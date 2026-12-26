import SwiftUI

public enum TimerStyle: String, CaseIterable, Identifiable, Codable, Sendable {
    case coral
    case teal
    case slate
    case sage
    case amber
    case plum

    public var id: String { rawValue }

    public var isPro: Bool {
        switch self {
        case .coral, .teal:
            return false
        case .slate, .sage, .amber, .plum:
            return true
        }
    }

    public var localizationKey: String {
        "style.\(rawValue)"
    }

    public var localizedName: String {
        String(localized: String.LocalizationValue(localizationKey))
    }

    public var accentColor: Color {
        switch self {
        case .coral:
            return Color(red: 0.886, green: 0.333, blue: 0.247) // #E2553F
        case .teal:
            return Color(red: 0.098, green: 0.569, blue: 0.553)
        case .slate:
            return Color(red: 0.267, green: 0.384, blue: 0.525)
        case .sage:
            return Color(red: 0.345, green: 0.553, blue: 0.416)
        case .amber:
            return Color(red: 0.851, green: 0.541, blue: 0.145)
        case .plum:
            return Color(red: 0.514, green: 0.298, blue: 0.576)
        }
    }

    public var wedgeHighlightColor: Color {
        switch self {
        case .coral:
            return Color(red: 0.941, green: 0.439, blue: 0.361) // #F0705C
        case .teal:
            return Color(red: 0.165, green: 0.663, blue: 0.643)
        case .slate:
            return Color(red: 0.349, green: 0.475, blue: 0.624)
        case .sage:
            return Color(red: 0.427, green: 0.643, blue: 0.502)
        case .amber:
            return Color(red: 0.918, green: 0.631, blue: 0.235)
        case .plum:
            return Color(red: 0.612, green: 0.384, blue: 0.675)
        }
    }

    public var wedgeDeepColor: Color {
        switch self {
        case .coral:
            return Color(red: 0.871, green: 0.314, blue: 0.239) // #DE503D
        case .teal:
            return Color(red: 0.075, green: 0.490, blue: 0.475)
        case .slate:
            return Color(red: 0.220, green: 0.325, blue: 0.455)
        case .sage:
            return Color(red: 0.286, green: 0.478, blue: 0.353)
        case .amber:
            return Color(red: 0.784, green: 0.471, blue: 0.106)
        case .plum:
            return Color(red: 0.443, green: 0.243, blue: 0.506)
        }
    }

    public var trackColor: Color {
        accentColor.opacity(0.14)
    }

    public var softSurfaceColor: Color {
        accentColor.opacity(0.10)
    }

    public static func resolved(id: String, isProUnlocked: Bool) -> TimerStyle {
        let candidate = TimerStyle(rawValue: id) ?? .coral
        if candidate.isPro && !isProUnlocked {
            return .coral
        }
        return candidate
    }
}
