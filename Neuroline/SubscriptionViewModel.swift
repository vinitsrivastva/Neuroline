import Foundation
import SwiftUI
import Combine
#if canImport(RevenueCat)
import RevenueCat
#endif

// MARK: - Subscription View Model
// RevenueCat-backed UI state for the pricing screen.

@MainActor
final class SubscriptionViewModel: ObservableObject {

    // MARK: - Billing Option

    enum BillingOption: String, CaseIterable, Identifiable {
        case weekly  = "Weekly"
        case monthly = "Monthly"
        case yearly  = "Yearly"
        var id: String { rawValue }
    }

    // MARK: - UI State

    @Published var selectedBilling: BillingOption = .monthly
    @Published var isPurchasing = false
    @Published var isRestoring  = false
    @Published var isLoadingProducts = false
    @Published var errorMessage: String? = nil
    @Published var showRevenueCatPaywall = false
    @Published var hasProEntitlement = false

    // MARK: - Price Strings

    var weeklyPrice: String = "$3.99"
    var monthlyPrice: String = "$5.99"
    var yearlyPrice:  String = "$49.99"
    var lifetimePrice: String = "$149.99"
    var yearlySavingsLabel: String? = "Best value"
    var yearlyPerMonthNote: String? = "≈ $4.17 / month"
    private var weeklyPackageIdentifier = "weekly"
    private var monthlyPackageIdentifier = "monthly"
    private var yearlyPackageIdentifier = "yearly"
    private var lifetimePackageIdentifier = "lifetime"

    // MARK: - Computed

    var currentDisplayPrice: String {
        switch selectedBilling {
        case .weekly:
            return "\(weeklyPrice) / week"
        case .monthly:
            return "\(monthlyPrice) / month"
        case .yearly:
            return "\(yearlyPrice) / year"
        }
    }

    var isBusy: Bool { isPurchasing || isRestoring }
    private var entitlementIdentifiers: [String] { ["Neuroline Pro", "neuroline_pro"] }

    // MARK: - Actions

    func loadProductsAndCustomerInfo() {
        Task {
            await refreshCustomerInfo()
            await fetchOfferings()
        }
    }

    func purchase() {
        guard !isBusy else { return }
        errorMessage = nil
        isPurchasing = true

        Task { @MainActor in
            defer { isPurchasing = false }
            do {
                if selectedBilling == .weekly {
                    try await purchase(packageIdentifier: weeklyPackageIdentifier)
                } else if selectedBilling == .monthly {
                    try await purchase(packageIdentifier: monthlyPackageIdentifier)
                } else {
                    try await purchase(packageIdentifier: yearlyPackageIdentifier)
                }
            } catch {
                CrashReportingService.shared.recordNonFatal(error, context: ["feature": "subscription", "stage": "purchase"])
                errorMessage = error.localizedDescription
            }
        }
    }

    func restore() {
        guard !isBusy else { return }
        errorMessage = nil
        isRestoring = true

        Task { @MainActor in
            defer { isRestoring = false }
            do {
                try await restorePurchases()
            } catch {
                CrashReportingService.shared.recordNonFatal(error, context: ["feature": "subscription", "stage": "restore"])
                errorMessage = error.localizedDescription
            }
        }
    }

    func refreshCustomerInfo() async {
        #if canImport(RevenueCat)
        do {
            let info = try await Purchases.shared.customerInfo()
            updateProState(from: info)
        } catch {
            CrashReportingService.shared.recordNonFatal(error, context: ["feature": "subscription", "stage": "customer_info"])
            errorMessage = "Couldn’t load subscription status. Please try again."
        }
        #else
        errorMessage = "RevenueCat SDK is not installed yet."
        #endif
    }

    // Optional hook to open a hosted paywall if package mapping fails.
    func presentPaywall() {
        showRevenueCatPaywall = true
    }

    private func fetchOfferings() async {
        #if canImport(RevenueCat)
        isLoadingProducts = true
        defer { isLoadingProducts = false }
        do {
            let offerings = try await Purchases.shared.offerings()
            guard let current = offerings.current else {
                errorMessage = "No active offering found. Check RevenueCat dashboard."
                return
            }

            if let weekly = resolvePackage(in: current.availablePackages, key: "weekly") {
                weeklyPrice = weekly.storeProduct.localizedPriceString
                weeklyPackageIdentifier = weekly.identifier
            }
            if let monthly = resolvePackage(in: current.availablePackages, key: "monthly") {
                monthlyPrice = monthly.storeProduct.localizedPriceString
                monthlyPackageIdentifier = monthly.identifier
            }
            if let yearly = resolvePackage(in: current.availablePackages, key: "yearly") {
                yearlyPrice = yearly.storeProduct.localizedPriceString
                yearlyPackageIdentifier = yearly.identifier
            }
            if let lifetime = resolvePackage(in: current.availablePackages, key: "lifetime") {
                lifetimePrice = lifetime.storeProduct.localizedPriceString
                lifetimePackageIdentifier = lifetime.identifier
            }
        } catch {
            CrashReportingService.shared.recordNonFatal(error, context: ["feature": "subscription", "stage": "offerings"])
            errorMessage = "Couldn’t load subscription options. Please try again."
        }
        #endif
    }

    #if canImport(RevenueCat)
    private func resolvePackage(in packages: [Package], key: String) -> Package? {
        packages.first {
            $0.identifier.lowercased().contains(key) ||
            $0.storeProduct.productIdentifier.lowercased().contains(key)
        }
    }

    private func purchase(packageIdentifier: String) async throws {
        let offerings = try await Purchases.shared.offerings()
        guard let current = offerings.current,
              let package = current.availablePackages.first(where: { $0.identifier == packageIdentifier }) else {
            // Fall back to paywall if direct package mapping isn't available.
            showRevenueCatPaywall = true
            return
        }
        let result = try await Purchases.shared.purchase(package: package)
        updateProState(from: result.customerInfo)
    }

    private func restorePurchases() async throws {
        let info = try await Purchases.shared.restorePurchases()
        updateProState(from: info)
    }

    private func updateProState(from customerInfo: CustomerInfo) {
        let hasNamedEntitlement = entitlementIdentifiers.contains { key in
            customerInfo.entitlements[key]?.isActive == true
        }
        let hasAnyActiveEntitlement = !customerInfo.entitlements.active.isEmpty
        let isActive = hasNamedEntitlement || hasAnyActiveEntitlement
        hasProEntitlement = isActive
        UserDefaults.standard.set(isActive, forKey: "neuroline.isPro")
    }
    #else
    private func purchase(packageIdentifier: String) async throws {
        throw NSError(domain: "RevenueCatMissing", code: 1, userInfo: [
            NSLocalizedDescriptionKey: "RevenueCat SDK is not installed yet."
        ])
    }

    private func restorePurchases() async throws {
        throw NSError(domain: "RevenueCatMissing", code: 1, userInfo: [
            NSLocalizedDescriptionKey: "RevenueCat SDK is not installed yet."
        ])
    }
    #endif
}

// MARK: - Pro Features

enum ProFeature: CaseIterable {
    case unlimited, voice, recall, aiAnswers, linked, reflections, memoryWindows, importNotes, onDevice, exportDelete

    var icon: String {
        switch self {
        case .unlimited:     return "infinity"
        case .voice:         return "mic.fill"
        case .recall:        return "magnifyingglass"
        case .aiAnswers:     return "sparkles"
        case .linked:        return "link"
        case .reflections:   return "chart.line.uptrend.xyaxis"
        case .memoryWindows: return "calendar"
        case .importNotes:   return "square.and.arrow.down"
        case .onDevice:      return "cpu"
        case .exportDelete:  return "square.and.arrow.up"
        }
    }

    var title: String {
        switch self {
        case .unlimited:     return "Unlimited thoughts"
        case .voice:         return "Unlimited voice capture"
        case .recall:        return "Unlimited memory recall"
        case .aiAnswers:     return "Memory answers"
        case .linked:        return "Linked memories across time"
        case .reflections:   return "Deeper reflection patterns"
        case .memoryWindows: return "Longer memory windows"
        case .importNotes:   return "Import old notes"
        case .onDevice:      return "Private memory features"
        case .exportDelete:  return "Export or delete anytime"
        }
    }

    var detail: String? {
        switch self {
        case .recall:        return "Finds memories by meaning"
        case .aiAnswers:     return "Grounded in your own thoughts"
        case .linked:        return "See what keeps connecting"
        case .reflections:   return "Notice what keeps coming back"
        case .importNotes:   return "From Notes, Markdown, text files"
        case .onDevice:      return "No cloud required"
        case .exportDelete:  return "Free and Pro"
        default: return nil
        }
    }
}

