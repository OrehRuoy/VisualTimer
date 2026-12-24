import Foundation
import Combine

@MainActor
public final class SettingsStore: ObservableObject {
    public static let freeCustomPresetLimit = 3

    private enum Keys {
        static let selectedStyleID = "visualtimer.selectedStyleID"
        static let selectedSoundID = "visualtimer.selectedSoundID"
        static let soundEnabled = "visualtimer.soundEnabled"
        static let hapticsEnabled = "visualtimer.hapticsEnabled"
        static let showNumeric = "visualtimer.showNumeric"
        static let customPresets = "visualtimer.customPresets"
    }

    private let defaults: UserDefaults

    @Published public var selectedStyleID: String {
        didSet { defaults.set(selectedStyleID, forKey: Keys.selectedStyleID) }
    }

    @Published public var selectedSoundID: String {
        didSet { defaults.set(selectedSoundID, forKey: Keys.selectedSoundID) }
    }

    @Published public var soundEnabled: Bool {
        didSet { defaults.set(soundEnabled, forKey: Keys.soundEnabled) }
    }

    @Published public var hapticsEnabled: Bool {
        didSet { defaults.set(hapticsEnabled, forKey: Keys.hapticsEnabled) }
    }

    @Published public var showNumeric: Bool {
        didSet { defaults.set(showNumeric, forKey: Keys.showNumeric) }
    }

    @Published public private(set) var customPresets: [TimerPreset] {
        didSet { persistCustomPresets() }
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.selectedStyleID = defaults.string(forKey: Keys.selectedStyleID) ?? TimerStyle.coral.rawValue
        self.selectedSoundID = defaults.string(forKey: Keys.selectedSoundID) ?? AlarmSoundOption.chime.rawValue
        self.soundEnabled = defaults.object(forKey: Keys.soundEnabled) as? Bool ?? true
        self.hapticsEnabled = defaults.object(forKey: Keys.hapticsEnabled) as? Bool ?? true
        self.showNumeric = defaults.object(forKey: Keys.showNumeric) as? Bool ?? true
        self.customPresets = Self.loadCustomPresets(from: defaults)
    }

    public func resolvedStyle(isProUnlocked: Bool) -> TimerStyle {
        TimerStyle.resolved(id: selectedStyleID, isProUnlocked: isProUnlocked)
    }

    public func resolvedSound(isProUnlocked: Bool) -> AlarmSoundOption {
        AlarmSoundOption.resolved(id: selectedSoundID, isProUnlocked: isProUnlocked)
    }

    public func canAddCustomPreset(isProUnlocked: Bool) -> Bool {
        isProUnlocked || customPresets.count < Self.freeCustomPresetLimit
    }

    @discardableResult
    public func addCustomPreset(_ preset: TimerPreset, isProUnlocked: Bool) -> Bool {
        guard canAddCustomPreset(isProUnlocked: isProUnlocked) else {
            return false
        }
        var clean = preset
        clean.isBuiltIn = false
        clean.labelKey = nil
        customPresets.insert(clean, at: 0)
        return true
    }

    public func deleteCustomPreset(id: UUID) {
        customPresets.removeAll { $0.id == id }
    }

    private func persistCustomPresets() {
        if let data = try? JSONEncoder().encode(customPresets) {
            defaults.set(data, forKey: Keys.customPresets)
        }
    }

    private static func loadCustomPresets(from defaults: UserDefaults) -> [TimerPreset] {
        guard let data = defaults.data(forKey: Keys.customPresets),
              let decoded = try? JSONDecoder().decode([TimerPreset].self, from: data) else {
            return []
        }
        return decoded
    }
}
