//
//  MarkdownDocument.swift
//  Tohru
//
//  Reading-side projection of a Markdown body: headings for the outline,
//  GitHub-style anchors, sections for jump targets, task-list checkboxes and a
//  block model for rendering. Replaces `md/MarkdownDocument.kt`.
//
//  Rewritten rather than translated: the Android version read intellij-markdown
//  AST nodes. iOS has no bundled CommonMark parser, and adding a package for
//  the eight block kinds this app actually renders would be heavier than the
//  parser below. Inline emphasis uses Foundation's AttributedString(markdown:).
//

import Foundation

struct MarkdownHeading: Equatable {
    var level: Int
    var depth: Int
    var text: String
    var line: Int
}

struct MarkdownSection: Equatable, Identifiable {
    var heading: MarkdownHeading?
    var startLine: Int
    var lines: [String]

    var id: Int { startLine }
}

struct MarkdownCheckbox: Equatable {
    var line: Int
    var checked: Bool
}

enum MarkdownBlock: Equatable, Identifiable {
    case heading(level: Int, text: String, line: Int)
    case paragraph(text: String, line: Int)
    case bullet(indent: Int, checked: Bool?, text: String, line: Int)
    case ordered(number: Int, text: String, line: Int)
    case quote(text: String, line: Int)
    case code(text: String, line: Int)
    case divider(line: Int)

    var id: Int {
        switch self {
        case let .heading(_, _, line): return line
        case let .paragraph(_, line): return line
        case let .bullet(_, _, _, line): return line
        case let .ordered(_, _, line): return line
        case let .quote(_, line): return line
        case let .code(_, line): return line
        case let .divider(line): return line
        }
    }
}

enum MarkdownDocument {
    // MARK: - Lines

    static func lines(_ content: String) -> [String] {
        content.components(separatedBy: "\n")
    }

    static func lineText(_ content: String, line: Int) -> String {
        let all = lines(content)
        guard line >= 0, line < all.count else { return "" }
        return all[line]
    }

    static func lineAt(_ content: String, offset: Int) -> Int {
        let end = min(max(offset, 0), content.utf16.count)
        let prefix = String(decoding: Array(content.utf16.prefix(end)), as: UTF16.self)
        return prefix.filter { $0 == "\n" }.count
    }

    // MARK: - Headings

    struct HeadingMatch: Equatable {
        var level: Int
        var text: String
    }

    /// ATX heading: up to three spaces, one to six '#', then a space or the
    /// end of the line. `#hashtag` is not a heading and four spaces is code.
    static func headingMatch(_ line: String) -> HeadingMatch? {
        let indent = line.prefix { $0 == " " }.count
        if indent > 3 { return nil }
        let rest = line.dropFirst(indent)
        let hashes = rest.prefix { $0 == "#" }.count
        if hashes == 0 || hashes > 6 { return nil }
        let after = rest.dropFirst(hashes)
        if let first = after.first, first != " " && first != "\t" { return nil }
        var text = after.drop { $0 == " " || $0 == "\t" }
        // A closing run of '#' is decoration: "## Two ##".
        while text.hasSuffix("#") { text = text.dropLast() }
        text = text.drop { $0 == " " || $0 == "\t" }
        return HeadingMatch(level: hashes, text: String(text))
    }

    /// Headings with a flattened depth, so a jump from h1 to h4 renders two
    /// levels in rather than four.
    static func headings(_ markdown: String) -> [MarkdownHeading] {
        var depth = 0
        var result: [MarkdownHeading] = []
        for (index, line) in lines(markdown).enumerated() {
            guard let match = headingMatch(line) else { continue }
            let text = match.text.trimmingCharacters(in: .whitespacesAndNewlines)
            if text.isEmpty { continue }
            depth = min(match.level, depth + 1)
            result.append(MarkdownHeading(level: match.level, depth: depth, text: text, line: index))
        }
        return result
    }

    /// GitHub-style heading anchors: lowercase, punctuation removed, spaces
    /// become hyphens. Repeated headings get a numeric suffix in order.
    static func anchors(_ headings: [MarkdownHeading]) -> [String] {
        var seen: [String: Int] = [:]
        return headings.map { heading in
            let base = anchor(heading.text)
            let count = seen[base, default: 0]
            seen[base] = count + 1
            return count == 0 ? base : "\(base)-\(count)"
        }
    }

    static func anchor(_ text: String) -> String {
        let stripped = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: "[^\\p{L}\\p{N}\\p{M}\\s_-]", with: "", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: "-", options: .regularExpression)
        return stripped.trimmingCharacters(in: CharacterSet(charactersIn: "-"))
    }

    // MARK: - Sections

    /// Top-level sections split at ATX headings. Text before the first heading
    /// is its own headerless section; blank documents have none.
    static func sections(_ markdown: String) -> [MarkdownSection] {
        let all = lines(markdown)
        var result: [MarkdownSection] = []
        var heading: MarkdownHeading?
        var buffer: [String] = []
        var start = 0
        var depth = 0

        func flush() {
            let visible = buffer.contains { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            guard visible else {
                buffer = []
                return
            }
            result.append(MarkdownSection(heading: heading, startLine: start, lines: buffer))
            buffer = []
        }

        for (index, line) in all.enumerated() {
            if let match = headingMatch(line) {
                let text = match.text.trimmingCharacters(in: .whitespacesAndNewlines)
                if !text.isEmpty {
                    flush()
                    depth = min(match.level, depth + 1)
                    heading = MarkdownHeading(level: match.level, depth: depth, text: text, line: index)
                    start = index
                    buffer = [line]
                    continue
                }
            }
            if heading == nil && buffer.isEmpty { start = index }
            buffer.append(line)
        }
        flush()
        return result
    }

    // MARK: - Task lists

    private static let checkboxPattern = Pattern("^(\\s*(?:[-*+]|\\d+[.)])\\s+)\\[([ xX])\\]")

    static func checkboxes(_ content: String) -> [MarkdownCheckbox] {
        lines(content).enumerated().compactMap { index, line in
            guard let groups = checkboxPattern.firstMatch(line) else { return nil }
            return MarkdownCheckbox(line: index, checked: groups[2].lowercased() == "x")
        }
    }

    /// Replaces only the marker, so indentation and text stay byte-identical.
    static func toggleCheckbox(_ content: String, at line: Int) -> String {
        var all = lines(content)
        guard line >= 0, line < all.count else { return content }
        guard let groups = checkboxPattern.firstMatch(all[line]) else { return content }

        let checked = groups[2].lowercased() == "x"
        let marker = checked ? "[ ]" : "[x]"
        let prefix = groups[1]
        let rest = String(all[line].dropFirst(prefix.count + groups[2].count + 2))
        all[line] = prefix + marker + rest
        return all.joined(separator: "\n")
    }

    /// A list item renders struck through when its own marker is checked.
    static func isCheckedLine(_ content: String, line: Int) -> Bool {
        guard let groups = checkboxPattern.firstMatch(lineText(content, line: line)) else { return false }
        return groups[2].lowercased() == "x"
    }

    // MARK: - Blocks

    /// Minimal block projection for the SwiftUI renderer: headings, paragraphs,
    /// bullet and ordered lists, quotes, fenced code and dividers.
    static func blocks(_ markdown: String) -> [MarkdownBlock] {
        var result: [MarkdownBlock] = []
        var paragraph: [String] = []
        var paragraphStart = 0
        var code: [String] = []
        var codeStart = 0
        var inCode = false

        func flushParagraph() {
            let text = paragraph.joined(separator: "\n")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty {
                result.append(.paragraph(text: text, line: paragraphStart))
            }
            paragraph = []
        }

        for (index, line) in lines(markdown).enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.hasPrefix("```") {
                if inCode {
                    result.append(.code(text: code.joined(separator: "\n"), line: codeStart))
                    code = []
                    inCode = false
                } else {
                    flushParagraph()
                    inCode = true
                    codeStart = index
                }
                continue
            }
            if inCode {
                code.append(line)
                continue
            }

            if trimmed.isEmpty {
                flushParagraph()
                continue
            }

            if let match = headingMatch(line) {
                let text = match.text.trimmingCharacters(in: .whitespacesAndNewlines)
                if !text.isEmpty {
                    flushParagraph()
                    result.append(.heading(level: match.level, text: text, line: index))
                    continue
                }
            }

            if trimmed == "---" || trimmed == "***" || trimmed == "___" {
                flushParagraph()
                result.append(.divider(line: index))
                continue
            }

            if trimmed.hasPrefix("> ") || trimmed == ">" {
                flushParagraph()
                result.append(.quote(text: String(trimmed.dropFirst()).trimmingCharacters(in: .whitespaces), line: index))
                continue
            }

            if let bullet = bulletMatch(line) {
                flushParagraph()
                result.append(
                    .bullet(indent: bullet.indent, checked: bullet.checked, text: bullet.text, line: index)
                )
                continue
            }

            if let ordered = orderedMatch(trimmed) {
                flushParagraph()
                result.append(.ordered(number: ordered.number, text: ordered.text, line: index))
                continue
            }

            if paragraph.isEmpty { paragraphStart = index }
            paragraph.append(line)
        }

        if inCode {
            result.append(.code(text: code.joined(separator: "\n"), line: codeStart))
        }
        flushParagraph()
        return result
    }

    private struct BulletMatch {
        var indent: Int
        var checked: Bool?
        var text: String
    }

    private static func bulletMatch(_ line: String) -> BulletMatch? {
        let indent = line.prefix { $0 == " " || $0 == "\t" }.count
        let rest = line.dropFirst(indent)
        guard let marker = rest.first, "-*+".contains(marker) else { return nil }
        let afterMarker = rest.dropFirst()
        guard let space = afterMarker.first, space == " " || space == "\t" else { return nil }
        var text = String(afterMarker.drop { $0 == " " || $0 == "\t" })
        var checked: Bool?
        if let groups = checkboxPattern.firstMatch(line) {
            checked = groups[2].lowercased() == "x"
            let afterMarker = line.dropFirst(groups[1].count + 3)
            text = String(afterMarker.drop { $0 == " " || $0 == "\t" })
        }
        return BulletMatch(indent: indent / 2, checked: checked, text: text)
    }

    private static func orderedMatch(_ trimmed: String) -> (number: Int, text: String)? {
        guard let dot = trimmed.firstIndex(where: { $0 == "." || $0 == ")" }) else { return nil }
        let digits = trimmed[..<dot]
        guard !digits.isEmpty, digits.allSatisfy(\.isNumber), let number = Int(digits) else { return nil }
        var rest = trimmed[trimmed.index(after: dot)...]
        guard let space = rest.first, space == " " else { return nil }
        rest = rest.drop { $0 == " " }
        return (number, String(rest))
    }
}
