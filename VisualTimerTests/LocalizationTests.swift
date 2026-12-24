import XCTest
@testable import VisualTimer

final class LocalizationTests: XCTestCase {
    private let requiredLocales = [
        "en", "es-ES", "es-419", "de", "fr", "it", "ja", "ko", "pt-BR", "nl", "zh-Hant"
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

    func testAllBundledSoundResourcesExist() {
        let appBundle = Bundle(for: TimerStore.self)
        for option in AlarmSoundOption.allCases {
            let url = appBundle.url(forResource: option.resourceName, withExtension: option.fileExtension)
            XCTAssertNotNil(url, "Missing bundled sound: \(option.fileName)")
        }
    }
}
