//
//  BoardView.swift
//  Tohru
//
//  The task tree: groups, topics and untagged tasks, with a Done section at
//  the bottom. Native list, swipe actions, context menus and drag and drop;
//  headers select their subtree in selection mode. Search filtering comes from
//  `store.query`, bound to the field on the Search tab.
//

import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct BoardView: View {
    @Environment(TaskStore.self) private var store

    @State private var showingQuickAdd = false
    @State private var showingGroupComposer = false
    @State private var showingGroups = false
    @State private var pendingDeleteIDs: Set<String> = []
    @State private var showingImporter = false
    @State private var showingAlert = false
    @State private var alertMessage = ""
    @State private var detail: TaskRecord?
    @State private var selectionMode = false
    @State private var selected: Set<String> = []
    @State private var dragging: String?
    @State private var selectionFeedback = 0
    @State private var impactFeedback = 0

    var body: some View {
        @Bindable var store = store

        List {
            ForEach(store.rows) { row in
                rowView(row)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(TohruBackground())
        .refreshable {
            refresh()
            // Cancelling the pull just ends the wait.
            try? await Task.sleep(for: Timing.refreshMinimumDuration)
        }
        .navigationTitle(selectionMode ? "\(selected.count) selected" : "Tasks")
        .toolbarTitleDisplayMode(.large)
        .tohruNavigationBar()
        .tohruTabBar()
        .toolbar(selectionMode ? .hidden : .visible, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                leadingItem
            }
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

                commandMenu
            }

            if selectionMode {
                ToolbarItemGroup(placement: .bottomBar) {
                    selectionAction("Done", systemImage: "checkmark.circle") {
                        withAnimation(.snappy(duration: 0.24)) {
                            store.updateMany(selected, done: true)
                        }
                        exitSelection()
                    }

                    Spacer()

                    selectionAction("Archive", systemImage: "archivebox") {
                        store.updateMany(selected, archived: true)
                        exitSelection()
                    }

                    Spacer()

                    selectionAction("Copy", systemImage: "doc.on.doc") {
                        let chosen = store.tasks.filter { selected.contains($0.id) }
                        UIPasteboard.general.string = TaskCopy.format(chosen)
                        exitSelection()
                    }

                    Spacer()

                    selectionAction("Delete", systemImage: "trash", role: .destructive) {
                        pendingDeleteIDs = selected
                    }
                }
            }
        }
        .overlay {
            if store.rows.isEmpty {
                emptyState
                    .allowsHitTesting(false)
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
            title: pendingDeleteTitle,
            message: pendingDeleteMessage
        ) { ids in
            store.delete(ids)
            if selectionMode {
                exitSelection()
            }
        }
        .tohruFeedback(.selection, trigger: selectionFeedback)
        .tohruFeedback(.impact(weight: .light), trigger: impactFeedback)
    }

    // MARK: - Toolbar

    @ViewBuilder
    private var leadingItem: some View {
        if selectionMode {
            Button("Cancel") { exitSelection() }
        }
    }

    private var commandMenu: some View {
        Menu {
            Button {
                store.undo()
            } label: {
                Label("Undo", systemImage: "arrow.uturn.backward")
            }
            .disabled(!store.canUndo)

            Button {
                store.redo()
            } label: {
                Label("Redo", systemImage: "arrow.uturn.forward")
            }
            .disabled(!store.canRedo)

            Divider()

            Button {
                selectionMode = true
                selected = []
            } label: {
                Label("Select tasks", systemImage: "checkmark.circle")
            }

            Button {
                showingGroups = true
            } label: {
                Label("Groups", systemImage: "folder")
            }

            if !store.groupChips.isEmpty {
                Menu {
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
                } label: {
                    Label("Filter groups", systemImage: "line.3.horizontal.decrease.circle")
                }
            }

            Divider()

            Button {
                showingImporter = true
            } label: {
                Label("Import repository", systemImage: "tray.and.arrow.down")
            }
        } label: {
            Image(systemName: "ellipsis.circle")
                .foregroundStyle(Palette.ink)
        }
        .accessibilityLabel("More")
    }

    // MARK: - Rows

    @ViewBuilder
    private func rowView(_ row: TreeRow) -> some View {
        switch row.kind {
        case .group:
            headerRow(row, isDone: false)

        case .done:
            headerRow(row, isDone: true)

        case .untagged:
            headerRow(row, isDone: false)

        case .topic:
            headerRow(row, isDone: false)

        case .divider:
            Divider()
                .padding(.horizontal, 20)
                .padding(.vertical, 4)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)

        case .task:
            if let task = row.task {
                taskRow(task, row: row)
            }
        }
    }

    private func headerRow(_ row: TreeRow, isDone: Bool) -> some View {
        Button {
            if selectionMode {
                toggleSubtree(row.id)
            } else {
                withAnimation(.snappy(duration: 0.18)) {
                    store.toggleCollapsed(row.id)
                }
                selectionFeedback += 1
            }
        } label: {
            HStack(spacing: 10) {
                if selectionMode {
                    Image(systemName: subtreeSelected(row) ? "checkmark.circle.fill" : "circle")
                        .font(.footnote)
                        .foregroundStyle(subtreeSelected(row) ? Palette.accent : Palette.muted)
                        .frame(width: 14)
                } else {
                    Image(systemName: row.collapsed ? "chevron.right" : "chevron.down")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(Palette.muted)
                        .frame(width: 12)
                }

                Text(displayName(row))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(
                        Palette.group(
                            displayName(row),
                            isDone: isDone,
                            color: row.kind == .group
                                ? store.groupColor(for: displayName(row))
                                : nil
                        )
                    )
                    .lineLimit(1)

                Spacer(minLength: 8)

                if row.count > 0 {
                    Text("\(row.count)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(Palette.muted)
                        .contentTransition(.numericText())
                }
            }
            .padding(.leading, row.kind == .topic ? 18 : 0)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowInsets(EdgeInsets(top: 8, leading: 20, bottom: 2, trailing: 20))
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }

    private func taskRow(_ task: TaskRecord, row: TreeRow) -> some View {
        HStack(alignment: .center, spacing: 14) {
            if selectionMode {
                Image(systemName: selected.contains(task.id) ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(selected.contains(task.id) ? Palette.accent : Palette.muted)
                    .accessibilityLabel(selected.contains(task.id) ? "Selected" : "Not selected")
            } else {
                Button {
                    toggleDone(task)
                } label: {
                    Image(systemName: task.done ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(
                            task.done ? Palette.onAccent : Palette.muted,
                            task.done ? Palette.accent : Palette.muted
                        )
                        .contentTransition(.symbolEffect(.replace))
                        .symbolEffect(.bounce, value: task.done)
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(task.done ? "Mark open" : "Mark done")
            }

            Text(task.parsed.body)
                .font(.body.weight(.medium))
                .foregroundStyle(task.done ? Palette.muted : Palette.ink)
                .strikethrough(task.done)
                .lineLimit(3)
                .multilineTextAlignment(.leading)

            Spacer(minLength: 0)

            Image(systemName: "line.3.horizontal")
                .font(.caption)
                .foregroundStyle(Palette.muted)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 15)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 18))
        .opacity(dragging == task.id ? 0.4 : 1)
        .contentShape(RoundedRectangle(cornerRadius: 18))
        .onTapGesture {
            if selectionMode {
                toggleSelected(task.id)
            } else {
                detail = task
            }
        }
        .draggable(task.id) {
            Text(task.parsed.body)
                .font(.subheadline)
                .padding(8)
                .background(Palette.card, in: RoundedRectangle(cornerRadius: 8))
        }
        .dropDestination(for: String.self) { items, _ in
            guard let sourceID = items.first else { return false }
            return move(sourceID, before: task.id, siblingKey: row.siblingKey ?? "")
        } isTargeted: { targeted in
            dragging = targeted ? task.id : (dragging == task.id ? nil : dragging)
        }
        .contextMenu {
            if !selectionMode {
                Button {
                    toggleDone(task)
                } label: {
                    Label(task.done ? "Mark open" : "Mark done", systemImage: "checkmark.circle")
                }

                Button {
                    store.update(id: task.id, archived: true)
                } label: {
                    Label("Archive", systemImage: "archivebox")
                }

                ShareLink(item: TaskCopy.format([task])) {
                    Label("Share", systemImage: "square.and.arrow.up")
                }

                Divider()

                Button(role: .destructive) {
                    pendingDeleteIDs = [task.id]
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            if !selectionMode {
                Button(role: .destructive) {
                    pendingDeleteIDs = [task.id]
                } label: {
                    Label("Delete", systemImage: "trash")
                }

                Button {
                    store.update(id: task.id, archived: true)
                } label: {
                    Label("Archive", systemImage: "archivebox")
                }
                .tint(Palette.accent)
            }
        }
        .swipeActions(edge: .leading) {
            if !selectionMode {
                Button {
                    toggleDone(task)
                } label: {
                    Label(
                        task.done ? "Open" : "Done",
                        systemImage: task.done ? "arrow.uturn.backward" : "checkmark"
                    )
                }
                .tint(Palette.green)
            }
        }
        .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }

    @ViewBuilder
    private var emptyState: some View {
        if !store.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            ContentUnavailableView.search(text: store.query)
        } else if !store.filter.isEmpty {
            ContentUnavailableView(
                "No matching tasks",
                systemImage: "line.3.horizontal.decrease.circle",
                description: Text("Clear the group filter to see the board again.")
            )
        } else {
            ContentUnavailableView(
                "No tasks yet",
                systemImage: "checklist",
                description: Text("Capture the first thing you do not want to forget.")
            )
        }
    }

    // MARK: - Selection actions

    private func selectionAction(
        _ title: String,
        systemImage: String,
        role: ButtonRole? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(role: role, action: action) {
            Image(systemName: systemImage)
                .font(.title3)
                .frame(width: 44, height: 44)
        }
        .accessibilityLabel(title)
        .disabled(selected.isEmpty)
        .tint(role == .destructive ? Palette.red : Palette.accent)
    }

    // MARK: - Deletion

    private var pendingDeleteTitle: String {
        pendingDeleteIDs.count == 1
            ? "Delete task?"
            : "Delete \(pendingDeleteIDs.count) tasks?"
    }

    private var pendingDeleteMessage: String {
        if pendingDeleteIDs.count == 1,
           let task = store.tasks.first(where: { pendingDeleteIDs.contains($0.id) }) {
            return "\(task.parsed.body) will be permanently deleted."
        }
        return "These tasks will be permanently deleted."
    }

    // MARK: - Actions

    /// Keeps the checkmark and the row moving into Done in one animation
    /// transaction instead of snapping between sections.
    private func toggleDone(_ task: TaskRecord) {
        impactFeedback += 1
        withAnimation(.snappy(duration: 0.24)) {
            store.update(id: task.id, done: !task.done)
        }
    }

    private func refresh() {
        store.reload()
        store.recordVersionSnapshot()
        impactFeedback += 1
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

    private func toggleSelected(_ id: String) {
        if selected.contains(id) {
            selected.remove(id)
        } else {
            selected.insert(id)
        }
        selectionFeedback += 1
    }

    private func toggleSubtree(_ nodeKey: String) {
        let ids = TaskSelection.ids(forNode: nodeKey, tasks: store.tasks)
        if ids.isSubset(of: selected) {
            selected.subtract(ids)
        } else {
            selected.formUnion(ids)
        }
        selectionFeedback += 1
    }

    private func subtreeSelected(_ row: TreeRow) -> Bool {
        let ids = TaskSelection.ids(forNode: row.id, tasks: store.tasks)
        return !ids.isEmpty && ids.isSubset(of: selected)
    }

    private func exitSelection() {
        selectionMode = false
        selected = []
    }

    private func move(_ sourceID: String, before targetID: String, siblingKey: String) -> Bool {
        guard let source = store.rows.first(where: {
            $0.kind == .task && $0.task?.id == sourceID
        }), source.siblingKey == siblingKey, !source.doneSection else {
            return false
        }

        store.moveTask(sourceID, before: targetID, siblingKey: siblingKey)
        dragging = nil
        impactFeedback += 1
        return true
    }

    // MARK: - Helpers

    private func displayName(_ row: TreeRow) -> String {
        switch row.kind {
        case .done: return "Done"
        case .untagged: return "Ungrouped"
        case .topic: return row.topic ?? ""
        default: return row.prefix ?? ""
        }
    }
}

#Preview {
    NavigationStack {
        BoardView()
    }
    .environment(
        TaskStore(
            persistence: MemoryPersistence([
                TaskRecord(id: "1", title: "work(ui): fix layout", body: "# Notes\n- [ ] first"),
                TaskRecord(id: "2", title: "buy milk"),
            ]),
            seedDemo: false
        )
    )
    .environment(ThemeStore.shared)
}
