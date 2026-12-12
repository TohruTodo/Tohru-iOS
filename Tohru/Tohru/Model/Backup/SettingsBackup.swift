//
//  SettingsBackup.swift
//  Tohru
//
//  Export and import of user-visible configuration. Ported from
//  `backup/SettingsBackup.kt` with the Git-specific fields removed: there is no
//  remote, no branch and no credential store on iOS yet, so backing those up
//  would invent settings the app does not have.
//

import Foundation

struct SettingsBackup: Codable, Equatable {
    static let currentVersion = 1

    var schemaVersion: Int
    var themeMode: String
    var themePreset: String?
    var haptics: Bool
    var versionHistory: Bool
    var inboxPrefixes: String
    var notePrefixes: String
    var archivedTaskCount: Int
    /// Empty groups created from the Groups screen. Optional so backups
    /// written before groups existed still decode.
    var groups: [String]?
    /// Explicit group colours as `name: GroupColor.rawValue`. Optional so
    /// backups written before colours existed still decode.
    var groupColors: [String: String]?

    init(
        schemaVersion: Int = SettingsBackup.currentVersion,
        themeMode: String = "system",
        themePreset: String? = nil,
        haptics: Bool = true,
        versionHistory: Bool = true,
        inboxPrefixes: String = "inbox",
        notePrefixes: String = "note",
        archivedTaskCount: Int = 0,
        groups: [String]? = nil,
        groupColors: [String: String]? = nil
    ) {
        self.schemaVersion = schemaVersion
        self.themeMode = themeMode
        self.themePreset = themePreset
        self.haptics = haptics
        self.versionHistory = versionHistory
        self.inboxPrefixes = inboxPrefixes
        self.notePrefixes = notePrefixes
        self.archivedTaskCount = archivedTaskCount
        self.groups = groups
        self.groupColors = groupColors
    }

    // MARK: - Keys

    enum Key {
        static let theme = "theme-mode"
        static let themePreset = "theme-preset"
        static let haptics = "haptics"
        static let versionHistory = "version-history"
        static let inbox = "inbox-prefixes"
        static let note = "note-prefixes"
        static let groups = "groups"
        static let groupColors = "group-colors"
    }

    static func read(from defaults: UserDefaults) -> SettingsBackup {
        SettingsBackup(
            themeMode: defaults.string(forKey: Key.theme) ?? "system",
            themePreset: defaults.string(forKey: Key.themePreset),
            haptics: defaults.object(forKey: Key.haptics) as? Bool ?? true,
            versionHistory: defaults.object(forKey: Key.versionHistory) as? Bool ?? true,
            inboxPrefixes: defaults.string(forKey: Key.inbox) ?? "inbox",
            notePrefixes: defaults.string(forKey: Key.note) ?? "note",
            groups: defaults.stringArray(forKey: Key.groups),
            groupColors: defaults.dictionary(forKey: Key.groupColors)?
                .compactMapValues { $0 as? String }
        )
    }

    func write(to defaults: UserDefaults) {
        defaults.set(themeMode, forKey: Key.theme)
        defaults.set(themePreset, forKey: Key.themePreset)
        defaults.set(haptics, forKey: Key.haptics)
        defaults.set(versionHistory, forKey: Key.versionHistory)
        defaults.set(inboxPrefixes, forKey: Key.inbox)
        defaults.set(notePrefixes, forKey: Key.note)
        if let groups {
            defaults.set(groups, forKey: Key.groups)
        }
        if let groupColors {
            defaults.set(groupColors, forKey: Key.groupColors)
        }
    }

    // MARK: - JSON

    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(self)
    }

    static func decode(_ data: Data) throws -> SettingsBackup {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let backup = try decoder.decode(SettingsBackup.self, from: data)
        guard backup.schemaVersion <= currentVersion else {
            throw BackupError.unsupportedVersion(backup.schemaVersion)
        }
        return backup
    }

    enum BackupError: LocalizedError {
        case unsupportedVersion(Int)

        var errorDescription: String? {
            switch self {
            case let .unsupportedVersion(version):
                return "This backup was written by a newer version (format \(version))."
            }
        }
    }
}
