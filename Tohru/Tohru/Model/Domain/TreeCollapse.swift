//
//  TreeCollapse.swift
//  Tohru
//
//  Transient collapse during a header drag: the dragged header and every
//  header currently on screen hide their children. The persisted collapse
//  state is never touched, and headers outside the viewport are left alone, so
//  the work stays bounded by what is visible. Translated from
//  `task/TreeCollapse.kt`.
//

import Foundation

enum TreeCollapse {
    static func isHeader(_ row: TreeRow) -> Bool {
        row.kind == .group || row.kind == .topic
    }

    static func isDescendant(_ row: TreeRow, nodeKey: String) -> Bool {
        guard let sibling = row.siblingKey else { return false }
        if nodeKey.hasPrefix(TaskOrder.prefixKey) {
            let prefix = String(nodeKey.dropFirst(TaskOrder.prefixKey.count))
            return sibling == nodeKey
                || sibling.hasPrefix(TaskOrder.topicKey + prefix + "|")
        }
        if nodeKey.hasPrefix(TaskOrder.topicKey) {
            return sibling == nodeKey
        }
        return false
    }

    static func visible(_ rows: [TreeRow], collapsedKeys: Set<String>) -> [TreeRow] {
        if collapsedKeys.isEmpty { return rows }
        var kept: [TreeRow] = []
        kept.reserveCapacity(rows.count)

        // A collapsed subtree is one contiguous run of rows, so a single
        // active key is enough: the scan stays linear instead of testing every
        // collapsed key against every row.
        var hiddenKey: String?
        var hiddenTopicPrefix: String?

        for row in rows {
            if let key = hiddenKey {
                let inside: Bool
                if let sibling = row.siblingKey {
                    inside = sibling == key
                        || (hiddenTopicPrefix.map { sibling.hasPrefix($0) } ?? false)
                } else {
                    inside = false
                }
                if inside { continue }
                hiddenKey = nil
                hiddenTopicPrefix = nil
            }

            kept.append(row)

            if row.kind == .group, collapsedKeys.contains(row.id) {
                hiddenKey = row.id
                hiddenTopicPrefix = row.doneSection
                    ? TreeRow.doneTopicPrefix + (row.prefix ?? "") + "|"
                    : TaskOrder.topicKey + (row.prefix ?? "") + "|"
            } else if row.kind == .topic, collapsedKeys.contains(row.id) {
                hiddenKey = row.id
            }
        }
        return kept
    }

    /// The row's ancestor that sits in `level`; a row already in that level is
    /// its own block root. A topic or group moves together with its children.
    static func blockRoot(rowsByKey: [String: TreeRow], rowKey: String, level: String) -> String? {
        var key: String? = rowKey
        var guardCount = 0
        while let current = key, guardCount < 8 {
            guardCount += 1
            guard let row = rowsByKey[current] else { return nil }
            if row.siblingKey == level { return current }
            key = row.siblingKey.flatMap { rowsByKey[$0] == nil ? nil : $0 }
        }
        return nil
    }
}
