//
//  GroupColor.swift
//  Tohru
//
//  The colour choices a filing group can carry. The raw values are what gets
//  stored; the actual light and dark colours live in the theme.
//

import Foundation

/// The colour choices a filing group can carry.
enum GroupColor: String, CaseIterable, Identifiable, Codable {
    case red
    case orange
    case gold
    case green
    case blue
    case purple

    var id: String { rawValue }

    var label: String {
        switch self {
        case .red: return "Red"
        case .orange: return "Orange"
        case .gold: return "Gold"
        case .green: return "Green"
        case .blue: return "Blue"
        case .purple: return "Purple"
        }
    }
}
