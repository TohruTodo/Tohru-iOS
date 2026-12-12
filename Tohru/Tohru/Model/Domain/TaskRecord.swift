//
//  Task.swift
//  Tohru
//
//  One task, as read from or written to the store. Translated from
//  `task/Task.kt`.
//

import Foundation

struct TaskRecord: Equatable, Identifiable {
    var id: String
    var title: String
    var done: Bool
    var archived: Bool
    var created: Int64
    var updated: Int64
    var body: String

    init(
        id: String,
        title: String,
        done: Bool = false,
        archived: Bool = false,
        created: Int64? = nil,
        updated: Int64? = nil,
        body: String = ""
    ) {
        let now = TaskRecord.now()
        self.id = id
        self.title = title
        self.done = done
        self.archived = archived
        self.created = created ?? now
        self.updated = updated ?? now
        self.body = body
    }

    /// Parsing is pure for a title, and the tree reads it repeatedly.
    var parsed: ParsedTitle {
        TaskParser.parse(title)
    }

    /// Unix epoch milliseconds, the unit stored in the file format.
    static func now() -> Int64 {
        Int64((Date().timeIntervalSince1970 * 1000).rounded())
    }
}
