//
//  TaskFilterTests.swift
//  TohruTests
//
//  Ported from `TaskFilterTest.kt` and `TaskSelectionTest.kt`.
//

import Testing
@testable import Tohru

struct TaskFilterTests {
    private let release = TaskRecord(id: "1", title: "work(release): one")
    private let work = TaskRecord(id: "2", title: "work: two")
    private let home = TaskRecord(id: "3", title: "home: three")
    private let plain = TaskRecord(id: "4", title: "plain")

    @Test func emptyFilterMatchesEveryTask() {
        let filter = TaskFilter()
        for task in [release, work, home, plain] {
            #expect(filter.matches(task))
        }
    }

    @Test func groupFilterMatchesEveryTaskInThatGroup() {
        let filter = TaskFilter(groups: ["work"])
        #expect(filter.matches(release))
        #expect(filter.matches(work))
        #expect(!filter.matches(home))
        #expect(!filter.matches(plain))
    }

    @Test func topicFilterNarrowsItsGroupOnly() {
        let filter = TaskFilter(groups: ["work", "home"], topics: ["work": ["release"]])
        #expect(filter.matches(release))
        #expect(!filter.matches(work))
        #expect(filter.matches(home))
        #expect(!filter.matches(plain))
    }

    @Test func togglingGroupOffClearsItsTopics() {
        let filter = TaskFilter(groups: ["work"], topics: ["work": ["release"]])
        #expect(filter.toggleGroup("work") == TaskFilter())
    }

    @Test func togglingTopicSelectsTheGroup() {
        let filter = TaskFilter().toggleTopic("work", "release")
        #expect(filter.groups == ["work"])
        #expect(filter.topics["work"] == ["release"])
    }

    @Test func clearingLastTopicKeepsTheGroupSelected() {
        let filter = TaskFilter().toggleTopic("work", "release").toggleTopic("work", "release")
        #expect(filter.groups == ["work"])
        #expect(filter.topics.isEmpty)
        #expect(filter.matches(work))
    }

    @Test func multipleTopicsInOneGroupAreCombined() {
        let filter = TaskFilter().toggleTopic("work", "release").toggleTopic("work", "ui")
        #expect(filter.topics["work"] == ["release", "ui"])
        #expect(filter.matches(release))
        #expect(filter.matches(TaskRecord(id: "5", title: "work(ui): three")))
        #expect(!filter.matches(work))
    }

    @Test func pruneDropsMissingGroupsAndTopics() {
        let filter = TaskFilter(
            groups: ["work", "gone"],
            topics: ["work": ["release", "gone"], "gone": ["one"]]
        )
        #expect(
            filter.prune(validGroups: ["work"], topicsByGroup: ["work": ["release"]])
                == TaskFilter(groups: ["work"], topics: ["work": ["release"]])
        )
    }

    @Test func pruneKeepsGroupFromATopicSelection() {
        let filter = TaskFilter(topics: ["work": ["release"]])
        let pruned = filter.prune(validGroups: ["work"], topicsByGroup: ["work": ["release"]])
        #expect(pruned.groups == ["work"])
    }

    @Test func topicsRoundTripThroughTheSaveableForm() {
        let filter = TaskFilter(
            groups: ["work", "home"],
            topics: ["work": ["release", "ui"], "home": ["moving"]]
        )
        #expect(TaskFilter.decodeTopics(filter.encodeTopics()) == filter.topics)
    }
}

struct TaskSelectionTests {
    private let tasks = [
        TaskRecord(id: "1", title: "aniyt(back):one"),
        TaskRecord(id: "2", title: "aniyt(ui):two"),
        TaskRecord(id: "3", title: "work:three"),
        TaskRecord(id: "4", title: "plain"),
    ]

    private let doneTasks = [
        TaskRecord(id: "0", title: "plainDone", done: true),
        TaskRecord(id: "1", title: "p(t):done", done: true),
        TaskRecord(id: "2", title: "p(t):open"),
        TaskRecord(id: "3", title: "p:plainDone", done: true),
        TaskRecord(id: "5", title: "q:done", done: true),
    ]

    @Test func nodeKindsSelectTheirScope() {
        #expect(TaskSelection.taskIds(["k:2"], tasks) == ["2"])
        #expect(TaskSelection.taskIds(["t:aniyt|back"], tasks) == ["1"])
        #expect(TaskSelection.taskIds(["p:aniyt"], tasks) == ["1", "2"])
        #expect(TaskSelection.taskIds(["p:inbox"], tasks) == ["4"])
        #expect(TaskSelection.taskIds(["t:aniyt|back", "k:3"], tasks) == ["1", "3"])
    }

    @Test func bulkSelectionHelpers() {
        #expect(!TaskSelection.allSelected([], tasks))
        #expect(!TaskSelection.allSelected(["1", "2", "3"], tasks))
        #expect(TaskSelection.allSelected(TaskSelection.ids(tasks), tasks))
        #expect(!TaskSelection.allSelected(["1"], []))
        #expect(TaskSelection.selectedIds(["1", "3", "missing"], tasks) == ["1", "3"])
    }

    @Test func doneNodesSelectOnlyCompletedTasks() {
        #expect(TaskSelection.ids(forNode: "done:all", tasks: doneTasks) == ["0", "1", "3", "5"])
        #expect(TaskSelection.ids(forNode: "done-group:p", tasks: doneTasks) == ["1", "3"])
        #expect(TaskSelection.ids(forNode: "done-topic:p|t", tasks: doneTasks) == ["1"])
    }

    @Test func openScopeExcludesDone() {
        #expect(TaskSelection.ids(forNode: "p:p", tasks: doneTasks, scope: .open) == ["2"])
        #expect(TaskSelection.ids(forNode: "t:p|t", tasks: doneTasks, scope: .open) == ["2"])
        #expect(TaskSelection.ids(forNode: "p:p", tasks: doneTasks, scope: .all) == ["1", "2", "3"])
    }

    @Test func untaggedHeaderSelectsPlainItems() {
        let list = [
            TaskRecord(id: "1", title: "plain", done: true),
            TaskRecord(id: "2", title: "work:one"),
        ]
        #expect(TaskSelection.ids(forNode: TreeRow.untaggedKey, tasks: list) == ["1"])
        #expect(TaskSelection.ids(forNode: TreeRow.untaggedKey, tasks: list, scope: .open).isEmpty)
    }
}
