//
//  GitRepository.swift
//  Tohru
//
//  Local Git engine: repository creation, worktree tree building, commits,
//  history, branches and a clean/dirty check. Everything here is pure Swift
//  and writes standard objects, so `git fsck`, `git log` and `git status`
//  agree with it.
//
//  Remote transports (fetch, pull, push) are not part of this engine. They
//  need a smart-HTTP or SSH client; libgit2 is the practical dependency for
//  that and is wired through `VersionControl` when it is added.
//

import Foundation

struct GitCommit: Equatable, Identifiable {
    var id: GitOID
    var tree: GitOID
    var parents: [GitOID]
    var author: String
    var email: String
    var date: Date
    var message: String

    var subject: String {
        message.components(separatedBy: "\n").first ?? message
    }
}

final class GitRepository {
    let root: URL
    let gitDirectory: URL
    let branch: String
    let objects: GitObjectStore

    private let fileManager = FileManager.default
    private var blobCache: [String: (modified: TimeInterval, size: Int, oid: GitOID)] = [:]

    var indexURL: URL { gitDirectory.appendingPathComponent("index") }

    // MARK: - Lifecycle

    @discardableResult
    static func create(at root: URL, branch: String = "main") throws -> GitRepository {
        let manager = FileManager.default
        let git = root.appendingPathComponent(".git", isDirectory: true)

        try manager.createDirectory(at: root, withIntermediateDirectories: true)
        for directory in ["objects/info", "objects/pack", "refs/heads", "refs/tags", "info"] {
            try manager.createDirectory(
                at: git.appendingPathComponent(directory, isDirectory: true),
                withIntermediateDirectories: true
            )
        }

        try Data("ref: refs/heads/\(branch)\n".utf8)
            .write(to: git.appendingPathComponent("HEAD"), options: .atomic)

        let config = """
        [core]
        \trepositoryformatversion = 0
        \tfilemode = true
        \tbare = false
        \tlogallrefupdates = true
        [user]
        \tname = Tohru
        \temail = tohru@localhost

        """
        try Data(config.utf8)
            .write(to: git.appendingPathComponent("config"), options: .atomic)

        // Conflict copies stay local, matching the Android repository.
        try Data(".sync-conflict/\n".utf8)
            .write(to: git.appendingPathComponent("info/exclude"), options: .atomic)

        return GitRepository(root: root, branch: branch)
    }

    init(root: URL, branch: String = "main") {
        self.root = root
        self.branch = branch
        gitDirectory = root.appendingPathComponent(".git", isDirectory: true)
        objects = GitObjectStore(gitDirectory: gitDirectory)
    }

    static func open(at root: URL) -> GitRepository {
        let head = try? String(
            contentsOf: root.appendingPathComponent(".git/HEAD"),
            encoding: .utf8
        )
        let branch = head?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: "refs/heads/")
            .last ?? "main"
        return GitRepository(root: root, branch: branch)
    }

    func exists() -> Bool {
        fileManager.fileExists(atPath: gitDirectory.appendingPathComponent("HEAD").path)
    }

    // MARK: - Refs

    private var refURL: URL {
        gitDirectory.appendingPathComponent("refs/heads/\(branch)")
    }

    func head() throws -> GitOID? {
        guard fileManager.fileExists(atPath: refURL.path) else { return nil }
        let text = try String(contentsOf: refURL, encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return GitOID(hex: text)
    }

    private func updateRef(_ oid: GitOID) throws {
        try fileManager.createDirectory(
            at: refURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try Data((oid.hex + "\n").utf8).write(to: refURL, options: .atomic)
    }

    func branches() throws -> [String] {
        let directory = gitDirectory.appendingPathComponent("refs/heads", isDirectory: true)
        let names = (try? fileManager.contentsOfDirectory(atPath: directory.path)) ?? []
        return names.sorted()
    }

    // MARK: - Worktree

    /// Files tracked by the app, relative to the repository root.
    func worktreeFiles() -> [String] {
        guard let enumerator = fileManager.enumerator(
            at: root,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }

        var files: [String] = []
        for case let url as URL in enumerator {
            let values = try? url.resourceValues(forKeys: [.isRegularFileKey])
            guard values?.isRegularFile == true else { continue }
            let relative = relativePath(of: url)
            if relative.hasPrefix(".git/") { continue }
            // Only the tasks tree is app-owned; anything else stays untracked.
            guard relative.hasPrefix("tasks/") else { continue }
            files.append(relative)
        }
        return files.sorted()
    }

    private func relativePath(of url: URL) -> String {
        let base = root.standardizedFileURL.path
        let path = url.standardizedFileURL.path
        if path.hasPrefix(base + "/") {
            return String(path.dropFirst(base.count + 1))
        }
        return url.lastPathComponent
    }

    // MARK: - Trees

    private final class TreeNode {
        var files: [String: GitOID] = [:]
        var directories: [String: TreeNode] = [:]
    }

    private func buildTree() throws -> GitOID {
        let rootNode = TreeNode()

        for relative in worktreeFiles() {
            let url = root.appendingPathComponent(relative)
            let values = try? url.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
            let modified = values?.contentModificationDate?.timeIntervalSince1970 ?? 0
            let size = values?.fileSize ?? 0

            let oid: GitOID
            if let cached = blobCache[relative], cached.modified == modified, cached.size == size {
                oid = cached.oid
            } else {
                let data = (try? Data(contentsOf: url)) ?? Data()
                oid = try objects.write(.blob, data)
                blobCache[relative] = (modified, size, oid)
            }

            var node = rootNode
            let components = relative.components(separatedBy: "/")
            for component in components.dropLast() {
                if node.directories[component] == nil {
                    node.directories[component] = TreeNode()
                }
                node = node.directories[component]!
            }
            if let name = components.last {
                node.files[name] = oid
            }
        }

        return try writeTree(rootNode)
    }

    private func writeTree(_ node: TreeNode) throws -> GitOID {
        var entries: [GitTreeEntry] = []
        for (name, child) in node.directories {
            entries.append(
                GitTreeEntry(mode: "40000", name: name, oid: try writeTree(child), isDirectory: true)
            )
        }
        for (name, oid) in node.files {
            entries.append(
                GitTreeEntry(mode: "100644", name: name, oid: oid, isDirectory: false)
            )
        }
        return try objects.write(.tree, GitObjectStore.treeBody(entries))
    }

    // MARK: - Commits

    @discardableResult
    func commit(
        message: String,
        author: GitSignature = .defaultAuthor,
        date: Date = Date()
    ) throws -> GitOID? {
        let tree = try buildTree()
        let parent = try head()

        if let parent, try treeOfCommit(parent) == tree {
            return nil
        }

        let body = GitObjectStore.commitBody(
            tree: tree,
            parents: parent.map { [$0] } ?? [],
            author: author,
            message: message,
            date: date
        )
        let oid = try objects.write(.commit, body)
        try updateRef(oid)
        try writeIndex()
        return oid
    }

    private func treeOfCommit(_ oid: GitOID) throws -> GitOID? {
        let object = try objects.read(oid)
        guard object.type == .commit else { return nil }
        let text = String(decoding: object.body, as: UTF8.self)
        for line in text.components(separatedBy: "\n") {
            if line.hasPrefix("tree ") {
                return GitOID(hex: String(line.dropFirst(5)))
            }
            if line.isEmpty { break }
        }
        return nil
    }

    private func writeIndex() throws {
        var entries: [GitIndex.Entry] = []
        for relative in worktreeFiles() {
            let url = root.appendingPathComponent(relative)
            guard let oid = blobCache[relative]?.oid else { continue }
            entries.append(GitIndex.makeEntry(path: relative, fileURL: url, oid: oid))
        }
        try GitIndex.write(entries, to: indexURL)
    }

    // MARK: - History

    /// Walks the first-parent chain and counts commits. Capped so a large
    /// repository cannot stall the status card; `capped` says the count is a
    /// lower bound.
    func countCommits(limit: Int = 1_000) throws -> (count: Int, capped: Bool) {
        var count = 0
        var current = try head()
        while let oid = current {
            if count >= limit { return (count, true) }
            let object = try objects.read(oid)
            guard let commit = Self.parseCommit(oid: oid, body: object.body) else { break }
            count += 1
            current = commit.parents.first
        }
        return (count, false)
    }

    func log(limit: Int = 100) throws -> [GitCommit] {
        var result: [GitCommit] = []
        var current = try head()
        while let oid = current, result.count < limit {
            let object = try objects.read(oid)
            guard let commit = Self.parseCommit(oid: oid, body: object.body) else { break }
            result.append(commit)
            current = commit.parents.first
        }
        return result
    }

    static func parseCommit(oid: GitOID, body: Data) -> GitCommit? {
        let text = String(decoding: body, as: UTF8.self)
        let parts = text.components(separatedBy: "\n\n")
        guard parts.count >= 1 else { return nil }

        var tree: GitOID?
        var parents: [GitOID] = []
        var author = ""
        var email = ""
        var date = Date()

        for line in parts[0].components(separatedBy: "\n") {
            if line.hasPrefix("tree ") {
                tree = GitOID(hex: String(line.dropFirst(5)))
            } else if line.hasPrefix("parent ") {
                if let parent = GitOID(hex: String(line.dropFirst(7))) {
                    parents.append(parent)
                }
            } else if line.hasPrefix("author ") {
                let value = String(line.dropFirst(7))
                if let open = value.lastIndex(of: "<"),
                   let close = value.firstIndex(of: ">"),
                   open < close {
                    author = String(value[value.startIndex..<open]).trimmingCharacters(in: .whitespaces)
                    email = String(value[value.index(after: open)..<close])
                    let rest = value[value.index(after: close)...].trimmingCharacters(in: .whitespaces)
                    if let seconds = rest.components(separatedBy: " ").first.flatMap(Double.init) {
                        date = Date(timeIntervalSince1970: seconds)
                    }
                }
            }
        }

        guard let tree else { return nil }
        let message = parts.dropFirst().joined(separator: "\n\n")
        return GitCommit(
            id: oid,
            tree: tree,
            parents: parents,
            author: author,
            email: email,
            date: date,
            message: message
        )
    }

    // MARK: - Status

    /// True when the worktree tree matches HEAD, which is what a commit would
    /// check anyway.
    func isClean() throws -> Bool {
        guard let head = try head() else { return false }
        return try buildTree() == treeOfCommit(head)
    }

    func fileCount() -> Int {
        worktreeFiles().count
    }
}
