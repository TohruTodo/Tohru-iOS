//
//  RootView.swift
//  Tohru
//
//  Two content tabs, a settings tab, and a separated search tab whose field
//  expands in the tab bar. The system tab bar handles selection, accessibility,
//  the keyboard and hiding on pushed screens; the cream palette is applied
//  through the tab bar appearance.
//

import SwiftUI

enum AppTab: Hashable {
    case tasks
    case manage
    case settings
    case search
}

struct RootView: View {
    @Environment(TaskStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("theme-mode") private var themeRaw = ThemeMode.system.rawValue

    @State private var tab: AppTab = .tasks

    var body: some View {
        @Bindable var store = store

        TabView(selection: $tab) {
            Tab("Tasks", systemImage: "checklist", value: .tasks) {
                NavigationStack {
                    BoardView()
                }
            }

            Tab("Manage", systemImage: "square.grid.2x2", value: .manage) {
                NavigationStack {
                    ManageView()
                }
            }

            Tab("Settings", systemImage: "gearshape", value: .settings) {
                NavigationStack {
                    SettingsView()
                }
            }

            Tab("Search", systemImage: "magnifyingglass", value: .search, role: .search) {
                NavigationStack {
                    BoardView()
                        .searchable(text: $store.query, prompt: "Search tasks")
                }
            }
        }
        .tabViewSearchActivation(.searchTabSelection)
        .tint(Palette.accent)
        .toolbarBackground(Palette.canvas, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .background(TohruBackground())
        .preferredColorScheme(ThemeMode(rawValue: themeRaw)?.colorScheme)
        .onChange(of: tab) { _, newTab in
            // The query belongs to the search tab; leaving it resets the filter
            // instead of silently filtering the other tabs.
            if newTab != .search {
                store.query = ""
            }
        }
        .onChange(of: scenePhase) { _, phase in
            // Intents and the widget can add tasks while the app is in the
            // background; reload when it comes back to the foreground.
            if phase == .active {
                store.reload()
            }
        }
    }
}

#Preview {
    RootView()
        .environment(TaskStore(persistence: MemoryPersistence([
            TaskRecord(id: "1", title: "work(ui): fix layout", body: "# Notes\n- [ ] first"),
            TaskRecord(id: "2", title: "buy milk"),
        ]), seedDemo: false))
        .environment(ThemeStore.shared)
}
