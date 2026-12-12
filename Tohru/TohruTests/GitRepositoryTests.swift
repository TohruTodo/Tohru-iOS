//
//  GitRepositoryTests.swift
//  TohruTests
//
//  Exercises the local Git engine without shelling out: iOS has no `git`
//  binary. The cross-check against the real CLI lives in the development
//  harness; these tests pin the engine's own contract.
//

import Foundation
import Testing
@testable import Tohru

struct GitRepositoryTests {
    private func makeRepository() throws -> (GitRepository, URL) {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("tohru-git-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        return (try GitRepository.create(at: root), root)
    }

    @discardableResult
    private func write(_ relative: String, _ text: String, in root: URL) throws -> URL {
        let url = root.appendingPathComponent(relative)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try Data(text.utf8).write(to: url)
        return url
    }

    @Test func commitCreatesObjectsAndHistory() throws {
        let (repository, root) = try makeRepository()
        defer { try? FileManager.default.removeItem(at: root) }

        try write("tasks/1-0001_one.md", "one", in: root)
        try write("tasks/group/2-0002_two.md", "two", in: root)

        let first = try repository.commit(message: "chore(tasks): autosave")
        #expect(first != nil)

        let history = try repository.log()
        #expect(history.count == 1)
        #expect(history.first?.subject == "chore(tasks): autosave")
        #expect(history.first?.author == "Tohru")
        #expect(history.first?.email == "tohru@localhost")
        #expect(history.first?.parents.isEmpty == true)

        let value3 = try repository.isClean()

        #expect(value3)
        let value4 = try repository.head() == first
        #expect(value4)
    }

    @Test func unchangedWorktreeDoesNotCommit() throws {
        let (repository, root) = try makeRepository()
        defer { try? FileManager.default.removeItem(at: root) }

        try write("tasks/a.md", "a", in: root)
        let value5 = try repository.commit(message: "one") != nil
        #expect(value5)
        let value6 = try repository.commit(message: "two") == nil
        #expect(value6)
        let value7 = try repository.log().count == 1
        #expect(value7)
    }

    @Test func editsAndDeletionsProduceNewCommits() throws {
        let (repository, root) = try makeRepository()
        defer { try? FileManager.default.removeItem(at: root) }

        let file = try write("tasks/a.md", "first", in: root)
        let first = try repository.commit(message: "one")

        try Data("second".utf8).write(to: file)
        let second = try repository.commit(message: "two")
        #expect(second != first)
        let value8 = try repository.log().count == 2
        #expect(value8)
        let value9 = try repository.isClean()
        #expect(value9)
        try FileManager.default.removeItem(at: file)
        let third = try repository.commit(message: "three")
        #expect(third != nil)
        let value10 = try repository.isClean()
        #expect(value10)
    }

    @Test func countCommitsWalksTheChainAndCaps() throws {
        let (repository, root) = try makeRepository()
        defer { try? FileManager.default.removeItem(at: root) }

        let file = try write("tasks/a.md", "one", in: root)
        try repository.commit(message: "one")
        try Data("two".utf8).write(to: file)
        try repository.commit(message: "two")
        try Data("three".utf8).write(to: file)
        try repository.commit(message: "three")

        let all = try repository.countCommits()
        #expect(all.count == 3)
        #expect(all.capped == false)

        let capped = try repository.countCommits(limit: 2)
        #expect(capped.count == 2)
        #expect(capped.capped == true)
    }

    @Test func blobsRoundTripThroughZlib() throws {
        let (repository, root) = try makeRepository()
        defer { try? FileManager.default.removeItem(at: root) }

        var bytes = Data()
        for value in 0...255 { bytes.append(UInt8(value)) }
        bytes.append(contentsOf: [UInt8](repeating: 0, count: 2048))

        let oid = try repository.objects.write(.blob, bytes)
        let object = try repository.objects.read(oid)
        #expect(object.type == .blob)
        #expect(object.body == bytes)
    }

    @Test func emptyBlobRoundTrips() throws {
        let (repository, root) = try makeRepository()
        defer { try? FileManager.default.removeItem(at: root) }

        let oid = try repository.objects.write(.blob, Data())
        let value11 = try repository.objects.read(oid).body.isEmpty
        #expect(value11)
    }

    @Test func indexIsWrittenForOtherGitClients() throws {
        let (repository, root) = try makeRepository()
        defer { try? FileManager.default.removeItem(at: root) }

        try write("tasks/a.md", "a", in: root)
        try repository.commit(message: "one")

        let index = try Data(contentsOf: repository.indexURL)
        #expect(index.count > 12)
        #expect(String(decoding: index.prefix(4), as: UTF8.self) == "DIRC")
        // Version 2, then the entry count.
        #expect(index[4] == 0 && index[5] == 0 && index[6] == 0 && index[7] == 2)
        #expect(index[11] == 1)
    }

    @Test func orderFileIsTracked() throws {
        let (repository, root) = try makeRepository()
        defer { try? FileManager.default.removeItem(at: root) }

        try write("tasks/_order.json", "{}", in: root)
        try write("tasks/a.md", "a", in: root)
        try repository.commit(message: "one")
        #expect(repository.worktreeFiles() == ["tasks/_order.json", "tasks/a.md"])
    }

    @Test func onlyTheTasksTreeIsTracked() throws {
        let (repository, root) = try makeRepository()
        defer { try? FileManager.default.removeItem(at: root) }

        try write("tasks/a.md", "a", in: root)
        try write("notes.txt", "outside", in: root)
        try repository.commit(message: "one")
        #expect(repository.worktreeFiles() == ["tasks/a.md"])
    }

    @Test func branchesListAndHeadFollowMain() throws {
        let (repository, root) = try makeRepository()
        defer { try? FileManager.default.removeItem(at: root) }

        try write("tasks/a.md", "a", in: root)
        try repository.commit(message: "one")
        let value12 = try repository.branches() == ["main"]
        #expect(value12)
        #expect(repository.branch == "main")
    }

    @Test func signatureFormatsIdentLine() {
        let signature = GitSignature(name: "Tohru", email: "tohru@localhost")
        let line = signature.ident(
            at: Date(timeIntervalSince1970: 0),
            timeZone: TimeZone(secondsFromGMT: 0)!
        )
        #expect(line == "Tohru <tohru@localhost> 0 +0000")
    }
}
