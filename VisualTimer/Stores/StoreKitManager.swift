import Foundation
import StoreKit
import Combine

@MainActor
public final class StoreKitManager: ObservableObject {
    public static let proProductID = "orehruoy.visualtimer.pro"

    @Published public private(set) var proProduct: Product?
    @Published public private(set) var isProUnlocked: Bool = false
    @Published public private(set) var isLoadingProduct: Bool = false
    @Published public private(set) var isPurchasing: Bool = false
    @Published public var statusMessageKey: String?

    private var updatesTask: Task<Void, Never>?

    public init() {
        updatesTask = observeTransactionUpdates()
        Task {
            await loadProducts()
            await refreshEntitlements()
        }
    }

    deinit {
        updatesTask?.cancel()
    }

    public var displayPrice: String? {
        proProduct?.displayPrice
    }

    public func loadProducts() async {
        isLoadingProduct = true
        defer { isLoadingProduct = false }
        do {
            let products = try await Product.products(for: [Self.proProductID])
            proProduct = products.first
        } catch {
            proProduct = nil
        }
    }

    public func refreshEntitlements() async {
        var unlocked = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               transaction.productID == Self.proProductID,
               transaction.revocationDate == nil {
                unlocked = true
            }
        }
        isProUnlocked = unlocked
    }

    public func purchasePro() async {
        statusMessageKey = nil
        if proProduct == nil {
            await loadProducts()
        }
        guard let product = proProduct else {
            statusMessageKey = "pro.status.unavailable"
            return
        }

        isPurchasing = true
        defer { isPurchasing = false }

        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                switch verification {
                case .verified(let transaction):
                    await transaction.finish()
                    isProUnlocked = true
                    statusMessageKey = "pro.status.unlocked"
                case .unverified:
                    statusMessageKey = "pro.status.failed"
                }
            case .userCancelled:
                statusMessageKey = nil
            case .pending:
                statusMessageKey = "pro.status.pending"
            @unknown default:
                statusMessageKey = "pro.status.failed"
            }
        } catch {
            statusMessageKey = "pro.status.failed"
        }
    }

    public func restorePurchases() async {
        statusMessageKey = nil
        isPurchasing = true
        defer { isPurchasing = false }

        do {
            try await AppStore.sync()
            await refreshEntitlements()
            statusMessageKey = isProUnlocked ? "pro.status.restored" : "pro.status.nothing_to_restore"
        } catch {
            statusMessageKey = "pro.status.failed"
        }
    }

    private func observeTransactionUpdates() -> Task<Void, Never> {
        Task { [weak self] in
            for await result in Transaction.updates {
                guard let self else { return }
                if case .verified(let transaction) = result {
                    await transaction.finish()
                    await self.refreshEntitlements()
                }
            }
        }
    }
}
