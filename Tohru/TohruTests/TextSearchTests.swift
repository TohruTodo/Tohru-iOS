//
//  TextSearchTests.swift
//  TohruTests
//
//  Ported from `TextSearchTest.kt`. Ranges are compared as matched substrings.
//

import Foundation
import Testing
@testable import Tohru

struct TextSearchTests {
    private func ranges(
        _ text: String,
        _ query: String,
        _ options: SearchOptions = SearchOptions()
    ) -> [String] {
        TextSearch.find(text, query: query, options: options).map {
            (text as NSString).substring(with: $0)
        }
    }

    @Test func exactIsCaseInsensitiveByDefault() {
        #expect(ranges("Ab ab AB", "ab") == ["Ab", "ab", "AB"])
    }

    @Test func matchCaseFiltersDifferentCase() {
        #expect(ranges("Ab ab AB", "Ab", SearchOptions(matchCase: true)) == ["Ab"])
    }

    @Test func wildcardMatchesAnySequence() {
        #expect(ranges("work warm word", "w*rk", SearchOptions(mode: .wildcard)) == ["work"])
        #expect(ranges("work warm word", "w?rm", SearchOptions(mode: .wildcard)) == ["warm"])
    }

    @Test func wildcardStarCrossesLines() {
        #expect(ranges("one\ntwo three", "one*two", SearchOptions(mode: .wildcard)) == ["one\ntwo"])
    }

    @Test func regexUsesQueryPattern() {
        #expect(
            ranges("task-1 task-22 note", "task-\\d+", SearchOptions(mode: .regex))
                == ["task-1", "task-22"]
        )
    }

    @Test func invalidRegexReturnsNoMatches() {
        #expect(TextSearch.find("text", query: "(", options: SearchOptions(mode: .regex)).isEmpty)
    }

    @Test func wholeWordSkipsSubstrings() {
        #expect(ranges("cat concat scatter", "cat", SearchOptions(wholeWord: true)) == ["cat"])
    }

    @Test func wholeWordWorksWithUnicodeLetters() {
        #expect(
            ranges("việc làm, mọi việc", "việc", SearchOptions(wholeWord: true)) == ["việc", "việc"]
        )
    }

    @Test func emptyQueryReturnsNoMatches() {
        #expect(TextSearch.find("text", query: "", options: SearchOptions()).isEmpty)
    }

    @Test func regexWholeWordUsesQueryPattern() {
        #expect(
            ranges("task-1 xtask-22", "task-\\d+", SearchOptions(mode: .regex, wholeWord: true))
                == ["task-1"]
        )
    }
}
