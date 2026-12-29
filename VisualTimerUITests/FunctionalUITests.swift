import XCTest

final class FunctionalUITests: XCTestCase {
    private var interruptionToken: NSObjectProtocol?

    override func setUpWithError() throws {
        try super.setUpWithError()
        continueAfterFailure = false

        // Deny system permission alerts (Alarms / Notifications) to keep CI deterministic
        // and verify live permission-denied fallback behavior without crashing.
        interruptionToken = addUIInterruptionMonitor(withDescription: "System Permissions") { alert in
            let denyButtons = ["Don’t Allow", "Don't Allow", "Not Now"]
            for title in denyButtons {
                if alert.buttons[title].exists {
                    alert.buttons[title].tap()
                    return true
                }
            }
            return false
        }
    }

    override func tearDownWithError() throws {
        if let token = interruptionToken {
            removeUIInterruptionMonitor(token)
            interruptionToken = nil
        }
        try super.tearDownWithError()
    }

    private func launchApp(resetState: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        var args = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "--disable-review-prompts"]
        if resetState {
            args.append("--reset-state")
        }
        app.launchArguments = args
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20), "App failed to launch")
        return app
    }

    private func dismissSpringBoardAlertIfPresent() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for _ in 0..<2 {
            let alert = springboard.alerts.firstMatch
            guard alert.waitForExistence(timeout: 1.5) else { break }
            let denyTitles = ["Don’t Allow", "Don't Allow", "Not Now", "OK"]
            var tapped = false
            for title in denyTitles {
                if alert.buttons[title].exists {
                    alert.buttons[title].tap()
                    tapped = true
                    break
                }
            }
            if !tapped, alert.buttons.firstMatch.exists {
                alert.buttons.firstMatch.tap()
            }
            Thread.sleep(forTimeInterval: 0.4)
        }
    }

    private func setSetupDuration(app: XCUIApplication, minutes: String, seconds: String) {
        let wheels = app.pickerWheels
        XCTAssertTrue(wheels.element(boundBy: 2).waitForExistence(timeout: 10), "Duration wheel pickers not found")
        wheels.element(boundBy: 1).adjust(toPickerWheelValue: minutes)
        wheels.element(boundBy: 2).adjust(toPickerWheelValue: seconds)
        Thread.sleep(forTimeInterval: 0.4)
    }

    private func parseSeconds(_ label: String) -> Int? {
        let parts = label.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: ":").compactMap { Int($0) }
        if parts.count == 2 {
            return parts[0] * 60 + parts[1]
        } else if parts.count == 3 {
            return parts[0] * 3600 + parts[1] * 60 + parts[2]
        }
        return nil
    }

    private func waitForPaywallPrice(app: XCUIApplication) {
        let purchaseButton = app.buttons["pro.purchase.button"]
        XCTAssertTrue(purchaseButton.waitForExistence(timeout: 15), "Pro paywall purchase button did not appear")

        let priceLoaded = NSPredicate(format: "label CONTAINS '3.99' OR label CONTAINS '3,99'")
        let exp = expectation(for: priceLoaded, evaluatedWith: purchaseButton)
        let result = XCTWaiter.wait(for: [exp], timeout: 15)
        XCTAssertEqual(
            result,
            .completed,
            "Expected StoreKit 2 price (3.99) on paywall, got: \(purchaseButton.label)"
        )
        XCTAssertTrue(app.buttons["pro.restore.button"].exists, "Restore Purchases button missing on paywall")
    }

    private func confirmStoreKitPurchaseSheet(app: XCUIApplication) {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let deadline = Date().addingTimeInterval(25)
        var confirmedPurchase = false

        while Date() < deadline {
            if app.staticTexts["pro.unlocked.badge"].exists || app.otherElements["pro.unlocked.badge"].exists {
                break
            }

            if !confirmedPurchase {
                for host in [springboard, app] {
                    for title in ["Purchase", "Buy", "Confirm"] {
                        let btn = host.buttons[title].firstMatch
                        if btn.exists && btn.isHittable {
                            btn.tap()
                            confirmedPurchase = true
                            Thread.sleep(forTimeInterval: 1.0)
                            break
                        }
                    }
                    if confirmedPurchase { break }
                }
            }

            for host in [springboard, app] {
                let okBtn = host.alerts.buttons["OK"].firstMatch
                if okBtn.exists && okBtn.isHittable {
                    okBtn.tap()
                    Thread.sleep(forTimeInterval: 0.8)
                    break
                }
            }

            Thread.sleep(forTimeInterval: 0.5)
        }
    }

    private func savePreset(app: XCUIApplication, name: String) {
        let labelField = app.textFields["setup.label.field"]
        let saveButton = app.buttons["setup.save_preset.button"]
        XCTAssertTrue(labelField.waitForExistence(timeout: 5))
        XCTAssertTrue(saveButton.waitForExistence(timeout: 5))
        labelField.tap()
        if let existing = labelField.value as? String, !existing.isEmpty, existing != labelField.placeholderValue {
            let deleteString = String(repeating: XCUIKeyboardKey.delete.rawValue, count: existing.count)
            labelField.typeText(deleteString)
        }
        labelField.typeText(name + "\n")
        saveButton.tap()
    }

    // MARK: - Check 1 & 6: Timer controls (Start, Countdown, Pause, Resume, Reset, Hold to Stop) + permission-denied UI safety
    func test01TimerControlsAndHoldToStopFlow() throws {
        let app = launchApp(resetState: true)
        setSetupDuration(app: app, minutes: "00", seconds: "45")

        let startButton = app.buttons["setup.start.button"]
        XCTAssertTrue(startButton.waitForExistence(timeout: 5))
        startButton.tap()

        dismissSpringBoardAlertIfPresent()

        let countdown = app.staticTexts["running.countdown.text"]
        XCTAssertTrue(countdown.waitForExistence(timeout: 10), "Running countdown text did not appear")

        let initialSeconds = try XCTUnwrap(parseSeconds(countdown.label), "Unexpected countdown format: \(countdown.label)")
        Thread.sleep(forTimeInterval: 2.2)
        let tickedSeconds = try XCTUnwrap(parseSeconds(countdown.label))
        XCTAssertLessThan(tickedSeconds, initialSeconds, "Countdown should decrease while running (\(initialSeconds) -> \(tickedSeconds))")

        // Pause: countdown must stop advancing
        dismissSpringBoardAlertIfPresent()
        let pauseResumeButton = app.buttons["running.pause_resume.button"]
        XCTAssertTrue(pauseResumeButton.waitForExistence(timeout: 5))
        pauseResumeButton.tap()
        let becameResume = NSPredicate(format: "label == 'Resume'")
        if XCTWaiter.wait(for: [expectation(for: becameResume, evaluatedWith: pauseResumeButton)], timeout: 5) != .completed {
            dismissSpringBoardAlertIfPresent()
            pauseResumeButton.tap()
            XCTAssertEqual(
                XCTWaiter.wait(for: [expectation(for: becameResume, evaluatedWith: pauseResumeButton)], timeout: 5),
                .completed,
                "Pause button did not transition to Resume"
            )
        }
        Thread.sleep(forTimeInterval: 0.5)
        let pausedValue = countdown.label
        Thread.sleep(forTimeInterval: 2.0)
        XCTAssertEqual(countdown.label, pausedValue, "Countdown must not advance while paused")

        // Resume: countdown resumes advancing
        pauseResumeButton.tap()
        Thread.sleep(forTimeInterval: 2.2)
        let resumedSeconds = try XCTUnwrap(parseSeconds(countdown.label))
        let pausedSeconds = try XCTUnwrap(parseSeconds(pausedValue))
        XCTAssertLessThan(resumedSeconds, pausedSeconds, "Countdown should resume decreasing after Resume")

        // Reset: returns near initial 15s duration
        let resetButton = app.buttons["running.reset.button"]
        XCTAssertTrue(resetButton.exists)
        resetButton.tap()
        Thread.sleep(forTimeInterval: 0.4)
        let resetSeconds = try XCTUnwrap(parseSeconds(countdown.label))
        XCTAssertGreaterThanOrEqual(resetSeconds, 40, "Reset should restore initial 45s duration, got \(resetSeconds)")

        // Hold to Stop: quick tap must NOT stop timer
        let holdToStop = app.buttons["running.hold_to_stop.button"]
        XCTAssertTrue(holdToStop.waitForExistence(timeout: 5))
        holdToStop.tap()
        Thread.sleep(forTimeInterval: 0.5)
        XCTAssertTrue(countdown.exists, "Quick tap on Hold to Stop must NOT stop the timer")

        // Hold to Stop: sustained press (>= 0.6s) stops cleanly and returns to Setup
        holdToStop.press(forDuration: 1.0)
        XCTAssertTrue(startButton.waitForExistence(timeout: 8), "Sustained press on Hold to Stop should return to Setup")
    }

    // MARK: - Check 2: Timer completion reaches Time's Up and resets cleanly
    func test02TimerCompletionResetsCleanly() throws {
        let app = launchApp(resetState: true)
        setSetupDuration(app: app, minutes: "00", seconds: "03")

        let startButton = app.buttons["setup.start.button"]
        XCTAssertTrue(startButton.waitForExistence(timeout: 5))
        startButton.tap()

        dismissSpringBoardAlertIfPresent()

        let timesUp = app.staticTexts["running.times_up.text"]
        XCTAssertTrue(timesUp.waitForExistence(timeout: 12), "Expected Time's Up state after 3s countdown")

        let doneButton = app.buttons["running.done.button"]
        XCTAssertTrue(doneButton.waitForExistence(timeout: 5), "Done button should appear on finished state")
        doneButton.tap()

        XCTAssertTrue(startButton.waitForExistence(timeout: 8), "Done on finished timer should return cleanly to Setup")
    }

    // MARK: - Check 3: Custom presets persistence across relaunch + 4th preset triggers Pro paywall
    func test03CustomPresetsPersistenceAndFreeCapPaywall() throws {
        var app = launchApp(resetState: true)

        let freeCount = app.staticTexts["setup.presets.free_count"]
        XCTAssertTrue(freeCount.waitForExistence(timeout: 10))
        XCTAssertEqual(freeCount.label, "0/3 custom")

        let presetNames = ["Preset One", "Preset Two", "Preset Three"]
        for (index, name) in presetNames.enumerated() {
            savePreset(app: app, name: name)
            let expectedCount = "\(index + 1)/3 custom"
            let countPred = NSPredicate(format: "label == %@", expectedCount)
            let exp = expectation(for: countPred, evaluatedWith: freeCount)
            XCTAssertEqual(XCTWaiter.wait(for: [exp], timeout: 5), .completed, "Expected \(expectedCount), got \(freeCount.label)")
        }

        // Relaunch WITHOUT --reset-state to verify UserDefaults persistence
        app.terminate()
        app = launchApp(resetState: false)

        let reloadedCount = app.staticTexts["setup.presets.free_count"]
        XCTAssertTrue(reloadedCount.waitForExistence(timeout: 10))
        XCTAssertEqual(reloadedCount.label, "3/3 custom", "Custom preset count must persist across relaunch")
        for name in presetNames {
            XCTAssertTrue(app.staticTexts[name].waitForExistence(timeout: 5), "Saved preset '\(name)' did not persist across relaunch")
        }

        // Attempting a 4th custom preset must open the Pro paywall rather than silently saving
        savePreset(app: app, name: "Preset Four")
        waitForPaywallPrice(app: app)

        app.buttons["pro.paywall.done.button"].tap()
        XCTAssertTrue(reloadedCount.waitForExistence(timeout: 5))
        XCTAssertEqual(reloadedCount.label, "3/3 custom", "4th preset must not be saved when Pro is locked")
        XCTAssertFalse(app.staticTexts["Preset Four"].exists, "Blocked 4th preset must not appear in list")
    }

    // MARK: - Check 4: Settings free styles/sounds persist; locked styles/sounds open Pro paywall
    func test04SettingsFreeSelectionPersistenceAndLockedPaywall() throws {
        var app = launchApp(resetState: true)

        app.buttons["setup.settings.button"].tap()

        let tealStyle = app.buttons["settings.style.teal"]
        XCTAssertTrue(tealStyle.waitForExistence(timeout: 10))
        tealStyle.tap()
        XCTAssertEqual(tealStyle.value as? String, "selected", "Free style Teal should become selected")

        let bellSound = app.buttons["settings.sound.bell"]
        XCTAssertTrue(bellSound.waitForExistence(timeout: 5))
        bellSound.tap()
        XCTAssertEqual(bellSound.value as? String, "selected", "Free sound Classic Bell should become selected")

        // Tapping a locked style opens the Pro paywall with live StoreKit price
        let plumStyle = app.buttons["settings.style.plum"]
        XCTAssertTrue(plumStyle.exists)
        XCTAssertEqual(plumStyle.value as? String, "locked")
        plumStyle.tap()
        waitForPaywallPrice(app: app)
        app.buttons["pro.paywall.done.button"].tap()

        // Tapping a locked sound opens the Pro paywall
        let warmSound = app.buttons["settings.sound.warm"]
        if !warmSound.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(warmSound.waitForExistence(timeout: 5))
        XCTAssertEqual(warmSound.value as? String, "locked")
        warmSound.tap()
        waitForPaywallPrice(app: app)
        app.buttons["pro.paywall.done.button"].tap()

        app.buttons["settings.done.button"].tap()

        // Relaunch WITHOUT --reset-state to verify free selections persisted
        app.terminate()
        app = launchApp(resetState: false)
        app.buttons["setup.settings.button"].tap()

        let persistedTeal = app.buttons["settings.style.teal"]
        XCTAssertTrue(persistedTeal.waitForExistence(timeout: 10))
        XCTAssertEqual(persistedTeal.value as? String, "selected", "Selected free style Teal must persist across relaunch")

        let persistedBell = app.buttons["settings.sound.bell"]
        XCTAssertTrue(persistedBell.waitForExistence(timeout: 5))
        XCTAssertEqual(persistedBell.value as? String, "selected", "Selected free sound Classic Bell must persist across relaunch")
    }

    // MARK: - Check 5: End-to-end local StoreKit 2 purchase, Pro unlock, 4th preset, locked styles/sounds, and Restore Purchases
    func test05StoreKitPurchaseUnlockAndRestoreFlow() throws {
        var app = launchApp(resetState: true)

        // Open Settings and trigger Pro paywall via locked style Plum
        app.buttons["setup.settings.button"].tap()
        let plumStyle = app.buttons["settings.style.plum"]
        XCTAssertTrue(plumStyle.waitForExistence(timeout: 10))
        XCTAssertEqual(plumStyle.value as? String, "locked")
        plumStyle.tap()

        waitForPaywallPrice(app: app)

        // Paywall smoke checks always run (including unsigned CI Simulator): buttons are usable.
        let purchaseButton = app.buttons["pro.purchase.button"]
        let restoreButton = app.buttons["pro.restore.button"]
        XCTAssertTrue(purchaseButton.isEnabled, "Purchase button should be enabled on the paywall")
        XCTAssertTrue(purchaseButton.isHittable, "Purchase button should be tappable on the paywall")
        XCTAssertTrue(restoreButton.isEnabled, "Restore Purchases button should be enabled on the paywall")
        XCTAssertTrue(restoreButton.isHittable, "Restore Purchases button should be tappable on the paywall")
        XCTAssertFalse(
            app.staticTexts["pro.unlocked.badge"].exists || app.otherElements["pro.unlocked.badge"].exists,
            "Pro should still be locked before purchase"
        )

        // On the unsigned CI Simulator a live StoreKit 2 purchase prompts for a real Apple Account,
        // so CI sets TEST_RUNNER_VISUALTIMER_SKIP_LIVE_STOREKIT_TX=1 (xcodebuild strips the
        // TEST_RUNNER_ prefix and passes VISUALTIMER_SKIP_LIVE_STOREKIT_TX into the UI test runner).
        // Only the live Purchase/Restore taps are skipped; local Xcode runs have no flag and run the full flow.
        let skipLiveTransactions = ProcessInfo.processInfo.environment["VISUALTIMER_SKIP_LIVE_STOREKIT_TX"] == "1"
        if skipLiveTransactions {
            print("VISUALTIMER_SKIP_LIVE_STOREKIT_TX=1 reached the UI test runner; paywall smoke assertions passed.")
        }
        try XCTSkipIf(
            skipLiveTransactions,
            "Paywall smoke checks passed; skipping live StoreKit Purchase/Restore taps (VISUALTIMER_SKIP_LIVE_STOREKIT_TX=1, unsigned CI Simulator)"
        )

        // Tap Unlock Pro — $3.99 and complete real local StoreKit 2 purchase dialog
        app.buttons["pro.purchase.button"].tap()
        confirmStoreKitPurchaseSheet(app: app)

        // Verify unlocked state displays on paywall
        let unlockedBadge = app.staticTexts["pro.unlocked.badge"]
        if !unlockedBadge.waitForExistence(timeout: 15) {
            let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
            let dump = "APP HIERARCHY:\n\(app.debugDescription)\nSPRINGBOARD HIERARCHY:\n\(springboard.debugDescription)"
            let attachment = XCTAttachment(string: dump)
            attachment.name = "post-purchase-hierarchy"
            attachment.lifetime = .keepAlways
            add(attachment)
            print("POST_PURCHASE_HIERARCHY_BEGIN\n\(dump)\nPOST_PURCHASE_HIERARCHY_END")
            XCTFail("Expected Pro unlocked badge after StoreKit 2 purchase")
        }

        // Verify Restore Purchases works cleanly on paywall
        app.buttons["pro.restore.button"].tap()
        Thread.sleep(forTimeInterval: 1.0)
        XCTAssertTrue(unlockedBadge.exists, "Pro must remain unlocked after Restore Purchases")

        app.buttons["pro.paywall.done.button"].tap()

        // Verify previously locked style (Plum) and locked sound (Warm Tone) are now selectable
        XCTAssertTrue(plumStyle.waitForExistence(timeout: 5))
        plumStyle.tap()
        XCTAssertEqual(plumStyle.value as? String, "selected", "Locked style Plum should become selectable after Pro unlock")

        let warmSound = app.buttons["settings.sound.warm"]
        if !warmSound.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(warmSound.waitForExistence(timeout: 5))
        warmSound.tap()
        XCTAssertEqual(warmSound.value as? String, "selected", "Locked sound Warm Tone should become selectable after Pro unlock")

        app.buttons["settings.done.button"].tap()

        // Verify 4th custom preset saves without hitting free cap
        XCTAssertFalse(app.staticTexts["setup.presets.free_count"].exists, "Free preset cap counter should hide when Pro is unlocked")
        for i in 1...4 {
            savePreset(app: app, name: "Pro Preset \(i)")
        }
        XCTAssertTrue(app.staticTexts["Pro Preset 4"].waitForExistence(timeout: 5), "4th custom preset must save after Pro unlock")

        // Relaunch WITHOUT --reset-state and verify Pro entitlement + Restore Purchases persist
        app.terminate()
        app = launchApp(resetState: false)
        XCTAssertTrue(app.staticTexts["Pro Preset 4"].waitForExistence(timeout: 10), "4th custom preset must persist across relaunch")
        app.buttons["setup.settings.button"].tap()
        let persistedPlum = app.buttons["settings.style.plum"]
        XCTAssertTrue(persistedPlum.waitForExistence(timeout: 10))
        XCTAssertEqual(persistedPlum.value as? String, "selected", "Pro style Plum must persist across relaunch")
    }
}
