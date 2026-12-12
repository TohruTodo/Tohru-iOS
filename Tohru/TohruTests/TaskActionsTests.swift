//
//  TaskActionsTests.swift
//  TohruTests
//
//  Ported from `TaskCopyTest.kt`, `TaskEditorTest.kt`, `ReadmeDocTest.kt` and
//  the stats cases in `TaskSortingTest.kt`.
//

import Testing
@testable import Tohru

struct TaskCopyTests {
    private func task(_ title: String, done: Bool = false, body: String = "") -> TaskRecord {
        TaskRecord(id: title, title: title, done: done, body: body)
    }

    @Test func markersFollowDoneState() {
        #expect(TaskCopy.format([task("one")]) == "- [ ] one")
        #expect(TaskCopy.format([task("one", done: true)]) == "- [x] one")
    }

    @Test func bodyLinesAreIndentedAndBlankLinesStayBlank() {
        #expect(TaskCopy.format([task("one", body: "line a\nline b")]) == "- [ ] one\n  line a\n  line b")
        #expect(TaskCopy.format([task("one", body: "first\n\nsecond\n")]) == "- [ ] one\n  first\n\n  second")
    }

    @Test func tasksAreSeparatedByOneBlankLine() {
        #expect(
            TaskCopy.format([task("one"), task("two", done: true, body: "body")])
                == "- [ ] one\n\n- [x] two\n  body"
        )
        #expect(TaskCopy.format([]) == "")
    }
}

struct TaskEditorTests {
    @Test func unchangedDraftIsNotDirty() {
        let loaded = TaskRecord(id: "x", title: "a", body: "b")
        #expect(!TaskEditor.needsSave(loaded, title: "a", body: "b"))
        #expect(!TaskEditor.needsSave(loaded, title: " a ", body: "b"))
        #expect(TaskEditor.needsSave(loaded, title: "a2", body: "b"))
        #expect(TaskEditor.needsSave(loaded, title: "a", body: "b\nc"))
        #expect(!TaskEditor.needsSave(nil, title: "a", body: "b"))
    }

    @Test func blankTitleIsNeverSaved() {
        #expect(!TaskEditor.shouldSave(nil, title: "", body: "body", done: false))
        #expect(!TaskEditor.shouldSave(nil, title: "   ", body: "body", done: true))
    }

    @Test func existingTaskSavesOnlyWhenSomethingChanged() {
        let loaded = TaskRecord(id: "x", title: "a", body: "b")
        #expect(!TaskEditor.shouldSave(loaded, title: "a", body: "b", done: false))
        #expect(!TaskEditor.shouldSave(loaded, title: " a ", body: "b", done: false))
        #expect(TaskEditor.shouldSave(loaded, title: "a", body: "b", done: true))
        #expect(TaskEditor.shouldSave(nil, title: " a ", body: "", done: false))
    }

    @Test func adoptExternalOnlyWhenDraftMatchesPreviousCopy() {
        let previous = TaskRecord(id: "x", title: "a", body: "b")
        let next = TaskRecord(id: "x", title: "a2", body: "b2")
        #expect(TaskEditor.shouldAdoptExternal(previous, next: next, title: "a", body: "b"))
        #expect(!TaskEditor.shouldAdoptExternal(previous, next: next, title: "draft", body: "b"))
        #expect(!TaskEditor.shouldAdoptExternal(nil, next: next, title: "a", body: "b"))
    }

    @Test func draftTrimsTitleOnly() {
        let loaded = TaskRecord(id: "x", title: "a")
        let draft = TaskEditor.draft(loaded, title: "  new title  ", body: "body\n")
        #expect(draft.title == "new title")
        #expect(draft.body == "body\n")
    }
}

struct ReadmeDocTests {
    @Test func pathAndLabelFollowTheFolder() {
        #expect(ReadmeDoc(segments: [], body: "").path == "README.md")
        #expect(ReadmeDoc(segments: [], body: "").label == "Repo")

        let topic = ReadmeDoc(segments: ["nhóm_công_việc", "báo_cáo"], body: "")
        #expect(topic.path == "nhóm_công_việc/báo_cáo/README.md")
        #expect(topic.label == "báo cáo")
    }

    @Test func labelsIncludeParentGroupAndTaskNames() {
        let tasks = [
            TaskRecord(id: "1-0001", title: "tohru: việc"),
            TaskRecord(id: "2-0002", title: "tohru(đồng bộ): việc"),
        ]
        #expect(readmeLabels([], tasks: tasks) == ["Repo"])
        #expect(readmeLabels(["tohru"], tasks: tasks) == ["tohru"])
        #expect(readmeLabels(["tohru", "đồng_bộ"], tasks: tasks) == ["tohru", "đồng bộ"])
        #expect(readmeLabels(["lạ"], tasks: tasks) == ["lạ"])
    }

    @Test func matchesTitlePathAndBody() {
        let doc = ReadmeDoc(segments: ["tohru"], body: "Đồng bộ dùng JGit")
        #expect(doc.matches("tohru"))
        #expect(doc.matches("đồng bộ"))
        #expect(doc.matches("jgit"))
        #expect(doc.matches("  "))
        #expect(!doc.matches("không có"))
    }
}

struct TaskStatsTests {
    @Test func statsSplitDoneAndOpen() {
        let tasks = [
            TaskRecord(id: "1", title: "p:one"),
            TaskRecord(id: "2", title: "p:two", done: true),
            TaskRecord(id: "3", title: "plain"),
        ]
        #expect(TaskStats.of(tasks) == TaskStats(total: 3, done: 1, open: 2))
    }

    @Test func statsSkipExcludedPrefixAndArchived() {
        let tasks = [
            TaskRecord(id: "1", title: "p:one"),
            TaskRecord(id: "2", title: "note:two"),
            TaskRecord(id: "3", title: "p:old", archived: true),
        ]
        #expect(TaskStats.of(tasks, excludedPrefixes: ["note"]) == TaskStats(total: 1, done: 0, open: 1))
    }
}
