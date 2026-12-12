//
//  TaskNameTests.swift
//  TohruTests
//
//  Ported from `TaskNameTest.kt`. These pin the canonical text rules that the
//  title parser and the file layout both depend on.
//

import Testing
@testable import Tohru

struct TaskNameTests {
    @Test func normalizeUsesNfcAndLowercase() {
        let decomposed = "co\u{0302}ng vie\u{0302}\u{0323}c"
        #expect(TaskName.normalize(decomposed) == "công việc")
    }

    @Test func groupDecodesUnderscoresAndCollapsesSpaces() {
        #expect(TaskName.group("Nhóm___Công  Việc") == "nhóm công việc")
        #expect(TaskName.group("   ") == nil)
    }

    @Test func encodeGroupProducesPathSegment() {
        #expect(TaskName.encodeGroup("Nhóm Công Việc") == "nhóm_công_việc")
        #expect(TaskName.encodeGroup("work-ui") == "work_ui")
        #expect(TaskName.encodeGroup("   ") == nil)
    }

    @Test func topicKeepsValidSeparators() {
        #expect(TaskName.topic("Chủ  Đề") == "chủ đề")
        #expect(TaskName.topic("Chủ_đề-1") == "chủ_đề-1")
        #expect(TaskName.topic("Chủ(đề)") == "chủđề")
    }

    @Test func slugMatchesFileContract() {
        let long = String(repeating: "A", count: 60)
        #expect(TaskName.slug("   ") == "task")
        #expect(TaskName.slug(long) == String(repeating: "a", count: 48))
        #expect(TaskName.slug("Nhóm Công Việc") == TaskFile.slug("Nhóm Công Việc"))
    }
}
