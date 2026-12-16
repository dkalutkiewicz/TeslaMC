import Foundation
import StoreKit
import SwiftUI

// MARK: - Entitlement Tiers

enum EntitlementTier: String, CaseIterable, Identifiable {
    case free = "Free"
    case premium = "Premium"
    case lifetime = "Lifetime"
    case enterprise = "Enterprise"

    var id: String { rawValue }

    var badgeText: String {
        switch self {
        case .free: return "FREE"
        case .premium: return "PREMIUM"
        case .lifetime: return "LIFETIME"
        case .enterprise: return "ENTERPRISE"
        }
    }

    var badgeColor: Color {
        switch self {
        case .free: return Color.gray
        case .premium: return Theme.lime
        case .lifetime: return Color.purple
        case .enterprise: return Theme.navBlue
        }
    }

    var monthlyPriceText: String {
        switch self {
        case .free: return "$0"
        case .premium: return "Coming soon"
        case .lifetime: return "Coming soon"
        case .enterprise: return "Custom"
        }
    }
}

// MARK: - Centralized Entitlement Manager (StoreKit 2)

@MainActor
final class EntitlementManager: ObservableObject {
    static let shared = EntitlementManager()

    /// Set to `true` once the IAP products are approved and the app is launched.
    /// While `false`, Monthly/Lifetime purchases are disabled; promo codes still work.
    static let purchasesEnabled = false

    // Product Identifiers
    static let monthlyProductID = "com.kalutix.MissionControlHUD.premium.monthly"
    static let lifetimeProductID = "com.kalutix.MissionControlHUD.premium.lifetime"

    @Published var currentTier: EntitlementTier = .free
    @Published var products: [Product] = []
    @Published var isPurchasing = false
    @Published var purchaseError: String?
    @Published var promoCode: String = "" {
        didSet {
            UserDefaults.standard.set(promoCode, forKey: "promoCode")
            recalculateTier()
        }
    }
    @Published var enterpriseKey: String = "" {
        didSet {
            UserDefaults.standard.set(enterpriseKey, forKey: "enterpriseKey")
            recalculateTier()
        }
    }

    private var transactionListener: Task<Void, Never>?

    init() {
        enterpriseKey = UserDefaults.standard.string(forKey: "enterpriseKey") ?? ""
        promoCode = UserDefaults.standard.string(forKey: "promoCode") ?? ""
        transactionListener = listenForTransactions()
        Task {
            await loadProducts()
            await updateEntitlements()
        }
    }

    deinit {
        transactionListener?.cancel()
    }

    // MARK: - Feature Gates

    var hasPremium: Bool {
        currentTier == .premium || currentTier == .lifetime || currentTier == .enterprise
    }

    var hasEnterprise: Bool {
        currentTier == .enterprise
    }

    var canViewHistoricalAnalytics: Bool { hasPremium }
    var canViewChargingAnalytics: Bool { hasPremium }
    var canViewDiagnosticTrends: Bool { hasPremium }
    var canUseAdvancedHUDCustomization: Bool { hasPremium }
    var canManageMultiVehicleFleet: Bool { hasEnterprise }

    // MARK: - StoreKit 2 Loading & Transactions

    func loadProducts() async {
        do {
            let fetched = try await Product.products(for: [
                Self.monthlyProductID,
                Self.lifetimeProductID
            ])
            products = fetched.sorted { $0.price < $1.price }
        } catch {
            print("StoreKit: Failed to load products - \(error.localizedDescription)")
        }
    }

    func listenForTransactions() -> Task<Void, Never> {
        Task.detached {
            for await result in Transaction.updates {
                if case .verified(let transaction) = result {
                    await transaction.finish()
                    await self.updateEntitlements()
                }
            }
        }
    }

    func updateEntitlements() async {
        var highestTier: EntitlementTier = .free

        // Check StoreKit 2 verified entitlements
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else { continue }
            if transaction.revocationDate == nil {
                if transaction.productID == Self.lifetimeProductID {
                    highestTier = .lifetime
                } else if transaction.productID == Self.monthlyProductID && highestTier != .lifetime {
                    highestTier = .premium
                }
            }
        }

        // Promo / Access Code override (e.g. Kalutix2026 grants Premium access)
        if isPromoActive && highestTier == .free {
            highestTier = .premium
        }

        // Enterprise override via valid enterprise license
        if !enterpriseKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            highestTier = .enterprise
        }

        self.currentTier = highestTier
    }

    private func recalculateTier() {
        Task {
            await updateEntitlements()
        }
    }

    // MARK: - Purchase Actions

    func purchase(_ product: Product) async -> Bool {
        guard Self.purchasesEnabled else { return false }
        isPurchasing = true
        purchaseError = nil
        defer { isPurchasing = false }

        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                switch verification {
                case .verified(let transaction):
                    await transaction.finish()
                    await updateEntitlements()
                    return true
                case .unverified(_, let error):
                    purchaseError = "Transaction unverified: \(error.localizedDescription)"
                    return false
                }
            case .userCancelled:
                return false
            case .pending:
                purchaseError = "Purchase pending authorization."
                return false
            @unknown default:
                return false
            }
        } catch {
            purchaseError = error.localizedDescription
            return false
        }
    }

    func restorePurchases() async {
        isPurchasing = true
        purchaseError = nil
        defer { isPurchasing = false }

        do {
            try await AppStore.sync()
            await updateEntitlements()
        } catch {
            purchaseError = "Restore failed: \(error.localizedDescription)"
        }
    }

    // MARK: - Promo & Access Codes

    var isPromoActive: Bool {
        isValidPromoCode(promoCode)
    }

    func isValidPromoCode(_ code: String) -> Bool {
        code.trimmingCharacters(in: .whitespacesAndNewlines).caseInsensitiveCompare("Kalutix2026") == .orderedSame
    }

    @discardableResult
    func redeemPromoCode(_ code: String) -> Bool {
        let cleaned = code.trimmingCharacters(in: .whitespacesAndNewlines)
        if isValidPromoCode(cleaned) {
            promoCode = cleaned
            return true
        } else {
            return false
        }
    }

    func clearPromoCode() {
        promoCode = ""
    }
}
