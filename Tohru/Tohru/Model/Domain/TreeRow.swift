//
//  TreeRow.swift
//  Tohru
//
//  Row model of the task tree. Translated from `task/TreeRow.kt`, but as one
//  value type with a kind instead of a sealed hierarchy: rows are identified
//  by `id`, which is what SwiftUI's List needs.
//

import Foundation

struct TreeRow: Identifiable, Equatable {
    enum Kind: Equatable {
        case group
        case untagged
        case topic
        case done
        case divider
        case task
    }

    let id: String
    let kind: Kind
    let prefix: String?
    let topic: String?
    let count: Int
    let collapsed: Bool
    let doneSection: Bool
    let siblingKey: String?
    let task: TaskRecord?

    /// Rows in the bottom Done section can be collapsed and selected, but they
    /// mirror the open tree instead of owning a manual position of their own.
    var dragSiblingKey: String? { doneSection ? nil : siblingKey }

    static let donePrefix = "done:"
    static let dividerKey = "done-divider"
    static let untaggedKey = "u:inbox"
    static let doneGroupPrefix = "done-group:"
    static let doneTopicPrefix = "done-topic:"

    static func groupHeader(
        rowKey: String,
        prefix: String,
        count: Int,
        collapsed: Bool,
        doneSection: Bool = false
    ) -> TreeRow {
        TreeRow(
            id: rowKey,
            kind: .group,
            prefix: prefix,
            topic: nil,
            count: count,
            collapsed: collapsed,
            doneSection: doneSection,
            siblingKey: doneSection ? nil : TaskOrder.groupsKey,
            task: nil
        )
    }

    static func untaggedHeader(count: Int, collapsed: Bool) -> TreeRow {
        TreeRow(
            id: untaggedKey,
            kind: .untagged,
            prefix: nil,
            topic: nil,
            count: count,
            collapsed: collapsed,
            doneSection: false,
            siblingKey: nil,
            task: nil
        )
    }

    static func topicHeader(
        rowKey: String,
        prefix: String,
        topic: String,
        count: Int,
        collapsed: Bool,
        doneSection: Bool = false,
        siblingKey: String? = nil
    ) -> TreeRow {
        TreeRow(
            id: rowKey,
            kind: .topic,
            prefix: prefix,
            topic: topic,
            count: count,
            collapsed: collapsed,
            doneSection: doneSection,
            siblingKey: siblingKey ?? TaskOrder.groupKey(prefix),
            task: nil
        )
    }

    static func doneHeader(rowKey: String, count: Int, depth: Int, collapsed: Bool) -> TreeRow {
        TreeRow(
            id: rowKey,
            kind: .done,
            prefix: nil,
            topic: nil,
            count: count,
            collapsed: collapsed,
            doneSection: true,
            siblingKey: nil,
            task: nil
        )
    }

    static let divider = TreeRow(
        id: dividerKey,
        kind: .divider,
        prefix: nil,
        topic: nil,
        count: 0,
        collapsed: false,
        doneSection: false,
        siblingKey: nil,
        task: nil
    )

    static func item(_ task: TaskRecord, siblingKey: String, doneSection: Bool = false) -> TreeRow {
        TreeRow(
            id: TaskOrder.taskId(task.id),
            kind: .task,
            prefix: task.parsed.prefix,
            topic: task.parsed.topic,
            count: 0,
            collapsed: false,
            doneSection: doneSection,
            siblingKey: siblingKey,
            task: task
        )
    }
}
