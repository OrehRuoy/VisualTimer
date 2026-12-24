import XCTest
import StoreKit
@testable import VisualTimer

final class StoreKitProTests: XCTestCase {
    @MainActor
    func testStoreKitLoadsProProductFromLocalConfiguration() async throws {
        let manager = StoreKitManager()
        await manager.loadProducts()
        await manager.refreshEntitlements()

        let product = try XCTUnwrap(
            manager.proProduct,
            "Expected orehruoy.visualtimer.pro to load from VisualTimer.storekit attached to the VisualTimer scheme"
        )
        XCTAssertEqual(product.id, StoreKitManager.proProductID)
        XCTAssertEqual(product.type, .nonConsumable)
        XCTAssertTrue(product.isFamilyShareable, "Visual Timer Pro must have Family Sharing enabled")

        let price = try XCTUnwrap(manager.displayPrice, "displayPrice must be populated dynamically from StoreKit")
        XCTAssertTrue(
            price.contains("3.99") || price.contains("3,99"),
            "Expected live StoreKit price 3.99, got: \(price)"
        )
    }
}
