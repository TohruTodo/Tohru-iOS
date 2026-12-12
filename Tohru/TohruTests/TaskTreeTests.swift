//
//  TaskTreeTests.swift
//  TohruTests
//
//  Ported from `TaskTreeTest.kt` and `TaskSortingTest.kt`. These pin the board
//  shape: untagged first, newest activity first, plain tasks above topics, one
//  Done section at the bottom, and manual order overriding activity order.
//

import Testing
@testable import Tohru

struct TaskTreeTests {
    private let now: Int64 = 1_000

    private func task(
        _ id: String,
        _ title: String,
        done: Bool = false,
        created: Int64? = nil,
        updated: Int64? = nil,
        archived: Bool = false
    ) -> TaskRecord {
        let created = created ?? now
        return TaskRecord(
            id: id,
            title: title,
            done: done,
            archived: archived,
            created: created,
            updated: updated ?? created
        )
    }

    private func keys(
        _ tasks: [TaskRecord],
        order: TaskOrder = TaskOrder(),
        query: String = "",
        prefixes: Set<String> = [],
        collapsed: Set<String> = [],
        archived: Bool = false,
        groups: [String] = []
    ) -> [String] {
        TaskTree.rows(
            tasks: tasks,
            order: order,
            query: query,
            prefixes: prefixes,
            collapsed: collapsed,
            archivedOnly: archived,
            groups: groups
        ).map(\.id)
    }

    @Test func untaggedTasksComeFirstUnderTheirHeader() {
        let tasks = [task("1", "work:later", created: 500), task("2", "plain", created: 10)]
        #expect(keys(tasks) == ["u:inbox", "k:2", "p:work", "k:1"])
    }

    @Test func emptyGroupsKeepAHeaderBelowGroupsWithTasks() {
        let tasks = [task("1", "p:work", created: 100)]
        #expect(keys(tasks, groups: ["home"]) == ["p:p", "k:1", "p:home"])
    }

    @Test func emptyGroupsStillRenderWithoutAnyTask() {
        #expect(keys([], groups: ["home"]) == ["p:home"])
    }

    @Test func untaggedBlockCollapsesLikeAGroup() {
        let tasks = [task("1", "plain"), task("2", "p:work")]
        #expect(keys(tasks) == ["u:inbox", "k:1", "p:p", "k:2"])
        #expect(keys(tasks, collapsed: [TreeRow.untaggedKey]) == ["u:inbox", "p:p", "k:2"])
    }

    @Test func searchingKeepsTheUntaggedBlockOpen() {
        let tasks = [task("1", "plain"), task("2", "p:work")]
        let result = keys(tasks, query: "plain", collapsed: [TreeRow.untaggedKey])
        #expect(result.contains("k:1"))
    }

    @Test func newerChildLiftsItsTopicAndGroup() {
        let tasks = [
            task("a", "old(t1):a", created: 100),
            task("b", "old(t2):b", created: 200),
            task("c", "old(t1):c", created: 300),
            task("d", "new:other", created: 50),
        ]
        #expect(keys(tasks) == [
            "p:old", "t:old|t1", "k:c", "k:a", "t:old|t2", "k:b", "p:new", "k:d",
        ])
    }

    @Test func newestActivitySortsFirstInsideTopic() {
        let tasks = [
            task("a", "p(t):old", created: 100),
            task("b", "p(t):new", created: 300),
            task("c", "p(t):edited", created: 50, updated: 900),
        ]
        #expect(TaskTree.rows(tasks: tasks).compactMap { $0.task?.id } == ["c", "b", "a"])
    }

    @Test func doneTasksDropBelowOpenOnes() {
        let tasks = [
            task("a", "p(t):done", done: true, created: 900),
            task("b", "p(t):open", created: 100),
        ]
        #expect(TaskTree.rows(tasks: tasks).compactMap { $0.task?.id } == ["b", "a"])
    }

    @Test func topicScopedTasksStayInTheirTopic() {
        let tasks = [
            task("a", "p(one):a", created: 100),
            task("b", "p(two):b", created: 200),
            task("c", "p:plain", created: 50),
        ]
        #expect(keys(tasks) == ["p:p", "k:c", "t:p|two", "k:b", "t:p|one", "k:a"])
    }

    @Test func plainTasksStayAboveTopicsWhateverTheStoredOrder() {
        let tasks = [task("a", "p:plain", created: 50), task("b", "p(topic):topic", created: 300)]
        let order = TaskOrder(children: ["p": ["t:topic", "k:a"]])
        #expect(keys(tasks, order: order) == ["p:p", "k:a", "t:p|topic", "k:b"])
    }

    @Test func doneUntaggedTasksLiveInTheBottomSection() {
        let tasks = [
            task("1", "plainDone", done: true),
            task("2", "plainOpen"),
            task("3", "p:work"),
        ]
        #expect(keys(tasks) == [
            "u:inbox", "k:2", "p:p", "k:3", "done-divider", "done:all", "k:1",
        ])
    }

    @Test func collapsedDoneSectionHidesItsContents() {
        let tasks = [
            task("1", "plainDone", done: true),
            task("2", "plainOpen"),
            task("3", "closed:done", done: true),
        ]
        #expect(keys(tasks, collapsed: ["done:all"]) == ["u:inbox", "k:2", "done-divider", "done:all"])
    }

    @Test func doneSectionShowsUntaggedAndDonePrefixes() {
        let tasks = [
            task("1", "plainDone", done: true),
            task("2", "plainOpen"),
            task("3", "closed:done", done: true),
            task("4", "open:live"),
        ]
        #expect(keys(tasks) == [
            "u:inbox", "k:2", "p:open", "k:4",
            "done-divider", "done:all", "k:1", "done-group:closed", "k:3",
        ])
    }

    @Test func manualOrderWinsWithinTopic() {
        let tasks = [
            task("a", "p(t):a", created: 300),
            task("b", "p(t):b", created: 200),
            task("c", "p(t):c", created: 100),
        ]
        let order = TaskOrder(tasks: ["p|t": ["c", "a", "b"]])
        #expect(TaskTree.rows(tasks: tasks, order: order).compactMap { $0.task?.id } == ["c", "a", "b"])
    }

    @Test func newTaskLandsOnTopOfManualOrder() {
        let tasks = [
            task("a", "p(t):a", created: 300),
            task("b", "p(t):b", created: 200),
            task("fresh", "p(t):fresh", created: 900),
        ]
        let order = TaskOrder(tasks: ["p|t": ["b", "a"]])
        #expect(
            TaskTree.rows(tasks: tasks, order: order).compactMap { $0.task?.id }
                == ["fresh", "b", "a"]
        )
    }

    @Test func collapsedPrefixHidesChildren() {
        let tasks = [task("a", "p(t):a"), task("b", "other:b")]
        #expect(keys(tasks, collapsed: ["p:p", "p:other", "t:p|t"]) == ["p:p", "p:other"])
    }

    @Test func searchExpandsCollapsedBranchesAndFilters() {
        let tasks = [task("a", "p(t):alpha"), task("b", "p(t):beta"), task("c", "other:gamma")]
        #expect(keys(tasks, query: "alp", collapsed: ["p:p", "t:p|t"]) == ["p:p", "t:p|t", "k:a"])
    }

    @Test func searchIsCaseInsensitiveButKeepsDiacritics() {
        let tasks = [task("a", "p:Đổi màu"), task("b", "p:doi mau")]
        #expect(TaskTree.rows(tasks: tasks, query: "ĐỔI").compactMap { $0.task?.id } == ["a"])
        #expect(TaskTree.rows(tasks: tasks, query: "doi").compactMap { $0.task?.id } == ["b"])
    }

    @Test func prefixFilterKeepsMatchingBranches() {
        let tasks = [task("a", "p:a"), task("b", "other:b")]
        #expect(keys(tasks, prefixes: ["other"]) == ["p:other", "k:b"])
    }

    @Test func archiveBuildsItsOwnTree() {
        let tasks = [task("a", "p(t):a", archived: true), task("b", "p:plain")]
        #expect(keys(tasks, archived: true) == ["p:p", "t:p|t", "k:a"])
    }

    @Test func mixedPrefixAppearsInBothBranches() {
        let tasks = [
            task("a", "p(t):done", done: true, created: 300),
            task("b", "p(t):open", created: 200),
            task("c", "p:plainDone", done: true, created: 100),
            task("d", "p:plainOpen", created: 50),
            task("e", "q:allDone", done: true, created: 400),
        ]
        let result = keys(tasks)
        #expect(result == [
            "p:p", "k:d", "t:p|t", "k:b",
            "done-divider", "done:all",
            "done-group:q", "k:e",
            "done-group:p", "k:c", "done-topic:p|t", "k:a",
        ])
        #expect(Set(result).count == result.count)
    }

    @Test func doneCollapseIsIndependentFromOpenCollapse() {
        let tasks = [
            task("a", "p:done", done: true, created: 200),
            task("b", "p:open", created: 100),
        ]
        #expect(keys(tasks, collapsed: ["p:p"]) == [
            "p:p", "done-divider", "done:all", "done-group:p", "k:a",
        ])
        #expect(keys(tasks, collapsed: ["done-group:p"]) == [
            "p:p", "k:b", "done-divider", "done:all", "done-group:p",
        ])
    }

    @Test func doneTopicCollapsesSeparately() {
        let tasks = [
            task("a", "p(t):doneA", done: true, created: 300),
            task("b", "p(t):doneB", done: true, created: 200),
            task("c", "p:open", created: 100),
        ]
        #expect(keys(tasks, collapsed: ["done-topic:p|t"]) == [
            "p:p", "k:c", "done-divider", "done:all", "done-group:p", "done-topic:p|t",
        ])
    }

    @Test func doneTopicKeepsStoredOrder() {
        let tasks = [
            task("a", "p(t):a", done: true, created: 100),
            task("b", "p(t):b", done: true, created: 200),
            task("c", "p(t):c", done: true, created: 300),
        ]
        let order = TaskOrder(tasks: ["p|t": ["c", "a", "b"]])
        #expect(
            TaskTree.rows(tasks: tasks, order: order).compactMap { $0.task?.id }
                == ["c", "a", "b"]
        )
    }

    @Test func allDonePrefixesSinkBelowOpenOnes() {
        let tasks = [
            task("a", "closed:one", done: true, created: 300),
            task("b", "open:two", created: 200),
            task("c", "open2:three", created: 100),
            task("d", "also:four", done: true, created: 50),
        ]
        #expect(keys(tasks) == [
            "p:open", "k:b", "p:open2", "k:c", "done-divider", "done:all",
            "done-group:closed", "k:a", "done-group:also", "k:d",
        ])
    }

    @Test func orderedTopicsFollowStoredChildren() {
        let tasks = [
            task("a", "p(first):x", created: 100),
            task("b", "p(second):x", created: 300),
            task("c", "p(third):x", created: 200),
            task("d", "q(other):x", created: 400),
        ]
        let order = TaskOrder(children: ["p": ["t:second", "t:first"]])
        #expect(TaskTree.orderedTopics(tasks, prefix: "p", order: order) == ["third", "second", "first"])
    }

    @Test func orderedTopicsUseNewestActivityWithoutStoredOrder() {
        let tasks = [
            task("a", "p(first):x", created: 100),
            task("b", "p(second):x", created: 300),
            task("c", "p(third):x", created: 200),
        ]
        #expect(TaskTree.orderedTopics(tasks, prefix: "p") == ["second", "third", "first"])
    }

    @Test func orderedTopicsIncludeDoneAndSkipArchived() {
        let tasks = [
            task("a", "p(open):x", created: 100),
            task("b", "p(done):x", done: true, created: 200),
            task("c", "p(archived):x", created: 300, archived: true),
        ]
        #expect(TaskTree.orderedTopics(tasks, prefix: "p") == ["done", "open"])
    }

    @Test func alphabeticalSortsOpenFirst() {
        let tasks = [task("a", "p:zeta"), task("b", "p:alpha"), task("c", "p:beta", done: true)]
        #expect(TaskSorting.alphabetical(tasks).map { $0.parsed.body } == ["alpha", "zeta", "beta"])
    }

    @Test func allDonePrefixesSinkInChips() {
        let tasks = [
            task("1", "p:open", updated: 100),
            task("2", "r:open", updated: 300),
            task("3", "q:done", done: true, updated: 200),
            task("4", "s:done", done: true, updated: 400),
        ]
        let order = TaskOrder(groups: ["s", "q", "p", "r"])
        #expect(TaskSorting.prefixes(tasks, order: order) == ["p", "r", "s", "q"])
    }
}
