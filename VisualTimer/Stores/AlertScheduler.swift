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

@MainActor
public final class AlertScheduler: ObservableObject {
    @Published public private(set) var alarmKitStatus: AlarmKitPermissionStatus = .unavailable
    @Published public private(set) var notificationStatus: NotificationPermissionStatus = .notDetermined

    private var activeAlarmID: UUID?
    private let notificationIdentifier = "com.orehruoy.visualtimer.countdown.finished"
    private let notificationCenter: UNUserNotificationCenter

    public static var isAlarmKitCompiledIn: Bool {
        #if canImport(AlarmKit)
        return true
        #else
        return false
        #endif
    }

    public var isAlarmKitSupportedOnDevice: Bool {
        #if canImport(AlarmKit)
        if #available(iOS 26, *) {
            return true
        }
        #endif
        return false
    }

    public init(notificationCenter: UNUserNotificationCenter = .current()) {
        self.notificationCenter = notificationCenter
        Task {
            await refreshAuthorizationStatuses()
        }
    }

    public func refreshAuthorizationStatuses() async {
        #if canImport(AlarmKit)
        if #available(iOS 26, *) {
            switch AlarmManager.shared.authorizationState {
            case .notDetermined:
                alarmKitStatus = .notDetermined
            case .authorized:
                alarmKitStatus = .authorized
            case .denied:
                alarmKitStatus = .denied
            @unknown default:
                alarmKitStatus = .denied
            }
        } else {
            alarmKitStatus = .unavailable
        }
        #else
        alarmKitStatus = .unavailable
        #endif

        let settings = await notificationCenter.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            notificationStatus = .authorized
        case .denied:
            notificationStatus = .denied
        case .notDetermined:
            notificationStatus = .notDetermined
        @unknown default:
            notificationStatus = .denied
        }
    }

    @discardableResult
    public func requestAlarmKitPermission() async -> Bool {
        #if canImport(AlarmKit)
        if #available(iOS 26, *) {
            do {
                let state = try await AlarmManager.shared.requestAuthorization()
                await refreshAuthorizationStatuses()
                return state == .authorized
            } catch {
                await refreshAuthorizationStatuses()
                return false
            }
        }
        #endif
        return false
    }

    @discardableResult
    public func requestNotificationPermission() async -> Bool {
        do {
            let granted = try await notificationCenter.requestAuthorization(options: [.alert, .sound])
            await refreshAuthorizationStatuses()
            return granted
        } catch {
            await refreshAuthorizationStatuses()
            return false
        }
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

        #if canImport(AlarmKit)
        if #available(iOS 26, *) {
            var authorized = (alarmKitStatus == .authorized)
            if alarmKitStatus == .notDetermined {
                authorized = await requestAlarmKitPermission()
            }
            if authorized {
                if await scheduleAlarmKitCountdown(
                    duration: safeDuration,
                    label: label,
                    style: style,
                    sound: sound,
                    soundEnabled: soundEnabled
                ) {
                    return .alarmKit
                }
            }
        }
        #endif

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
        #if canImport(AlarmKit)
        if #available(iOS 26, *), let id = activeAlarmID {
            do {
                try AlarmManager.shared.pause(id: id)
                return
            } catch {
                // Fall through to cancel pending alerts cleanly.
            }
        }
        #endif
        notificationCenter.removePendingNotificationRequests(withIdentifiers: [notificationIdentifier])
    }

    public func resumeCountdown(
        remainingDuration: TimeInterval,
        label: String,
        style: TimerStyle,
        sound: AlarmSoundOption,
        soundEnabled: Bool
    ) async -> ActiveAlertMode {
        #if canImport(AlarmKit)
        if #available(iOS 26, *), let id = activeAlarmID {
            do {
                try AlarmManager.shared.resume(id: id)
                return .alarmKit
            } catch {
                // Re-schedule fresh if the alarm could not be resumed.
            }
        }
        #endif
        return await scheduleCountdown(
            duration: remainingDuration,
            label: label,
            style: style,
            sound: sound,
            soundEnabled: soundEnabled
        )
    }

    public func cancelAll() async {
        #if canImport(AlarmKit)
        if #available(iOS 26, *), let id = activeAlarmID {
            try? AlarmManager.shared.cancel(id: id)
            activeAlarmID = nil
        }
        #endif
        notificationCenter.removePendingNotificationRequests(withIdentifiers: [notificationIdentifier])
        notificationCenter.removeDeliveredNotifications(withIdentifiers: [notificationIdentifier])
    }

    public func stopRingingAlarm() async {
        #if canImport(AlarmKit)
        if #available(iOS 26, *), let id = activeAlarmID {
            try? AlarmManager.shared.stop(id: id)
            activeAlarmID = nil
        }
        #endif
        notificationCenter.removeDeliveredNotifications(withIdentifiers: [notificationIdentifier])
    }

    #if canImport(AlarmKit)
    @available(iOS 26, *)
    private func scheduleAlarmKitCountdown(
        duration: TimeInterval,
        label: String,
        style: TimerStyle,
        sound: AlarmSoundOption,
        soundEnabled: Bool
    ) async -> Bool {
        let alarmID = UUID()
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
            _ = try await AlarmManager.shared.schedule(id: alarmID, configuration: configuration)
            activeAlarmID = alarmID
            return true
        } catch {
            activeAlarmID = nil
            return false
        }
    }
    #endif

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
            try await notificationCenter.add(request)
            return true
        } catch {
            return false
        }
    }
}
