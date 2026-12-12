//
//  TaskName.swift
//  Tohru
//
//  Canonical text rules shared by the title parser and the file layout.
//  The grammar itself lives in `TaskParser`; this type only normalises
//  values. Translated from `task/TaskName.kt`.
//

import Foundation

enum TaskName {
    private static let nonSlug = Pattern("[^\\p{L}\\p{M}\\p{N}]+")
    private static let invalidTopic = Pattern("[^\\p{L}\\p{M}\\p{N} _-]+")
    private static let whitespace = Pattern("\\s+")
    private static let underscores = CharacterSet(charactersIn: "_")

    static func nfc(_ raw: String) -> String {
        TextRules.nfc(raw)
    }

    /// Locale-independent, unlike `lowercased(with:)`.
    static func normalize(_ raw: String) -> String {
        nfc(raw).lowercased()
    }

    /// Group text as stored in `ParsedTitle`: underscores stand for spaces.
    static func group(_ raw: String?) -> String? {
        let normalized = normalize(TextRules.trimmed(raw ?? ""))
        if normalized.isEmpty { return nil }
        let decoded = normalized.replacingOccurrences(of: "_", with: " ")
        return nonEmpty(TextRules.trimmed(whitespace.replacingAll(in: decoded, with: " ")))
    }

    /// Group text as written in a title or a folder segment.
    static func encodeGroup(_ raw: String?) -> String? {
        let normalized = normalize(TextRules.trimmed(raw ?? ""))
        if normalized.isEmpty { return nil }
        let replaced = nonSlug.replacingAll(in: normalized, with: "_")
        return nonEmpty(trimUnderscores(replaced))
    }

    static func topic(_ raw: String?) -> String? {
        let normalized = normalize(TextRules.trimmed(raw ?? ""))
        if normalized.isEmpty { return nil }
        let cleaned = invalidTopic.replacingAll(in: normalized, with: "")
        return nonEmpty(TextRules.trimmed(whitespace.replacingAll(in: cleaned, with: " ")))
    }

    static func slug(_ raw: String) -> String {
        let normalized = normalize(raw)
        let replaced = nonSlug.replacingAll(in: normalized, with: "_")
        var value = trimUnderscores(replaced)
        // The cap counts Characters (grapheme clusters). The Android rule says
        // "48 characters" and Kotlin counts UTF-16 units; they differ only for
        // astral script, where splitting a surrogate pair would be worse.
        value = String(value.prefix(48))
        value = trimUnderscores(value)
        return value.isEmpty ? "task" : value
    }

    private static func trimUnderscores(_ value: String) -> String {
        value.trimmingCharacters(in: underscores)
    }

    private static func nonEmpty(_ value: String) -> String? {
        value.isEmpty ? nil : value
    }
}
