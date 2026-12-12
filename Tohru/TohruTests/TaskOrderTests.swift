//
//  TaskOrderTests.swift
//  TohruTests
//
//  Ported from `TaskOrderTest.kt`. Manual order is user data, so it round
//  trips through `_order.json` without loss.
//

import Testing
@testable import Tohru

struct TaskOrderTests {
    private var sample: TaskOrder {
        TaskOrder(
            groups: ["aniyt", "work"],
            children: ["aniyt": ["k:1", "t:back"], "work": ["k:2"]],
            tasks: ["aniyt|back": ["3", "4"]]
        )
    }

    @Test func roundTripKeepsEveryLevel() {
        let encoded = OrderFile.serialize(sample)
        #expect(OrderFile.parse(encoded) == sample)
    }

    @Test func malformedInputFallsBackToEmpty() {
        #expect(OrderFile.parse("") == TaskOrder())
        #expect(OrderFile.parse("{oops") == TaskOrder())
        #expect(OrderFile.parse("[]") == TaskOrder())
    }

    @Test func siblingKeysReadAndWrite() {
        let updated = sample
            .withSibling(TaskOrder.groupsKey, ["work", "aniyt"])
            .withSibling(TaskOrder.groupKey("work"), ["k:9"])
            .withSibling(TaskOrder.topicSiblingKey("aniyt", "back"), ["4", "3"])

        #expect(updated.forSibling(TaskOrder.groupsKey) == ["work", "aniyt"])
        #expect(updated.forSibling(TaskOrder.groupKey("work")) == ["k:9"])
        #expect(updated.forSibling(TaskOrder.topicSiblingKey("aniyt", "back")) == ["4", "3"])
    }

    @Test func pruneDropsMissingIds() {
        let pruned = sample.prune(
            validTasks: ["1", "2"],
            validPrefixes: ["aniyt", "work"],
            validTopics: []
        )
        #expect(pruned.children["aniyt"]?.contains("k:1") == true)
        #expect(pruned.children["aniyt"]?.contains("t:back") == false)
        #expect(pruned.tasks.isEmpty)
    }

    @Test func escapingSurvivesQuotes() {
        let tricky = TaskOrder(groups: ["a\"b", "c\\d"])
        #expect(OrderFile.parse(OrderFile.serialize(tricky)) == tricky)
    }

    @Test func serializedShapeMatchesTheContract() {
        let order = TaskOrder(groups: ["g"], children: ["p:g": ["k:1"]], tasks: [:])
        let text = OrderFile.serialize(order)
        #expect(text.hasPrefix("{\n"))
        #expect(text.contains("  \"groups\": [\"g\"],\n"))
        #expect(text.contains("  \"children\": {\"p:g\": [\"k:1\"]},\n"))
        #expect(text.contains("  \"tasks\": {}"))
        #expect(text.hasSuffix("}\n"))
    }
}
