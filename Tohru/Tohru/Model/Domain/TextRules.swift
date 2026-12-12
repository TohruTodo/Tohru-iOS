//
//  TextRules.swift
//  Tohru
//
//  Text primitives shared by the title parser and the file layout. These
//  mirror the helpers in the Android core (`task/TaskName.kt`): NFC
//  normalisation, locale-independent lowercasing, and Kotlin-style line
//  splitting.
//

import Foundation

enum TextRules {
    /// Unicode NFC. Every stored name, slug and path segment goes through it.
    static func nfc(_ value: String) -> String {
        value.precomposedStringWithCanonicalMapping
    }

    static func trimmed(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Same semantics as Kotlin's `String.lines()`: split on `\n`, `\r\n` and
    /// `\r`, and drop the trailing empty segment. Used by the frontmatter
    /// reader, where the exact body reconstruction matters.
    static func lines(_ value: String) -> [String] {
        var result: [String] = []
        var current = ""
        var index = value.startIndex

        while index < value.endIndex {
            let character = value[index]
            if character == "\r" || character == "\n" {
                result.append(current)
                current = ""
                let next = value.index(after: index)
                if character == "\r", next < value.endIndex, value[next] == "\n" {
                    index = value.index(after: next)
                } else {
                    index = next
                }
                continue
            }
            current.append(character)
            index = value.index(after: index)
        }

        if !current.isEmpty {
            result.append(current)
        }
        return result
    }
}

/// A compiled regular expression with Kotlin-like helpers.
///
/// `NSRegularExpression` is documented as thread-safe for matching, so the
/// wrapper is safe to share as a stored constant.
struct Pattern: @unchecked Sendable {
    private let regex: NSRegularExpression

    init(_ pattern: String) {
        do {
            regex = try NSRegularExpression(pattern: pattern)
        } catch {
            // Patterns are compile-time constants; a bad one is a programmer
            // error, not a runtime condition.
            preconditionFailure("invalid pattern \(pattern): \(error)")
        }
    }

    /// Full-string match, equivalent to Kotlin's `Regex.matchEntire`.
    /// Returns the whole match followed by the capture groups. Groups that
    /// did not participate are reported as empty strings, matching Kotlin's
    /// `groupValues`.
    func entire(_ input: String) -> [String]? {
        let length = (input as NSString).length
        let full = NSRange(location: 0, length: length)
        guard let match = regex.firstMatch(in: input, range: full) else { return nil }
        guard match.range.location == 0, match.range.length == length else { return nil }
        return groups(match, in: input)
    }

    private func groups(_ match: NSTextCheckingResult, in input: String) -> [String] {
        (0..<match.numberOfRanges).map { index in
            let range = match.range(at: index)
            guard range.location != NSNotFound, let swiftRange = Range(range, in: input) else {
                return ""
            }
            return String(input[swiftRange])
        }
    }

    /// Prefix match: the pattern may describe only the start of the input.
    func firstMatch(_ input: String) -> [String]? {
        let full = NSRange(location: 0, length: (input as NSString).length)
        guard let match = regex.firstMatch(in: input, range: full) else { return nil }
        return groups(match, in: input)
    }

    /// Equivalent to Kotlin's `Regex.containsMatchIn`.
    func contains(in input: String) -> Bool {
        let range = NSRange(location: 0, length: (input as NSString).length)
        return !regex.matches(in: input, range: range).isEmpty
    }

    /// Literal replacement of every match. Templates must not contain `$` or
    /// `\`, which is true for every caller here.
    func replacingAll(in input: String, with template: String) -> String {
        let range = NSRange(location: 0, length: (input as NSString).length)
        return regex.stringByReplacingMatches(in: input, range: range, withTemplate: template)
    }
}
