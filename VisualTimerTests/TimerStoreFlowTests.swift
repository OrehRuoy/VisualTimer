import XCTest
@testable import VisualTimer

final class TimerStoreFlowTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "com.orehruoy.visualtimer.flowtests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    @MainActor
    private func makeSilentTimerStore() -> TimerStore {
        let settings = SettingsStore(defaults: defaults)
        settings.soundEnabled = false
        settings.hapticsEnabled = false
        let storeKit = StoreKitManager()
        let scheduler = AlertScheduler(
            notificationClient: TestNotificationClient(status: .denied, grantOnRequest: false),
            alarmKitClient: TestAlarmKitClient(supported: true, status: .denied, grantOnRequest: false)
        )
        return TimerStore(
            settingsStore: settings,
            storeKitManager: storeKit,
            alertScheduler: scheduler
        )
    }

    @MainActor
    func testStartPauseResumeResetStopLifecycle() async throws {
        let store = makeSilentTimerStore()
        XCTAssertEqual(store.phase, .idle)
        XCTAssertFalse(store.isSessionActive)

        // Start 10s timer
        store.start(duration: 10, label: "  Focus Sprint  ")
        XCTAssertEqual(store.phase, .running)
        XCTAssertTrue(store.isSessionActive)
        XCTAssertEqual(store.activeLabel, "Focus Sprint")

        try await Task.sleep(nanoseconds: 1_200_000_000)
        let afterTick = store.currentRemaining()
        XCTAssertLessThan(afterTick, 9.5, "Countdown should decrease while running")
        // Lower bound is loose on purpose: a loaded CI runner can stretch the 1.2s sleep by several seconds.
        XCTAssertGreaterThan(afterTick, 0.5, "Countdown should still be running after the short wait")

        // Pause freezes remaining time
        store.pause()
        XCTAssertEqual(store.phase, .paused)
        let pausedRemaining = store.currentRemaining()
        try await Task.sleep(nanoseconds: 1_000_000_000)
        XCTAssertEqual(store.currentRemaining(), pausedRemaining, accuracy: 0.01, "Paused timer must not advance")

        // Resume continues counting down
        store.resume()
        XCTAssertEqual(store.phase, .running)
        try await Task.sleep(nanoseconds: 1_200_000_000)
        XCTAssertLessThan(store.currentRemaining(), pausedRemaining - 0.5, "Resumed timer should continue counting down")

        // Reset restores initial duration
        store.reset()
        XCTAssertEqual(store.phase, .running)
        XCTAssertGreaterThan(store.currentRemaining(), 8.5, "Reset should restore initial 10s duration")

        // Stop returns to idle cleanly
        store.stop()
        XCTAssertEqual(store.phase, .idle)
        XCTAssertFalse(store.isSessionActive)
        XCTAssertEqual(store.activeAlertMode, .none)
    }

    @MainActor
    func testTimerCompletionReachesFinishedAndResetsCleanly() async throws {
        let store = makeSilentTimerStore()
        store.settingsStore.soundEnabled = true
        store.start(duration: 2, label: "Quick Finish")
        XCTAssertEqual(store.phase, .running)

        let deadline = Date().addingTimeInterval(5.0)
        while store.phase != .finished && Date() < deadline {
            try await Task.sleep(nanoseconds: 100_000_000)
        }

        XCTAssertEqual(store.phase, .finished, "Timer should transition to .finished after duration elapses")
        XCTAssertEqual(store.currentRemaining(), 0, accuracy: 0.001)

        // Stopping from finished returns cleanly to idle
        store.stop()
        XCTAssertEqual(store.phase, .idle)
        XCTAssertFalse(store.isSessionActive)
    }

    @MainActor
    func testOverEightHourLiveActivityCapFlag() {
        let store = makeSilentTimerStore()
        store.start(duration: 9 * 3600, label: "Long Session")
        XCTAssertTrue(store.liveActivityCappedOverEightHours)
        store.stop()
        XCTAssertFalse(store.liveActivityCappedOverEightHours)

        store.start(duration: 3600, label: "Normal Session")
        XCTAssertFalse(store.liveActivityCappedOverEightHours)
        store.stop()
    }
}
