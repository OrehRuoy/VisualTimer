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
            ("04-paywall", ["--screenshot-screen", "paywall"]),
        ]

        for item in screens {
            let app = XCUIApplication()
            app.launchArguments = [
                "-AppleLanguages", "(\(appleLang))",
                "-AppleLocale", locale,
            ] + item.args
            app.launch()

            XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20), "App failed to launch for \(item.name)")

            if item.name == "04-paywall" {
                let purchaseButton = app.buttons["pro.purchase.button"]
                XCTAssertTrue(purchaseButton.waitForExistence(timeout: 15), "Purchase button did not appear on paywall screen")

                let priceLoaded = NSPredicate(format: "label CONTAINS '3.99' OR label CONTAINS '3,99'")
                let exp = expectation(for: priceLoaded, evaluatedWith: purchaseButton)
                let result = XCTWaiter.wait(for: [exp], timeout: 15)
                XCTAssertEqual(
                    result,
                    .completed,
                    "Expected StoreKit 2 price (3.99) from VisualTimer.storekit, but button label was: \(purchaseButton.label)"
                )
            } else {
                _ = app.otherElements.firstMatch.waitForExistence(timeout: 10)
            }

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
