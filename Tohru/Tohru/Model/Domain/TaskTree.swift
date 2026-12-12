//
//  TaskTree.swift
//  Tohru
//
//  Builds the board rows and the ordering rules behind them. Translated from
//  `task/TaskTree.kt`.
//
//  Untagged tasks sit at the top without a header. Below them, groups hold
//  their plain tasks and topic branches as siblings. Groups created before
//  they hold a task still render an empty header at the end of that section.
//  Automatic order is newest activity first (max of created/updated). Manual
//  order overrides the automatic order inside a level; unknown nodes are
//  inserted at the top. Active boards render open tasks in the tree and every
//  completed task in one Done section that mirrors the same hierarchy.
//

import Foundation

enum TaskTree {
    static func activity(_ task: TaskRecord) -> Int64 {
        max(task.created, task.updated)
    }

    static func matches(_ task: TaskRecord, query: String) -> Bool {
        if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return true }
        let parsed = task.parsed
        let needle = query.lowercased()
        return [parsed.prefix ?? "", parsed.topic ?? "", parsed.body, task.body]
            .contains { $0.lowercased().contains(needle) }
    }

    static func rows(
        tasks: [TaskRecord],
        order: TaskOrder = TaskOrder(),
        query: String = "",
        prefixes: Set<String> = [],
        collapsed: Set<String> = [],
        archivedOnly: Bool = false,
        groups: [String] = []
    ) -> [TreeRow] {
        let filtered = tasks.filter { task in
            task.archived == archivedOnly
                && (prefixes.isEmpty || task.parsed.prefix.map(prefixes.contains) == true)
                && matches(task, query: query)
        }
        if filtered.isEmpty && groups.isEmpty { return [] }
        if !archivedOnly {
            return activeRows(
                filtered,
                order: order,
                query: query,
                collapsed: collapsed,
                groups: groups
            )
        }
        return archivedRows(filtered, order: order, query: query, collapsed: collapsed)
    }

    // MARK: - Archived board

    private static func archivedRows(
        _ filtered: [TaskRecord],
        order: TaskOrder,
        query: String,
        collapsed: Set<String>
    ) -> [TreeRow] {
        let searching = !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        var rows: [TreeRow] = []
        let sibling = TaskOrder.groupKey(TaskParser.inbox)

        let untagged = filtered.filter { $0.parsed.prefix == nil }
        let untaggedOpen = untagged.filter { !$0.done }
        let untaggedDone = untagged.filter { $0.done }

        if !untaggedOpen.isEmpty {
            let isCollapsed = collapsed.contains(TreeRow.untaggedKey) && !searching
            rows.append(TreeRow.untaggedHeader(count: untaggedOpen.count, collapsed: isCollapsed))
            if !isCollapsed {
                rows += orderedLevel(untaggedOpen, order: order, siblingKey: sibling)
                    .map { TreeRow.item($0, siblingKey: sibling) }
            }
        }

        let groupedByPrefix = grouped(filtered.filter { $0.parsed.prefix != nil }) { $0.parsed.prefix }
        let byPrefix = groupedByPrefix.map

        let orderedPrefixes = orderedKeys(
            stored: order.groups.filter { $0 != TaskParser.inbox },
            present: groupedByPrefix.order,
            activity: { prefix in byPrefix[prefix]!.map(activity).max() ?? 0 }
        )
        let openPrefixes = orderedPrefixes.filter { prefix in
            byPrefix[prefix]!.contains { !$0.done }
        }
        let donePrefixes = orderedPrefixes.filter { prefix in
            byPrefix[prefix]!.allSatisfy(\.done)
        }

        func emitTopic(_ prefix: String, _ topic: String, _ topicTasks: [TaskRecord]) {
            let topicKey = TaskOrder.topicSiblingKey(prefix, topic)
            let isCollapsed = collapsed.contains(topicKey) && !searching
            rows.append(
                TreeRow.topicHeader(
                    rowKey: topicKey,
                    prefix: prefix,
                    topic: topic,
                    count: topicTasks.filter { !$0.done }.count,
                    collapsed: isCollapsed
                )
            )
            if isCollapsed { return }
            rows += orderedLevel(topicTasks, order: order, siblingKey: topicKey)
                .map { TreeRow.item($0, siblingKey: topicKey) }
        }

        func emitPrefix(_ prefix: String, doneSection: Bool) {
            let prefixTasks = byPrefix[prefix]!
            let plain = prefixTasks.filter { $0.parsed.topic == nil }
            let groupedTopics = grouped(prefixTasks.filter { $0.parsed.topic != nil }) { $0.parsed.topic }
            let topics = groupedTopics.map
            let topicNodes = groupedTopics.order

            let topicSiblingItems = plain.map { TaskOrder.taskId($0.id) }
                + topicNodes.map { TaskOrder.topicChild($0) }
            let siblingKey = TaskOrder.groupKey(prefix)
            let storedSiblings = order.children[prefix] ?? []

            let presentKeys = Set(topicSiblingItems)
            let orderedSiblings: [String]
            if searching {
                orderedSiblings = autoSortSiblings(plain, topics, topicNodes)
            } else {
                orderedSiblings = orderedKeys(
                    stored: storedSiblings.filter { presentKeys.contains($0) },
                    present: topicSiblingItems,
                    activity: { node in siblingActivity(node, plain: plain, topics: topics) }
                )
            }

            let plainById = Dictionary(uniqueKeysWithValues: plain.map { (TaskOrder.taskId($0.id), $0) })
            let doneNodes = doneNodes(prefixTasks, siblingKey: siblingKey)
            let blocked = blockOrder(siblingKey: siblingKey, nodes: orderedSiblings)
            let grouped = blocked.filter { $0.hasPrefix("k:") }
                .sorted { lhs, rhs in
                    (doneNodes.contains(lhs) ? 1 : 0) < (doneNodes.contains(rhs) ? 1 : 0)
                }
                + blocked.filter { !$0.hasPrefix("k:") }
                .sorted { lhs, rhs in
                    (doneNodes.contains(lhs) ? 1 : 0) < (doneNodes.contains(rhs) ? 1 : 0)
                }

            let rowKey = doneSection ? TreeRow.doneGroupPrefix + prefix : siblingKey
            let isCollapsed = collapsed.contains(rowKey) && !searching
            rows.append(
                TreeRow.groupHeader(
                    rowKey: rowKey,
                    prefix: prefix,
                    count: doneSection
                        ? prefixTasks.filter(\.done).count
                        : prefixTasks.filter { !$0.done }.count,
                    collapsed: isCollapsed,
                    doneSection: doneSection
                )
            )
            if isCollapsed { return }

            for node in grouped {
                if node.hasPrefix("k:") {
                    if let task = plainById[node] {
                        rows.append(TreeRow.item(task, siblingKey: rowKey, doneSection: doneSection))
                    }
                } else {
                    let topic = String(node.dropFirst(TaskOrder.topicKey.count))
                    if doneSection {
                        emitDoneTopic(prefix, rowKey, topic, topics[topic] ?? [])
                    } else {
                        emitTopic(prefix, topic, topics[topic] ?? [])
                    }
                }
            }
        }

        func emitDoneTopic(_ prefix: String, _ groupKey: String, _ topic: String, _ topicTasks: [TaskRecord]) {
            guard !topicTasks.isEmpty else { return }
            let rowKey = TreeRow.doneTopicPrefix + prefix + "|" + topic
            let isCollapsed = collapsed.contains(rowKey) && !searching
            rows.append(
                TreeRow.topicHeader(
                    rowKey: rowKey,
                    prefix: prefix,
                    topic: topic,
                    count: topicTasks.count,
                    collapsed: isCollapsed,
                    doneSection: true,
                    siblingKey: groupKey
                )
            )
            if isCollapsed { return }
            rows += orderedLevel(
                topicTasks,
                order: order,
                siblingKey: TaskOrder.topicSiblingKey(prefix, topic)
            ).map { TreeRow.item($0, siblingKey: rowKey, doneSection: true) }
        }

        for prefix in openPrefixes {
            emitPrefix(prefix, doneSection: false)
        }

        if !untaggedDone.isEmpty || !donePrefixes.isEmpty {
            let sectionKey = TreeRow.donePrefix + "all"
            let isCollapsed = collapsed.contains(sectionKey) && !searching
            let count = untaggedDone.count + donePrefixes.reduce(0) { $0 + byPrefix[$1]!.count }
            rows.append(TreeRow.divider)
            rows.append(TreeRow.doneHeader(rowKey: sectionKey, count: count, depth: 0, collapsed: isCollapsed))
            if !isCollapsed {
                rows += orderedLevel(untaggedDone, order: order, siblingKey: sibling)
                    .map { TreeRow.item($0, siblingKey: sibling) }
                for prefix in donePrefixes {
                    emitPrefix(prefix, doneSection: false)
                }
            }
        }

        return rows
    }


    /// Grouping that preserves first-appearance order. `Dictionary(grouping:)`
    /// has no order, and equal `activity` values would otherwise render in a
    /// different order on each launch.
    private static func grouped<T>(
        _ items: [T],
        key: (T) -> String?
    ) -> (map: [String: [T]], order: [String]) {
        var map: [String: [T]] = [:]
        var order: [String] = []
        for item in items {
            guard let name = key(item) else { continue }
            if map[name] == nil { order.append(name) }
            map[name, default: []].append(item)
        }
        return (map, order)
    }

    // MARK: - Active board

    private static func activeRows(
        _ filtered: [TaskRecord],
        order: TaskOrder,
        query: String,
        collapsed: Set<String>,
        groups: [String]
    ) -> [TreeRow] {
        let searching = !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        var rows: [TreeRow] = []
        let sibling = TaskOrder.groupKey(TaskParser.inbox)

        let untagged = filtered.filter { $0.parsed.prefix == nil }
        let untaggedOpen = untagged.filter { !$0.done }
        let untaggedDone = untagged.filter(\.done)

        if !untaggedOpen.isEmpty {
            let isCollapsed = collapsed.contains(TreeRow.untaggedKey) && !searching
            rows.append(TreeRow.untaggedHeader(count: untaggedOpen.count, collapsed: isCollapsed))
            if !isCollapsed {
                rows += orderedLevel(untaggedOpen, order: order, siblingKey: sibling)
                    .map { TreeRow.item($0, siblingKey: sibling) }
            }
        }

        let groupedByPrefix = grouped(filtered.filter { $0.parsed.prefix != nil }) { $0.parsed.prefix }
        let byPrefix = groupedByPrefix.map
        let orderedPrefixes = orderedKeys(
            stored: order.groups.filter { $0 != TaskParser.inbox },
            present: groupedByPrefix.order,
            activity: { byPrefix[$0]!.map(activity).max() ?? 0 }
        )
        let openPrefixes = orderedPrefixes.filter { byPrefix[$0]!.contains { !$0.done } }
        let donePrefixes = orderedPrefixes.filter { byPrefix[$0]!.contains(where: \.done) }

        func split(_ tasks: [TaskRecord])
            -> (plain: [TaskRecord], topics: [String: [TaskRecord]], order: [String]) {
            let groupedTopics = grouped(tasks.filter { $0.parsed.topic != nil }) { $0.parsed.topic }
            return (tasks.filter { $0.parsed.topic == nil }, groupedTopics.map, groupedTopics.order)
        }

        // The full level order keeps group/topic positions identical in the
        // open and done branches; each branch only filters what it renders.
        func levelOrder(_ prefix: String) -> [String] {
            let prefixTasks = byPrefix[prefix]!
            let (allPlain, allTopics, topicOrder) = split(prefixTasks)
            let topicNodes = topicOrder
            let plainNodes = allPlain.map { TaskOrder.taskId($0.id) }
            let present = plainNodes + topicNodes.map { TaskOrder.topicChild($0) }
            let byNode = Dictionary(uniqueKeysWithValues: plainNodes.map { ($0, $0) })
                .merging(topicNodes.map { (TaskOrder.topicChild($0), $0) }) { _, new in new }

            let base: [String]
            if searching {
                base = autoSortSiblings(allPlain, allTopics, topicNodes)
            } else {
                base = orderedKeys(
                    stored: (order.children[prefix] ?? []).filter { present.contains($0) },
                    present: present,
                    activity: { node in
                        if let topic = byNode[node] {
                            return allTopics[topic]?.map(activity).max() ?? 0
                        }
                        return allPlain.first { TaskOrder.taskId($0.id) == node }.map(activity) ?? 0
                    }
                )
            }
            return blockOrder(siblingKey: TaskOrder.groupKey(prefix), nodes: base)
        }

        func emitOpenTopic(_ prefix: String, _ topic: String, _ topicTasks: [TaskRecord]) {
            guard !topicTasks.isEmpty else { return }
            let topicKey = TaskOrder.topicSiblingKey(prefix, topic)
            let isCollapsed = collapsed.contains(topicKey) && !searching
            rows.append(
                TreeRow.topicHeader(
                    rowKey: topicKey,
                    prefix: prefix,
                    topic: topic,
                    count: topicTasks.count,
                    collapsed: isCollapsed
                )
            )
            if isCollapsed { return }
            rows += orderedLevel(topicTasks, order: order, siblingKey: topicKey)
                .map { TreeRow.item($0, siblingKey: topicKey) }
        }

        func emitOpenPrefix(_ prefix: String) {
            let prefixTasks = byPrefix[prefix]!
            let openTasks = prefixTasks.filter { !$0.done }
            guard !openTasks.isEmpty else { return }
            let (plain, topics, _) = split(openTasks)
            let plainById = Dictionary(uniqueKeysWithValues: plain.map { (TaskOrder.taskId($0.id), $0) })
            let siblingKey = TaskOrder.groupKey(prefix)
            let isCollapsed = collapsed.contains(siblingKey) && !searching

            rows.append(
                TreeRow.groupHeader(
                    rowKey: siblingKey,
                    prefix: prefix,
                    count: openTasks.count,
                    collapsed: isCollapsed
                )
            )
            if isCollapsed { return }

            for node in levelOrder(prefix) {
                if node.hasPrefix("k:") {
                    if let task = plainById[node] {
                        rows.append(TreeRow.item(task, siblingKey: siblingKey))
                    }
                } else {
                    let topic = String(node.dropFirst(TaskOrder.topicKey.count))
                    if let items = topics[topic] {
                        emitOpenTopic(prefix, topic, items)
                    }
                }
            }
        }

        func emitDoneTopic(_ prefix: String, _ groupKey: String, _ topic: String, _ topicTasks: [TaskRecord]) {
            guard !topicTasks.isEmpty else { return }
            let rowKey = TreeRow.doneTopicPrefix + prefix + "|" + topic
            let isCollapsed = collapsed.contains(rowKey) && !searching
            rows.append(
                TreeRow.topicHeader(
                    rowKey: rowKey,
                    prefix: prefix,
                    topic: topic,
                    count: topicTasks.count,
                    collapsed: isCollapsed,
                    doneSection: true,
                    siblingKey: groupKey
                )
            )
            if isCollapsed { return }
            rows += orderedLevel(
                topicTasks,
                order: order,
                siblingKey: TaskOrder.topicSiblingKey(prefix, topic)
            ).map { TreeRow.item($0, siblingKey: rowKey, doneSection: true) }
        }

        func emitDonePrefix(_ prefix: String) {
            let doneTasks = byPrefix[prefix]!.filter(\.done)
            guard !doneTasks.isEmpty else { return }
            let (plain, topics, _) = split(doneTasks)
            let plainById = Dictionary(uniqueKeysWithValues: plain.map { (TaskOrder.taskId($0.id), $0) })
            let groupKey = TreeRow.doneGroupPrefix + prefix
            let isCollapsed = collapsed.contains(groupKey) && !searching

            rows.append(
                TreeRow.groupHeader(
                    rowKey: groupKey,
                    prefix: prefix,
                    count: doneTasks.count,
                    collapsed: isCollapsed,
                    doneSection: true
                )
            )
            if isCollapsed { return }

            for node in levelOrder(prefix) {
                if node.hasPrefix("k:") {
                    if let task = plainById[node] {
                        rows.append(TreeRow.item(task, siblingKey: groupKey, doneSection: true))
                    }
                } else {
                    let topic = String(node.dropFirst(TaskOrder.topicKey.count))
                    if let items = topics[topic] {
                        emitDoneTopic(prefix, groupKey, topic, items)
                    }
                }
            }
        }

        for prefix in openPrefixes {
            emitOpenPrefix(prefix)
        }

        // Groups created before they hold a task keep their header so the
        // filing structure is visible; they follow the groups with tasks.
        let emptyGroups = groups.filter { byPrefix[$0] == nil }
        for prefix in emptyGroups {
            rows.append(
                TreeRow.groupHeader(
                    rowKey: TaskOrder.groupKey(prefix),
                    prefix: prefix,
                    count: 0,
                    collapsed: false
                )
            )
        }

        if !untaggedDone.isEmpty || !donePrefixes.isEmpty {
            let sectionKey = TreeRow.donePrefix + "all"
            let isCollapsed = collapsed.contains(sectionKey) && !searching
            let count = untaggedDone.count + donePrefixes.reduce(0) {
                $0 + byPrefix[$1]!.filter(\.done).count
            }
            rows.append(TreeRow.divider)
            rows.append(TreeRow.doneHeader(rowKey: sectionKey, count: count, depth: 0, collapsed: isCollapsed))
            if !isCollapsed {
                rows += orderedLevel(untaggedDone, order: order, siblingKey: sibling)
                    .map { TreeRow.item($0, siblingKey: sibling, doneSection: true) }
                for prefix in donePrefixes {
                    emitDonePrefix(prefix)
                }
            }
        }

        return rows
    }

    // MARK: - Ordering helpers

    /// Topics in the order their headers render inside a group. Manual order
    /// wins; unknown topics follow the newest activity first.
    static func orderedTopics(
        _ tasks: [TaskRecord],
        prefix: String,
        order: TaskOrder = TaskOrder()
    ) -> [String] {
        let groupedTopics = grouped(tasks.filter {
            !$0.archived && $0.parsed.prefix == prefix && $0.parsed.topic != nil
        }) { $0.parsed.topic }
        let byTopic = groupedTopics.map
        if byTopic.isEmpty { return [] }

        let stored = (order.children[prefix] ?? []).filter { $0.hasPrefix(TaskOrder.topicKey) }
        let present = groupedTopics.order.map { TaskOrder.topicChild($0) }
        return orderedKeys(
            stored: stored,
            present: present,
            activity: { node in
                byTopic[String(node.dropFirst(TaskOrder.topicKey.count))]?.map(activity).max() ?? 0
            }
        ).map { String($0.dropFirst(TaskOrder.topicKey.count)) }
    }

    /// Prefixes in the order the tree renders them. Used by filter chips so
    /// they follow the board instead of an unrelated alphabetical sort.
    static func orderedPrefixes(_ tasks: [TaskRecord], order: TaskOrder) -> [String] {
        let groupedByPrefix = grouped(tasks.filter { $0.parsed.prefix != nil }) { $0.parsed.prefix }
        let byPrefix = groupedByPrefix.map
        return orderedKeys(
            stored: order.groups.filter { $0 != TaskParser.inbox },
            present: groupedByPrefix.order,
            activity: { byPrefix[$0]?.map(activity).max() ?? 0 }
        )
    }

    /// Group levels keep plain tasks above topic blocks; other sibling lists
    /// are plain and return unchanged.
    static func blockOrder(siblingKey: String, nodes: [String]) -> [String] {
        guard siblingKey.hasPrefix(TaskOrder.prefixKey) else { return nodes }
        return nodes.filter { $0.hasPrefix("k:") } + nodes.filter { !$0.hasPrefix("k:") }
    }

    /// Done nodes of one sibling level: plain tasks that are done and topics
    /// whose tasks are all done.
    static func doneNodes(_ tasks: [TaskRecord], siblingKey: String) -> Set<String> {
        if siblingKey.hasPrefix(TaskOrder.topicKey) {
            let scope = String(siblingKey.dropFirst(TaskOrder.topicKey.count))
            let prefix = scope.components(separatedBy: "|").first ?? scope
            let topic = scope.components(separatedBy: "|").dropFirst().joined(separator: "|")
            return Set(tasks.filter {
                ($0.parsed.prefix ?? TaskParser.inbox) == prefix
                    && $0.parsed.topic == topic && $0.done
            }.map { TaskOrder.taskId($0.id) })
        }
        if siblingKey.hasPrefix(TaskOrder.prefixKey) {
            let prefix = String(siblingKey.dropFirst(TaskOrder.prefixKey.count))
            let scoped = tasks.filter { ($0.parsed.prefix ?? TaskParser.inbox) == prefix }
            var result = Set<String>()
            for task in scoped where task.parsed.topic == nil && task.done {
                result.insert(TaskOrder.taskId(task.id))
            }
            for (topic, group) in Dictionary(grouping: scoped.filter { $0.parsed.topic != nil }, by: {
                $0.parsed.topic!
            }) where group.allSatisfy(\.done) {
                result.insert(TaskOrder.topicChild(topic))
            }
            return result
        }
        return []
    }

    /// Automatic sibling order for a level, ignoring manual order.
    static func autoSiblingOrder(
        _ tasks: [TaskRecord],
        siblingKey: String,
        archivedOnly: Bool = false
    ) -> [String] {
        let scoped = tasks.filter { $0.archived == archivedOnly }

        if siblingKey == TaskOrder.groupsKey {
            let groupedPrefixes = grouped(scoped) { $0.parsed.prefix ?? TaskParser.inbox }
            let grouped = groupedPrefixes.map
            return groupedPrefixes.order
                .enumerated()
                .sorted { lhs, rhs in
                    let left = grouped[lhs.element]?.map(activity).max() ?? 0
                    let right = grouped[rhs.element]?.map(activity).max() ?? 0
                    return left == right ? lhs.offset < rhs.offset : left > right
                }
                .map(\.element)
        }

        if siblingKey.hasPrefix(TaskOrder.prefixKey) {
            let prefix = String(siblingKey.dropFirst(TaskOrder.prefixKey.count))
            let prefixTasks = scoped.filter { ($0.parsed.prefix ?? TaskParser.inbox) == prefix }
            if prefix == TaskParser.inbox {
                return stableSort(prefixTasks.map { (TaskOrder.taskId($0.id), activity($0)) })
                    .map(\.0)
            }
            let plain = prefixTasks.filter { $0.parsed.topic == nil }
            let topics = Dictionary(grouping: prefixTasks.filter { $0.parsed.topic != nil }) {
                $0.parsed.topic!
            }
            let entries = plain.map { (TaskOrder.taskId($0.id), activity($0)) }
                + topics.map { (TaskOrder.topicChild($0.key), $0.value.map(activity).max() ?? 0) }
            return stableSort(entries).map(\.0)
        }

        if siblingKey.hasPrefix(TaskOrder.topicKey) {
            let scope = String(siblingKey.dropFirst(TaskOrder.topicKey.count))
            let parts = scope.components(separatedBy: "|")
            let prefix = parts.first ?? scope
            let topic = parts.dropFirst().joined(separator: "|")
            let matching = scoped.filter {
                ($0.parsed.prefix ?? TaskParser.inbox) == prefix && $0.parsed.topic == topic
            }
            return matching
                .enumerated()
                .sorted { lhs, rhs in
                    let ld = lhs.element.done ? 1 : 0
                    let rd = rhs.element.done ? 1 : 0
                    if ld != rd { return ld < rd }
                    let la = activity(lhs.element)
                    let ra = activity(rhs.element)
                    return la == ra ? lhs.offset < rhs.offset : la > ra
                }
                .map(\.element.id)
        }

        return []
    }

    /// Ordered tasks for one level (a topic, or the untagged bucket). Manual
    /// positions come from the order file; done tasks always sit at the bottom.
    private static func orderedLevel(
        _ tasks: [TaskRecord],
        order: TaskOrder,
        siblingKey: String
    ) -> [TaskRecord] {
        let stored: [String]
        if siblingKey.hasPrefix(TaskOrder.topicKey) {
            stored = order.tasks[String(siblingKey.dropFirst(TaskOrder.topicKey.count))] ?? []
        } else if siblingKey.hasPrefix(TaskOrder.prefixKey) {
            stored = (order.children[String(siblingKey.dropFirst(TaskOrder.prefixKey.count))] ?? [])
                .compactMap { $0.hasPrefix("k:") ? String($0.dropFirst(2)) : nil }
        } else {
            stored = []
        }

        let byID = Dictionary(uniqueKeysWithValues: tasks.map { ($0.id, $0) })
        let ordered = orderedKeys(
            stored: stored,
            present: tasks.map(\.id),
            activity: { byID[$0].map(activity) ?? 0 }
        )
        return ordered
            .compactMap { byID[$0] }
            .sorted { ($0.done ? 1 : 0) < ($1.done ? 1 : 0) }
    }

    /// Stored order wins; unknown nodes go first, newest activity first.
    private static func orderedKeys(
        stored: [String],
        present: [String],
        activity keyOf: (String) -> Int64
    ) -> [String] {
        let presentSet = Set(present)
        var seen = Set<String>()
        let known = stored.filter { presentSet.contains($0) && seen.insert($0).inserted }

        var unknown: [String] = []
        var emitted = Set<String>()
        for key in present where !known.contains(key) && emitted.insert(key).inserted {
            unknown.append(key)
        }
        unknown = stableSort(unknown.map { ($0, keyOf($0)) }).map(\.0)
        return unknown + known
    }

    private static func siblingActivity(
        _ node: String,
        plain: [TaskRecord],
        topics: [String: [TaskRecord]]
    ) -> Int64 {
        if node.hasPrefix("k:") {
            return plain.first { TaskOrder.taskId($0.id) == node }.map(activity) ?? 0
        }
        return topics[String(node.dropFirst(TaskOrder.topicKey.count))]?.map(activity).max() ?? 0
    }

    private static func autoSortSiblings(
        _ plain: [TaskRecord],
        _ topics: [String: [TaskRecord]],
        _ topicNodes: [String]
    ) -> [String] {
        let entries = plain.map { (TaskOrder.taskId($0.id), activity($0)) }
            + topicNodes.map { (TaskOrder.topicChild($0), topics[$0]?.map(activity).max() ?? 0) }
        return stableSort(entries.map { ($0.0, $0.1) }).map(\.0)
    }

    /// Swift's sort is not stable, so ties keep their original position.
    private static func stableSort(_ entries: [(String, Int64)]) -> [(String, Int64)] {
        entries.enumerated()
            .sorted { lhs, rhs in
                if lhs.element.1 == rhs.element.1 { return lhs.offset < rhs.offset }
                return lhs.element.1 > rhs.element.1
            }
            .map(\.element)
    }
}
