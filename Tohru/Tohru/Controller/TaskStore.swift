//
//  TaskStore.swift
//  Tohru
//
//  Owns the task list, manual order, folder notes and selection state, and
//  writes every change through `TaskPersistence`. Replaces `store/TaskStore.kt`
//  and `store/UndoHistory.kt`: the Android version mirrored a directory and
//  ran Git commits; there is no filesystem or commit step here, so the store
//  is a value cache over SwiftData plus a snapshot undo stack.
//

import Foundation
import Observation

@MainActor
@Observable
final class TaskStore {
    private(set) var tasks: [TaskRecord] = []
    private(set) var order = TaskOrder()
    private(set) var readmes: [ReadmeDoc] = []
    private(set) var canUndo = false
    private(set) var canRedo = false

    var collapsed: Set<String> {
        didSet { defaults.set(collapsed.sorted(), forKey: Self.collapsedKey) }
    }
    var filter = TaskFilter()
    var query = ""
    var range: BoardRange = .active
    var versionHistoryEnabled: Bool {
        didSet { defaults.set(versionHistoryEnabled, forKey: Self.versionHistoryKey) }
    }
    var inboxPrefixes: Set<String> {
        didSet {
            defaults.set(TaskSettings.encode(inboxPrefixes), forKey: Self.inboxKey)
            TaskParser.configureInbox(inboxPrefixes)
        }
    }
    var notePrefixes: Set<String> {
        didSet { defaults.set(TaskSettings.encode(notePrefixes), forKey: Self.noteKey) }
    }
    /// Groups created before they hold a task. A group with tasks is still
    /// derived from the title prefixes; this list only lets an empty group
    /// exist so the filing structure can be set up first.
    private(set) var groups: [String] {
        didSet { defaults.set(groups, forKey: Self.groupsKey) }
    }
    /// Explicit colours chosen for groups, keyed by the canonical group name.
    /// A group without an entry keeps the automatic name-derived tint.
    private(set) var groupColors: [String: GroupColor] {
        didSet {
            defaults.set(
                groupColors.mapValues(\.rawValue),
                forKey: Self.groupColorsKey
            )
        }
    }

    enum BoardRange: String, CaseIterable {
        case active
        case manage
    }

    @ObservationIgnored private let persistence: TaskPersistence
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let versionControl: VersionControl?

    @ObservationIgnored private var undoStack: [[TaskRecord]] = []
    @ObservationIgnored private var redoStack: [[TaskRecord]] = []

    private static let collapsedKey = "collapsed"
    private static let orderKey = "manual-order"
    private static let versionHistoryKey = "version-history"
    private static let inboxKey = "inbox-prefixes"
    private static let noteKey = "note-prefixes"
    private static let groupsKey = "groups"
    private static let groupColorsKey = "group-colors"
    private static let demoSeededKey = "demo-seeded"

    init(
        persistence: TaskPersistence,
        defaults: UserDefaults = .standard,
        versionControl: VersionControl? = nil,
        seedDemo: Bool = true
    ) {
        self.persistence = persistence
        self.defaults = defaults
        self.versionControl = versionControl
        versionHistoryEnabled = defaults.object(forKey: Self.versionHistoryKey) as? Bool ?? true
        inboxPrefixes = TaskSettings.parseList(
            defaults.string(forKey: Self.inboxKey) ?? TaskSettings.defaultInbox
        )
        notePrefixes = TaskSettings.parseList(
            defaults.string(forKey: Self.noteKey) ?? TaskSettings.defaultNote
        )
        collapsed = Set(defaults.stringArray(forKey: Self.collapsedKey) ?? [])
        groups = defaults.stringArray(forKey: Self.groupsKey) ?? []
        groupColors = Self.decodeGroupColors(defaults.dictionary(forKey: Self.groupColorsKey))
        TaskParser.configureInbox(inboxPrefixes)
        reload()
        if seedDemo {
            seedDemoIfNeeded()
        }
    }

    // MARK: - Loading

    func reload() {
        tasks = (try? persistence.load()) ?? []
        order = Self.decodeOrder(defaults.string(forKey: Self.orderKey))
        pruneState()
        publishSnapshot()
    }

    private func publishSnapshot() {
        WidgetSnapshotStore.publish(
            WidgetSnapshot(
                open: open.count,
                done: stats.done,
                titles: open
                    .sorted { $0.updated > $1.updated }
                    .prefix(5)
                    .map { $0.parsed.body }
            )
        )
    }

    private func pruneState() {
        let validTasks = Set(tasks.map(\.id))
        let validPrefixes = Set(tasks.compactMap { $0.parsed.prefix }).union(groups)
        var topicsByGroup: [String: [String]] = [:]
        for task in tasks {
            guard let prefix = task.parsed.prefix, let topic = task.parsed.topic else { continue }
            topicsByGroup[prefix, default: []].append(topic)
        }
        let validTopics = Set(topicsByGroup.flatMap { group, topics in
            topics.map { "\(group)|\($0)" }
        })

        let pruned = order.prune(
            validTasks: validTasks,
            validPrefixes: validPrefixes,
            validTopics: validTopics
        )
        if pruned != order {
            order = pruned
            persistOrder()
        }
        filter = filter.prune(
            validGroups: validPrefixes,
            topicsByGroup: topicsByGroup
        )
    }

    // MARK: - Derived state

    var open: [TaskRecord] { tasks.filter { !$0.done && !$0.archived } }
    var archived: [TaskRecord] { tasks.filter(\.archived) }

    var stats: TaskStats { TaskStats.of(tasks, excludedPrefixes: notePrefixes) }

    var visibleTasks: [TaskRecord] {
        let range = tasks.filter { range == .active ? !$0.archived : $0.archived }
        return range.filter { filter.matches($0) }
    }

    var rows: [TreeRow] {
        TaskTree.rows(
            tasks: visibleTasks,
            order: order,
            query: query,
            collapsed: collapsed,
            archivedOnly: range == .manage,
            groups: showsEmptyGroups ? groups : []
        )
    }

    /// Empty groups belong on the plain board only: a search, a group filter or
    /// the archive would otherwise list headers with nothing under them.
    private var showsEmptyGroups: Bool {
        range == .active
            && filter.isEmpty
            && query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Groups that can be filed under: those with tasks, then the explicitly
    /// created empty ones. Note prefixes are filing metadata, not groups.
    var groupChips: [String] {
        let derived = TaskSorting.prefixes(tasks, order: order, excludedPrefixes: notePrefixes)
        let extra = groups.filter {
            !derived.contains($0) && !notePrefixes.contains($0)
        }
        return derived + extra
    }

    /// Unarchived tasks filed under a group name, open and done.
    func taskCount(inGroup name: String) -> Int {
        tasks.filter { $0.parsed.prefix == name && !$0.archived }.count
    }

    // MARK: - Mutations

    func create(title rawTitle: String, body: String = "") -> TaskRecord? {
        let trimmed = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let parsed = TaskParser.parse(trimmed)
        let title = TaskParser.format(parsed.prefix, parsed.topic, parsed.body)
        guard !title.isEmpty else { return nil }

        let now = TaskRecord.now()
        let record = TaskRecord(
            id: TaskFile.newId(now: now),
            title: title,
            created: now,
            updated: now,
            body: body
        )
        mutate { tasks in tasks.append(record) }
        return record
    }

    /// Creates an empty group with an optional colour. Returns the stored name,
    /// or nil when the name is not a valid group or already exists. Creating a
    /// group never creates or captures a task.
    @discardableResult
    func createGroup(_ rawName: String, color: GroupColor? = nil) -> String? {
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let name = TaskName.group(trimmed),
              TaskParser.formatPrefix(name, nil) != nil,
              !notePrefixes.contains(name),
              !groupChips.contains(name)
        else { return nil }
        groups.append(name)
        groupColors[name] = color
        return name
    }

    /// Drops an empty group. A group with tasks stays, because its title
    /// prefixes still define it.
    func deleteGroup(_ name: String) {
        guard groups.contains(name) else { return }
        groups.removeAll { $0 == name }
        groupColors[name] = nil
    }

    /// Sets a group's colour, or clears it with nil so the automatic tint
    /// applies again.
    func setGroupColor(_ color: GroupColor?, for name: String) {
        groupColors[name] = color
    }

    /// The colour chosen for a group, or nil when it uses the automatic tint.
    func groupColor(for name: String) -> GroupColor? {
        groupColors[name]
    }

    func update(
        id: String,
        title: String? = nil,
        body: String? = nil,
        done: Bool? = nil,
        archived: Bool? = nil
    ) {
        mutate { tasks in
            guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
            var task = tasks[index]
            if let title {
                let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { return }
                task.title = trimmed
            }
            if let body { task.body = body }
            if let done { task.done = done }
            if let archived { task.archived = archived }
            task.updated = TaskRecord.now()
            tasks[index] = task
        }
    }

    /// Applies the same change to a selection in one snapshot and one commit.
    func updateMany(_ ids: Set<String>, done: Bool? = nil, archived: Bool? = nil) {
        guard !ids.isEmpty else { return }
        mutate { tasks in
            for index in tasks.indices where ids.contains(tasks[index].id) {
                if let done { tasks[index].done = done }
                if let archived { tasks[index].archived = archived }
                tasks[index].updated = TaskRecord.now()
            }
        }
    }

    func delete(_ ids: Set<String>) {
        mutate { tasks in tasks.removeAll { ids.contains($0.id) } }
    }

    func restore(_ ids: Set<String>) {
        mutate { tasks in
            for index in tasks.indices where ids.contains(tasks[index].id) {
                tasks[index].archived = false
                tasks[index].updated = TaskRecord.now()
            }
        }
    }

    func toggleCollapsed(_ key: String) {
        if collapsed.contains(key) {
            collapsed.remove(key)
        } else {
            collapsed.insert(key)
        }
    }

    /// Moves one task in front of another inside the rendered sibling level.
    /// Works on the row ids the board shows, so topic headers keep their place.
    func moveTask(_ sourceID: String, before targetID: String, siblingKey: String) {
        var list = renderedNodeIds(siblingKey)
        let sourceKey = TaskOrder.taskId(sourceID)
        let targetKey = TaskOrder.taskId(targetID)
        guard let from = list.firstIndex(of: sourceKey),
              let target = list.firstIndex(of: targetKey),
              from != target
        else { return }

        list.remove(at: from)
        var to = target
        if from < to { to -= 1 }
        list.insert(sourceKey, at: min(max(to, 0), list.count))
        order = order.withSibling(siblingKey, list)
        persistOrder()
    }

    private func renderedNodeIds(_ siblingKey: String) -> [String] {
        // Built from the whole store, not the filtered board: reordering inside
        // a search or a chip filter must not drop hidden positions.
        TaskTree.rows(tasks: tasks, order: order)
            .filter { $0.siblingKey == siblingKey && !$0.doneSection }
            .map(\.id)
    }

    func history(limit: Int = 100) -> [GitCommit] {
        (try? versionControl?.history(limit: limit)) ?? []
    }

    func repositoryStatus(limit: Int = 50) -> GitRepositoryStatus? {
        guard let versionControl else { return nil }
        return try? versionControl.status(limit: limit)
    }

    /// Writes the current store to the repository immediately. Used when
    /// version history is turned on from the Git tab, so its first commit
    /// exists without waiting for the next edit.
    func recordVersionSnapshot() {
        guard versionHistoryEnabled else { return }
        versionControl?.isEnabled = true
        do {
            try versionControl?.record(tasks: tasks, readmes: readmes, order: order)
        } catch {
            assertionFailure("version history failed: \(error)")
        }
    }

    var repositoryURL: URL? {
        versionControl?.repositoryURL
    }

    /// Reorders one sibling list. Manual order wins over activity sort.
    func move(siblingKey: String, from: Int, to: Int) {
        guard from != to else { return }
        var list = order.forSibling(siblingKey)
        if list.isEmpty {
            list = TaskTree.autoSiblingOrder(tasks, siblingKey: siblingKey)
        }
        guard from >= 0, from < list.count else { return }
        let item = list.remove(at: from)
        let target = min(max(to, 0), list.count)
        list.insert(item, at: target)
        mutateOrder { $0.withSibling(siblingKey, list) }
    }

    // MARK: - Undo

    func undo() {
        guard let previous = undoStack.popLast() else { return }
        redoStack.append(tasks)
        tasks = previous
        persist()
        updateUndoFlags()
    }

    func redo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(tasks)
        tasks = next
        persist()
        updateUndoFlags()
    }

    // MARK: - Import and reset

    /// Merges an imported repository. Tasks with the same id keep the newest
    /// `updated` value; nothing is deleted.
    func merge(_ result: TohruImport.Result) {
        mutate { tasks in
            var index: [String: Int] = [:]
            for (offset, task) in tasks.enumerated() {
                index[task.id] = offset
            }
            for task in result.tasks {
                if let offset = index[task.id] {
                    if task.updated <= tasks[offset].updated { continue }
                    tasks[offset] = task
                } else {
                    tasks.append(task)
                    index[task.id] = tasks.count - 1
                }
            }
            tasks.sort { $0.created < $1.created }
        }

        if !result.readmes.isEmpty {
            readmes = result.readmes
        }
        if !(result.order.groups.isEmpty && result.order.children.isEmpty && result.order.tasks.isEmpty) {
            order = result.order
            persistOrder()
        }
    }

    func resetAll() {
        mutate { tasks in tasks.removeAll() }
        order = TaskOrder()
        persistOrder()
        readmes = []
        groups = []
        groupColors = [:]
        filter = TaskFilter()
        query = ""
        collapsed = []
    }

    // MARK: - Demo content

    /// Seeds the demo once, only when the library is empty. Deleting every
    /// task later does not bring it back; Settings can reload it explicitly.
    func seedDemoIfNeeded() {
        guard tasks.isEmpty, !defaults.bool(forKey: Self.demoSeededKey) else { return }
        loadDemoTasks()
        defaults.set(true, forKey: Self.demoSeededKey)
    }

    func loadDemoTasks() {
        let demo = DemoData.tasks()
        mutate { tasks in
            let existing = Set(tasks.map(\.id))
            tasks.append(contentsOf: demo.filter { !existing.contains($0.id) })
            tasks.sort { $0.created < $1.created }
        }
        readmes = DemoData.readmes()
    }

    // MARK: - Settings backup

    func settingsBackup() -> SettingsBackup {
        SettingsBackup(
            themeMode: defaults.string(forKey: SettingsBackup.Key.theme) ?? "system",
            themePreset: defaults.string(forKey: SettingsBackup.Key.themePreset),
            haptics: defaults.object(forKey: SettingsBackup.Key.haptics) as? Bool ?? true,
            versionHistory: versionHistoryEnabled,
            inboxPrefixes: TaskSettings.encode(inboxPrefixes),
            notePrefixes: TaskSettings.encode(notePrefixes),
            archivedTaskCount: archived.count,
            groups: groups,
            groupColors: groupColors.mapValues(\.rawValue)
        )
    }

    func apply(_ backup: SettingsBackup) {
        defaults.set(backup.themeMode, forKey: SettingsBackup.Key.theme)
        defaults.set(backup.themePreset, forKey: SettingsBackup.Key.themePreset)
        ThemeStore.shared.preset = backup.themePreset
            .flatMap(ThemePreset.init(rawValue:)) ?? .cream
        defaults.set(backup.haptics, forKey: SettingsBackup.Key.haptics)
        versionHistoryEnabled = backup.versionHistory
        inboxPrefixes = TaskSettings.parseList(backup.inboxPrefixes)
        notePrefixes = TaskSettings.parseList(backup.notePrefixes)
        if let restored = backup.groups {
            groups = restored
        }
        if let restored = backup.groupColors {
            groupColors = Self.decodeGroupColors(restored)
        }
    }

    // MARK: - Internals

    private func mutate(_ body: (inout [TaskRecord]) -> Void) {
        undoStack.append(tasks)
        if undoStack.count > 50 { undoStack.removeFirst() }
        redoStack.removeAll()

        var copy = tasks
        body(&copy)
        tasks = copy
        persist()
        updateUndoFlags()
    }

    private func mutateOrder(_ body: (TaskOrder) -> TaskOrder) {
        order = body(order)
        persistOrder()
    }

    private func persist() {
        do {
            try persistence.save(tasks)
        } catch {
            assertionFailure("task persistence failed: \(error)")
        }

        if versionHistoryEnabled {
            versionControl?.isEnabled = true
            do {
                try versionControl?.record(tasks: tasks, readmes: readmes, order: order)
            } catch {
                assertionFailure("version history failed: \(error)")
            }
        } else {
            versionControl?.isEnabled = false
        }

        publishSnapshot()
    }

    private func persistOrder() {
        defaults.set(OrderFile.serialize(order), forKey: Self.orderKey)
    }

    private func updateUndoFlags() {
        canUndo = !undoStack.isEmpty
        canRedo = !redoStack.isEmpty
    }

    private static func decodeOrder(_ text: String?) -> TaskOrder {
        guard let text, !text.isEmpty else { return TaskOrder() }
        return OrderFile.parse(text)
    }

    private static func decodeGroupColors(_ raw: [String: Any]?) -> [String: GroupColor] {
        guard let raw else { return [:] }
        var result: [String: GroupColor] = [:]
        for (name, value) in raw {
            guard let string = value as? String,
                  let color = GroupColor(rawValue: string)
            else { continue }
            result[name] = color
        }
        return result
    }

    private static func decodeGroupColors(_ raw: [String: String]) -> [String: GroupColor] {
        var result: [String: GroupColor] = [:]
        for (name, value) in raw {
            guard let color = GroupColor(rawValue: value) else { continue }
            result[name] = color
        }
        return result
    }
}
