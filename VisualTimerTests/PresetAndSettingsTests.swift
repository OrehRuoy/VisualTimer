import XCTest
@testable import VisualTimer

final class PresetAndSettingsTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "com.orehruoy.visualtimer.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    func testPresetCodableRoundTrip() throws {
        let original = TimerPreset(
            label: "Tea Steep",
            durationSeconds: 185,
            styleID: TimerStyle.teal.rawValue,
            soundID: AlarmSoundOption.bell.rawValue,
            isBuiltIn: false
        )
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(TimerPreset.self, from: data)
        XCTAssertEqual(decoded, original)
        XCTAssertEqual(decoded.formattedDuration, "03:05")
    }

    @MainActor
    func testFreeTierPresetCapAndProUnlimited() {
        let store = SettingsStore(defaults: defaults)
        for i in 1...3 {
            let added = store.addCustomPreset(
                TimerPreset(label: "Custom \(i)", durationSeconds: 60 * i),
                isProUnlocked: false
            )
            XCTAssertTrue(added)
        }
        XCTAssertFalse(store.canAddCustomPreset(isProUnlocked: false))
        let fourthFree = store.addCustomPreset(
            TimerPreset(label: "Blocked", durationSeconds: 240),
            isProUnlocked: false
        )
        XCTAssertFalse(fourthFree)
        XCTAssertEqual(store.customPresets.count, 3)

        // Pro allows unlimited custom presets
        XCTAssertTrue(store.canAddCustomPreset(isProUnlocked: true))
        let fourthPro = store.addCustomPreset(
            TimerPreset(label: "Pro Preset", durationSeconds: 300),
            isProUnlocked: true
        )
        XCTAssertTrue(fourthPro)
        XCTAssertEqual(store.customPresets.count, 4)

        // Persistence round-trip
        let reloaded = SettingsStore(defaults: defaults)
        XCTAssertEqual(reloaded.customPresets.count, 4)
    }

    func testStyleAndSoundFallbackWhenLocked() {
        XCTAssertEqual(TimerStyle.resolved(id: TimerStyle.coral.rawValue, isProUnlocked: false), .coral)
        XCTAssertEqual(TimerStyle.resolved(id: TimerStyle.teal.rawValue, isProUnlocked: false), .teal)
        XCTAssertEqual(TimerStyle.resolved(id: TimerStyle.plum.rawValue, isProUnlocked: false), .coral)
        XCTAssertEqual(TimerStyle.resolved(id: TimerStyle.plum.rawValue, isProUnlocked: true), .plum)

        XCTAssertEqual(AlarmSoundOption.resolved(id: AlarmSoundOption.bell.rawValue, isProUnlocked: false), .bell)
        XCTAssertEqual(AlarmSoundOption.resolved(id: AlarmSoundOption.warm.rawValue, isProUnlocked: false), .chime)
        XCTAssertEqual(AlarmSoundOption.resolved(id: AlarmSoundOption.warm.rawValue, isProUnlocked: true), .warm)
    }
}
