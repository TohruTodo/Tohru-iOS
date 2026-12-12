//
//  TaskActions.swift
//  Tohru
//
//  Small pure helpers around a task: copying a selection as a checklist,
//  header counts, draft-vs-stored comparison and prefix settings. Translated
//  from `TaskCopy.kt`, `TaskStats.kt`, `TaskEditor.kt` and `TaskSettings.kt`.
//

import Foundation

enum TaskCopy {
    /// Plain text for copying a selection into notes or chat. The first line
    /// is a Markdown checklist item; body lines stay inside it with two
    /// spaces of indentation.
    static func format(_ tasks: [TaskRecord]) -> String {
        tasks.map { task in
            let marker = task.done ? "[x]" : "[ ]"
            let title = task.title.trimmingCharacters(in: .whitespacesAndNewlines)
            let body = task.body.replacingOccurrences(
                of: "\\s+$",
                with: "",
                options: .regularExpression
            )
            if body.isEmpty {
                return "- \(marker) \(title)"
            }
            let indented = body.components(separatedBy: "\n")
                .map { $0.isEmpty ? "" : "  \($0)" }
                .joined(separator: "\n")
            return "- \(marker) \(title)\n\(indented)"
        }.joined(separator: "\n\n")
    }
}

struct TaskStats: Equatable {
    var total: Int
    var done: Int
    var open: Int

    static func of(_ tasks: [TaskRecord], excludedPrefixes: Set<String> = []) -> TaskStats {
        let scoped = tasks.filter { task in
            if task.archived { return false }
            if let prefix = task.parsed.prefix, excludedPrefixes.contains(prefix) { return false }
            return true
        }
        let done = scoped.filter(\.done).count
        return TaskStats(total: scoped.count, done: done, open: scoped.count - done)
    }
}

enum TaskEditor {
    /// Decides whether an edited draft differs from the task on disk.
    static func needsSave(_ loaded: TaskRecord?, title: String, body: String) -> Bool {
        guard let loaded else { return false }
        return loaded.title != title.trimmingCharacters(in: .whitespacesAndNewlines)
            || loaded.body != body
    }

    /// An external edit (undo, redo, sync) replaces the loaded task. Adopt it
    /// only when the draft still matches the previous copy, so unsaved typing
    /// is never overwritten.
    static func shouldAdoptExternal(
        _ loaded: TaskRecord?,
        next: TaskRecord,
        title: String,
        body: String
    ) -> Bool {
        guard let loaded else { return false }
        if loaded.title == next.title && loaded.body == next.body { return false }
        return !needsSave(loaded, title: title, body: body)
    }

    /// A blank title is discarded instead of stored, so the editor can close
    /// without saving when the composer is left empty.
    static func shouldSave(_ loaded: TaskRecord?, title: String, body: String, done: Bool) -> Bool {
        if title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return false }
        guard let loaded else { return true }
        return needsSave(loaded, title: title, body: body) || loaded.done != done
    }

    static func draft(_ loaded: TaskRecord, title: String, body: String) -> TaskRecord {
        var copy = loaded
        copy.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.body = body
        return copy
    }
}

enum TaskSettings {
    static let defaultInbox = TaskParser.inbox
    static let defaultNote = "note"

    static func parseList(_ raw: String) -> Set<String> {
        Set(raw.components(separatedBy: ",").compactMap { item in
            let value = item.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            return value.isEmpty ? nil : value
        })
    }

    static func encode(_ values: Set<String>) -> String {
        values.sorted().joined(separator: ", ")
    }
}
