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
    enum RestoreState: Equatable {
        case idle
        case restoring
        case restored
        case notFound
        case failed
    }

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
    @Published var infoMessage: String? = nil
    @Published var showRevenueCatPaywall = false
    @Published var hasProEntitlement = false
    @Published var restoreState: RestoreState = .idle

    // MARK: - Price Strings

    var weeklyPrice: String = "$3.99"
    var monthlyPrice: String = "$5.99"
    var yearlyPrice:  String = "$49.99"
    var lifetimePrice: String = "$149.99"
    @Published var yearlySavingsLabel: String? = nil
    @Published var yearlyPerMonthNote: String? = nil
    @Published var weeklyIntro: SubscriptionIntroOfferDisplay? = nil
    @Published var monthlyIntro: SubscriptionIntroOfferDisplay? = nil
    @Published var yearlyIntro: SubscriptionIntroOfferDisplay? = nil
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

    var selectedIntroOffer: SubscriptionIntroOfferDisplay? {
        introOffer(for: selectedBilling)
    }

    func introOffer(for option: BillingOption) -> SubscriptionIntroOfferDisplay? {
        switch option {
        case .weekly: return weeklyIntro
        case .monthly: return monthlyIntro
        case .yearly: return yearlyIntro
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
        infoMessage = nil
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
        infoMessage = nil
        isRestoring = true
        restoreState = .restoring

        Task { @MainActor in
            defer { isRestoring = false }
            #if canImport(RevenueCat)
            do {
                let info = try await restorePurchases()
                updateProState(from: info)
                let isActive = isProActive(in: info)
                if isActive {
                    restoreState = .restored
                    infoMessage = "Your Neuroline access has been restored."
                } else {
                    restoreState = .notFound
                    errorMessage = "No previous purchases were found for this Apple account."
                }
                await refreshCustomerInfo()
                #if DEBUG
                print("[Subscription] restore finished active=\(isActive)")
                #endif
            } catch {
                restoreState = .failed
                CrashReportingService.shared.recordNonFatal(error, context: ["feature": "subscription", "stage": "restore"])
                errorMessage = "We couldn’t restore purchases right now. Please try again."
                #if DEBUG
                print("[Subscription] restore failed: \(error.localizedDescription)")
                #endif
            }
            #else
            restoreState = .failed
            errorMessage = "We couldn’t restore purchases right now. Please try again."
            #endif
        }
    }

    func refreshCustomerInfo() async {
        #if canImport(RevenueCat)
        do {
            let info = try await Purchases.shared.customerInfo()
            updateProState(from: info)
        } catch {
            CrashReportingService.shared.recordNonFatal(error, context: ["feature": "subscription", "stage": "customer_info"])
            // Temporarily suppress paywall noise while StoreKit/RevenueCat offerings are unstable.
            #if DEBUG
            errorMessage = "Couldn’t load subscription status. Please try again."
            #endif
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
            #if DEBUG
            logOfferingsDiagnostics(offerings)
            #endif
            guard let current = offerings.current else {
                #if DEBUG
                errorMessage = "No active offering found. Check RevenueCat dashboard."
                print("[RevenueCat] offerings.current is nil")
                #endif
                return
            }

            let weeklyPackage = resolvePackage(in: current.availablePackages, key: "weekly")
            let monthlyPackage = resolvePackage(in: current.availablePackages, key: "monthly")
            let yearlyPackage = resolvePackage(in: current.availablePackages, key: "yearly")

            if let weekly = weeklyPackage {
                weeklyPrice = weekly.storeProduct.localizedPriceString
                weeklyPackageIdentifier = weekly.identifier
            }
            if let monthly = monthlyPackage {
                monthlyPrice = monthly.storeProduct.localizedPriceString
                monthlyPackageIdentifier = monthly.identifier
            }
            if let yearly = yearlyPackage {
                yearlyPrice = yearly.storeProduct.localizedPriceString
                yearlyPackageIdentifier = yearly.identifier
            }
            if let lifetime = resolvePackage(in: current.availablePackages, key: "lifetime") {
                lifetimePrice = lifetime.storeProduct.localizedPriceString
                lifetimePackageIdentifier = lifetime.identifier
            }

            updateYearlyDerivedPricing(monthlyPackage: monthlyPackage, yearlyPackage: yearlyPackage)
            await applyIntroductoryOffers(
                weekly: weeklyPackage,
                monthly: monthlyPackage,
                yearly: yearlyPackage
            )
        } catch {
            #if DEBUG
            logOfferingsFetchFailure(error)
            #endif
            CrashReportingService.shared.recordNonFatal(error, context: ["feature": "subscription", "stage": "offerings"])
            // Temporarily suppress paywall noise while App Store / RevenueCat product mapping is fixed.
            #if DEBUG
            errorMessage = "Couldn’t load subscription options. Please try again."
            #endif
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

    private func updateYearlyDerivedPricing(monthlyPackage: Package?, yearlyPackage: Package?) {
        guard let yearlyPackage else {
            yearlyPerMonthNote = nil
            yearlySavingsLabel = nil
            return
        }

        let yearlyProduct = yearlyPackage.storeProduct
        let currencyCode = yearlyProduct.currencyCode ?? monthlyPackage?.storeProduct.currencyCode ?? "USD"

        if let perMonth = SubscriptionPriceFormatting.yearlyEquivalentPerMonth(
            yearlyAmount: yearlyProduct.price,
            currencyCode: currencyCode
        ) {
            yearlyPerMonthNote = "≈ \(perMonth) / month"
        } else {
            yearlyPerMonthNote = nil
        }

        if let monthlyProduct = monthlyPackage?.storeProduct,
           let percent = SubscriptionPriceFormatting.savingsPercent(
               monthlyAmount: monthlyProduct.price,
               yearlyAmount: yearlyProduct.price
           ) {
            yearlySavingsLabel = String(format: String(localized: "Save %d%%"), percent)
        } else {
            yearlySavingsLabel = String(localized: "Best value")
        }
    }

    private func applyIntroductoryOffers(weekly: Package?, monthly: Package?, yearly: Package?) async {
        let packages = [weekly, monthly, yearly].compactMap { $0 }
        guard !packages.isEmpty else {
            weeklyIntro = nil
            monthlyIntro = nil
            yearlyIntro = nil
            return
        }

        let eligibility = await Purchases.shared.checkTrialOrIntroDiscountEligibility(packages: packages)
        weeklyIntro = introDisplay(for: weekly, eligibility: eligibility, regularPriceLine: "\(weeklyPrice) / week")
        monthlyIntro = introDisplay(for: monthly, eligibility: eligibility, regularPriceLine: "\(monthlyPrice) / month")
        yearlyIntro = introDisplay(for: yearly, eligibility: eligibility, regularPriceLine: "\(yearlyPrice) / year")
        #if DEBUG
        logIntroOfferDiagnostics(weekly: weekly, monthly: monthly, yearly: yearly, eligibility: eligibility)
        #endif
    }

    private func introDisplay(
        for package: Package?,
        eligibility: [Package: IntroEligibility],
        regularPriceLine: String
    ) -> SubscriptionIntroOfferDisplay? {
        guard let package,
              let discount = package.storeProduct.introductoryDiscount,
              eligibility[package]?.status == .eligible else {
            return nil
        }
        let unitCount = max(discount.subscriptionPeriod.value, 1) * max(discount.numberOfPeriods, 1)
        let duration = SubscriptionPriceFormatting.durationPhrase(
            unitCount: unitCount,
            unitName: periodUnitName(discount.subscriptionPeriod.unit)
        )
        return SubscriptionPriceFormatting.introOffer(
            isFreeTrial: discount.paymentMode == .freeTrial,
            localizedIntroPrice: discount.localizedPriceString,
            durationPhrase: duration,
            regularPriceLine: regularPriceLine
        )
    }

    private func periodUnitName(_ unit: SubscriptionPeriod.Unit) -> String {
        switch unit {
        case .day: return "day"
        case .week: return "week"
        case .month: return "month"
        case .year: return "year"
        @unknown default: return "period"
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

    private func restorePurchases() async throws -> CustomerInfo {
        try await Purchases.shared.restorePurchases()
    }

    private func updateProState(from customerInfo: CustomerInfo) {
        let isActive = isProActive(in: customerInfo)
        hasProEntitlement = isActive
        UserDefaults.standard.set(isActive, forKey: "neuroline.isPro")
    }

    private func isProActive(in customerInfo: CustomerInfo) -> Bool {
        let hasNamedEntitlement = entitlementIdentifiers.contains { key in
            customerInfo.entitlements[key]?.isActive == true
        }
        let hasAnyActiveEntitlement = !customerInfo.entitlements.active.isEmpty
        return hasNamedEntitlement || hasAnyActiveEntitlement
    }

    #if DEBUG
    private func logOfferingsDiagnostics(_ offerings: Offerings) {
        let bundleId = Bundle.main.bundleIdentifier ?? "(missing)"
        let environment = Bundle.main.object(forInfoDictionaryKey: "APP_ENVIRONMENT") as? String ?? "(missing)"
        let currentID = offerings.current?.identifier ?? "(nil)"
        let allOfferingIDs = offerings.all.keys.sorted().joined(separator: ", ")

        print("[RevenueCat] Diagnostics start")
        print("[RevenueCat] bundle_id=\(bundleId) app_environment=\(environment)")
        print("[RevenueCat] offering_current=\(currentID) all_offerings=[\(allOfferingIDs)]")

        for (offeringID, offering) in offerings.all.sorted(by: { $0.key < $1.key }) {
            let packageDetails = offering.availablePackages.map { package in
                let productID = package.storeProduct.productIdentifier
                return "\(package.identifier):\(productID)"
            }.joined(separator: ", ")
            print("[RevenueCat] offering=\(offeringID) packages=[\(packageDetails)]")
            for package in offering.availablePackages {
                let intro = package.storeProduct.introductoryDiscount
                let introDescription: String
                if let intro {
                    introDescription = "mode=\(intro.paymentMode.rawValue) price=\(intro.localizedPriceString) periods=\(intro.numberOfPeriods) unit=\(intro.subscriptionPeriod.value)/\(intro.subscriptionPeriod.unit.rawValue)"
                } else {
                    introDescription = "none"
                }
                print("[RevenueCat] intro \(package.storeProduct.productIdentifier) \(introDescription)")
            }
        }
        print("[RevenueCat] Diagnostics end")
    }

    private func logIntroOfferDiagnostics(
        weekly: Package?,
        monthly: Package?,
        yearly: Package?,
        eligibility: [Package: IntroEligibility]
    ) {
        func line(_ name: String, package: Package?) {
            guard let package else {
                print("[RevenueCat] intro_eligibility \(name)=missing_package")
                return
            }
            let status = eligibility[package]?.status.description ?? "missing"
            print("[RevenueCat] intro_eligibility \(name)=\(package.storeProduct.productIdentifier) status=\(status)")
        }
        line("weekly", package: weekly)
        line("monthly", package: monthly)
        line("yearly", package: yearly)
    }

    private func logOfferingsFetchFailure(_ error: Error) {
        let bundleId = Bundle.main.bundleIdentifier ?? "(missing)"
        let environment = Bundle.main.object(forInfoDictionaryKey: "APP_ENVIRONMENT") as? String ?? "(missing)"
        print("[RevenueCat] offerings fetch failed bundle_id=\(bundleId) app_environment=\(environment)")
        print("[RevenueCat] offerings error=\(error.localizedDescription)")
    }
    #endif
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

