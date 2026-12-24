import Foundation
import SwiftUI
import Combine
import UserNotifications
import ActivityKit
#if canImport(AlarmKit)
import AlarmKit
#endif

public enum AlarmKitPermissionStatus: Equatable, Sendable {
    case unavailable
    case notDetermined
    case authorized
    case denied
}

public enum NotificationPermissionStatus: Equatable, Sendable {
    case notDetermined
    case authorized
    case denied
}

public enum ActiveAlertMode: Equatable, Sendable {
    case none
    case alarmKit
    case localNotification
    case silentOnly
}

public protocol AlertNotificationClient: Sendable {
    func notificationPermissionStatus() async -> NotificationPermissionStatus
    func requestNotificationPermission() async -> Bool
    func addNotificationRequest(_ request: UNNotificationRequest) async throws
    func removePendingRequests(withIdentifiers identifiers: [String])
    func removeDeliveredNotifications(withIdentifiers identifiers: [String])
}

public struct LiveAlertNotificationClient: AlertNotificationClient {
    public init() {}

    public func notificationPermissionStatus() async -> NotificationPermissionStatus {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return .authorized
        case .denied:
            return .denied
        case .notDetermined:
            return .notDetermined
        @unknown default:
            return .denied
        }
    }

    public func requestNotificationPermission() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        } catch {
            return false
        }
    }

    public func addNotificationRequest(_ request: UNNotificationRequest) async throws {
        try await UNUserNotificationCenter.current().add(request)
    }

    public func removePendingRequests(withIdentifiers identifiers: [String]) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    public func removeDeliveredNotifications(withIdentifiers identifiers: [String]) {
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: identifiers)
    }
}

public protocol AlarmKitClient: Sendable {
    var isSupportedOnDevice: Bool { get }
    func currentAuthorizationStatus() -> AlarmKitPermissionStatus
    func requestAuthorization() async -> Bool
    func scheduleTimer(
        id: UUID,
        duration: TimeInterval,
        label: String,
        style: TimerStyle,
        sound: AlarmSoundOption,
        soundEnabled: Bool
    ) async -> Bool
    func pause(id: UUID) -> Bool
    func resume(id: UUID) -> Bool
    func cancel(id: UUID)
    func stop(id: UUID)
}

public struct LiveAlarmKitClient: AlarmKitClient {
    public init() {}

    public var isSupportedOnDevice: Bool {
        #if canImport(AlarmKit)
        if #available(iOS 26, *) {
            return true
        }
        #endif
        return false
    }

    public func currentAuthorizationStatus() -> AlarmKitPermissionStatus {
        #if canImport(AlarmKit)
        if #available(iOS 26, *) {
            switch AlarmManager.shared.authorizationState {
            case .notDetermined:
                return .notDetermined
            case .authorized:
                return .authorized
            case .denied:
                return .denied
            @unknown default:
                return .denied
            }
        }
        #endif
        return .unavailable
    }

    public func requestAuthorization() async -> Bool {
        #if canImport(AlarmKit)
        if #available(iOS 26, *) {
            do {
                let state = try await AlarmManager.shared.requestAuthorization()
                return state == .authorized
            } catch {
                return false
            }
        }
        #endif
        return false
    }

    public func scheduleTimer(
        id: UUID,
        duration: TimeInterval,
        label: String,
        style: TimerStyle,
        sound: AlarmSoundOption,
        soundEnabled: Bool
    ) async -> Bool {
        #if canImport(AlarmKit)
        if #available(iOS 26, *) {
            let trimmedLabel = label.trimmingCharacters(in: .whitespacesAndNewlines)

            let alertTitle: LocalizedStringResource = trimmedLabel.isEmpty
                ? LocalizedStringResource("alert.times_up")
                : LocalizedStringResource("\(trimmedLabel)")

            let countdownTitle: LocalizedStringResource = trimmedLabel.isEmpty
                ? LocalizedStringResource("app.name")
                : LocalizedStringResource("\(trimmedLabel)")

            let stopButton = AlarmButton(
                text: LocalizedStringResource("alert.done"),
                textColor: .white,
                systemImageName: "checkmark"
            )

            let presentation = AlarmPresentation(
                alert: AlarmPresentation.Alert(
                    title: alertTitle,
                    stopButton: stopButton
                ),
                countdown: AlarmPresentation.Countdown(
                    title: countdownTitle
                )
            )

            let attributes = AlarmAttributes<VisualTimerAlarmMetadata>(
                presentation: presentation,
                tintColor: style.accentColor
            )

            let alarmSound: AlertConfiguration.AlertSound = soundEnabled
                ? .named(sound.fileName)
                : .default

            let configuration = AlarmManager.AlarmConfiguration.timer(
                duration: duration,
                attributes: attributes,
                sound: alarmSound
            )

            do {
                _ = try await AlarmManager.shared.schedule(id: id, configuration: configuration)
                return true
            } catch {
                return false
            }
        }
        #endif
        return false
    }

    public func pause(id: UUID) -> Bool {
        #if canImport(AlarmKit)
        if #available(iOS 26, *) {
            do {
                try AlarmManager.shared.pause(id: id)
                return true
            } catch {
                return false
            }
        }
        #endif
        return false
    }

    public func resume(id: UUID) -> Bool {
        #if canImport(AlarmKit)
        if #available(iOS 26, *) {
            do {
                try AlarmManager.shared.resume(id: id)
                return true
            } catch {
                return false
            }
        }
        #endif
        return false
    }

    public func cancel(id: UUID) {
        #if canImport(AlarmKit)
        if #available(iOS 26, *) {
            try? AlarmManager.shared.cancel(id: id)
        }
        #endif
    }

    public func stop(id: UUID) {
        #if canImport(AlarmKit)
        if #available(iOS 26, *) {
            try? AlarmManager.shared.stop(id: id)
        }
        #endif
    }
}

@MainActor
public final class AlertScheduler: ObservableObject {
    @Published public private(set) var alarmKitStatus: AlarmKitPermissionStatus = .unavailable
    @Published public private(set) var notificationStatus: NotificationPermissionStatus = .notDetermined

    private var activeAlarmID: UUID?
    private let notificationIdentifier = "com.orehruoy.visualtimer.countdown.finished"
    private let notificationClient: any AlertNotificationClient
    private let alarmKitClient: any AlarmKitClient

    public static var isAlarmKitCompiledIn: Bool {
        #if canImport(AlarmKit)
        return true
        #else
        return false
        #endif
    }

    public var isAlarmKitSupportedOnDevice: Bool {
        alarmKitClient.isSupportedOnDevice
    }

    public init(
        notificationClient: any AlertNotificationClient = LiveAlertNotificationClient(),
        alarmKitClient: any AlarmKitClient = LiveAlarmKitClient()
    ) {
        self.notificationClient = notificationClient
        self.alarmKitClient = alarmKitClient
        Task {
            await refreshAuthorizationStatuses()
        }
    }

    public func refreshAuthorizationStatuses() async {
        alarmKitStatus = alarmKitClient.currentAuthorizationStatus()
        notificationStatus = await notificationClient.notificationPermissionStatus()
    }

    @discardableResult
    public func requestAlarmKitPermission() async -> Bool {
        guard alarmKitClient.isSupportedOnDevice else { return false }
        let granted = await alarmKitClient.requestAuthorization()
        await refreshAuthorizationStatuses()
        return granted
    }

    @discardableResult
    public func requestNotificationPermission() async -> Bool {
        let granted = await notificationClient.requestNotificationPermission()
        await refreshAuthorizationStatuses()
        return granted
    }

    public func scheduleCountdown(
        duration: TimeInterval,
        label: String,
        style: TimerStyle,
        sound: AlarmSoundOption,
        soundEnabled: Bool
    ) async -> ActiveAlertMode {
        await cancelAll()
        await refreshAuthorizationStatuses()

        let safeDuration = TimerMath.clampDuration(duration)

        if alarmKitClient.isSupportedOnDevice {
            var authorized = (alarmKitStatus == .authorized)
            if alarmKitStatus == .notDetermined {
                authorized = await requestAlarmKitPermission()
            }
            if authorized {
                let alarmID = UUID()
                let scheduled = await alarmKitClient.scheduleTimer(
                    id: alarmID,
                    duration: safeDuration,
                    label: label,
                    style: style,
                    sound: sound,
                    soundEnabled: soundEnabled
                )
                if scheduled {
                    activeAlarmID = alarmID
                    return .alarmKit
                } else {
                    activeAlarmID = nil
                }
            }
        }

        var notificationsAllowed = (notificationStatus == .authorized)
        if notificationStatus == .notDetermined {
            notificationsAllowed = await requestNotificationPermission()
        }
        if notificationsAllowed {
            if await scheduleLocalNotification(
                duration: safeDuration,
                label: label,
                sound: sound,
                soundEnabled: soundEnabled
            ) {
                return .localNotification
            }
        }

        return .silentOnly
    }

    public func pauseCountdown() async {
        if let id = activeAlarmID, alarmKitClient.pause(id: id) {
            return
        }
        notificationClient.removePendingRequests(withIdentifiers: [notificationIdentifier])
    }

    public func resumeCountdown(
        remainingDuration: TimeInterval,
        label: String,
        style: TimerStyle,
        sound: AlarmSoundOption,
        soundEnabled: Bool
    ) async -> ActiveAlertMode {
        if let id = activeAlarmID, alarmKitClient.resume(id: id) {
            return .alarmKit
        }
        return await scheduleCountdown(
            duration: remainingDuration,
            label: label,
            style: style,
            sound: sound,
            soundEnabled: soundEnabled
        )
    }

    public func cancelAll() async {
        if let id = activeAlarmID {
            alarmKitClient.cancel(id: id)
            activeAlarmID = nil
        }
        notificationClient.removePendingRequests(withIdentifiers: [notificationIdentifier])
        notificationClient.removeDeliveredNotifications(withIdentifiers: [notificationIdentifier])
    }

    public func stopRingingAlarm() async {
        if let id = activeAlarmID {
            alarmKitClient.stop(id: id)
            activeAlarmID = nil
        }
        notificationClient.removeDeliveredNotifications(withIdentifiers: [notificationIdentifier])
    }

    private func scheduleLocalNotification(
        duration: TimeInterval,
        label: String,
        sound: AlarmSoundOption,
        soundEnabled: Bool
    ) async -> Bool {
        let content = UNMutableNotificationContent()
        let trimmedLabel = label.trimmingCharacters(in: .whitespacesAndNewlines)
        content.title = String(localized: "alert.times_up")
        content.body = trimmedLabel.isEmpty
            ? String(localized: "alert.notification_body_default")
            : trimmedLabel
        content.interruptionLevel = .timeSensitive
        if soundEnabled {
            content.sound = UNNotificationSound(named: UNNotificationSoundName(rawValue: sound.fileName))
        }

        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: max(1, duration),
            repeats: false
        )
        let request = UNNotificationRequest(
            identifier: notificationIdentifier,
            content: content,
            trigger: trigger
        )
        do {
            try await notificationClient.addNotificationRequest(request)
            return true
        } catch {
            return false
        }
    }
}
