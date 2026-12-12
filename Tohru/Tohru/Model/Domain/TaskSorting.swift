//
//  TaskSorting.swift
//  Tohru
//
//  Alphabetical ordering for the manage tab: open items first, then done,
//  each block A-Z with Vietnamese collation. Translated from
//  `task/TaskSorting.kt`.
//

import Foundation

enum TaskSorting {
    // PRIMARY collation ignores case and diacritics; Foundation has no
    // strength setting, so this is the closest equivalent.
    private static let vietnamese = Locale(identifier: "vi_VN")

    static func compare(_ lhs: String, _ rhs: String) -> ComparisonResult {
        lhs.compare(
            rhs,
            options: [.caseInsensitive, .diacriticInsensitive],
            range: nil,
            locale: vietnamese
        )
    }

    static func alphabetical(_ tasks: [TaskRecord]) -> [TaskRecord] {
        tasks.enumerated()
            .sorted { lhs, rhs in
                let ld = lhs.element.done ? 1 : 0
                let rd = rhs.element.done ? 1 : 0
                if ld != rd { return ld < rd }
                let result = compare(lhs.element.parsed.body, rhs.element.parsed.body)
                if result == .orderedSame { return lhs.offset < rhs.offset }
                return result == .orderedAscending
            }
            .map(\.element)
    }

    /// Chips follow the board order. Prefixes whose every task is done move to
    /// the end, but keep their relative order.
    static func prefixes(
        _ tasks: [TaskRecord],
        order: TaskOrder = TaskOrder(),
        excludedPrefixes: Set<String> = []
    ) -> [String] {
        let scoped = tasks.filter { !$0.archived }
        let ordered = TaskTree.orderedPrefixes(scoped, order: order)
            .filter { !excludedPrefixes.contains($0) }
        let withOpen = ordered.filter { prefix in
            scoped.contains { $0.parsed.prefix == prefix && !$0.done }
        }
        let doneOnly = ordered.filter { prefix in
            let group = scoped.filter { $0.parsed.prefix == prefix }
            return !group.isEmpty && group.allSatisfy(\.done)
        }
        return withOpen + doneOnly
    }
}
