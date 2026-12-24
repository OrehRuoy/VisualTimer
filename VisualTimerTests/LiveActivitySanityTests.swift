import XCTest
import ActivityKit
@testable import VisualTimer

final class LiveActivitySanityTests: XCTestCase {
    @MainActor
    func testLiveActivityControllerLifecycleDoesNotCrashOnSimulator() async {
        let controller = LiveActivityController()
        let endDate = Date().addingTimeInterval(60)

        let started = await controller.start(
            endDate: endDate,
            totalDuration: 60,
            label: "Sanity Timer",
            styleID: TimerStyle.coral.rawValue,
            showNumeric: true
        )

        // Whether ActivityKit is enabled or unavailable on headless Simulator, update/end must never crash.
        await controller.update(
            endDate: endDate,
            totalDuration: 60,
            isPaused: true,
            remainingWhenPaused: 45,
            label: "Sanity Timer",
            styleID: TimerStyle.coral.rawValue,
            showNumeric: true
        )

        await controller.update(
            endDate: Date().addingTimeInterval(45),
            totalDuration: 60,
            isPaused: false,
            remainingWhenPaused: 45,
            label: "Sanity Timer",
            styleID: TimerStyle.teal.rawValue,
            showNumeric: false
        )

        await controller.end()

        if !ActivityAuthorizationInfo().areActivitiesEnabled {
            XCTAssertFalse(started)
        }
    }

    @MainActor
    func testLiveActivityControllerRejectsDurationOverEightHours() async {
        let controller = LiveActivityController()
        let started = await controller.start(
            endDate: Date().addingTimeInterval(9 * 3600),
            totalDuration: 9 * 3600,
            label: "Over 8h",
            styleID: TimerStyle.coral.rawValue,
            showNumeric: true
        )
        XCTAssertFalse(started, "Live Activity must not start for durations over 8 hours")
    }

    func testTimerActivityAttributesContentStateCodableRoundTrip() throws {
        let attributes = TimerActivityAttributes(timerID: UUID())
        let state = TimerActivityAttributes.ContentState(
            endDate: Date(timeIntervalSince1970: 1_800_000_000),
            totalDuration: 900,
            isPaused: false,
            remainingWhenPaused: 900,
            label: "Sprint",
            styleID: TimerStyle.teal.rawValue,
            showNumeric: true
        )

        let attrData = try JSONEncoder().encode(attributes)
        let decodedAttr = try JSONDecoder().decode(TimerActivityAttributes.self, from: attrData)
        XCTAssertEqual(decodedAttr.timerID, attributes.timerID)

        let stateData = try JSONEncoder().encode(state)
        let decodedState = try JSONDecoder().decode(TimerActivityAttributes.ContentState.self, from: stateData)
        XCTAssertEqual(decodedState, state)
    }
}
