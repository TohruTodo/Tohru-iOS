//
//  WidgetSnapshot.swift
//  Tohru
//
//  Small read-only projection published for the widget. The widget runs in a
//  different process and cannot open the app's SwiftData container, so the app
//  writes this snapshot into the shared App Group instead.
//

import Foundation

struct WidgetSnapshot: Codable, Equatable, Sendable {
    var open: Int = 0
    var done: Int = 0
    var titles: [String] = []
    var updated: Date = .distantPast
}

enum WidgetSnapshotStore {
    /// Must match the App Group enabled for both targets.
    static let appGroup = "group.io.github.tohrutodo.tohru"
    private static let key = "widget-snapshot"

    static func publish(_ snapshot: WidgetSnapshot) {
        var value = snapshot
        value.updated = Date()
        guard let data = try? JSONEncoder().encode(value) else { return }
        UserDefaults(suiteName: appGroup)?.set(data, forKey: key)
    }

    static func read() -> WidgetSnapshot {
        guard let data = UserDefaults(suiteName: appGroup)?.data(forKey: key),
              let snapshot = try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
        else {
            return WidgetSnapshot()
        }
        return snapshot
    }
}
