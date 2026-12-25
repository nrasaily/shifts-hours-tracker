import StoreKit
import SwiftUI

/// The product ID must match the non-consumable configured in App Store Connect.
@MainActor
final class ProStore: ObservableObject {
    static let productID = "com.shiftandhours.tracker.pro"

    @Published private(set) var product: Product?
    @Published private(set) var isPro = false
    @Published private(set) var isBusy = false
    @Published private(set) var message: String?

    func observeTransactions() async {
        await refreshEntitlements()
        for await result in Transaction.updates {
            guard !Task.isCancelled else { return }
            if case .verified(let transaction) = result,
               transaction.productID == Self.productID {
                await refreshEntitlements()
                await transaction.finish()
            }
        }
    }

    func loadProduct() async {
        guard product == nil else { return }
        do {
            product = try await Product.products(for: [Self.productID]).first
            if product == nil {
                message = "Pro is currently unavailable. Please try again later."
            } else {
                message = nil
            }
        } catch {
            message = "Couldn’t load the purchase. Please try again."
        }
    }

    func purchase() async {
        guard !isBusy, let product else { return }
        isBusy = true
        message = nil
        defer { isBusy = false }
        do {
            switch try await product.purchase() {
            case .success(let verification):
                guard case .verified(let transaction) = verification else {
                    message = "The purchase couldn’t be verified. Try Restore Purchases."
                    return
                }
                await refreshEntitlements()
                await transaction.finish()
                if !isPro { message = "Purchase received. Try Restore Purchases to refresh access." }
            case .pending:
                message = "Your purchase is awaiting approval."
            case .userCancelled:
                break
            @unknown default:
                message = "The purchase couldn’t be completed. Please try again."
            }
        } catch {
            message = "The purchase couldn’t be completed. Please try again."
        }
    }

    func restore() async {
        guard !isBusy else { return }
        isBusy = true
        message = nil
        defer { isBusy = false }
        do {
            try await AppStore.sync()
            await refreshEntitlements()
            if !isPro { message = "No previous Pro purchase was found for this Apple Account." }
        } catch {
            message = "Couldn’t restore purchases. Please try again."
        }
    }

    private func refreshEntitlements() async {
        var hasPro = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               transaction.productID == Self.productID,
               transaction.productType == .nonConsumable,
               transaction.revocationDate == nil {
                hasPro = true
            }
        }
        isPro = hasPro
    }
}
