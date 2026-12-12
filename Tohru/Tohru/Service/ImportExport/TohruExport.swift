//
//  TohruExport.swift
//  Tohru
//
//  Writes the current tasks back into the documented layout: one Markdown file
//  per task under `tasks/`, state carried by the folder, plus `_order.json`
//  and folder notes. Round trip is best-effort by design — the app's model is
//  the database, the files are the escape hatch.
//

import Foundation

enum TohruExport {
    struct Result {
        var written: Int
        var directory: URL
    }

    /// Writes into `directory`, creating `tasks/` below it. Files that no
    /// longer correspond to a task are left alone.
    @discardableResult
    static func write(
        tasks: [TaskRecord],
        readmes: [ReadmeDoc],
        order: TaskOrder,
        to directory: URL
    ) throws -> Result {
        let manager = FileManager.default
        let root = directory.appendingPathComponent("tasks", isDirectory: true)
        try manager.createDirectory(at: root, withIntermediateDirectories: true)

        var written = 0
        for task in tasks {
            let relative = TaskFile.relativePath(task)
            let url = root.appendingPathComponent(relative)
            try manager.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try AtomicFile.write(TaskFile.serialize(task), to: url)
            written += 1
        }

        for readme in readmes {
            var url = root
            for segment in readme.segments {
                url.appendPathComponent(segment)
            }
            try manager.createDirectory(at: url, withIntermediateDirectories: true)
            try AtomicFile.write(readme.body, to: url.appendingPathComponent(ReadmeDoc.readmeName))
        }

        try AtomicFile.write(
            OrderFile.serialize(order),
            to: root.appendingPathComponent("_order.json")
        )

        return Result(written: written, directory: directory)
    }
}

/// Same-directory atomic write: temp file, then replace. Mirrors the Android
/// `AtomicFiles` contract without the batch rollback, which the store no
/// longer needs.
enum AtomicFile {
    static func write(_ text: String, to url: URL) throws {
        let data = Data(text.utf8)
        let directory = url.deletingLastPathComponent()
        let temp = directory.appendingPathComponent(".\(url.lastPathComponent).\(UUID().uuidString).tmp")

        do {
            try data.write(to: temp, options: .atomic)
            if FileManager.default.fileExists(atPath: url.path) {
                _ = try FileManager.default.replaceItemAt(url, withItemAt: temp)
            } else {
                try FileManager.default.moveItem(at: temp, to: url)
            }
        } catch {
            try? FileManager.default.removeItem(at: temp)
            throw error
        }
    }
}
