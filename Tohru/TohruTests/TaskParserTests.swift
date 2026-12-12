//
//  TaskParserTests.swift
//  TohruTests
//
//  Ported from `TaskParserTest.kt`. The title grammar is the contract between
//  the editor, the chips and the file layout.
//

import Testing
@testable import Tohru

struct TaskParserTests {
    @Test func plainTitleHasNoPrefix() {
        let parsed = TaskParser.parse("upload training data")
        #expect(parsed.prefix == nil)
        #expect(parsed.topic == nil)
        #expect(parsed.body == "upload training data")
    }

    @Test func prefixIsExtracted() {
        let parsed = TaskParser.parse("aniyt:add zero entry")
        #expect(parsed.prefix == "aniyt")
        #expect(parsed.topic == nil)
        #expect(parsed.body == "add zero entry")
    }

    @Test func prefixAndTopicAreExtracted() {
        let parsed = TaskParser.parse("task1(topic1): fix layout")
        #expect(parsed.prefix == "task1")
        #expect(parsed.topic == "topic1")
        #expect(parsed.body == "fix layout")
    }

    @Test func unicodePrefixAndTopicAreAccepted() {
        let parsed = TaskParser.parse("Nhóm_Công_Việc(Chủ Đề): Việc cần làm")
        #expect(parsed.prefix == "nhóm công việc")
        #expect(parsed.topic == "chủ đề")
        #expect(parsed.body == "Việc cần làm")
    }

    @Test func unicodeWithoutSpacesIsAccepted() {
        let parsed = TaskParser.parse("仕事(今日): やる")
        #expect(parsed.prefix == "仕事")
        #expect(parsed.topic == "今日")
        #expect(parsed.body == "やる")
    }

    @Test func colonWithoutSpaceStillParses() {
        let parsed = TaskParser.parse("nhóm(chủ đề):title")
        #expect(parsed.prefix == "nhóm")
        #expect(parsed.topic == "chủ đề")
        #expect(parsed.body == "title")
    }

    @Test func underscoresInTopicStayLiteral() {
        let parsed = TaskParser.parse("work(chủ_đề): task")
        #expect(parsed.prefix == "work")
        #expect(parsed.topic == "chủ_đề")
    }

    @Test func inboxAliasBecomesUntagged() {
        #expect(TaskParser.parse("inbox:buy milk").prefix == nil)
        #expect(TaskParser.parse("inbox(topic):buy milk").topic == nil)
        #expect(TaskParser.parse("inbox(topic):buy milk").body == "buy milk")
    }

    @Test func configuredInboxAliasBecomesUntagged() {
        TaskParser.configureInbox(["inbox", "hộp"])
        defer { TaskParser.configureInbox(["inbox"]) }
        #expect(TaskParser.parse("hộp: việc").prefix == nil)
    }

    @Test func urlsAndTimesAreNotGroups() {
        #expect(TaskParser.parse("https://example.com").prefix == nil)
        #expect(TaskParser.parse("http://example.com").prefix == nil)
        #expect(TaskParser.parse("10:30 họp").prefix == nil)
        #expect(TaskParser.parse("C:\\Users\\me").prefix == nil)
        #expect(TaskParser.parse("mailto:user@example.com").prefix == nil)
    }

    @Test func uppercaseIsAcceptedAndNormalized() {
        let parsed = TaskParser.parse("TODO: fix tests")
        #expect(parsed.prefix == "todo")
        #expect(parsed.body == "fix tests")
    }

    @Test func invalidSpecialCharactersStayPlain() {
        let parsed = TaskParser.parse("work+:fix")
        #expect(parsed.prefix == nil)
        #expect(parsed.body == "work+:fix")
    }

    @Test func inboxGroupsUnprefixed() {
        #expect(TaskParser.groupKey(TaskParser.parse("plain")) == "inbox")
        #expect(TaskParser.groupKey(TaskParser.parse("aniyt:x")) == "aniyt")
    }

    @Test func formatKeepsPlainTitlesPlain() {
        #expect(TaskParser.format(nil, nil, "buy milk") == "buy milk")
    }

    @Test func formatWritesGroupWithoutTopic() {
        #expect(TaskParser.format("work", nil, "fix layout") == "work: fix layout")
    }

    @Test func formatWritesGroupAndTopic() {
        #expect(TaskParser.format("work", "ui", "fix layout") == "work(ui): fix layout")
    }

    @Test func formatEncodesGroupSpaces() {
        let title = TaskParser.format("Nhóm Công Việc", "Chủ Đề", "Việc cần làm")
        #expect(title == "nhóm_công_việc(chủ đề): Việc cần làm")

        let parsed = TaskParser.parse(title)
        #expect(parsed.prefix == "nhóm công việc")
        #expect(parsed.topic == "chủ đề")
        #expect(parsed.body == "Việc cần làm")
    }

    @Test func formatDropsInboxAlias() {
        #expect(TaskParser.format("inbox", "errand", "buy milk") == "buy milk")
    }

    @Test func formatDropsTopicWithoutGroup() {
        #expect(TaskParser.format(nil, "errand", "buy milk") == "buy milk")
    }

    @Test func formatTrimsBody() {
        #expect(TaskParser.format("work", nil, "  fix layout  ") == "work: fix layout")
    }

    @Test func formatDropsGroupForBlankBody() {
        #expect(TaskParser.format("work", "ui", "   ") == "")
    }

    @Test func formatRoundTripsUnicode() {
        let title = TaskParser.format("công việc", "chủ đề", "Việc cần làm")
        let parsed = TaskParser.parse(title)
        #expect(parsed.prefix == "công việc")
        #expect(parsed.topic == "chủ đề")
        #expect(parsed.body == "Việc cần làm")
    }

    @Test func editableTitleRecognizesPrefixWithoutBody() {
        let group = TaskParser.parseEditable("work: ")
        #expect(group.prefix == "work")
        #expect(group.topic == nil)
        #expect(group.body == "")

        let topic = TaskParser.parseEditable("work(ui):")
        #expect(topic.prefix == "work")
        #expect(topic.topic == "ui")
        #expect(topic.body == "")
    }

    @Test func editableTitleKeepsPlainText() {
        let parsed = TaskParser.parseEditable("fix layout")
        #expect(parsed.prefix == nil)
        #expect(parsed.body == "fix layout")
    }

    @Test func formatPrefixWritesEmptyBodyPrefix() {
        #expect(TaskParser.formatPrefix("work", nil) == "work:")
        #expect(TaskParser.formatPrefix("work", "ui") == "work(ui):")
        #expect(TaskParser.formatPrefix("inbox", nil) == nil)
    }

    @Test func formatDraftKeepsPrefixForEmptyBody() {
        #expect(TaskParser.formatDraft("work", nil, "") == "work: ")
        #expect(TaskParser.formatDraft("work", "ui", " ") == "work(ui): ")
        #expect(TaskParser.formatDraft("inbox", "ui", "") == "")
    }

    @Test func formatDraftWritesBodyAfterPrefix() {
        #expect(TaskParser.formatDraft("work", "ui", " fix layout ") == "work(ui): fix layout")
        #expect(TaskParser.formatDraft(nil, nil, "fix layout") == "fix layout")
    }

    @Test func draftDetectsJustOpenedTopic() {
        let draft = TaskParser.parseDraft("work(")
        #expect(draft.title.prefix == "work")
        #expect(draft.title.topic == nil)
        #expect(draft.title.body == "")
        #expect(draft.editingTopic)
    }

    @Test func draftDetectsOpenTopicText() {
        let draft = TaskParser.parseDraft("work(ui")
        #expect(draft.title.prefix == "work")
        #expect(draft.title.topic == "ui")
        #expect(draft.title.body == "")
        #expect(draft.editingTopic)
    }

    @Test func draftSplitsOpenTopicAtColon() {
        let draft = TaskParser.parseDraft("work(rele: a")
        #expect(draft.title.prefix == "work")
        #expect(draft.title.topic == "rele")
        #expect(draft.title.body == "a")
        #expect(draft.editingTopic)
    }

    @Test func draftAcceptsClosedTopicWithoutColon() {
        let draft = TaskParser.parseDraft("work(ui) fix layout")
        #expect(draft.title.prefix == "work")
        #expect(draft.title.topic == "ui")
        #expect(draft.title.body == "fix layout")
        #expect(draft.editingTopic)
    }

    @Test func draftRecognizesCompleteTopicSyntax() {
        let draft = TaskParser.parseDraft("work(ui): fix layout")
        #expect(draft.title.prefix == "work")
        #expect(draft.title.topic == "ui")
        #expect(draft.title.body == "fix layout")
        #expect(draft.editingTopic)
    }

    @Test func draftGroupOnlyIsNotTopicEditing() {
        let draft = TaskParser.parseDraft("work: fix layout")
        #expect(draft.title.prefix == "work")
        #expect(draft.title.topic == nil)
        #expect(draft.title.body == "fix layout")
        #expect(!draft.editingTopic)
    }

    @Test func draftRejectsInboxAndUrlTopicHeads() {
        #expect(!TaskParser.parseDraft("inbox(ui): task").editingTopic)
        #expect(TaskParser.parseDraft("inbox(ui): task").title.prefix == nil)
        #expect(!TaskParser.parseDraft("http(ui): task").editingTopic)
        #expect(TaskParser.parseDraft("http(ui): task").title.prefix == nil)
    }

    @Test func draftKeepsPlainText() {
        let draft = TaskParser.parseDraft("fix layout")
        #expect(draft.title.prefix == nil)
        #expect(draft.title.body == "fix layout")
        #expect(!draft.editingTopic)
    }
}
