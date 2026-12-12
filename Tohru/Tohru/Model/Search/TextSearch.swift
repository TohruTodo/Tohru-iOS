//
//  TextSearch.swift
//  Tohru
//
//  Finds matches in plain text. Modes differ only in how the query is turned
//  into a pattern; navigation and highlighting consume the returned ranges.
//  Translated from `search/TextSearch.kt`.
//

import Foundation

enum SearchMode: String, CaseIterable, Equatable {
    case exact
    case wildcard
    case regex
}

struct SearchOptions: Equatable {
    var mode: SearchMode = .exact
    var matchCase = false
    var wholeWord = false
}

enum TextSearch {
    private static let wordEdge = "[\\p{L}\\p{N}_]"

    static func find(_ text: String, query: String, options: SearchOptions) -> [NSRange] {
        if query.isEmpty { return [] }

        let body: String
        switch options.mode {
        case .exact: body = NSRegularExpression.escapedPattern(for: query)
        case .wildcard: body = wildcardPattern(query)
        case .regex: body = query
        }

        let pattern = options.wholeWord
            ? "(?<!\(wordEdge))(?:\(body))(?!\(wordEdge))"
            : body

        var flags: NSRegularExpression.Options = []
        if !options.matchCase { flags.insert(.caseInsensitive) }
        if options.mode == .wildcard { flags.insert(.dotMatchesLineSeparators) }

        guard let regex = try? NSRegularExpression(pattern: pattern, options: flags) else {
            return []
        }

        let full = NSRange(location: 0, length: (text as NSString).length)
        return regex.matches(in: text, range: full)
            .map(\.range)
            .filter { $0.length > 0 }
    }

    private static func wildcardPattern(_ query: String) -> String {
        query.map { character in
            switch character {
            case "*": return ".*?"
            case "?": return "."
            default: return NSRegularExpression.escapedPattern(for: String(character))
            }
        }.joined()
    }
}
