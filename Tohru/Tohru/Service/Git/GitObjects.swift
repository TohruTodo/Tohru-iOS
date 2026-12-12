//
//  GitObjects.swift
//  Tohru
//
//  Loose object store and the three object encodings the app writes: blobs,
//  trees and commits. Reading is limited to what the history screen needs.
//

import Foundation

enum GitObjectType: String {
    case blob
    case tree
    case commit
}

enum GitError: LocalizedError {
    case notARepository
    case corruptObject(String)
    case unsupportedIndex
    case writeFailed(String)

    var errorDescription: String? {
        switch self {
        case .notARepository: return "Not a Git repository."
        case let .corruptObject(id): return "Corrupt Git object \(id)."
        case .unsupportedIndex: return "Unsupported index version."
        case let .writeFailed(path): return "Could not write \(path)."
        }
    }
}

struct GitSignature: Equatable {
    var name: String
    var email: String

    static let defaultAuthor = GitSignature(name: "Tohru", email: "tohru@localhost")

    /// `<name> <email> <seconds> <+hhmm>`
    func ident(at date: Date = Date(), timeZone: TimeZone = .current) -> String {
        let seconds = Int(date.timeIntervalSince1970)
        let offset = timeZone.secondsFromGMT(for: date)
        let sign = offset < 0 ? "-" : "+"
        let absolute = abs(offset)
        let zone = String(format: "%@%02d%02d", sign, absolute / 3600, (absolute % 3600) / 60)
        return "\(name) <\(email)> \(seconds) \(zone)"
    }
}

struct GitTreeEntry {
    var mode: String
    var name: String
    var oid: GitOID
    var isDirectory: Bool
}

final class GitObjectStore {
    private let objectsDirectory: URL
    private let fileManager = FileManager.default

    init(gitDirectory: URL) {
        objectsDirectory = gitDirectory.appendingPathComponent("objects", isDirectory: true)
    }

    func objectPath(_ oid: GitOID) -> URL {
        let hex = oid.hex
        let folder = String(hex.prefix(2))
        let rest = String(hex.dropFirst(2))
        return objectsDirectory
            .appendingPathComponent(folder, isDirectory: true)
            .appendingPathComponent(rest)
    }

    func exists(_ oid: GitOID) -> Bool {
        fileManager.fileExists(atPath: objectPath(oid).path)
    }

    @discardableResult
    func write(_ type: GitObjectType, _ body: Data) throws -> GitOID {
        var raw = Data("\(type.rawValue) \(body.count)\u{0}".utf8)
        raw.append(body)
        let oid = GitOID.hash(raw)

        if exists(oid) { return oid }

        let path = objectPath(oid)
        try fileManager.createDirectory(
            at: path.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let compressed = Zlib.deflate(raw)
        guard !compressed.isEmpty else { throw GitError.writeFailed(path.path) }
        do {
            try compressed.write(to: path, options: .atomic)
        } catch {
            throw GitError.writeFailed(path.path)
        }
        return oid
    }

    func read(_ oid: GitOID) throws -> (type: GitObjectType, body: Data) {
        guard let compressed = try? Data(contentsOf: objectPath(oid)) else {
            throw GitError.corruptObject(oid.hex)
        }
        let raw = try Zlib.inflate(compressed)
        guard let separator = raw.firstIndex(of: 0) else {
            throw GitError.corruptObject(oid.hex)
        }
        let header = String(decoding: raw[raw.startIndex..<separator], as: UTF8.self)
        let parts = header.split(separator: " ", maxSplits: 1)
        guard parts.count == 2,
              let type = GitObjectType(rawValue: String(parts[0])),
              let size = Int(parts[1])
        else {
            throw GitError.corruptObject(oid.hex)
        }
        let start = raw.index(after: separator)
        let body = raw[start...]
        guard body.count == size else { throw GitError.corruptObject(oid.hex) }
        return (type, Data(body))
    }

    // MARK: - Encodings

    /// Git orders trees by name, comparing directories as `name/`.
    static func treeBody(_ entries: [GitTreeEntry]) -> Data {
        let sorted = entries.sorted { lhs, rhs in
            let left = Array((lhs.name + (lhs.isDirectory ? "/" : "")).utf8)
            let right = Array((rhs.name + (rhs.isDirectory ? "/" : "")).utf8)
            return left.lexicographicallyPrecedes(right)
        }

        var body = Data()
        for entry in sorted {
            body.append(Data("\(entry.mode) \(entry.name)".utf8))
            body.append(0)
            body.append(contentsOf: entry.oid.bytes)
        }
        return body
    }

    static func commitBody(
        tree: GitOID,
        parents: [GitOID],
        author: GitSignature,
        message: String,
        date: Date = Date(),
        timeZone: TimeZone = .current
    ) -> Data {
        let ident = author.ident(at: date, timeZone: timeZone)
        var text = "tree \(tree.hex)\n"
        for parent in parents {
            text += "parent \(parent.hex)\n"
        }
        text += "author \(ident)\n"
        text += "committer \(ident)\n"
        text += "\n"
        text += message.hasSuffix("\n") ? message : message + "\n"
        return Data(text.utf8)
    }
}
