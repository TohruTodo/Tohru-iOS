//
//  MarkdownDocumentTests.swift
//  TohruTests
//
//  Ported from `MarkdownDocumentTest.kt`, adapted to the line-based parser.
//

import Testing
@testable import Tohru

struct MarkdownDocumentTests {
    @Test func headingsFlattenDeepLevels() {
        let doc = "# One\n#### Deep\n# Two\n###### Deeper"
        let headings = MarkdownDocument.headings(doc)
        #expect(headings.map(\.depth) == [1, 2, 1, 2])
        #expect(headings.map(\.level) == [1, 4, 1, 6])
        #expect(headings.map(\.text) == ["One", "Deep", "Two", "Deeper"])
        #expect(headings.map(\.line) == [0, 1, 2, 3])
    }

    @Test func headingsIgnoreHashtagsAndEmptyText() {
        #expect(MarkdownDocument.headings("#hashtag\n    # indented\n## \nplain").isEmpty)
    }

    @Test func headingsStripClosingHashes() {
        let headings = MarkdownDocument.headings("## Two ##")
        #expect(headings.map(\.text) == ["Two"])
    }

    @Test func sectionsSplitAtHeadings() {
        let doc = "intro\n\n# One\na\n\n## Two\nb"
        let sections = MarkdownDocument.sections(doc)
        #expect(sections.count == 3)
        #expect(sections[0].heading == nil)
        #expect(sections[1].heading?.text == "One")
        #expect(sections[1].startLine == 2)
        #expect(sections[2].heading?.text == "Two")
        #expect(sections[2].startLine == 5)
    }

    @Test func plainTextIsOneSectionAndBlankHasNone() {
        let sections = MarkdownDocument.sections("just text\nline two")
        #expect(sections.count == 1)
        #expect(sections[0].heading == nil)
        #expect(sections[0].startLine == 0)
        #expect(MarkdownDocument.sections("   \n").isEmpty)
    }

    @Test func headingLineTextKeepsMarkers() {
        #expect(MarkdownDocument.lineText("intro\n## Two\nb", line: 1) == "## Two")
    }

    @Test func toggleCheckboxReplacesOnlyTheMarker() {
        let body = "- [ ] one\n- [x] two\n"
        #expect(MarkdownDocument.toggleCheckbox(body, at: 0) == "- [x] one\n- [x] two\n")
        #expect(MarkdownDocument.toggleCheckbox(body, at: 1) == "- [ ] one\n- [ ] two\n")
    }

    @Test func checkboxesFollowTheirOwnMarkers() {
        #expect(MarkdownDocument.checkboxes("- [x] done\n- [ ] open") == [
            MarkdownCheckbox(line: 0, checked: true),
            MarkdownCheckbox(line: 1, checked: false),
        ])
        #expect(MarkdownDocument.isCheckedLine("- [x] done\n- [ ] open", line: 0))
        #expect(!MarkdownDocument.isCheckedLine("- [x] done\n- [ ] open", line: 1))
    }

    @Test func anchorsFollowGithubAndDeduplicate() {
        let headings = MarkdownDocument.headings(
            "## Danh sách kiểm tra\n## Danh sách kiểm tra\n### C# (C Sharp)!\n### Đề mục"
        )
        #expect(MarkdownDocument.anchors(headings) == [
            "danh-sách-kiểm-tra", "danh-sách-kiểm-tra-1", "c-c-sharp", "đề-mục",
        ])
    }

    @Test func blocksCoverTheRenderedKinds() {
        let blocks = MarkdownDocument.blocks("# Title\ntext\n- [x] done\n```\ncode\n```")
        #expect(blocks == [
            .heading(level: 1, text: "Title", line: 0),
            .paragraph(text: "text", line: 1),
            .bullet(indent: 0, checked: true, text: "done", line: 2),
            .code(text: "code", line: 3),
        ])
    }

    @Test func lineAtMapsOffsetsToLines() {
        let text = "one\ntwo\nthree"
        #expect(MarkdownDocument.lineAt(text, offset: 0) == 0)
        #expect(MarkdownDocument.lineAt(text, offset: 4) == 1)
        #expect(MarkdownDocument.lineAt(text, offset: 8) == 2)
    }
}
