//
//  TohruTask.swift
//  Tohru
//
//  SwiftData entity. The in-memory model is `TaskRecord`; this class only
//  persists it. Attributes carry defaults so the schema stays CloudKit
//  compatible (no optionals required, no unique constraints), as planned.
//

import Foundation
import SwiftData

@Model
final class TohruTask {
    var id: String = ""
    var title: String = ""
    var body: String = ""
    var isDone: Bool = false
    var isArchived: Bool = false
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    init(
        id: String,
        title: String,
        body: String,
        isDone: Bool,
        isArchived: Bool,
        createdAt: Date,
        updatedAt: Date
    ) {
        self.id = id
        self.title = title
        self.body = body
        self.isDone = isDone
        self.isArchived = isArchived
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    convenience init(_ record: TaskRecord) {
        self.init(
            id: record.id,
            title: record.title,
            body: record.body,
            isDone: record.done,
            isArchived: record.archived,
            createdAt: Date(timeIntervalSince1970: Double(record.created) / 1000),
            updatedAt: Date(timeIntervalSince1970: Double(record.updated) / 1000)
        )
    }

    var record: TaskRecord {
        TaskRecord(
            id: id,
            title: title,
            done: isDone,
            archived: isArchived,
            created: Int64(createdAt.timeIntervalSince1970 * 1000),
            updated: Int64(updatedAt.timeIntervalSince1970 * 1000),
            body: body
        )
    }

    func apply(_ record: TaskRecord) {
        title = record.title
        body = record.body
        isDone = record.done
        isArchived = record.archived
        createdAt = Date(timeIntervalSince1970: Double(record.created) / 1000)
        updatedAt = Date(timeIntervalSince1970: Double(record.updated) / 1000)
    }
}
