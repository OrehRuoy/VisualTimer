import Foundation

/// Resolves alert, notification, AlarmKit, and Live Activity / Widget strings in-process
/// so out-of-process system daemons (e.g. AlarmKit Lock Screen) never fall back to raw keys.
public enum AlertStrings {
    public static func localized(_ key: String, bundle: Bundle = .main) -> String {
        bundle.localizedString(forKey: key, value: nil, table: nil)
    }

    public static func alarmTitle(label: String, bundle: Bundle = .main) -> String {
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? localized("alert.times_up", bundle: bundle) : trimmed
    }

    public static func alarmCountdownTitle(label: String, bundle: Bundle = .main) -> String {
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? localized("app.name", bundle: bundle) : trimmed
    }

    public static func alarmStopButtonTitle(bundle: Bundle = .main) -> String {
        localized("alert.done", bundle: bundle)
    }

    public static func notificationTitle(bundle: Bundle = .main) -> String {
        localized("alert.times_up", bundle: bundle)
    }

    public static func notificationBody(label: String, bundle: Bundle = .main) -> String {
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? localized("alert.notification_body_default", bundle: bundle) : trimmed
    }

    public static func widgetPausedLabel(bundle: Bundle = .main) -> String {
        localized("widget.paused", bundle: bundle)
    }

    public static func alarmTitleResource(label: String, bundle: Bundle = .main) -> LocalizedStringResource {
        LocalizedStringResource(stringLiteral: alarmTitle(label: label, bundle: bundle))
    }

    public static func alarmCountdownTitleResource(label: String, bundle: Bundle = .main) -> LocalizedStringResource {
        LocalizedStringResource(stringLiteral: alarmCountdownTitle(label: label, bundle: bundle))
    }

    public static func alarmStopButtonResource(bundle: Bundle = .main) -> LocalizedStringResource {
        LocalizedStringResource(stringLiteral: alarmStopButtonTitle(bundle: bundle))
    }
}
