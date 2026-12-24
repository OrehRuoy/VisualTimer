import Foundation

public enum AlarmSoundOption: String, CaseIterable, Identifiable, Codable, Sendable {
    case chime
    case bell
    case pulse
    case bright
    case warm

    public var id: String { rawValue }

    public var isPro: Bool {
        switch self {
        case .chime, .bell:
            return false
        case .pulse, .bright, .warm:
            return true
        }
    }

    public var resourceName: String { rawValue }
    public var fileExtension: String { "caf" }
    public var fileName: String { "\(rawValue).caf" }

    public var localizationKey: String {
        "sound.\(rawValue)"
    }

    public var localizedName: String {
        String(localized: String.LocalizationValue(localizationKey))
    }

    public static func resolved(id: String, isProUnlocked: Bool) -> AlarmSoundOption {
        let candidate = AlarmSoundOption(rawValue: id) ?? .chime
        if candidate.isPro && !isProUnlocked {
            return .chime
        }
        return candidate
    }
}
