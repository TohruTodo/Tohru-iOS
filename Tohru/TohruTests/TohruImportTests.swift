//
//  TohruImportTests.swift
//  TohruTests
//
//  Round trips through the on-disk format. This is the migration path for a
//  repository written by the Android app, so it must stay lossless for the
//  fields the app owns.
//

import Foundation
import Testing
@testable import Tohru

struct TohruImportTests {
    private func makeDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("tohru-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test func exportThenImportKeepsTasksOrderAndNotes() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let tasks = [
            TaskRecord(
                id: "1-0001",
                title: "Nhóm_Công_Việc(báo cáo): Việc",
                created: 10,
                updated: 20,
                body: "body one"
            ),
            TaskRecord(id: "2-0002", title: "one", done: true, created: 11, updated: 21),
        ]
        let order = TaskOrder(
            groups: ["nhóm công việc"],
            children: ["nhóm công việc": ["k:1-0001"]]
        )

        try TohruExport.write(
            tasks: tasks,
            readmes: [ReadmeDoc(segments: ["nhóm_công_việc"], body: "notes")],
            order: order,
            to: directory
        )

        let imported = TohruImport.read(directory: directory)
        #expect(imported.tasks.count == 2)
        #expect(imported.skipped.isEmpty)
        #expect(imported.order == order)
        #expect(imported.readmes.first?.body == "notes")

        let byID = Dictionary(uniqueKeysWithValues: imported.tasks.map { ($0.id, $0) })
        #expect(byID["1-0001"]?.title == "Nhóm_Công_Việc(báo cáo): Việc")
        #expect(byID["1-0001"]?.body == "body one")
        #expect(byID["2-0002"]?.done == true)
    }

    @Test func importsAFlatTasksDirectory() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let file = directory.appendingPathComponent("9-0009_note.md")
        try """
        ---
        id: 9-0009
        title: note
        created: 1
        updated: 2
        ---
        hello
        """.write(to: file, atomically: true, encoding: .utf8)

        let imported = TohruImport.read(directory: directory)
        #expect(imported.tasks.count == 1)
        #expect(imported.tasks.first?.body == "hello")
    }

    @Test func invalidFilesAreReportedNotDropped() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        try "no frontmatter here".write(
            to: directory.appendingPathComponent("bad.md"),
            atomically: true,
            encoding: .utf8
        )

        let imported = TohruImport.read(directory: directory)
        #expect(imported.tasks.isEmpty)
        #expect(imported.skipped == ["bad.md"])
    }

    @Test func duplicateIdsKeepTheNewestEdit() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let older = """
        ---
        id: 1-0001
        title: older
        created: 1
        updated: 10
        ---
        old
        """
        let newer = """
        ---
        id: 1-0001
        title: newer
        created: 1
        updated: 99
        ---
        new
        """
        try older.write(to: directory.appendingPathComponent("a.md"), atomically: true, encoding: .utf8)
        try newer.write(to: directory.appendingPathComponent("b.md"), atomically: true, encoding: .utf8)

        let imported = TohruImport.read(directory: directory)
        #expect(imported.tasks.count == 1)
        #expect(imported.tasks.first?.title == "newer")
    }

    @Test func missingTasksDirectoryIsReported() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let missing = directory.appendingPathComponent("nope", isDirectory: true)
        let imported = TohruImport.read(directory: missing)
        #expect(imported.tasks.isEmpty)
        #expect(imported.skipped == ["tasks/ not found"])
    }
}
