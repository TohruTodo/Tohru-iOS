//
//  Readme.swift
//  Tohru
//
//  A README placed beside the folder it documents:
//  tasks/README.md, tasks/<group>/README.md, tasks/<group>/<topic>/README.md.
//  Segments are the folder path below tasks; an empty list is the repo root.
//  Translated from `task/Readme.kt`.
//

import Foundation

struct ReadmeDoc: Equatable, Identifiable {
    var segments: [String]
    var body: String

    var id: String { path }

    var path: String {
        (segments + [Self.readmeName]).joined(separator: "/")
    }

    var label: String {
        segments.last?.replacingOccurrences(of: "_", with: " ") ?? "Repo"
    }

    func matches(_ query: String) -> Bool {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if needle.isEmpty { return true }
        return label.localizedCaseInsensitiveContains(needle)
            || path.localizedCaseInsensitiveContains(needle)
            || body.localizedCaseInsensitiveContains(needle)
    }

    static let readmeName = "README.md"
}

/// Display labels for a readme path, using task titles when a matching group
/// or topic exists and falling back to the folder segment.
func readmeLabels(_ segments: [String], tasks: [TaskRecord]) -> [String] {
    if segments.isEmpty { return ["Repo"] }
    return segments.enumerated().map { index, segment in
        let match = tasks.first { task in
            let parsed = task.parsed
            guard let prefix = parsed.prefix else { return false }
            if TaskFile.slug(prefix) != segments.first { return false }
            if index == 0 { return true }
            return parsed.topic.map { TaskFile.slug($0) == segment } ?? false
        }
        let label: String?
        switch index {
        case 0: label = match?.parsed.prefix
        case 1: label = match?.parsed.topic
        default: label = nil
        }
        return label ?? segment.replacingOccurrences(of: "_", with: " ")
    }
}
