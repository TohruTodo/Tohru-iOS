//
//  TaskFile.swift
//  Tohru
//
//  One task maps to one Markdown file under `<repo>/tasks`. The relative path
//  mirrors the title: [<group>/][<topic>/]<id>_<slug>.md, with done and
//  archived as top-level state directories.
//
//  Path segments keep Unicode letters but normalise to NFC and replace every
//  other character with '_', so directory names and file slugs share one rule.
//  Translated from `task/TaskFile.kt`.
//

import Foundation

struct TaskState: Equatable {
    var done: Bool = false
    var archived: Bool = false
}

enum TaskFile {
    // A leading '_' keeps these names outside the group namespace: parsed
    // prefixes start with a letter or digit.
    static let doneDir = "_done"
    static let archivedDir = "_archived"

    static func newId(now: Int64 = TaskRecord.now()) -> String {
        // "%d-%04d" in the Android source, where %d is a Long.
        String(format: "%lld-%04d", now, Int32.random(in: 0..<10000))
    }

    // File names keep the stable id but add a readable slug. Titles can be
    // arbitrarily long; only the path segment is capped.
    static func fileName(_ task: TaskRecord) -> String {
        "\(task.id)_\(slug(task.title)).md"
    }

    static func slug(_ raw: String) -> String {
        TaskName.slug(raw)
    }

    /// Path relative to the tasks directory, always with '/' separators.
    static func relativePath(_ task: TaskRecord) -> String {
        var parts: [String] = []
        if task.archived && task.done {
            parts += [archivedDir, doneDir]
        } else if task.archived {
            parts.append(archivedDir)
        } else if task.done {
            parts.append(doneDir)
        }

        let parsed = task.parsed
        if let prefix = parsed.prefix { parts.append(slug(prefix)) }
        if let topic = parsed.topic { parts.append(slug(topic)) }
        parts.append(fileName(task))
        return parts.joined(separator: "/")
    }

    /// The folder carries the state. A group cannot start with '_', so these
    /// names cannot collide with a group folder.
    static func state(of relativePath: String) -> TaskState {
        let parts = relativePath.components(separatedBy: "/")
        switch parts.first {
        case archivedDir:
            return TaskState(done: parts.count > 1 && parts[1] == doneDir, archived: true)
        case doneDir:
            return TaskState(done: true)
        default:
            return TaskState()
        }
    }

    /// Markdown destination that reaches `toPath` from the file at `fromPath`.
    /// Both are paths relative to the tasks directory.
    static func link(from fromPath: String?, to toPath: String) -> String {
        let fromDir: [String]
        if let fromPath {
            fromDir = fromPath.components(separatedBy: "/").dropLast().filter { !$0.isEmpty }
        } else {
            fromDir = []
        }
        let target = toPath.components(separatedBy: "/").filter { !$0.isEmpty }

        var common = 0
        while common < fromDir.count,
              common < target.count - 1,
              fromDir[common] == target[common] {
            common += 1
        }

        var parts = Array(repeating: "..", count: fromDir.count - common)
        parts += target.dropFirst(common)
        let value = parts.joined(separator: "/")
        return value.contains(where: \.isWhitespace) ? "<\(value)>" : value
    }

    static func serialize(_ task: TaskRecord) -> String {
        var text = "---\n"
        text += "id: \(task.id)\n"
        text += "title: \(singleLine(task.title))\n"
        text += "created: \(task.created)\n"
        text += "updated: \(task.updated)\n"
        text += "---\n"
        text += task.body
        return text
    }

    static func deserialize(_ text: String, state: TaskState = TaskState()) -> TaskRecord? {
        let lines = TextRules.lines(text)
        guard lines.first == "---" else { return nil }

        let afterOpen = Array(lines.dropFirst())
        guard let closing = afterOpen.firstIndex(of: "---") else { return nil }
        let end = closing + 1
        guard end > 0, end <= lines.count else { return nil }

        var header: [String: String] = [:]
        for line in lines[1..<end] {
            guard let cut = line.firstIndex(of: ":") else { return nil }
            let key = TextRules.trimmed(String(line[..<cut]))
            let value = TextRules.trimmed(String(line[line.index(after: cut)...]))
            header[key] = value
        }

        guard let id = header["id"], !id.isEmpty,
              let title = header["title"],
              let created = header["created"].flatMap(Int64.init),
              let updated = header["updated"].flatMap(Int64.init)
        else {
            return nil
        }

        let body = lines.dropFirst(end + 1).joined(separator: "\n")
        return TaskRecord(
            id: id,
            title: title,
            done: state.done,
            archived: state.archived,
            created: created,
            updated: updated,
            body: body
        )
    }

    private static func singleLine(_ value: String) -> String {
        value.replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
