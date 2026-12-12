//
//  TaskOrder.swift
//  Tohru
//
//  Persisted manual ordering. Lists are ordered node ids:
//    groups   -> prefix keys
//    children -> prefix -> ["k:<taskId>", "t:<topic>", ...]
//    tasks    -> "<prefix>|<topic>" -> ["<taskId>", ...]
//  Manual order wins over the automatic activity sort for its level.
//
//  Translated from `task/TaskOrder.kt`, including the small JSON subset
//  reader/writer used for `_order.json`.
//

import Foundation

struct TaskOrder: Equatable {
    var groups: [String]
    var children: [String: [String]]
    var tasks: [String: [String]]

    init(
        groups: [String] = [],
        children: [String: [String]] = [:],
        tasks: [String: [String]] = [:]
    ) {
        self.groups = groups
        self.children = children
        self.tasks = tasks
    }

    // Kotlin keeps these in a companion object; Swift cannot have a static
    // `groups` next to the instance property, so the key is suffixed.
    static let groupsKey = "groups"
    static let prefixKey = "p:"
    static let topicKey = "t:"

    func forSibling(_ siblingKey: String) -> [String] {
        if siblingKey == Self.groupsKey {
            return groups
        }
        if siblingKey.hasPrefix(Self.prefixKey) {
            return children[String(siblingKey.dropFirst(Self.prefixKey.count))] ?? []
        }
        if siblingKey.hasPrefix(Self.topicKey) {
            return tasks[String(siblingKey.dropFirst(Self.topicKey.count))] ?? []
        }
        return []
    }

    func withSibling(_ siblingKey: String, _ value: [String]) -> TaskOrder {
        var copy = self
        if siblingKey == Self.groupsKey {
            copy.groups = value
        } else if siblingKey.hasPrefix(Self.prefixKey) {
            copy.children[String(siblingKey.dropFirst(Self.prefixKey.count))] = value
        } else if siblingKey.hasPrefix(Self.topicKey) {
            copy.tasks[String(siblingKey.dropFirst(Self.topicKey.count))] = value
        }
        return copy
    }

    /// Drops entries whose task, prefix, or topic no longer exists. Topic
    /// entries are given as "prefix|topic".
    func prune(
        validTasks: Set<String>,
        validPrefixes: Set<String>,
        validTopics: Set<String>
    ) -> TaskOrder {
        let keptGroups = groups.filter { validPrefixes.contains($0) }

        var keptChildren: [String: [String]] = [:]
        for (prefix, ids) in children {
            guard validPrefixes.contains(prefix) else { continue }
            let kept = ids.filter { node in
                if node.hasPrefix("k:") {
                    return validTasks.contains(String(node.dropFirst(2)))
                }
                if node.hasPrefix("t:") {
                    return validTopics.contains("\(prefix)|\(node.dropFirst(2))")
                }
                return false
            }
            if !kept.isEmpty {
                keptChildren[prefix] = kept
            }
        }

        var keptTasks: [String: [String]] = [:]
        for (scope, ids) in tasks {
            let kept = ids.filter { validTasks.contains($0) }
            if !kept.isEmpty {
                keptTasks[scope] = kept
            }
        }

        return TaskOrder(groups: keptGroups, children: keptChildren, tasks: keptTasks)
    }

    static func groupKey(_ prefix: String) -> String {
        "\(prefixKey)\(prefix)"
    }

    static func topicSiblingKey(_ prefix: String, _ topic: String) -> String {
        "\(topicKey)\(prefix)|\(topic)"
    }

    static func taskId(_ id: String) -> String {
        "k:\(id)"
    }

    static func topicChild(_ topic: String) -> String {
        "t:\(topic)"
    }
}

/// Minimal JSON subset reader/writer for the order file. The document is
/// written by this app only: an object with array fields and
/// arrays-of-arrays maps, all values are strings.
enum OrderFile {
    static func serialize(_ order: TaskOrder) -> String {
        var text = "{\n"
        text += "  \"groups\": \(array(order.groups)),\n"
        text += "  \"children\": \(object(order.children)),\n"
        text += "  \"tasks\": \(object(order.tasks))\n"
        text += "}\n"
        return text
    }

    static func parse(_ text: String) -> TaskOrder {
        guard let data = text.data(using: .utf8),
              let raw = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        else {
            return TaskOrder()
        }
        return TaskOrder(
            groups: stringList(raw["groups"]),
            children: arrayMap(raw["children"]),
            tasks: arrayMap(raw["tasks"])
        )
    }

    private static func stringList(_ value: Any?) -> [String] {
        (value as? [Any])?.compactMap { $0 as? String } ?? []
    }

    private static func arrayMap(_ value: Any?) -> [String: [String]] {
        guard let entries = value as? [String: Any] else { return [:] }
        var result: [String: [String]] = [:]
        for (key, raw) in entries {
            result[key] = stringList(raw)
        }
        return result
    }

    private static func array(_ values: [String]) -> String {
        "[" + values.map { "\"\(escape($0))\"" }.joined(separator: ", ") + "]"
    }

    // Keys are sorted for a stable file: Swift dictionaries have no order,
    // and JSON objects are unordered by specification.
    private static func object(_ values: [String: [String]]) -> String {
        let entries = values.keys.sorted().map { key in
            "\"\(escape(key))\": \(array(values[key] ?? []))"
        }
        return "{" + entries.joined(separator: ", ") + "}"
    }

    private static func escape(_ value: String) -> String {
        value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
    }
}
