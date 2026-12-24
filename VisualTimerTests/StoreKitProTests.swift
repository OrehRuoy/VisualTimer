import XCTest
import StoreKit
import StoreKitTest
@testable import VisualTimer

final class StoreKitProTests: XCTestCase {
    private var session: SKTestSession!
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() async throws {
        try await super.setUp()
        session = try SKTestSession(configurationFileNamed: "VisualTimer")
        session.disableDialogs = true
        session.clearTransactions()

        suiteName = "com.orehruoy.visualtimer.storekittests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() async throws {
        session?.clearTransactions()
        session = nil
        if let suiteName {
            defaults?.removePersistentDomain(forName: suiteName)
        }
        defaults = nil
        suiteName = nil
        try await super.tearDown()
    }

    @MainActor
    func testStoreKitLoadPurchaseUnlockAndRestoreFlow() async throws {
        let manager = StoreKitManager()
        await manager.loadProducts()
        await manager.refreshEntitlements()

        // 1. Product loads dynamically from VisualTimer.storekit with $3.99 and Family Sharing
        let product = try XCTUnwrap(manager.proProduct, "Expected orehruoy.visualtimer.pro from VisualTimer.storekit")
        XCTAssertEqual(product.id, StoreKitManager.proProductID)
        XCTAssertTrue(product.isFamilyShareable, "Pro IAP must have Family Sharing enabled")
        let price = try XCTUnwrap(manager.displayPrice)
        XCTAssertTrue(
            price.contains("3.99") || price.contains("3,99"),
            "Expected live StoreKit price 3.99, got: \(price)"
        )
        XCTAssertFalse(manager.isProUnlocked, "Pro should start locked before purchase")

        // Verify free cap and locked items before purchase
        let settings = SettingsStore(defaults: defaults)
        for i in 1...3 {
            XCTAssertTrue(settings.addCustomPreset(TimerPreset(label: "Free \(i)", durationSeconds: 60 * i), isProUnlocked: manager.isProUnlocked))
        }
        XCTAssertFalse(settings.addCustomPreset(TimerPreset(label: "Blocked 4th", durationSeconds: 240), isProUnlocked: manager.isProUnlocked))
        XCTAssertEqual(TimerStyle.resolved(id: TimerStyle.plum.rawValue, isProUnlocked: manager.isProUnlocked), .coral)
        XCTAssertEqual(AlarmSoundOption.resolved(id: AlarmSoundOption.warm.rawValue, isProUnlocked: manager.isProUnlocked), .chime)

        // 2. Real StoreKit 2 purchase unlocks Pro
        await manager.purchasePro()
        XCTAssertTrue(manager.isProUnlocked, "Purchase should unlock Pro")
        XCTAssertEqual(manager.statusMessageKey, "pro.status.unlocked")

        // Verify Pro unlocks 4th custom preset, locked styles, and locked sounds
        XCTAssertTrue(settings.addCustomPreset(TimerPreset(label: "Pro 4th", durationSeconds: 240), isProUnlocked: manager.isProUnlocked))
        XCTAssertEqual(settings.customPresets.count, 4)
        XCTAssertEqual(TimerStyle.resolved(id: TimerStyle.plum.rawValue, isProUnlocked: manager.isProUnlocked), .plum)
        XCTAssertEqual(AlarmSoundOption.resolved(id: AlarmSoundOption.warm.rawValue, isProUnlocked: manager.isProUnlocked), .warm)

        // 3. Restore Purchases restores Pro cleanly on a fresh StoreKitManager instance
        let restoredManager = StoreKitManager()
        await restoredManager.restorePurchases()
        XCTAssertTrue(restoredManager.isProUnlocked, "Restore Purchases must restore Pro entitlement")
        XCTAssertEqual(restoredManager.statusMessageKey, "pro.status.restored")

        // 4. Clearing transactions resets entitlement and Restore reports nothing to restore
        session.clearTransactions()
        await restoredManager.refreshEntitlements()
        XCTAssertFalse(restoredManager.isProUnlocked)
        await restoredManager.restorePurchases()
        XCTAssertFalse(restoredManager.isProUnlocked)
        XCTAssertEqual(restoredManager.statusMessageKey, "pro.status.nothing_to_restore")

        // 5. Re-entitling via StoreKit session and restoring recovers Pro cleanly
        try await session.buyProduct(productIdentifier: StoreKitManager.proProductID)
        await restoredManager.restorePurchases()
        XCTAssertTrue(restoredManager.isProUnlocked)
        XCTAssertEqual(restoredManager.statusMessageKey, "pro.status.restored")
    }
}
