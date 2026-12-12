//
//  Diagnostics.swift
//  Tohru
//
//  Plain-text report for bug reports. Ported from `debug/Diagnostics.kt`:
//  device and app information, store counts and version-history state. No task
//  content and no credentials are included.
//

import Foundation
import UIKit

enum Diagnostics {
    @MainActor
    static func report(store: TaskStore) -> String {
        let bundle = Bundle.main
        let version = bundle.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let build = bundle.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        let device = UIDevice.current
        let history = store.history(limit: 1_000)

        var lines: [String] = [
            "Tohru diagnostics",
            "generated: \(ISO8601DateFormatter().string(from: Date()))",
            "",
            "app",
            "  version: \(version) (\(build))",
            "  bundle: \(bundle.bundleIdentifier ?? "?")",
            "",
            "device",
            "  model: \(device.model)",
            "  system: \(device.systemName) \(device.systemVersion)",
            "  idiom: \(idiomName(device.userInterfaceIdiom))",
            "",
            "library",
            "  tasks: \(store.tasks.count)",
            "  open: \(store.open.count)",
            "  done: \(store.stats.done)",
            "  archived: \(store.archived.count)",
            "  groups: \(store.groupChips.count)",
            "  folder notes: \(store.readmes.count)",
            "",
            "history",
            "  enabled: \(store.versionHistoryEnabled)",
            "  commits: \(history.count)",
            "  latest: \(history.first?.subject ?? "none")",
            "",
            "settings",
            "  theme: \(UserDefaults.standard.string(forKey: "theme-mode") ?? "system")",
            "  palette: \(UserDefaults.standard.string(forKey: "theme-preset") ?? "cream")",
            "  haptics: \(Haptics.isEnabled)",
            "  inbox prefixes: \(TaskSettings.encode(store.inboxPrefixes))",
            "  note prefixes: \(TaskSettings.encode(store.notePrefixes))",
        ]

        if let url = store.repositoryURL {
            lines.append("  repository: \(url.path)")
        }

        return lines.joined(separator: "\n") + "\n"
    }

    private static func idiomName(_ idiom: UIUserInterfaceIdiom) -> String {
        switch idiom {
        case .phone: return "phone"
        case .pad: return "pad"
        case .mac: return "mac"
        case .vision: return "vision"
        default: return "other"
        }
    }
}
