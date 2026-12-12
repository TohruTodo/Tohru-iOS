//
//  TaskFilter.swift
//  Tohru
//
//  Selected group and topic scopes for the board. A selected group raises
//  every task in it; selecting topics narrows that group to the chosen topics.
//  Groups are independent, so one group can show all tasks while another shows
//  only one topic. Translated from `task/TaskFilter.kt`.
//

import Foundation

struct TaskFilter: Equatable {
    var groups: Set<String>
    var topics: [String: Set<String>]

    init(groups: Set<String> = [], topics: [String: Set<String>] = [:]) {
        self.groups = groups
        self.topics = topics
    }

    var isEmpty: Bool {
        groups.isEmpty && topics.values.allSatisfy(\.isEmpty)
    }

    func matches(_ task: TaskRecord) -> Bool {
        if isEmpty { return true }
        guard let group = task.parsed.prefix else { return false }
        if let selected = topics[group], !selected.isEmpty {
            return task.parsed.topic.map(selected.contains) ?? false
        }
        return groups.contains(group)
    }

    func toggleGroup(_ group: String) -> TaskFilter {
        if groups.contains(group) {
            return TaskFilter(groups: groups.subtracting([group]), topics: topics.filter { $0.key != group })
        }
        return TaskFilter(groups: groups.union([group]), topics: topics)
    }

    func toggleTopic(_ group: String, _ topic: String) -> TaskFilter {
        let current = topics[group] ?? []
        let next = current.contains(topic) ? current.subtracting([topic]) : current.union([topic])
        var nextTopics = topics
        if next.isEmpty {
            nextTopics.removeValue(forKey: group)
        } else {
            nextTopics[group] = next
        }
        return TaskFilter(groups: groups.union([group]), topics: nextTopics)
    }

    /// Drops groups and topics that no longer exist. A group that still has a
    /// selected topic stays selected even if its group chip was not stored.
    func prune(validGroups: Set<String>, topicsByGroup: [String: [String]]) -> TaskFilter {
        var keptTopics: [String: Set<String>] = [:]
        for (group, selected) in topics where validGroups.contains(group) {
            let valid = Set(topicsByGroup[group] ?? [])
            let kept = selected.intersection(valid)
            if !kept.isEmpty {
                keptTopics[group] = kept
            }
        }
        return TaskFilter(
            groups: groups.intersection(validGroups).union(keptTopics.keys),
            topics: keptTopics
        )
    }

    /// Saveable form: group and topic separated by a NUL byte, which the name
    /// rules never produce. Sorted so equal filters persist identically.
    func encodeTopics() -> [String] {
        topics.keys.sorted().flatMap { group in
            (topics[group] ?? []).sorted().map { "\(group)\(Self.topicSeparator)\($0)" }
        }
    }

    private static let topicSeparator = "\u{0}"

    static func decodeTopics(_ entries: [String]) -> [String: Set<String>] {
        var result: [String: Set<String>] = [:]
        for entry in entries {
            guard let separator = entry.firstIndex(of: Character(topicSeparator)) else { continue }
            let group = String(entry[..<separator])
            let topic = String(entry[entry.index(after: separator)...])
            guard !group.isEmpty, !topic.isEmpty else { continue }
            result[group, default: []].insert(topic)
        }
        return result
    }
}
