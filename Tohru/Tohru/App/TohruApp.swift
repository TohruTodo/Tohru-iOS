//
//  TohruApp.swift
//  Tohru
//

import SwiftUI

@main
struct TohruApp: App {
    @State private var store: TaskStore

    init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let versionControl = RepositoryVersionControl(
            root: support.appendingPathComponent("repo", isDirectory: true)
        )

        if let container = TohruData.container {
            _store = State(
                initialValue: TaskStore(
                    persistence: SwiftDataPersistence(container: container),
                    versionControl: versionControl
                )
            )
        } else {
            // A corrupted or unreadable store must not block capture.
            _store = State(
                initialValue: TaskStore(
                    persistence: MemoryPersistence(),
                    versionControl: versionControl
                )
            )
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(ThemeStore.shared)
        }
    }
}
