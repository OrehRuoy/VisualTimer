import XCTest

final class ScreenshotUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testCaptureScreenshots() throws {
        let env = ProcessInfo.processInfo.environment
        let locale = env["SCREENSHOT_LOCALE"] ?? "en-US"
        let appleLang = (locale == "en-US") ? "en" : locale

        let screens: [(name: String, args: [String])] = [
            ("01-setup", ["--screenshot-screen", "setup"]),
            ("02-running", ["--screenshot-screen", "running", "--screenshot-seconds", "1500", "--screenshot-elapsed", "450", "--screenshot-preset-index", "2"]),
            ("03-settings", ["--screenshot-screen", "settings"]),
            ("04-highlights", ["--screenshot-screen", "highlights"]),
        ]

        for item in screens {
            let app = XCUIApplication()
            app.launchArguments = [
                "-AppleLanguages", "(\(appleLang))",
                "-AppleLocale", locale,
            ] + item.args
            app.launch()

            XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20), "App failed to launch for \(item.name)")
            _ = app.otherElements.firstMatch.waitForExistence(timeout: 10)

            // Brief settle for SwiftUI rendering / transitions
            Thread.sleep(forTimeInterval: 1.5)

            let screenshot = XCUIScreen.main.screenshot()
            let attachment = XCTAttachment(screenshot: screenshot)
            attachment.name = item.name
            attachment.lifetime = .keepAlways
            add(attachment)

            app.terminate()
        }
    }
}
