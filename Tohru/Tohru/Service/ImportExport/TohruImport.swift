//
//  TohruImport.swift
//  Tohru
//
//  Reads a Tohru repository produced by the Android app and maps it onto
//  `TaskRecord`. This is the one place the on-disk format still matters: it is
//  the migration path for existing users and the escape hatch in reverse.
//
//  Accepts either a repository root (containing `tasks/`) or a `tasks`
//  directory. Files outside the documented layout are reported, never moved or
//  deleted.
//

import Foundation

enum TohruImport {
    struct Result: Equatable {
        var tasks: [TaskRecord] = []
        var readmes: [ReadmeDoc] = []
        var order = TaskOrder()
        var skipped: [String] = []
    }

    static func read(directory: URL) -> Result {
        var result = Result()
        let manager = FileManager.default
        let root = tasksRoot(directory, manager: manager)

        guard manager.fileExists(atPath: root.path) else {
            result.skipped.append("tasks/ not found")
            return result
        }

        let files = markdownFiles(root, manager: manager)
        for url in files {
            let relative = relativePath(url, base: root)
            let text = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
            if relative == ReadmeDoc.readmeName || relative.hasSuffix("/" + ReadmeDoc.readmeName) {
                let segments = relative.components(separatedBy: "/").dropLast()
                if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    result.readmes.append(ReadmeDoc(segments: Array(segments), body: text))
                }
                continue
            }
            let state = TaskFile.state(of: relative)
            guard let task = TaskFile.deserialize(text, state: state) else {
                result.skipped.append(relative)
                continue
            }
            result.tasks.append(task)
        }

        let orderURL = root.appendingPathComponent("_order.json")
        if let text = try? String(contentsOf: orderURL, encoding: .utf8) {
            result.order = OrderFile.parse(text)
        }

        // Duplicate ids keep the newest `updated` value, as the Android store
        // does; nothing is deleted silently.
        var byID: [String: TaskRecord] = [:]
        for task in result.tasks {
            if let existing = byID[task.id], existing.updated >= task.updated {
                continue
            }
            byID[task.id] = task
        }
        result.tasks = byID.values.sorted { $0.created < $1.created }
        return result
    }

    private static func tasksRoot(_ directory: URL, manager: FileManager) -> URL {
        let nested = directory.appendingPathComponent("tasks", isDirectory: true)
        var isDirectory: ObjCBool = false
        if manager.fileExists(atPath: nested.path, isDirectory: &isDirectory), isDirectory.boolValue {
            return nested
        }
        return directory
    }

    private static func markdownFiles(_ root: URL, manager: FileManager) -> [URL] {
        guard let enumerator = manager.enumerator(
            at: root,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }
        var files: [URL] = []
        for case let url as URL in enumerator where url.pathExtension.lowercased() == "md" {
            files.append(url)
        }
        return files.sorted { $0.path < $1.path }
    }

    private static func relativePath(_ url: URL, base: URL) -> String {
        let basePath = base.standardizedFileURL.path
        let path = url.standardizedFileURL.path
        if path.hasPrefix(basePath + "/") {
            return String(path.dropFirst(basePath.count + 1))
        }
        return url.lastPathComponent
    }
}
