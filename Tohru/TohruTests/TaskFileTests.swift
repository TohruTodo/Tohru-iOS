//
//  TaskFileTests.swift
//  TohruTests
//
//  Ported from `TaskFileTest.kt`. These pin the on-disk layout: frontmatter,
//  state folders, slugs and relative links.
//

import Foundation
import Testing
@testable import Tohru

struct TaskFileTests {
    @Test func roundTripKeepsFields() {
        let task = TaskRecord(
            id: "1-0001",
            title: "aniyt:add zero entry",
            done: true,
            archived: true,
            created: 10,
            updated: 20,
            body: "line1\nline2"
        )
        let loaded = TaskFile.deserialize(
            TaskFile.serialize(task),
            state: TaskState(done: true, archived: true)
        )
        #expect(loaded == task)
    }

    @Test func malformedOrIncompleteFrontmatterIsRejected() {
        let incomplete = """
            ---
            id: 2-0002
            title: plain title
            done: false
            updated: 6
            ---
            body
            """
        #expect(TaskFile.deserialize(incomplete) == nil)
    }

    @Test func serializationOmitsStateFields() {
        let text = TaskFile.serialize(TaskRecord(id: "3-0003", title: "x", done: true, archived: true))
        #expect(!text.contains("done:"))
        #expect(!text.contains("archived:"))
    }

    @Test func stateComesFromThePath() {
        #expect(TaskFile.state(of: "g/t/1.md") == TaskState())
        #expect(TaskFile.state(of: "_done/g/t/1.md") == TaskState(done: true))
        #expect(TaskFile.state(of: "_archived/g/t/1.md") == TaskState(archived: true))
        #expect(TaskFile.state(of: "_archived/_done/g/t/1.md") == TaskState(done: true, archived: true))
    }

    @Test func slugKeepsUnicodeAndIsBounded() {
        let slug = TaskFile.slug("Nhóm Công Việc: Báo cáo tuần")
        #expect(slug == "nhóm_công_việc_báo_cáo_tuần")
        #expect(slug.count <= 48)
    }

    @Test func slugNormalizesToNfc() {
        let composed = "Nhóm Công Việc".precomposedStringWithCanonicalMapping
        let decomposed = "Nhóm Công Việc".decomposedStringWithCanonicalMapping
        // Swift's `==` compares canonically, so it cannot tell these apart.
        // The Android test asserts inequality, which needs a byte comparison.
        #expect(Array(composed.utf8) != Array(decomposed.utf8))
        #expect(TaskFile.slug(composed) == TaskFile.slug(decomposed))
    }

    @Test func fileNameUsesIdAndSlug() {
        let task = TaskRecord(id: "1-0001", title: "Nhóm Công Việc")
        #expect(TaskFile.fileName(task) == "1-0001_nhóm_công_việc.md")
    }

    @Test func relativePathMirrorsGroupTopicAndState() {
        let open = TaskRecord(id: "1-0001", title: "Nhóm_Công_Việc(báo cáo): Việc")
        #expect(
            TaskFile.relativePath(open)
                == "nhóm_công_việc/báo_cáo/1-0001_nhóm_công_việc_báo_cáo_việc.md"
        )

        var done = open
        done.done = true
        #expect(
            TaskFile.relativePath(done)
                == "_done/nhóm_công_việc/báo_cáo/1-0001_nhóm_công_việc_báo_cáo_việc.md"
        )

        // Archived tasks keep their done state in a nested folder.
        var archived = done
        archived.archived = true
        #expect(
            TaskFile.relativePath(archived)
                == "_archived/_done/nhóm_công_việc/báo_cáo/1-0001_nhóm_công_việc_báo_cáo_việc.md"
        )
    }

    @Test func relativePathLeavesUngroupedTasksAtTheRoot() {
        #expect(TaskFile.relativePath(TaskRecord(id: "1-0001", title: "one")) == "1-0001_one.md")
        #expect(
            TaskFile.relativePath(TaskRecord(id: "1-0001", title: "one", done: true))
                == "_done/1-0001_one.md"
        )
    }

    @Test func linkIsRelativeToTheSourceDirectory() {
        #expect(
            TaskFile.link(from: "group/1-0001_one.md", to: "other/2-0002_two.md")
                == "../other/2-0002_two.md"
        )
        #expect(
            TaskFile.link(from: "group/topic/1-0001_one.md", to: "group/topic/_done/2-0002_two.md")
                == "_done/2-0002_two.md"
        )
        #expect(
            TaskFile.link(from: "group/topic/_done/1-0001_one.md", to: "2-0002_two.md")
                == "../../../2-0002_two.md"
        )
        #expect(
            TaskFile.link(from: "1-0001_one.md", to: "2-0002_two.md") == "2-0002_two.md"
        )
    }

    @Test func malformedReturnsNil() {
        #expect(TaskFile.deserialize("no frontmatter") == nil)
        #expect(TaskFile.deserialize("---\ntitle: x\n") == nil)
    }

    @Test func bodyPreservesInternalBlankLines() {
        let body = "first\n\nsecond\n    indented"
        let task = TaskRecord(id: "9-0009", title: "body", created: 1, updated: 2, body: body)
        let loaded = TaskFile.deserialize(TaskFile.serialize(task))
        #expect(loaded?.body == body)
    }

    /// Kotlin's `String.lines()` drops the trailing empty segment, so a body
    /// ending in a newline loses that newline when written and read back.
    /// Faithful to the Android behaviour rather than an accident of the port.
    @Test func trailingNewlineFollowsLineSplitting() {
        let task = TaskRecord(id: "9-0010", title: "body", created: 1, updated: 2, body: "text\n")
        let loaded = TaskFile.deserialize(TaskFile.serialize(task))
        #expect(loaded?.body == "text")
    }
}
