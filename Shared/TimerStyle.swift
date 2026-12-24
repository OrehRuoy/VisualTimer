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
            return Color(red: 0.910, green: 0.365, blue: 0.290)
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

    public var trackColor: Color {
        accentColor.opacity(0.16)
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
