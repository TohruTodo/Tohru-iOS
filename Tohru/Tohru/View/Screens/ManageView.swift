//
//  ManageView.swift
//  Tohru
//
//  The management screen: version history, counters, folder notes, archive
//  and a two-column task grid. Task search lives on the Search tab.
//

import SwiftUI
import UniformTypeIdentifiers

struct ManageView: View {
    @Environment(TaskStore.self) private var store

    @State private var showingQuickAdd = false
    @State private var showingGroupComposer = false
    @State private var showingGroups = false
    @State private var pendingDeleteIDs: Set<String> = []
    @State private var showingImporter = false
    @State private var showingExport = false
    @State private var showingAlert = false
    @State private var alertMessage = ""
    @State private var detail: TaskRecord?
    @State private var exportURL: URL?
    @State private var selectionFeedback = 0
    @State private var impactFeedback = 0

    private var tasks: [TaskRecord] {
        TaskSorting.alphabetical(
            store.open.filter { store.filter.matches($0) }
        )
    }

    private var columns: [GridItem] {
        [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
    }

    var body: some View {
        @Bindable var store = store

        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                GitPanelCard(
                    onExport: exportTasks,
                    onImport: { showingImporter = true }
                )

                statsRow

                if !store.readmes.isEmpty {
                    NavigationLink {
                        ReadmeListView()
                    } label: {
                        LinkCard(
                            title: "Readme",
                            systemImage: "doc.text.fill",
                            detail: "\(store.readmes.count)",
                            tint: Palette.green
                        )
                    }
                    .buttonStyle(.plain)
                }

                if !store.archived.isEmpty {
                    NavigationLink {
                        ArchiveView()
                    } label: {
                        LinkCard(
                            title: "Archive",
                            systemImage: "archivebox.fill",
                            detail: "\(store.archived.count)"
                        )
                    }
                    .buttonStyle(.plain)
                }

                if tasks.isEmpty {
                    emptyState
                } else {
                    LazyVGrid(columns: columns, alignment: .leading, spacing: 12) {
                        ForEach(tasks) { task in
                            Button {
                                detail = task
                            } label: {
                                TaskCard(task: task)
                            }
                            .buttonStyle(.plain)
                            .contextMenu { contextMenu(for: task) }
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)
            .padding(.bottom, 24)
        }
        .background(TohruBackground())
        .refreshable {
            refresh()
            // Cancelling the pull just ends the wait.
            try? await Task.sleep(for: Timing.manageRefreshMinimumDuration)
        }
        .navigationTitle("Manage")
        .toolbarTitleDisplayMode(.large)
        .tohruNavigationBar()
        .tohruTabBar()
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Menu {
                    Button {
                        showingQuickAdd = true
                    } label: {
                        Label("New task", systemImage: "square.and.pencil")
                    }

                    Button {
                        showingGroupComposer = true
                    } label: {
                        Label("New group", systemImage: "folder.badge.plus")
                    }
                } label: {
                    Image(systemName: "plus")
                        .foregroundStyle(Palette.ink)
                }
                .accessibilityLabel("Create")

                overflowMenu
            }
        }
        .sheet(isPresented: $showingQuickAdd) {
            QuickAddView()
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
                .presentationBackground(Palette.canvas)
        }
        .sheet(isPresented: $showingGroupComposer) {
            GroupComposerView()
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .presentationBackground(Palette.canvas)
        }
        .navigationDestination(isPresented: $showingGroups) {
            GroupListView()
        }
        .sheet(item: $detail) { task in
            NavigationStack { TaskDetailView(task: task) }
                .presentationDragIndicator(.visible)
                .presentationBackground(Palette.canvas)
        }
        .sheet(isPresented: $showingExport) {
            if let exportURL {
                ExportShareView(url: exportURL)
            }
        }
        .fileImporter(
            isPresented: $showingImporter,
            allowedContentTypes: [.folder],
            allowsMultipleSelection: false
        ) { result in
            importRepository(result)
        }
        .alert("Tohru", isPresented: $showingAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(alertMessage)
        }
        .tohruDeleteConfirmation(
            ids: $pendingDeleteIDs,
            title: "Delete task?",
            message: pendingDeleteMessage
        ) { ids in
            store.delete(ids)
        }
        .tohruFeedback(.selection, trigger: selectionFeedback)
        .tohruFeedback(.impact(weight: .light), trigger: impactFeedback)
    }

    // MARK: - Sections

    private var filterMenu: some View {
        Menu {
            if store.groupChips.isEmpty {
                Text("No groups yet")
            } else {
                ForEach(store.groupChips, id: \.self) { group in
                    Button {
                        store.filter = store.filter.toggleGroup(group)
                        selectionFeedback += 1
                    } label: {
                        if store.filter.groups.contains(group) {
                            Label(group, systemImage: "checkmark")
                        } else {
                            Text(group)
                        }
                    }
                }

                if !store.filter.isEmpty {
                    Divider()
                    Button("Clear filters") {
                        store.filter = TaskFilter()
                    }
                }
            }
        } label: {
            Label(
                "Filter groups",
                systemImage: store.filter.isEmpty
                    ? "line.3.horizontal.decrease.circle"
                    : "line.3.horizontal.decrease.circle.fill"
            )
        }
    }

    private var overflowMenu: some View {
        Menu {
            filterMenu

            Divider()

            Button {
                showingImporter = true
            } label: {
                Label("Import repository", systemImage: "tray.and.arrow.down")
            }

            Button {
                exportTasks()
            } label: {
                Label("Export tasks", systemImage: "square.and.arrow.up")
            }

            Divider()

            Button {
                showingGroups = true
            } label: {
                Label("Groups", systemImage: "folder")
            }
        } label: {
            Image(systemName: "ellipsis.circle")
                .foregroundStyle(store.filter.isEmpty ? Palette.ink : Palette.accent)
        }
        .accessibilityLabel("More")
    }

    private var statsRow: some View {
        HStack(spacing: 20) {
            stat("\(store.stats.total)", "Total", color: Palette.ink)
            stat("\(store.stats.open)", "Open", color: Palette.red)
            stat("\(store.stats.done)", "Done", color: Palette.ink)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 4)
        .padding(.top, 2)
    }

    private func stat(_ value: String, _ label: String, color: Color) -> some View {
        HStack(spacing: 5) {
            Text(value)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(color)
                .contentTransition(.numericText())
            Text(label)
                .font(.subheadline)
                .foregroundStyle(Palette.ink)
        }
        .monospacedDigit()
    }

    private var emptyState: some View {
        ContentUnavailableView(
            "Nothing open",
            systemImage: "checkmark.circle",
            description: Text("Every task is done or archived.")
        )
        .padding(.top, 40)
    }

    @ViewBuilder
    private func contextMenu(for task: TaskRecord) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.24)) {
                store.update(id: task.id, done: true)
            }
        } label: {
            Label("Mark done", systemImage: "checkmark.circle")
        }

        Button {
            store.update(id: task.id, archived: true)
        } label: {
            Label("Archive", systemImage: "archivebox")
        }

        Divider()

        Button(role: .destructive) {
            pendingDeleteIDs = [task.id]
        } label: {
            Label("Delete", systemImage: "trash")
        }
    }

    // MARK: - Deletion

    private var pendingDeleteMessage: String {
        if let task = store.tasks.first(where: { pendingDeleteIDs.contains($0.id) }) {
            return "\(task.parsed.body) will be permanently deleted."
        }
        return "This task will be permanently deleted."
    }

    // MARK: - Actions

    private func refresh() {
        store.reload()
        store.recordVersionSnapshot()
        impactFeedback += 1
    }

    private func exportTasks() {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("Tohru Export", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let result = try TohruExport.write(
                tasks: store.tasks,
                readmes: store.readmes,
                order: store.order,
                to: directory
            )
            exportURL = result.directory
            showingExport = true
        } catch {
            alertMessage = "Export failed: \(error.localizedDescription)"
            showingAlert = true
        }
    }

    private func importRepository(_ result: Result<[URL], Error>) {
        switch result {
        case let .success(urls):
            guard let url = urls.first else { return }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }

            let imported = TohruImport.read(directory: url)
            store.merge(imported)

            var summary = "Imported \(imported.tasks.count) tasks"
            if !imported.skipped.isEmpty {
                summary += ", skipped \(imported.skipped.count)"
            }
            alertMessage = summary + "."
            showingAlert = true
        case let .failure(error):
            alertMessage = "Import failed: \(error.localizedDescription)"
            showingAlert = true
        }
    }
}

#Preview {
    NavigationStack {
        ManageView()
    }
    .environment(
        TaskStore(
            persistence: MemoryPersistence([
                TaskRecord(id: "1", title: "work(ui): fix layout"),
                TaskRecord(id: "2", title: "buy milk"),
            ]),
            seedDemo: false
        )
    )
    .environment(ThemeStore.shared)
}
