//
//  TaskStoreTests.swift
//  TohruTests
//
//  Store behaviour: create, update, bulk changes, undo, manual order and the
//  version-control mirror. Uses the in-memory persistence so the tests stay
//  independent of SwiftData.
//

import Foundation
import Testing
@testable import Tohru

@MainActor
struct TaskStoreTests {
    private func makeStore() -> (TaskStore, URL) {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("tohru-store-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let defaults = UserDefaults(suiteName: "tohru-tests-\(UUID().uuidString)")!
        let store = TaskStore(
            persistence: MemoryPersistence(),
            defaults: defaults,
            versionControl: RepositoryVersionControl(root: root.appendingPathComponent("repo")),
            seedDemo: false
        )
        return (store, root)
    }

    @Test func createParsesTheTitleGrammar() {
        let (store, root) = makeStore()
        defer { try? FileManager.default.removeItem(at: root) }

        let task = store.create(title: "work(ui): fix layout")!
        #expect(task.parsed.prefix == "work")
        #expect(task.parsed.topic == "ui")
        #expect(task.parsed.body == "fix layout")
        #expect(store.tasks.count == 1)
    }

    @Test func blankTitlesAreRejected() {
        let (store, root) = makeStore()
        defer { try? FileManager.default.removeItem(at: root) }
        #expect(store.create(title: "   ") == nil)
        #expect(store.tasks.isEmpty)
    }

    @Test func emptyGroupsCanBeCreatedListedAndDeleted() {
        let (store, root) = makeStore()
        defer { try? FileManager.default.removeItem(at: root) }

        #expect(store.createGroup("Home") == "home")
        #expect(store.groupChips == ["home"])
        #expect(store.rows.map(\.id) == ["p:home"])

        #expect(store.createGroup("home") == nil)
        #expect(store.createGroup("   ") == nil)

        store.deleteGroup("home")
        #expect(store.groupChips.isEmpty)
        #expect(store.rows.isEmpty)
    }

    @Test func groupsWithTasksAreNotDuplicatedExplicitly() {
        let (store, root) = makeStore()
        defer { try? FileManager.default.removeItem(at: root) }

        _ = store.create(title: "work: fix layout")
        #expect(store.createGroup("work") == nil)
        #expect(store.groupChips == ["work"])
    }

    @Test func updatesAndUndoRestore() {
        let (store, root) = makeStore()
        defer { try? FileManager.default.removeItem(at: root) }

        let task = store.create(title: "one")!
        store.update(id: task.id, done: true)
        #expect(store.tasks.first?.done == true)

        store.undo()
        #expect(store.tasks.first?.done == false)

        store.redo()
        #expect(store.tasks.first?.done == true)
    }

    @Test func bulkChangesApplyOnce() {
        let (store, root) = makeStore()
        defer { try? FileManager.default.removeItem(at: root) }

        let a = store.create(title: "a")!
        let b = store.create(title: "b")!
        store.updateMany([a.id, b.id], archived: true)

        #expect(store.archived.count == 2)
        #expect(store.open.isEmpty)

        store.undo()
        #expect(store.open.count == 2)
    }

    @Test func manualOrderFollowsADrag() {
        let (store, root) = makeStore()
        defer { try? FileManager.default.removeItem(at: root) }

        let alpha = store.create(title: "alpha")!
        let beta = store.create(title: "beta")!

        #expect(
            store.rows.filter { $0.kind == .task }.compactMap { $0.task?.id }
                == [beta.id, alpha.id]
        )

        store.moveTask(alpha.id, before: beta.id, siblingKey: "p:inbox")
        #expect(
            store.rows.filter { $0.kind == .task }.compactMap { $0.task?.id }
                == [alpha.id, beta.id]
        )
        #expect(store.order.forSibling("p:inbox") == ["k:\(alpha.id)", "k:\(beta.id)"])
    }

    @Test func versionControlMirrorsSaves() throws {
        let (store, root) = makeStore()
        defer { try? FileManager.default.removeItem(at: root) }

        _ = store.create(title: "work: one")
        _ = store.create(title: "two")

        let repository = GitRepository.open(at: root.appendingPathComponent("repo"))
        #expect(repository.exists())
        let value1 = try repository.log().count >= 1
        #expect(value1)
        let value2 = try repository.isClean()
        #expect(value2)
        let files = repository.worktreeFiles()
        #expect(files.contains { $0.hasPrefix("tasks/work/") })
        #expect(files.contains("tasks/_order.json"))
    }

    @Test func disablingHistoryStopsCommitting() throws {
        let (store, root) = makeStore()
        defer { try? FileManager.default.removeItem(at: root) }

        _ = store.create(title: "first")
        let repository = GitRepository.open(at: root.appendingPathComponent("repo"))
        let before = try repository.log().count

        store.versionHistoryEnabled = false
        _ = store.create(title: "second")

        let after = try repository.log().count
        #expect(after == before)
    }

    @Test func groupColorsArePersisted() {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("tohru-color-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let defaults = UserDefaults(suiteName: "tohru-color-\(UUID().uuidString)")!

        let store = TaskStore(
            persistence: MemoryPersistence(),
            defaults: defaults,
            seedDemo: false
        )
        #expect(store.createGroup("Home", color: .blue) == "home")
        #expect(store.groupColor(for: "home") == .blue)

        store.setGroupColor(.purple, for: "home")
        let reloaded = TaskStore(
            persistence: MemoryPersistence(),
            defaults: defaults,
            seedDemo: false
        )
        #expect(reloaded.groupColor(for: "home") == .purple)
        #expect(reloaded.settingsBackup().groupColors?["home"] == "purple")

        reloaded.deleteGroup("home")
        #expect(reloaded.groupColor(for: "home") == nil)
    }

    @Test func deletingADerivedGroupKeepsItsColor() {
        let (store, root) = makeStore()
        defer { try? FileManager.default.removeItem(at: root) }

        _ = store.create(title: "work: one")
        store.setGroupColor(.blue, for: "work")

        store.deleteGroup("work")

        #expect(store.groupChips == ["work"])
        #expect(store.groupColor(for: "work") == .blue)
    }

    @Test func resetClearsEverything() {
        let (store, root) = makeStore()
        defer { try? FileManager.default.removeItem(at: root) }

        _ = store.create(title: "one")
        _ = store.create(title: "two")
        _ = store.createGroup("home", color: .green)
        store.resetAll()

        #expect(store.tasks.isEmpty)
        #expect(store.groups.isEmpty)
        #expect(store.groupColors.isEmpty)
        #expect(store.rows.isEmpty)
        #expect(store.order == TaskOrder())
        #expect(store.canUndo)
    }
}
