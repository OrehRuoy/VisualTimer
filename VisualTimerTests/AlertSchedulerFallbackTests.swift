import XCTest
import UserNotifications
@testable import VisualTimer

final class TestNotificationClient: AlertNotificationClient, @unchecked Sendable {
    private let lock = NSLock()
    private var status: NotificationPermissionStatus
    private let grantOnRequest: Bool
    private(set) var addedRequests: [UNNotificationRequest] = []
    private(set) var removedPendingIDs: [[String]] = []
    private(set) var removedDeliveredIDs: [[String]] = []

    init(status: NotificationPermissionStatus, grantOnRequest: Bool) {
        self.status = status
        self.grantOnRequest = grantOnRequest
    }

    func notificationPermissionStatus() async -> NotificationPermissionStatus {
        lock.withLock { status }
    }

    func requestNotificationPermission() async -> Bool {
        lock.withLock {
            status = grantOnRequest ? .authorized : .denied
            return grantOnRequest
        }
    }

    func addNotificationRequest(_ request: UNNotificationRequest) async throws {
        lock.withLock {
            addedRequests.append(request)
        }
    }

    func removePendingRequests(withIdentifiers identifiers: [String]) {
        lock.withLock {
            removedPendingIDs.append(identifiers)
        }
    }

    func removeDeliveredNotifications(withIdentifiers identifiers: [String]) {
        lock.withLock {
            removedDeliveredIDs.append(identifiers)
        }
    }
}

final class TestAlarmKitClient: AlarmKitClient, @unchecked Sendable {
    private let lock = NSLock()
    let isSupportedOnDevice: Bool
    private var status: AlarmKitPermissionStatus
    private let grantOnRequest: Bool
    private(set) var scheduledCount = 0

    init(supported: Bool, status: AlarmKitPermissionStatus, grantOnRequest: Bool) {
        self.isSupportedOnDevice = supported
        self.status = status
        self.grantOnRequest = grantOnRequest
    }

    func currentAuthorizationStatus() -> AlarmKitPermissionStatus {
        lock.withLock { status }
    }

    func requestAuthorization() async -> Bool {
        lock.withLock {
            status = grantOnRequest ? .authorized : .denied
            return grantOnRequest
        }
    }

    func scheduleTimer(
        id: UUID,
        duration: TimeInterval,
        label: String,
        style: TimerStyle,
        sound: AlarmSoundOption,
        soundEnabled: Bool
    ) async -> Bool {
        lock.withLock {
            guard status == .authorized else { return false }
            scheduledCount += 1
            return true
        }
    }

    func pause(id: UUID) -> Bool { false }
    func resume(id: UUID) -> Bool { false }
    func cancel(id: UUID) {}
    func stop(id: UUID) {}
}

final class AlertSchedulerFallbackTests: XCTestCase {
    @MainActor
    func testAlarmKitDeniedFallsBackToLocalNotification() async {
        let notifClient = TestNotificationClient(status: .authorized, grantOnRequest: true)
        let alarmClient = TestAlarmKitClient(supported: true, status: .denied, grantOnRequest: false)
        let scheduler = AlertScheduler(notificationClient: notifClient, alarmKitClient: alarmClient)

        let mode = await scheduler.scheduleCountdown(
            duration: 30,
            label: "Tea Steep",
            style: .coral,
            sound: .chime,
            soundEnabled: true
        )

        XCTAssertEqual(mode, .localNotification)
        XCTAssertEqual(scheduler.alarmKitStatus, .denied)
        XCTAssertEqual(scheduler.notificationStatus, .authorized)
        XCTAssertEqual(notifClient.addedRequests.count, 1)
        XCTAssertEqual(notifClient.addedRequests.first?.content.interruptionLevel, .timeSensitive)
        let title = notifClient.addedRequests.first?.content.title ?? ""
        XCTAssertFalse(title.isEmpty)
        XCTAssertNotEqual(title, "alert.times_up")
        XCTAssertFalse(title.contains("alert."))
        XCTAssertEqual(notifClient.addedRequests.first?.content.body, "Tea Steep")
        XCTAssertNotNil(notifClient.addedRequests.first?.content.sound)
    }

    @MainActor
    func testBothPermissionsDeniedFallsBackToSilentOnlyWithoutCrash() async throws {
        let notifClient = TestNotificationClient(status: .denied, grantOnRequest: false)
        let alarmClient = TestAlarmKitClient(supported: true, status: .denied, grantOnRequest: false)
        let scheduler = AlertScheduler(notificationClient: notifClient, alarmKitClient: alarmClient)

        let mode = await scheduler.scheduleCountdown(
            duration: 15,
            label: "Silent Check",
            style: .teal,
            sound: .bell,
            soundEnabled: true
        )

        XCTAssertEqual(mode, .silentOnly)
        XCTAssertTrue(notifClient.addedRequests.isEmpty)

        // Verify TimerStore reflects .silentOnly so RunningView renders user-facing guidance
        let suiteName = "com.orehruoy.visualtimer.alerttests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = TimerStore(
            settingsStore: SettingsStore(defaults: defaults),
            storeKitManager: StoreKitManager(),
            alertScheduler: scheduler
        )
        store.start(duration: 10, label: "No Perms")
        try await Task.sleep(nanoseconds: 300_000_000)
        XCTAssertEqual(store.activeAlertMode, .silentOnly)
        store.stop()
    }

    @MainActor
    func testAlarmKitRequestDeniedFallsBackToNotificationPromptAndSchedules() async {
        let notifClient = TestNotificationClient(status: .notDetermined, grantOnRequest: true)
        let alarmClient = TestAlarmKitClient(supported: true, status: .notDetermined, grantOnRequest: false)
        let scheduler = AlertScheduler(notificationClient: notifClient, alarmKitClient: alarmClient)

        let mode = await scheduler.scheduleCountdown(
            duration: 20,
            label: "Fallback Prompt",
            style: .coral,
            sound: .bell,
            soundEnabled: false
        )

        XCTAssertEqual(mode, .localNotification)
        XCTAssertEqual(scheduler.alarmKitStatus, .denied)
        XCTAssertEqual(scheduler.notificationStatus, .authorized)
        XCTAssertEqual(notifClient.addedRequests.count, 1)
        XCTAssertNil(notifClient.addedRequests.first?.content.sound)
    }

    @MainActor
    func testPauseResumeCancelInFallbackMode() async {
        let notifClient = TestNotificationClient(status: .authorized, grantOnRequest: true)
        let alarmClient = TestAlarmKitClient(supported: true, status: .denied, grantOnRequest: false)
        let scheduler = AlertScheduler(notificationClient: notifClient, alarmKitClient: alarmClient)

        _ = await scheduler.scheduleCountdown(duration: 45, label: "Pause Test", style: .coral, sound: .chime, soundEnabled: true)
        await scheduler.pauseCountdown()
        XCTAssertGreaterThanOrEqual(notifClient.removedPendingIDs.count, 2)

        let resumedMode = await scheduler.resumeCountdown(remainingDuration: 30, label: "Pause Test", style: .coral, sound: .chime, soundEnabled: true)
        XCTAssertEqual(resumedMode, .localNotification)
        XCTAssertEqual(notifClient.addedRequests.count, 2)

        await scheduler.cancelAll()
        await scheduler.stopRingingAlarm()
        XCTAssertGreaterThanOrEqual(notifClient.removedDeliveredIDs.count, 2)
    }

    @MainActor
    func testLiveSimulatorAlertSchedulerDoesNotCrash() async {
        let scheduler = AlertScheduler()
        await scheduler.refreshAuthorizationStatuses()
        await scheduler.pauseCountdown()
        await scheduler.cancelAll()
        await scheduler.stopRingingAlarm()
        XCTAssertTrue(AlertScheduler.isAlarmKitCompiledIn)
    }
}
