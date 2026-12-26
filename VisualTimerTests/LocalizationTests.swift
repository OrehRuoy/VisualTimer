import XCTest
@testable import VisualTimer

final class LocalizationTests: XCTestCase {
    private let requiredLocales = [
        "en", "es-ES", "es-419", "de", "fr", "it", "ja", "ko", "pt-BR", "nl", "zh-Hant"
    ]

    private let dottedKeyPrefixes = [
        "alert.", "widget.", "app.", "live_activity.", "running.", "setup.", "settings.", "pro.", "permission.", "unit.", "style.", "sound.", "preset."
    ]

    func testBundledLocalizationsPresentAndExcludeRussian() {
        let appBundle = Bundle(for: TimerStore.self)
        let bundled = Set(appBundle.localizations.map { $0.lowercased() })
        XCTAssertFalse(bundled.contains("ru"), "Russian locale must not be bundled")

        let keyCheck = NSLocalizedString("setup.start", bundle: appBundle, comment: "")
        XCTAssertFalse(keyCheck.isEmpty)
        XCTAssertNotEqual(keyCheck, "setup.start")
    }

    func testNoHardcodedPriceInProStrings() {
        let appBundle = Bundle(for: TimerStore.self)
        let keys = [
            "pro.headline",
            "pro.description",
            "pro.family_sharing_note",
            "pro.unlock_button",
            "pro.unlock_with_price_format"
        ]
        for key in keys {
            let value = NSLocalizedString(key, bundle: appBundle, comment: "")
            XCTAssertFalse(value.contains("$3.99"), "Hardcoded price found in \(key)")
            XCTAssertFalse(value.localizedCaseInsensitiveContains("for kids"), "Disallowed phrase in \(key)")
            XCTAssertFalse(value.localizedCaseInsensitiveContains("for children"), "Disallowed phrase in \(key)")
        }
    }

    func testAllAlertNotificationAlarmKitAndWidgetStringsResolveAcrossAll11Locales() {
        let appBundle = Bundle(for: TimerStore.self)

        for locale in requiredLocales {
            let lprojPath = appBundle.path(forResource: locale, ofType: "lproj")
            XCTAssertNotNil(lprojPath, "Missing compiled .lproj for locale '\(locale)'")
            guard let path = lprojPath, let locBundle = Bundle(path: path) else { continue }

            let resolvedPairs: [(key: String, value: String)] = [
                ("alert.times_up", AlertStrings.alarmTitle(label: "", bundle: locBundle)),
                ("alert.times_up", AlertStrings.notificationTitle(bundle: locBundle)),
                ("alert.done", AlertStrings.alarmStopButtonTitle(bundle: locBundle)),
                ("alert.notification_body_default", AlertStrings.notificationBody(label: "", bundle: locBundle)),
                ("app.name", AlertStrings.alarmCountdownTitle(label: "", bundle: locBundle)),
                ("widget.paused", AlertStrings.widgetPausedLabel(bundle: locBundle)),
                ("alert.times_up", String(localized: AlertStrings.alarmTitleResource(label: "", bundle: locBundle))),
                ("app.name", String(localized: AlertStrings.alarmCountdownTitleResource(label: "", bundle: locBundle))),
                ("alert.done", String(localized: AlertStrings.alarmStopButtonResource(bundle: locBundle)))
            ]

            for pair in resolvedPairs {
                let trimmed = pair.value.trimmingCharacters(in: .whitespacesAndNewlines)
                XCTAssertFalse(trimmed.isEmpty, "Empty localized string for '\(pair.key)' in locale '\(locale)'")
                XCTAssertNotEqual(trimmed, pair.key, "Raw key '\(pair.key)' leaked in locale '\(locale)'")
                for prefix in dottedKeyPrefixes {
                    XCTAssertFalse(
                        trimmed.contains(prefix),
                        "Resolved value '\(trimmed)' for '\(pair.key)' in locale '\(locale)' contains raw key prefix '\(prefix)'"
                    )
                }
            }

            // Custom labels should pass through verbatim without leaking any key
            XCTAssertEqual(AlertStrings.alarmTitle(label: "Deep Work", bundle: locBundle), "Deep Work")
            XCTAssertEqual(AlertStrings.alarmCountdownTitle(label: "Deep Work", bundle: locBundle), "Deep Work")
            XCTAssertEqual(AlertStrings.notificationBody(label: "Deep Work", bundle: locBundle), "Deep Work")
            XCTAssertEqual(String(localized: AlertStrings.alarmTitleResource(label: "Deep Work", bundle: locBundle)), "Deep Work")
        }
    }

    func testAllBundledSoundResourcesExist() {
        let appBundle = Bundle(for: TimerStore.self)
        for option in AlarmSoundOption.allCases {
            let url = appBundle.url(forResource: option.resourceName, withExtension: option.fileExtension)
            XCTAssertNotNil(url, "Missing bundled sound: \(option.fileName)")
        }
    }
}
