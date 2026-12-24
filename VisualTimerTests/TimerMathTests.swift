import XCTest
@testable import VisualTimer

final class TimerMathTests: XCTestCase {
    func testClampDurationBounds() {
        XCTAssertEqual(TimerMath.clampDuration(-5), 1)
        XCTAssertEqual(TimerMath.clampDuration(0), 1)
        XCTAssertEqual(TimerMath.clampDuration(1), 1)
        XCTAssertEqual(TimerMath.clampDuration(65.9), 65)
        XCTAssertEqual(TimerMath.clampDuration(999_999), 24 * 3600)
        XCTAssertEqual(TimerMath.clampDuration(.nan), 1)
        XCTAssertEqual(TimerMath.clampDuration(.infinity), 1)
    }

    func testSecondPrecisionDurationAndComponents() {
        let total = TimerMath.duration(hours: 1, minutes: 2, seconds: 7)
        XCTAssertEqual(total, 3727)

        let comps = TimerMath.components(from: 3727)
        XCTAssertEqual(comps.hours, 1)
        XCTAssertEqual(comps.minutes, 2)
        XCTAssertEqual(comps.seconds, 7)

        // Ensure 1-second steps work cleanly (not 10-second steps)
        XCTAssertEqual(TimerMath.duration(hours: 0, minutes: 0, seconds: 1), 1)
        XCTAssertEqual(TimerMath.duration(hours: 0, minutes: 0, seconds: 3), 3)
        XCTAssertEqual(TimerMath.duration(hours: 0, minutes: 1, seconds: 17), 77)
    }

    func testFormatting() {
        XCTAssertEqual(TimerMath.format(0), "00:00")
        XCTAssertEqual(TimerMath.format(0.2), "00:01")
        XCTAssertEqual(TimerMath.format(59), "00:59")
        XCTAssertEqual(TimerMath.format(60), "01:00")
        XCTAssertEqual(TimerMath.format(3599), "59:59")
        XCTAssertEqual(TimerMath.format(3600), "1:00:00")
        XCTAssertEqual(TimerMath.format(3727), "1:02:07")
    }

    func testProgressClamping() {
        XCTAssertEqual(TimerMath.progress(remaining: 50, total: 100), 0.5, accuracy: 0.0001)
        XCTAssertEqual(TimerMath.progress(remaining: 150, total: 100), 1.0, accuracy: 0.0001)
        XCTAssertEqual(TimerMath.progress(remaining: -10, total: 100), 0.0, accuracy: 0.0001)
        XCTAssertEqual(TimerMath.progress(remaining: 10, total: 0), 0.0, accuracy: 0.0001)
    }

    func testRemainingTimeFromEndDate() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let future = now.addingTimeInterval(42)
        let past = now.addingTimeInterval(-10)
        XCTAssertEqual(TimerMath.remainingTime(endDate: future, now: now), 42, accuracy: 0.001)
        XCTAssertEqual(TimerMath.remainingTime(endDate: past, now: now), 0, accuracy: 0.001)
    }

    func testLiveActivityEightHourCap() {
        XCTAssertTrue(TimerMath.supportsLiveActivity(duration: 1))
        XCTAssertTrue(TimerMath.supportsLiveActivity(duration: 8 * 3600))
        XCTAssertFalse(TimerMath.supportsLiveActivity(duration: 8 * 3600 + 1))
        XCTAssertFalse(TimerMath.supportsLiveActivity(duration: 0))
    }
}
