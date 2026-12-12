//
//  DemoAndBackupTests.swift
//  TohruTests
//
//  Demo content must be valid data the board can render, and settings backups
//  must round trip without losing fields.
//

import Foundation
import Testing
@testable import Tohru

struct DemoDataTests {
    @Test func demoCoversBothGroups() {
        let tasks = DemoData.tasks()
        #expect(tasks.count == 12)
        #expect(Set(tasks.compactMap { $0.parsed.prefix }) == ["work", "account"])
        #expect(Set(tasks.map(\.id)).count == tasks.count)
        #expect(tasks.contains { $0.done })
        #expect(tasks.contains { $0.archived })
        #expect(tasks.contains { $0.parsed.topic != nil })
        #expect(tasks.contains { $0.parsed.prefix == nil })
    }

    @Test func demoTitlesParseToTheirBodies() {
        for task in DemoData.tasks() {
            #expect(!task.parsed.body.trimmingCharacters(in: .whitespaces).isEmpty)
            #expect(TaskParser.parse(task.title).prefix == task.parsed.prefix)
        }
    }

    @Test func demoBodiesExerciseMarkdown() {
        let withBody = DemoData.tasks().filter { !$0.body.isEmpty }
        #expect(withBody.count >= 4)
        #expect(withBody.contains { !MarkdownDocument.headings($0.body).isEmpty })
        #expect(withBody.contains { !MarkdownDocument.checkboxes($0.body).isEmpty })
        #expect(withBody.contains { !MarkdownDocument.blocks($0.body).isEmpty })
    }

    @Test func demoBuildsABoard() {
        let rows = TaskTree.rows(tasks: DemoData.tasks())
        let headers = rows.filter { $0.kind == .group }.compactMap(\.prefix)
        #expect(headers.contains("work"))
        #expect(headers.contains("account"))
        #expect(rows.contains { $0.kind == .done })
        #expect(rows.filter { $0.kind == .task }.count > 0)
    }

    @Test func demoReadmesMatchTheGroups() {
        let labels = DemoData.readmes().map(\.label)
        #expect(labels == ["work", "account"])
    }
}

struct SettingsBackupTests {
    @Test func roundTripsThroughJSON() throws {
        let original = SettingsBackup(
            themeMode: "dark",
            themePreset: "stone",
            haptics: false,
            versionHistory: false,
            inboxPrefixes: "hộp, inbox",
            notePrefixes: "note",
            archivedTaskCount: 3,
            groups: ["home"],
            groupColors: ["home": "blue"]
        )
        let restored = try SettingsBackup.decode(original.encoded())
        #expect(restored == original)
        #expect(restored.themePreset == "stone")
        #expect(restored.groupColors == ["home": "blue"])
    }

    @Test func rejectsANewerFormat() throws {
        let future = SettingsBackup(schemaVersion: 99)
        #expect(throws: (any Error).self) {
            _ = try SettingsBackup.decode(future.encoded())
        }
    }

    @Test func readsDefaultsWhenNothingIsStored() {
        let suite = UserDefaults(suiteName: "backup-empty-\(UUID().uuidString)")!
        let backup = SettingsBackup.read(from: suite)
        #expect(backup.themeMode == "system")
        #expect(backup.themePreset == nil)
        #expect(backup.haptics)
        #expect(backup.versionHistory)
        #expect(backup.inboxPrefixes == "inbox")
        #expect(backup.notePrefixes == "note")
    }

    @Test func writesAndReadsBack() {
        let suite = UserDefaults(suiteName: "backup-\(UUID().uuidString)")!
        var backup = SettingsBackup.read(from: suite)
        backup.themeMode = "black"
        backup.themePreset = "sage"
        backup.haptics = false
        backup.inboxPrefixes = "hộp"
        backup.groups = ["home"]
        backup.groupColors = ["home": "red"]
        backup.write(to: suite)

        let restored = SettingsBackup.read(from: suite)
        #expect(restored.themeMode == "black")
        #expect(restored.themePreset == "sage")
        #expect(!restored.haptics)
        #expect(restored.inboxPrefixes == "hộp")
        #expect(restored.groupColors == ["home": "red"])
    }
}

@MainActor
struct DemoSeedingTests {
    private func store() -> (TaskStore, URL) {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("tohru-demo-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let defaults = UserDefaults(suiteName: "tohru-demo-\(UUID().uuidString)")!
        return (
            TaskStore(
                persistence: MemoryPersistence(),
                defaults: defaults,
                versionControl: nil
            ),
            root
        )
    }

    @Test func seedsOnceOnAnEmptyStore() {
        let (store, root) = store()
        defer { try? FileManager.default.removeItem(at: root) }

        #expect(store.tasks.count == 12)
        store.resetAll()
        store.seedDemoIfNeeded()
        #expect(store.tasks.isEmpty)
    }

    @Test func demoDoesNotDuplicateWhenLoadedTwice() {
        let (store, root) = store()
        defer { try? FileManager.default.removeItem(at: root) }

        store.loadDemoTasks()
        #expect(store.tasks.count == 12)
        #expect(Set(store.tasks.map(\.id)).count == 12)
    }

    @Test func notePrefixesAreOutsideTheCounters() {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("tohru-note-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let store = TaskStore(
            persistence: MemoryPersistence(),
            defaults: UserDefaults(suiteName: "tohru-note-\(UUID().uuidString)")!,
            seedDemo: false
        )
        _ = store.create(title: "work: one")
        _ = store.create(title: "note: remember this")

        #expect(store.stats.total == 1)
        #expect(store.groupChips == ["work"])
    }
}
