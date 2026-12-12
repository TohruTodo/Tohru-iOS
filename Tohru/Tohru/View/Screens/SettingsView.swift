//
//  SettingsView.swift
//  Tohru
//
//  Appearance, feedback, filing prefixes, version history, data import and
//  export, the demo content and the reset control.
//

import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(TaskStore.self) private var store
    @Environment(ThemeStore.self) private var themeStore

    @AppStorage("theme-mode") private var themeRaw = ThemeMode.system.rawValue
    @AppStorage("haptics") private var haptics = true

    @State private var showingRepositoryImporter = false
    @State private var showingBackupImporter = false
    @State private var showingReset = false

    @State private var inboxText = ""
    @State private var noteText = ""

    @State private var tasksExportURL: URL?
    @State private var settingsExportURL: URL?
    @State private var diagnosticsURL: URL?
    @State private var statusLine: String?

    private var theme: Binding<ThemeMode> {
        Binding(
            get: { ThemeMode(rawValue: themeRaw) ?? .system },
            set: { themeRaw = $0.rawValue }
        )
    }

    var body: some View {
        @Bindable var store = store

        Form {
            Section {
                Picker("Theme", selection: theme) {
                    ForEach(ThemeMode.allCases) { mode in
                        Text(mode.label).tag(mode)
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("Palette")
                        .font(.subheadline)
                        .foregroundStyle(Palette.muted)

                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: 150), spacing: 10)],
                        spacing: 10
                    ) {
                        ForEach(ThemePreset.allCases) { preset in
                            Button {
                                themeStore.preset = preset
                            } label: {
                                ThemeSwatch(
                                    preset: preset,
                                    isSelected: themeStore.preset == preset
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.vertical, 4)
                .animation(.easeInOut(duration: 0.2), value: themeStore.preset)
                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 12, trailing: 16))
                .listRowBackground(Color.clear)
            } header: {
                Text("Appearance")
            } footer: {
                Text("The palette sets the canvas, cards and accent. Light, Dark and Black still control brightness.")
            }

            Section("Feedback") {
                Toggle("Haptics", isOn: $haptics)
            }

            Section {
                TextField("Inbox prefixes", text: $inboxText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .onSubmit(commitFiling)
                TextField("Note prefixes", text: $noteText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .onSubmit(commitFiling)

                NavigationLink {
                    GroupListView()
                } label: {
                    Label("Groups", systemImage: "folder")
                }
            } header: {
                Text("Filing")
            } footer: {
                Text("Titles starting with an inbox prefix stay ungrouped. Note prefixes are left out of the counters and the group chips. Separate several values with commas.")
            }

            Section {
                Toggle("Version history", isOn: $store.versionHistoryEnabled)
                if store.versionHistoryEnabled {
                    NavigationLink {
                        HistoryView()
                    } label: {
                        Label("Browse commits", systemImage: "clock.arrow.circlepath")
                    }
                }
            } header: {
                Text("Version history")
            } footer: {
                Text("Every save is committed to a local Markdown repository. Nothing is fetched or pushed automatically.")
            }

            Section {
                Button {
                    exportTasks()
                } label: {
                    Label("Export tasks", systemImage: "square.and.arrow.up")
                }
                if let tasksExportURL {
                    ShareLink(item: tasksExportURL) {
                        Label("Share task export", systemImage: "doc.zipper")
                    }
                }

                Button {
                    showingRepositoryImporter = true
                } label: {
                    Label("Import repository", systemImage: "square.and.arrow.down")
                }
            } header: {
                Text("Tasks")
            } footer: {
                Text("Import reads a Tohru repository: Markdown files under tasks/, folder state for done and archived, and _order.json. Tasks with the same id keep the newest edit.")
            }

            Section("Settings backup") {
                Button {
                    exportSettings()
                } label: {
                    Label("Export settings", systemImage: "arrow.up.doc")
                }
                if let settingsExportURL {
                    ShareLink(item: settingsExportURL) {
                        Label("Share settings file", systemImage: "doc")
                    }
                }

                Button {
                    showingBackupImporter = true
                } label: {
                    Label("Restore settings", systemImage: "arrow.down.doc")
                }
            }

            Section("Diagnostics") {
                Button {
                    exportDiagnostics()
                } label: {
                    Label("Export diagnostics", systemImage: "stethoscope")
                }
                if let diagnosticsURL {
                    ShareLink(item: diagnosticsURL) {
                        Label("Share diagnostics", systemImage: "doc.text")
                    }
                }
            }

            Section("Demo") {
                Button {
                    store.loadDemoTasks()
                    statusLine = "Demo tasks added."
                } label: {
                    Label("Load demo tasks", systemImage: "sparkles")
                }
            }

            if let statusLine {
                Section {
                    Text(statusLine)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Library") {
                LabeledContent("Tasks", value: "\(store.tasks.count)")
                LabeledContent("Groups", value: "\(store.groupChips.count)")
                LabeledContent("Version", value: appVersion)
            }

            Section {
                Button(role: .destructive) {
                    showingReset = true
                } label: {
                    Label("Delete all tasks", systemImage: "trash")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(TohruBackground())
        .tint(Palette.accent)
        .tohruFeedback(.selection, trigger: themeStore.preset)
        .navigationTitle("Settings")
        .toolbarTitleDisplayMode(.large)
        .tohruNavigationBar()
        .onAppear {
            inboxText = TaskSettings.encode(store.inboxPrefixes)
            noteText = TaskSettings.encode(store.notePrefixes)
        }
        .onDisappear(perform: commitFiling)
        .fileImporter(
            isPresented: $showingRepositoryImporter,
            allowedContentTypes: [.folder],
            allowsMultipleSelection: false
        ) { result in
            importRepository(result)
        }
        .fileImporter(
            isPresented: $showingBackupImporter,
            allowedContentTypes: [.json],
            allowsMultipleSelection: false
        ) { result in
            restoreSettings(result)
        }
        .confirmationDialog(
            "Delete every task?",
            isPresented: $showingReset,
            titleVisibility: .visible
        ) {
            Button("Delete all tasks", role: .destructive) {
                store.resetAll()
                statusLine = "All tasks deleted."
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes every task on this device. Exports are not affected.")
        }
    }

    // MARK: - Actions

    private func commitFiling() {
        store.inboxPrefixes = TaskSettings.parseList(inboxText)
        store.notePrefixes = TaskSettings.parseList(noteText)
    }

    private var appVersion: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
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
            tasksExportURL = result.directory
            statusLine = "Exported \(result.written) tasks."
        } catch {
            statusLine = "Export failed: \(error.localizedDescription)"
        }
    }

    private func exportSettings() {
        do {
            let data = try store.settingsBackup().encoded()
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("Tohru Settings.json")
            try data.write(to: url, options: .atomic)
            settingsExportURL = url
            statusLine = "Settings exported."
        } catch {
            statusLine = "Settings export failed: \(error.localizedDescription)"
        }
    }

    private func exportDiagnostics() {
        let text = Diagnostics.report(store: store)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("Tohru Diagnostics.txt")
        do {
            try Data(text.utf8).write(to: url, options: .atomic)
            diagnosticsURL = url
            statusLine = "Diagnostics exported."
        } catch {
            statusLine = "Diagnostics failed: \(error.localizedDescription)"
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
            statusLine = summary + "."
        case let .failure(error):
            statusLine = "Import failed: \(error.localizedDescription)"
        }
    }

    private func restoreSettings(_ result: Result<[URL], Error>) {
        switch result {
        case let .success(urls):
            guard let url = urls.first else { return }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }

            do {
                let data = try Data(contentsOf: url)
                let backup = try SettingsBackup.decode(data)
                store.apply(backup)
                inboxText = TaskSettings.encode(store.inboxPrefixes)
                noteText = TaskSettings.encode(store.notePrefixes)
                statusLine = "Settings restored."
            } catch {
                statusLine = "Restore failed: \(error.localizedDescription)"
            }
        case let .failure(error):
            statusLine = "Restore failed: \(error.localizedDescription)"
        }
    }
}

#Preview {
    NavigationStack {
        SettingsView()
    }
    .environment(TaskStore(persistence: MemoryPersistence(), seedDemo: false))
    .environment(ThemeStore.shared)
}
