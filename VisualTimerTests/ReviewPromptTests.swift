import XCTest
@testable import VisualTimer

final class ReviewPromptTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    override func setUp() {
        super.setUp()
        suiteName = "com.orehruoy.visualtimer.reviewtests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    func testNeverRequestsDuringFirstSession() {
        let eligibility = ReviewPromptEligibility(defaults: defaults)
        eligibility.recordSession()
        for _ in 0..<5 {
            eligibility.recordCompletion(now: now)
            XCTAssertFalse(eligibility.requestReviewIfEligible(
                isTimerFinished: true,
                now: now,
                request: {
                    XCTFail("Review requested during the first session")
                    return true
                }
            ))
        }
    }

    func testRequestsAfterThirdCompletionInLaterSessionOnlyWhenFinished() {
        let eligibility = ReviewPromptEligibility(defaults: defaults)
        eligibility.recordSession()
        eligibility.recordCompletion(now: now)
        eligibility.recordSession()
        eligibility.recordCompletion(now: now)

        var requests = 0
        XCTAssertFalse(eligibility.requestReviewIfEligible(isTimerFinished: true, now: now) {
            requests += 1
            return true
        })

        eligibility.recordCompletion(now: now)
        XCTAssertFalse(eligibility.requestReviewIfEligible(isTimerFinished: false, now: now) {
            requests += 1
            return true
        })
        XCTAssertEqual(requests, 0)

        XCTAssertTrue(eligibility.requestReviewIfEligible(isTimerFinished: true, now: now) {
            requests += 1
            return true
        })
        XCTAssertEqual(requests, 1)
    }

    func testUnavailablePresentationDoesNotConsumeRequest() {
        let eligibility = ReviewPromptEligibility(defaults: defaults)
        eligibility.recordSession()
        eligibility.recordSession()
        for _ in 0..<3 {
            eligibility.recordCompletion(now: now)
        }

        XCTAssertFalse(eligibility.requestReviewIfEligible(isTimerFinished: true, now: now) {
            false
        })
        XCTAssertTrue(eligibility.isEligible(isTimerFinished: true, now: now))
        XCTAssertEqual(eligibility.completedTimers, 3)
    }

    func testCooldownPersistsAndRequiresThreeNewCompletions() {
        let eligibility = ReviewPromptEligibility(defaults: defaults)
        eligibility.recordSession()
        eligibility.recordSession()
        for _ in 0..<3 {
            eligibility.recordCompletion(now: now)
        }
        XCTAssertTrue(eligibility.requestReviewIfEligible(isTimerFinished: true, now: now) {
            true
        })

        let reloaded = ReviewPromptEligibility(defaults: UserDefaults(suiteName: suiteName)!)
        reloaded.recordSession()
        XCTAssertEqual(reloaded.sessionCount, 3)

        let duringCooldown = now.addingTimeInterval(ReviewPromptEligibility.cooldown - 1)
        for _ in 0..<4 {
            reloaded.recordCompletion(now: duringCooldown)
            XCTAssertFalse(reloaded.isEligible(isTimerFinished: true, now: duringCooldown))
        }
        XCTAssertFalse(reloaded.isEligible(
            isTimerFinished: true,
            now: now.addingTimeInterval(-3600)
        ))

        let afterCooldown = now.addingTimeInterval(ReviewPromptEligibility.cooldown)
        for _ in 0..<2 {
            reloaded.recordCompletion(now: afterCooldown)
            XCTAssertFalse(reloaded.isEligible(isTimerFinished: true, now: afterCooldown))
        }
        reloaded.recordCompletion(now: afterCooldown)
        XCTAssertTrue(reloaded.isEligible(isTimerFinished: true, now: afterCooldown))
    }

    @MainActor
    func testTimerLifecycleRequestsOnlyAfterNaturalCompletion() async throws {
        let eligibility = ReviewPromptEligibility(defaults: defaults)
        eligibility.recordSession()
        eligibility.recordSession()

        var requests = 0
        let prompter = ReviewPrompter(eligibility: eligibility, presentReview: {
            requests += 1
            return true
        })
        let settings = SettingsStore(defaults: defaults)
        settings.soundEnabled = false
        settings.hapticsEnabled = false
        let scheduler = AlertScheduler(
            notificationClient: TestNotificationClient(status: .denied, grantOnRequest: false),
            alarmKitClient: TestAlarmKitClient(supported: true, status: .denied, grantOnRequest: false)
        )
        let store = TimerStore(
            settingsStore: settings,
            storeKitManager: StoreKitManager(),
            alertScheduler: scheduler,
            reviewPrompter: prompter
        )

        store.start(duration: 10, label: "Cancelled")
        store.reset()
        store.pause()
        store.resume()
        store.stop()
        XCTAssertEqual(eligibility.completedTimers, 0)

        for index in 1...2 {
            store.start(duration: 1, label: "Completed \(index)")
            await waitForFinished(store)
            XCTAssertEqual(store.phase, .finished)
            XCTAssertEqual(eligibility.completedTimers, index)
        }

        // A third timer that finishes in the background waits until the app is active.
        store.start(duration: 1, label: "Third")
        store.reviewSessionDidEnterBackground()
        await waitForFinished(store)
        XCTAssertEqual(store.phase, .finished)
        XCTAssertEqual(eligibility.completedTimers, 3)
        try await Task.sleep(nanoseconds: 800_000_000)
        XCTAssertEqual(requests, 0)

        store.handleSceneDidBecomeActive()
        try await Task.sleep(nanoseconds: 900_000_000)
        XCTAssertEqual(eligibility.sessionCount, 3)
        XCTAssertEqual(requests, 1)

        store.handleSceneDidBecomeActive()
        store.stop()
        try await Task.sleep(nanoseconds: 700_000_000)
        XCTAssertEqual(requests, 1)
        XCTAssertEqual(eligibility.sessionCount, 3)
    }

    @MainActor
    func testStartingAnotherTimerCancelsPendingReview() async throws {
        let eligibility = ReviewPromptEligibility(defaults: defaults)
        eligibility.recordSession()
        eligibility.recordSession()
        eligibility.recordCompletion()
        eligibility.recordCompletion()

        var requests = 0
        let prompter = ReviewPrompter(eligibility: eligibility, presentReview: {
            requests += 1
            return true
        })
        let settings = SettingsStore(defaults: defaults)
        settings.soundEnabled = false
        settings.hapticsEnabled = false
        let store = TimerStore(
            settingsStore: settings,
            storeKitManager: StoreKitManager(),
            alertScheduler: AlertScheduler(
                notificationClient: TestNotificationClient(status: .denied, grantOnRequest: false),
                alarmKitClient: TestAlarmKitClient(supported: true, status: .denied, grantOnRequest: false)
            ),
            reviewPrompter: prompter
        )

        // Finish in the background so the pending request cannot race with the reset.
        store.start(duration: 1, label: "Third")
        store.reviewSessionDidEnterBackground()
        await waitForFinished(store)
        XCTAssertEqual(store.phase, .finished)
        store.reset()
        store.handleSceneDidBecomeActive()
        try await Task.sleep(nanoseconds: 800_000_000)
        XCTAssertEqual(store.phase, .running)
        XCTAssertEqual(requests, 0)
        store.stop()
    }

    @MainActor
    private func waitForFinished(_ store: TimerStore) async {
        let deadline = Date().addingTimeInterval(5)
        while store.phase != .finished && Date() < deadline {
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
    }
}
