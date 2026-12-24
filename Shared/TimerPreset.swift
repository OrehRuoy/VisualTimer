import Foundation

public struct TimerPreset: Codable, Identifiable, Equatable, Hashable, Sendable {
    public let id: UUID
    public var label: String
    public var labelKey: String?
    public var durationSeconds: Int
    public var styleID: String
    public var soundID: String
    public var isBuiltIn: Bool

    public init(
        id: UUID = UUID(),
        label: String,
        labelKey: String? = nil,
        durationSeconds: Int,
        styleID: String = TimerStyle.coral.rawValue,
        soundID: String = AlarmSoundOption.chime.rawValue,
        isBuiltIn: Bool = false
    ) {
        self.id = id
        self.label = label
        self.labelKey = labelKey
        self.durationSeconds = Int(TimerMath.clampDuration(TimeInterval(durationSeconds)))
        self.styleID = styleID
        self.soundID = soundID
        self.isBuiltIn = isBuiltIn
    }

    public var displayLabel: String {
        if let key = labelKey, !key.isEmpty {
            return String(localized: String.LocalizationValue(key))
        }
        return label
    }

    public var formattedDuration: String {
        TimerMath.format(TimeInterval(durationSeconds))
    }

    public static let starterPresets: [TimerPreset] = [
        TimerPreset(
            id: UUID(uuidString: "11111111-1111-1111-1111-111111111101")!,
            label: "Focus",
            labelKey: "preset.starter.focus",
            durationSeconds: 5 * 60,
            styleID: TimerStyle.coral.rawValue,
            soundID: AlarmSoundOption.chime.rawValue,
            isBuiltIn: true
        ),
        TimerPreset(
            id: UUID(uuidString: "11111111-1111-1111-1111-111111111102")!,
            label: "Sprint",
            labelKey: "preset.starter.sprint",
            durationSeconds: 15 * 60,
            styleID: TimerStyle.teal.rawValue,
            soundID: AlarmSoundOption.bell.rawValue,
            isBuiltIn: true
        ),
        TimerPreset(
            id: UUID(uuidString: "11111111-1111-1111-1111-111111111103")!,
            label: "Deep Work",
            labelKey: "preset.starter.deep_work",
            durationSeconds: 25 * 60,
            styleID: TimerStyle.coral.rawValue,
            soundID: AlarmSoundOption.chime.rawValue,
            isBuiltIn: true
        )
    ]
}
