//
//  TaskSelection.swift
//  Tohru
//
//  Node ids used by the selection model:
//    k:<taskId>          single task
//    t:<prefix>|<topic>  topic group
//    p:<prefix>          whole prefix group
//
//  Translated from `task/TaskSelection.kt`.
//

import Foundation

enum SelectionScope {
    case open
    case all
}

enum TaskSelection {
    static func taskIds(
        _ selected: Set<String>,
        _ tasks: [TaskRecord],
        scope: SelectionScope = .all
    ) -> Set<String> {
        if selected.isEmpty { return [] }
        return Set(tasks.filter { task in
            let parsed = task.parsed
            let prefix = parsed.prefix ?? TaskParser.inbox
            return selected.contains { node in
                if node.hasPrefix("k:") {
                    return String(node.dropFirst(2)) == task.id
                }
                if node.hasPrefix("t:") {
                    let scoped = scope == .all || !task.done
                    let body = String(node.dropFirst(2))
                    let parts = body.components(separatedBy: "|")
                    if !scoped { return false }
                    return (parts.first ?? "") == prefix
                        && (parts.dropFirst().joined(separator: "|")) == (parsed.topic ?? "")
                }
                if node.hasPrefix("p:") {
                    return (scope == .all || !task.done)
                        && String(node.dropFirst(2)) == prefix
                }
                return false
            }
        }.map(\.id))
    }

    static func ids(forNode nodeKey: String, tasks: [TaskRecord], scope: SelectionScope = .all) -> Set<String> {
        if nodeKey.hasPrefix(TreeRow.doneGroupPrefix) {
            let prefix = String(nodeKey.dropFirst(TreeRow.doneGroupPrefix.count))
            return Set(tasks.filter {
                ($0.parsed.prefix ?? TaskParser.inbox) == prefix && $0.done
            }.map(\.id))
        }
        if nodeKey.hasPrefix(TreeRow.doneTopicPrefix) {
            let scopeKey = String(nodeKey.dropFirst(TreeRow.doneTopicPrefix.count))
            let parts = scopeKey.components(separatedBy: "|")
            let prefix = parts.first ?? scopeKey
            let topic = parts.dropFirst().joined(separator: "|")
            return Set(tasks.filter {
                ($0.parsed.prefix ?? TaskParser.inbox) == prefix
                    && ($0.parsed.topic ?? "") == topic && $0.done
            }.map(\.id))
        }
        if nodeKey.hasPrefix(TreeRow.donePrefix) {
            return doneIds(String(nodeKey.dropFirst(TreeRow.donePrefix.count)), tasks)
        }
        if nodeKey == TreeRow.untaggedKey {
            return Set(tasks.filter {
                $0.parsed.prefix == nil && (scope == .all || !$0.done)
            }.map(\.id))
        }
        return taskIds([nodeKey], tasks, scope: scope)
    }

    /// The Done section holds every completed task, so its header selects all.
    private static func doneIds(_ scope: String, _ tasks: [TaskRecord]) -> Set<String> {
        guard scope == "all" else { return [] }
        return Set(tasks.filter(\.done).map(\.id))
    }

    static func allSelected(_ selected: Set<String>, _ tasks: [TaskRecord]) -> Bool {
        !tasks.isEmpty && tasks.allSatisfy { selected.contains($0.id) }
    }

    static func selectedIds(_ selected: Set<String>, _ tasks: [TaskRecord]) -> Set<String> {
        Set(tasks.filter { selected.contains($0.id) }.map(\.id))
    }

    static func ids(_ tasks: [TaskRecord]) -> Set<String> {
        Set(tasks.map(\.id))
    }

    static func nodeKey(for task: TaskRecord) -> String {
        "k:\(task.id)"
    }

    static func topicKey(for task: TaskRecord) -> String? {
        guard let topic = task.parsed.topic else { return nil }
        return "t:\(task.parsed.prefix ?? TaskParser.inbox)|\(topic)"
    }
}
