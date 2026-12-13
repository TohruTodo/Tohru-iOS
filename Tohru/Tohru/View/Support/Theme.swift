//
//  Theme.swift
//  Tohru
//
//  Appearance and spacing tokens. The palette stays the cream-and-olive one
//  from the Android build; the chrome around it is native SwiftUI.
//

import Observation
import SwiftUI
import UIKit

enum ThemeMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark
    case black

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        case .black: return "Black"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark, .black: return .dark
        }
    }

    var isPureBlack: Bool { self == .black }
}

enum Spacing {
    /// Space between summary items and between metadata groups.
    static let cluster: CGFloat = 14
    /// Space inside one group, such as a value and its label.
    static let inline: CGFloat = 3
}

enum Timing {
    /// Local reloads are instant; keep the refresh control visible long enough
    /// to read as an action.
    static let refreshMinimumDuration = Duration.milliseconds(800)
    /// The Manage grid reads as a lighter refresh than the board; hold its
    /// control a little longer so the gesture does not flash past.
    static let manageRefreshMinimumDuration = Duration.milliseconds(1500)
}

// MARK: - Palette

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

extension Color {
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

/// One complete colour set. Every token is a dynamic colour, so a palette only
/// has to be described once for both the light and the dark appearance.
struct ThemeColors {
    let canvas: Color
    let card: Color
    let cardAlt: Color
    let field: Color
    let ink: Color
    let muted: Color
    let accent: Color
    let accentSoft: Color
    let onAccent: Color
    let green: Color
    let greenSoft: Color
    let red: Color
    let divider: Color
}

private func pair(_ light: UInt32, _ dark: UInt32) -> Color {
    Color(light: light, dark: dark)
}

/// Colour themes. Cream keeps the original cream-and-olive look; the others
/// shift the canvas and accent without changing the layout or the type.
enum ThemePreset: String, CaseIterable, Identifiable {
    case cream
    case stone
    case sage
    case mist
    case lavender
    case rose

    var id: String { rawValue }

    var label: String {
        switch self {
        case .cream: return "Cream"
        case .stone: return "Stone"
        case .sage: return "Sage"
        case .mist: return "Mist"
        case .lavender: return "Lavender"
        case .rose: return "Rose"
        }
    }

    var detail: String {
        switch self {
        case .cream: return "Warm cream and olive"
        case .stone: return "Neutral gray, no yellow"
        case .sage: return "Soft garden green"
        case .mist: return "Cool blue-gray"
        case .lavender: return "Muted violet"
        case .rose: return "Dusty blush"
        }
    }

    var colors: ThemeColors {
        switch self {
        case .cream:
            return ThemeColors(
                canvas: pair(0xF7F4E4, 0x17171B),
                card: pair(0xEDEAD9, 0x232329),
                cardAlt: pair(0xE6E2D0, 0x2A2A31),
                field: pair(0xF0EDDC, 0x2C2C33),
                ink: pair(0x1C1E2C, 0xE8E8EE),
                muted: pair(0x5D5F6E, 0x9A9AA5),
                accent: pair(0x75640D, 0xE3D27A),
                accentSoft: pair(0xF2E28A, 0x6C5D18),
                onAccent: pair(0xFFFFFF, 0x1C1E2C),
                green: pair(0x2F7D5C, 0x6FC79E),
                greenSoft: pair(0xCBE8DA, 0x1F3B2E),
                red: pair(0xB3372C, 0xE9A09A),
                divider: pair(0xD3CEB8, 0x38383F)
            )
        case .stone:
            return ThemeColors(
                canvas: pair(0xF5F5F3, 0x161719),
                card: pair(0xEBEBE8, 0x202225),
                cardAlt: pair(0xE4E4E0, 0x272A2D),
                field: pair(0xEFEFEC, 0x2B2D30),
                ink: pair(0x1E1F21, 0xE7E8EA),
                muted: pair(0x60636A, 0x9A9DA3),
                accent: pair(0x4B6A63, 0x97C3B9),
                accentSoft: pair(0xCFE3DD, 0x2B4A43),
                onAccent: pair(0xFFFFFF, 0x131817),
                green: pair(0x2F7D5C, 0x6FC79E),
                greenSoft: pair(0xCBE8DA, 0x1F3B2E),
                red: pair(0xB3372C, 0xE9A09A),
                divider: pair(0xD2D2CD, 0x34373B)
            )
        case .sage:
            return ThemeColors(
                canvas: pair(0xF1F4EC, 0x151911),
                card: pair(0xE6EBDF, 0x1F241B),
                cardAlt: pair(0xDFE6D6, 0x262D21),
                field: pair(0xEBF0E4, 0x293023),
                ink: pair(0x1E241C, 0xE8EDE3),
                muted: pair(0x5B6358, 0x9BA593),
                accent: pair(0x4B6B3E, 0xA9CF8F),
                accentSoft: pair(0xD6E7C7, 0x34471F),
                onAccent: pair(0xFFFFFF, 0x141810),
                green: pair(0x2F7D5C, 0x6FC79E),
                greenSoft: pair(0xCBE8DA, 0x1F3B2E),
                red: pair(0xB3372C, 0xE9A09A),
                divider: pair(0xCDD6C2, 0x333B2B)
            )
        case .mist:
            return ThemeColors(
                canvas: pair(0xF1F4F8, 0x14171C),
                card: pair(0xE6ECF2, 0x1E2229),
                cardAlt: pair(0xDFE6ED, 0x252A32),
                field: pair(0xEBF1F6, 0x282D36),
                ink: pair(0x1B2027, 0xE5E9EF),
                muted: pair(0x57606B, 0x959DA8),
                accent: pair(0x2F5D8A, 0x8FBCE0),
                accentSoft: pair(0xD3E4F3, 0x24405A),
                onAccent: pair(0xFFFFFF, 0x12171C),
                green: pair(0x2F7D5C, 0x6FC79E),
                greenSoft: pair(0xCBE8DA, 0x1F3B2E),
                red: pair(0xB3372C, 0xE9A09A),
                divider: pair(0xCDD6E0, 0x30363E)
            )
        case .lavender:
            return ThemeColors(
                canvas: pair(0xF4F2F9, 0x17141C),
                card: pair(0xEAE6F2, 0x222029),
                cardAlt: pair(0xE2DEEB, 0x292631),
                field: pair(0xEFECF6, 0x2C2936),
                ink: pair(0x201C2A, 0xE9E5F0),
                muted: pair(0x5F5A6B, 0x9C96A8),
                accent: pair(0x5E4A86, 0xBFA6EA),
                accentSoft: pair(0xE0D5F2, 0x3E2F58),
                onAccent: pair(0xFFFFFF, 0x171320),
                green: pair(0x2F7D5C, 0x6FC79E),
                greenSoft: pair(0xCBE8DA, 0x1F3B2E),
                red: pair(0xB3372C, 0xE9A09A),
                divider: pair(0xD5CFE0, 0x363140)
            )
        case .rose:
            return ThemeColors(
                canvas: pair(0xF9F1F1, 0x1B1416),
                card: pair(0xF1E4E4, 0x262022),
                cardAlt: pair(0xEBDCDB, 0x2E2629),
                field: pair(0xF5EAEA, 0x322A2C),
                ink: pair(0x271B1D, 0xEFE5E7),
                muted: pair(0x6B5A5D, 0xA79A9D),
                accent: pair(0x8A3B4A, 0xE4A3AE),
                accentSoft: pair(0xF2D2D8, 0x57303A),
                onAccent: pair(0xFFFFFF, 0x1B1214),
                green: pair(0x2F7D5C, 0x6FC79E),
                greenSoft: pair(0xCBE8DA, 0x1F3B2E),
                red: pair(0xB3372C, 0xE9A09A),
                divider: pair(0xDCCBCC, 0x3C3336)
            )
        }
    }
}

/// Holds the selected palette. A single shared instance keeps the `Palette`
/// tokens readable from any view while still participating in Observation, so
/// every screen repaints the moment the theme changes.
@MainActor
@Observable
final class ThemeStore {
    static let shared = ThemeStore()
    static let storageKey = "theme-preset"

    private let defaults: UserDefaults

    var preset: ThemePreset {
        didSet {
            guard preset != oldValue else { return }
            defaults.set(preset.rawValue, forKey: Self.storageKey)
        }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let raw = defaults.string(forKey: Self.storageKey) ?? ThemePreset.cream.rawValue
        preset = ThemePreset(rawValue: raw) ?? .cream
    }
}

/// The active colour tokens. Colours adapt to the system or forced appearance;
/// the black theme keeps the dark values. Reads go through `ThemeStore`, so
/// changing the preset updates the whole app.
@MainActor
enum Palette {
    private static var colors: ThemeColors { ThemeStore.shared.preset.colors }

    static var canvas: Color { colors.canvas }
    static var card: Color { colors.card }
    static var cardAlt: Color { colors.cardAlt }
    static var field: Color { colors.field }
    static var ink: Color { colors.ink }
    static var muted: Color { colors.muted }
    static var accent: Color { colors.accent }
    static var accentSoft: Color { colors.accentSoft }
    static var onAccent: Color { colors.onAccent }
    static var green: Color { colors.green }
    static var greenSoft: Color { colors.greenSoft }
    static var red: Color { colors.red }
    static var divider: Color { colors.divider }

    /// The colour a user picked for a group, with a light and a dark value.
    static func swatch(_ color: GroupColor) -> Color {
        switch color {
        case .red: return red
        case .orange: return Color(light: 0xA85A1E, dark: 0xE7B183)
        case .gold: return Color(light: 0x7A640F, dark: 0xE3D27A)
        case .green: return green
        case .blue: return Color(light: 0x2F5D8A, dark: 0x8FBCE0)
        case .purple: return Color(light: 0x6B4A86, dark: 0xC3A6E0)
        }
    }

    /// Stable, low-saturation colours for group names. A user-picked colour
    /// wins; without one the demo names keep the exact red and green from the
    /// Android screenshots, and other names hash into the remaining slots so
    /// they stay consistent between launches.
    static func group(_ name: String, isDone: Bool = false, color: GroupColor? = nil) -> Color {
        if isDone { return muted }
        if let color { return swatch(color) }
        switch name.lowercased() {
        case "work", "travel": return swatch(.red)
        case "meeting", "meetings", "launch", "design", "packing": return swatch(.green)
        case "inbox", "ungrouped", "untagged": return ink
        default: break
        }
        let options: [Color] = [
            swatch(.red),
            swatch(.green),
            accent,
            swatch(.blue),
            swatch(.purple),
            swatch(.orange)
        ]
        let scalar = name.unicodeScalars.reduce(0) { ($0 + Int($1.value)) % 997 }
        return options[scalar % options.count]
    }
}

/// Background that becomes pure black in the black theme and cream otherwise.
struct TohruBackground: View {
    @AppStorage("theme-mode") private var themeRaw = ThemeMode.system.rawValue

    var body: some View {
        Group {
            if ThemeMode(rawValue: themeRaw)?.isPureBlack == true {
                Color.black
            } else {
                Palette.canvas
            }
        }
        .ignoresSafeArea()
    }
}

/// A small live preview of one palette, used by Settings.
struct ThemeSwatch: View {
    let preset: ThemePreset
    let isSelected: Bool

    private var colors: ThemeColors { preset.colors }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(colors.canvas)

                VStack(alignment: .leading, spacing: 6) {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(colors.card)
                        .frame(height: 26)
                        .overlay(alignment: .leading) {
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(colors.accent)
                                    .frame(width: 7, height: 7)
                                Capsule()
                                    .fill(colors.ink)
                                    .frame(width: 30, height: 4)
                            }
                            .padding(.horizontal, 7)
                        }

                    HStack(spacing: 5) {
                        Capsule()
                            .fill(colors.muted)
                            .frame(width: 42, height: 4)
                        Capsule()
                            .fill(colors.accent)
                            .frame(width: 18, height: 4)
                    }
                    .padding(.leading, 2)
                }
                .padding(8)
            }
            .frame(height: 62)
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(
                        isSelected ? colors.accent : Palette.divider.opacity(0.6),
                        lineWidth: isSelected ? 2 : 1
                    )
            }

            HStack(spacing: 5) {
                Text(preset.label)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(colors.ink)
                Spacer(minLength: 0)
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.footnote)
                        .foregroundStyle(colors.accent)
                }
            }

            Text(preset.detail)
                .font(.caption)
                .foregroundStyle(colors.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(9)
        .background(colors.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(isSelected ? colors.accent : colors.divider.opacity(0.7), lineWidth: isSelected ? 2 : 1)
        }
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(preset.label): \(preset.detail)"))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

extension View {
    /// Rounded card surface used by the board, manage grid and Git panel.
    func tohruCard(cornerRadius: CGFloat = 20) -> some View {
        padding(16)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: cornerRadius))
    }

    /// The cream navigation bar used by every screen. The colour applies once
    /// content scrolls under the bar; at rest it stays clear so the large title
    /// sits on the canvas and collapses natively.
    func tohruNavigationBar() -> some View {
        toolbarBackground(Palette.canvas, for: .navigationBar)
    }

    /// The cream tab bar used by the two root screens.
    func tohruTabBar() -> some View {
        toolbarBackground(Palette.canvas, for: .tabBar)
            .toolbarBackground(.visible, for: .tabBar)
    }
}

enum Haptics {
    /// Mirrors the Settings toggle. SwiftUI's sensory feedback checks it before
    /// every pulse, so changing the setting applies immediately.
    static var isEnabled: Bool {
        UserDefaults.standard.object(forKey: "haptics") as? Bool ?? true
    }
}

extension View {
    /// SwiftUI sensory feedback that honours the Settings haptics toggle.
    func tohruFeedback<T: Equatable>(
        _ feedback: SensoryFeedback,
        trigger: T
    ) -> some View {
        sensoryFeedback(feedback, trigger: trigger) { _, _ in Haptics.isEnabled }
    }
}
