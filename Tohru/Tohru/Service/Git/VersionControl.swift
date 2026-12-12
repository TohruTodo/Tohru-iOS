//
//  VersionControl.swift
//  Tohru
//
//  Version history on top of the local Git engine. The SwiftData store is the
//  source of truth; the repository is a derived Markdown mirror that the app
//  commits on every save. That is the same relationship the Android build has
//  between its files and its commits, without making the files authoritative.
//
//  Remote fetch, pull and push are not implemented here. They need a smart
//  HTTP or SSH transport; libgit2 is the practical dependency and plugs in
//  behind this protocol.
//

import Foundation

/// A quick summary of the local repository, for the Git tab.
struct GitRepositoryStatus: Equatable {
    var branch: String
    var fileCount: Int
    var commitCount: Int
    var commitCountIsCapped: Bool
    var isClean: Bool
    var head: GitOID?
    var latest: GitCommit?
}

@MainActor
protocol VersionControl: AnyObject {
    var isEnabled: Bool { get set }
    var repositoryURL: URL? { get }
    func record(tasks: [TaskRecord], readmes: [ReadmeDoc], order: TaskOrder) throws
    func history(limit: Int) throws -> [GitCommit]
    func status(limit: Int) throws -> GitRepositoryStatus
    func fileCount() -> Int
}

@MainActor
final class RepositoryVersionControl: VersionControl {
    var isEnabled = true

    private let root: URL
    private var repository: GitRepository?
    private var written: [String: Data] = [:]

    init(root: URL) {
        self.root = root
    }

    var repositoryURL: URL? { root }

    private func ensureRepository() throws -> GitRepository {
        if let repository { return repository }

        let manager = FileManager.default
        try manager.createDirectory(at: root, withIntermediateDirectories: true)
        let head = root.appendingPathComponent(".git/HEAD")
        let created: GitRepository
        if manager.fileExists(atPath: head.path) {
            created = GitRepository.open(at: root)
        } else {
            created = try GitRepository.create(at: root)
        }
        repository = created
        return created
    }

    func record(tasks: [TaskRecord], readmes: [ReadmeDoc], order: TaskOrder) throws {
        guard isEnabled else { return }
        let repository = try ensureRepository()

        var desired: [String: String] = [:]
        for task in tasks {
            desired["tasks/" + TaskFile.relativePath(task)] = TaskFile.serialize(task)
        }
        for readme in readmes {
            let path = (["tasks"] + readme.segments + [ReadmeDoc.readmeName]).joined(separator: "/")
            desired[path] = readme.body
        }
        desired["tasks/_order.json"] = OrderFile.serialize(order)

        for (path, text) in desired {
            let data = Data(text.utf8)
            if written[path] == data { continue }
            let url = root.appendingPathComponent(path)
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try AtomicFile.write(text, to: url)
            written[path] = data
        }

        for path in Array(written.keys) where desired[path] == nil {
            try? FileManager.default.removeItem(at: root.appendingPathComponent(path))
            written.removeValue(forKey: path)
        }

        try repository.commit(message: "chore(tasks): autosave")
    }

    func history(limit: Int = 100) throws -> [GitCommit] {
        try ensureRepository().log(limit: limit)
    }

    func status(limit: Int = 50) throws -> GitRepositoryStatus {
        let repository = try ensureRepository()
        let commits = try repository.log(limit: limit)
        let total = try repository.countCommits()
        return GitRepositoryStatus(
            branch: repository.branch,
            fileCount: repository.fileCount(),
            commitCount: total.count,
            commitCountIsCapped: total.capped,
            isClean: (try? repository.isClean()) ?? false,
            head: try repository.head(),
            latest: commits.first
        )
    }

    func fileCount() -> Int {
        repository?.fileCount() ?? 0
    }
}
