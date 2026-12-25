import StoreKit
import SwiftUI

/// Configure the annual auto-renewable product in App Store Connect.
@MainActor
final class ProStore: ObservableObject {
    static let productID = "com.shiftandhours.tracker.pro.annual"
    // Previously sold non-consumable purchases continue to unlock Pro.
    static let lifetimeProductID = "com.shiftandhours.tracker.pro"

    @Published private(set) var product: Product?
    @Published private(set) var isPro = false
    @Published private(set) var hasLifetimeAccess = false
    @Published private(set) var isBusy = false
    @Published private(set) var message: String?
    private var refreshTask: Task<Void, Never>?

    func observeTransactions() async {
        await refreshEntitlements()
        for await result in Transaction.updates {
            guard !Task.isCancelled else { return }
            if case .verified(let transaction) = result,
               [Self.productID, Self.lifetimeProductID].contains(transaction.productID) {
                await refreshEntitlements()
                await transaction.finish()
            }
        }
    }

    func loadProduct() async {
        guard product == nil else { return }
        do {
            let candidate = try await Product.products(for: [Self.productID]).first
            guard let candidate,
                  candidate.type == .autoRenewable,
                  let period = candidate.subscription?.subscriptionPeriod,
                  period.unit == .year, period.value == 1 else {
                product = nil
                message = "The annual subscription is currently unavailable. Please try again later."
                return
            }
            product = candidate
            message = nil
        } catch {
            message = "Couldn’t load the subscription. Please try again."
        }
    }

    func purchase() async {
        guard !isBusy, !isPro, let product else { return }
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
            if !isPro { message = "No active Pro subscription or lifetime purchase was found for this Apple Account." }
        } catch {
            message = "Couldn’t restore purchases. Please try again."
        }
    }

    // currentEntitlements includes subscriptions in a billing grace period.
    // Recheck on foreground, transaction updates and at the next expiration.
    func refreshEntitlements() async {
        var lifetime = false
        var annual = false
        var expiration: Date?
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result,
                  transaction.revocationDate == nil,
                  !transaction.isUpgraded else { continue }
            if transaction.productID == Self.lifetimeProductID,
               transaction.productType == .nonConsumable {
                lifetime = true
            } else if transaction.productID == Self.productID,
                      transaction.productType == .autoRenewable {
                annual = true
                expiration = transaction.expirationDate
            }
        }
        hasLifetimeAccess = lifetime
        isPro = lifetime || annual
        refreshTask?.cancel()
        refreshTask = nil
        if annual, let expiration {
            // A past expiration can indicate grace period. Check again in five minutes.
            let remaining = expiration.timeIntervalSinceNow
            let delay = remaining > 0 ? min(remaining + 1, 86_400) : 300
            refreshTask = Task { [weak self] in
                do { try await Task.sleep(for: .seconds(delay)) } catch { return }
                guard !Task.isCancelled else { return }
                await self?.refreshEntitlements()
            }
        }
    }
}
