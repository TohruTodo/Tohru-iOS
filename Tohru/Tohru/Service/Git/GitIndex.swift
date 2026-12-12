//
//  GitIndex.swift
//  Tohru
//
//  Index (dircache) version 2 writer. Git's status command compares the index
//  against the worktree, so writing it after a commit is what keeps
//  `git status` clean for anyone who opens the repository in another tool.
//

import Foundation

struct GitIndex {
    struct Entry {
        var path: String
        var oid: GitOID
        var mode: UInt32
        var size: UInt32
        var ctime: (seconds: UInt32, nanoseconds: UInt32)
        var mtime: (seconds: UInt32, nanoseconds: UInt32)
        var device: UInt32
        var inode: UInt32
        var uid: UInt32
        var gid: UInt32
    }

    private static let fileMode: UInt32 = 0o100644

    static func makeEntry(path: String, fileURL: URL, oid: GitOID) -> Entry {
        // Stat fields beyond size and mtime are left zero. Git falls back to a
        // content comparison when they differ, and the object id matches, so
        // status stays clean without C interop that differs between platforms.
        let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
        let seconds = UInt32(truncatingIfNeeded: Int(values?.contentModificationDate?.timeIntervalSince1970 ?? 0))
        let fraction = values?.contentModificationDate.map {
            UInt32(truncatingIfNeeded: Int(($0.timeIntervalSince1970 - $0.timeIntervalSince1970.rounded(.down)) * 1_000_000_000))
        } ?? 0

        return Entry(
            path: path,
            oid: oid,
            mode: fileMode,
            size: UInt32(truncatingIfNeeded: values?.fileSize ?? 0),
            ctime: (seconds, fraction),
            mtime: (seconds, fraction),
            device: 0,
            inode: 0,
            uid: 0,
            gid: 0
        )
    }

    static func write(_ entries: [Entry], to url: URL) throws {
        let sorted = entries.sorted { Array($0.path.utf8).lexicographicallyPrecedes(Array($1.path.utf8)) }

        var body = Data()
        body.append(contentsOf: Array("DIRC".utf8))
        body.append(contentsOf: be32(2))
        body.append(contentsOf: be32(UInt32(sorted.count)))

        for entry in sorted {
            let start = body.count

            body.append(contentsOf: be32(entry.ctime.seconds))
            body.append(contentsOf: be32(entry.ctime.nanoseconds))
            body.append(contentsOf: be32(entry.mtime.seconds))
            body.append(contentsOf: be32(entry.mtime.nanoseconds))
            body.append(contentsOf: be32(entry.device))
            body.append(contentsOf: be32(entry.inode))
            body.append(contentsOf: be32(entry.mode))
            body.append(contentsOf: be32(entry.uid))
            body.append(contentsOf: be32(entry.gid))
            body.append(contentsOf: be32(entry.size))
            body.append(contentsOf: entry.oid.bytes)

            let nameBytes = Array(entry.path.utf8)
            let flags = UInt16(min(nameBytes.count, 0x0FFF))
            body.append(UInt8(flags >> 8))
            body.append(UInt8(flags & 0xFF))
            body.append(contentsOf: nameBytes)

            // Pad with NULs so the entry length is a multiple of eight and at
            // least one NUL terminates the path.
            var length = body.count - start
            let padding = 8 - (length % 8)
            body.append(contentsOf: [UInt8](repeating: 0, count: padding))
            length += padding
            _ = length
        }

        body.append(contentsOf: GitOID.hash(body).bytes)
        try body.write(to: url, options: .atomic)
    }

    private static func be32(_ value: UInt32) -> [UInt8] {
        [
            UInt8((value >> 24) & 0xFF),
            UInt8((value >> 16) & 0xFF),
            UInt8((value >> 8) & 0xFF),
            UInt8(value & 0xFF),
        ]
    }
}
