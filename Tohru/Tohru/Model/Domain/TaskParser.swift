//
//  TaskParser.swift
//  Tohru
//
//  Parses titles shaped like "group:", "group(topic):" or plain text. The
//  group segment before ':' is stored as `prefix`, the parenthesised one as
//  `topic`. Translated from `task/TaskParser.kt`.
//
//  Group names use '_' for a literal space; topics keep spaces and
//  underscores as written. Unicode letters and combining marks are valid, so
//  Vietnamese and other scripts stay usable.
//

import Foundation

struct ParsedTitle: Equatable {
    var prefix: String?
    var topic: String?
    var body: String
}

/// A draft may hold an unfinished topic segment such as "work(ui" or
/// "work(ui)" before the colon is typed.
struct ParsedDraft: Equatable {
    var title: ParsedTitle
    var editingTopic: Bool
}

enum TaskParser {
    static let inbox = "inbox"

    // These patterns encode the documented title grammar. They are structural
    // parsing, not keyword-based intent detection or routing.
    private static let letter = "[\\p{L}\\p{M}\\p{N}]"
    private static let prefixPattern = "\(letter)+(?:[_-]+\(letter)+)*"
    private static let topicPattern = "\(letter)+(?:[ _-]+\(letter)+)*"

    private static let pattern = Pattern("^(\(prefixPattern))(?:\\((\(topicPattern))\\))?:\\s*(.+)$")
    private static let editablePattern = Pattern("^(\(prefixPattern))(?:\\((\(topicPattern))\\))?:\\s*(.*)$")
    private static let draftTopicOpen = Pattern("^(\(prefixPattern))\\(([^)]*)$")
    private static let draftTopicClosed = Pattern("^(\(prefixPattern))\\(([^)]*)\\)\\s*(.*)$")
    private static let timePattern = Pattern("^\\d{1,2}:\\d{2}(?:\\s|$)")

    private static let schemePrefixes: Set<String> = [
        "http", "https", "ftp", "file", "mailto", "tel", "data", "javascript",
    ]

    // The inbox alias is always reserved: a real prefix with the same key
    // would collide with the untagged bucket. Mirrors the Android `@Volatile`
    // field; configured once at launch and read from the parser.
    nonisolated(unsafe) private static var inboxAliases: Set<String> = [inbox]

    static func configureInbox(_ aliases: Set<String>) {
        var normalized = Set(aliases.compactMap { alias -> String? in
            let value = alias.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            return value.isEmpty ? nil : value
        })
        normalized.insert(inbox)
        inboxAliases = normalized
    }

    static func parse(_ raw: String) -> ParsedTitle {
        parse(raw, allowEmptyBody: false)
    }

    /// Draft editors need to recognise a prefix before the user has typed the
    /// task body, so "work: " still parses as group "work" with an empty body.
    static func parseEditable(_ raw: String) -> ParsedTitle {
        parse(raw, allowEmptyBody: true)
    }

    /// Editors also recognise a topic segment while it is still open. The
    /// title body excludes the typed segment so chip actions can replace it.
    static func parseDraft(_ raw: String) -> ParsedDraft {
        let editable = parseEditable(raw)
        if editable.topic != nil {
            return ParsedDraft(title: editable, editingTopic: true)
        }

        let trimmed = TextRules.trimmed(raw)

        if let groups = draftTopicClosed.entire(trimmed), let prefix = draftGroup(groups[1]) {
            var body = Substring(groups[3]).drop(while: \.isWhitespace)
            if body.first == ":" {
                body = body.dropFirst()
            }
            body = body.drop(while: \.isWhitespace)
            return ParsedDraft(
                title: ParsedTitle(prefix: prefix, topic: TaskName.topic(groups[2]), body: String(body)),
                editingTopic: true
            )
        }

        if let groups = draftTopicOpen.entire(trimmed), let prefix = draftGroup(groups[1]) {
            let segment = groups[2]
            if let colon = segment.firstIndex(of: ":") {
                return ParsedDraft(
                    title: ParsedTitle(
                        prefix: prefix,
                        topic: TaskName.topic(String(segment[..<colon])),
                        body: String(Substring(segment[segment.index(after: colon)...])
                            .drop(while: \.isWhitespace))
                    ),
                    editingTopic: true
                )
            }
            return ParsedDraft(
                title: ParsedTitle(prefix: prefix, topic: TaskName.topic(segment), body: ""),
                editingTopic: true
            )
        }

        return ParsedDraft(title: editable, editingTopic: false)
    }

    private static func parse(_ raw: String, allowEmptyBody: Bool) -> ParsedTitle {
        let trimmed = TextRules.trimmed(raw)
        if timePattern.contains(in: trimmed) {
            return ParsedTitle(prefix: nil, topic: nil, body: trimmed)
        }

        let matcher = allowEmptyBody ? editablePattern : pattern
        guard let groups = matcher.entire(trimmed),
              let prefix = TaskName.group(groups[1])
        else {
            return ParsedTitle(prefix: nil, topic: nil, body: trimmed)
        }

        let topic = TaskName.topic(groups[2])
        let body = TextRules.trimmed(groups[3])

        if body.isEmpty && !allowEmptyBody {
            return ParsedTitle(prefix: nil, topic: nil, body: trimmed)
        }
        // Reject URL and path-like shapes that happen to look like tags.
        if schemePrefixes.contains(prefix) || body.hasPrefix("//") || body.hasPrefix("\\") {
            return ParsedTitle(prefix: nil, topic: nil, body: trimmed)
        }
        if inboxAliases.contains(prefix) {
            return ParsedTitle(prefix: nil, topic: nil, body: body)
        }
        return ParsedTitle(prefix: prefix, topic: topic, body: body)
    }

    static func groupKey(_ parsed: ParsedTitle) -> String {
        parsed.prefix ?? inbox
    }

    /// Builds the canonical prefix for an editable title.
    static func formatPrefix(_ prefix: String?, _ topic: String?) -> String? {
        guard let group = canonicalGroup(prefix) else { return nil }
        guard let cleanTopic = TaskName.topic(topic) else { return "\(group):" }
        return "\(group)(\(cleanTopic)):"
    }

    /// Builds the canonical title for a parsed body. A blank or reserved group
    /// drops the prefix, and a topic without a group is ignored.
    static func format(_ prefix: String?, _ topic: String?, _ body: String) -> String {
        let text = TextRules.trimmed(body)
        if text.isEmpty { return "" }
        guard let head = formatPrefix(prefix, topic) else { return text }
        return "\(head) \(text)"
    }

    /// Chip actions in draft editors keep the prefix while the body is still
    /// empty, so tapping a topic does not erase the typed group.
    static func formatDraft(_ prefix: String?, _ topic: String?, _ body: String) -> String {
        let text = TextRules.trimmed(body)
        guard let head = formatPrefix(prefix, topic) else { return text }
        return text.isEmpty ? "\(head) " : "\(head) \(text)"
    }

    private static func draftGroup(_ raw: String) -> String? {
        guard let prefix = TaskName.group(raw) else { return nil }
        if schemePrefixes.contains(prefix) || inboxAliases.contains(prefix) { return nil }
        return prefix
    }

    // Normalisation for the documented title grammar; not semantic matching.
    private static func canonicalGroup(_ prefix: String?) -> String? {
        guard let encoded = TaskName.encodeGroup(prefix) else { return nil }
        if inboxAliases.contains(encoded.replacingOccurrences(of: "_", with: " ")) {
            return nil
        }
        return encoded
    }
}
