import Foundation
import SwiftUI
import Combine

// MARK: - Subscription View Model
// UI state for the pricing screen.
// Wire onPurchaseMonthly / onPurchaseYearly / onRestore to StoreKit or RevenueCat.

@MainActor
final class SubscriptionViewModel: ObservableObject {

    // MARK: - Billing Option

    enum BillingOption: String, CaseIterable, Identifiable {
        case monthly = "Monthly"
        case yearly  = "Yearly"
        var id: String { rawValue }
    }

    // MARK: - UI State

    @Published var selectedBilling: BillingOption = .yearly
    @Published var isPurchasing = false
    @Published var isRestoring  = false
    @Published var errorMessage: String? = nil

    // MARK: - Price Strings
    // Override these from your StoreKit / RevenueCat product.displayPrice in production.
    // Keep them as settable vars so the parent can inject localised prices without
    // subclassing or wrapping the VM.

    var monthlyPrice: String = "$6"
    var yearlyPrice:  String = "$49"
    var yearlySavingsLabel: String? = "Save 32%"
    var yearlyPerMonthNote: String? = "≈ $4.08 / month"

    // MARK: - Purchase Actions (plug in StoreKit / RevenueCat)
    // These are declared as optional async throwing closures so the purchase manager
    // can own the logic while the VM owns the loading/error state.

    var onPurchaseMonthly: (() async throws -> Void)? = nil
    var onPurchaseYearly:  (() async throws -> Void)? = nil
    var onRestore:         (() async throws -> Void)? = nil

    // MARK: - Computed

    var currentDisplayPrice: String {
        selectedBilling == .monthly
            ? "\(monthlyPrice) / month"
            : "\(yearlyPrice) / year"
    }

    var isBusy: Bool { isPurchasing || isRestoring }

    var primaryCTATitle: String {
        isPurchasing ? "Setting up…" : "Start your private memory"
    }

    // MARK: - Actions

    func purchase() {
        guard !isBusy else { return }
        errorMessage = nil
        isPurchasing = true

        Task { @MainActor in
            defer { isPurchasing = false }
            do {
                if selectedBilling == .monthly {
                    try await onPurchaseMonthly?()
                } else {
                    try await onPurchaseYearly?()
                }
            } catch {
                errorMessage = "Something went wrong. Please try again."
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
                try await onRestore?()
            } catch {
                errorMessage = "Couldn't restore purchases. Please check your Apple ID and try again."
            }
        }
    }
}

// MARK: - Pro Features

enum ProFeature: CaseIterable {
    case unlimited, voice, recall, aiAnswers, linked, reflections, importNotes, onDevice

    var icon: String {
        switch self {
        case .unlimited:   return "infinity"
        case .voice:       return "mic.fill"
        case .recall:      return "magnifyingglass"
        case .aiAnswers:   return "sparkles"
        case .linked:      return "link"
        case .reflections: return "chart.line.uptrend.xyaxis"
        case .importNotes: return "square.and.arrow.down"
        case .onDevice:    return "cpu"
        }
    }

    var title: String {
        switch self {
        case .unlimited:   return "Unlimited thoughts"
        case .voice:       return "Unlimited voice capture"
        case .recall:      return "Ask your memory anything"
        case .aiAnswers:   return "Private AI answers"
        case .linked:      return "Linked memories across time"
        case .reflections: return "Reflection patterns"
        case .importNotes: return "Import old notes"
        case .onDevice:    return "On-device intelligence"
        }
    }

    var detail: String? {
        switch self {
        case .recall:      return "Finds memories by meaning"
        case .aiAnswers:   return "Grounded in your own thoughts"
        case .linked:      return "See what keeps connecting"
        case .reflections: return "Notice what keeps coming back"
        case .importNotes: return "From Notes, Markdown, text files"
        case .onDevice:    return "No cloud required"
        default: return nil
        }
    }
}

// MARK: - Free Features

enum FreeFeature: String, CaseIterable {
    case capture   = "Up to 50 thoughts"
    case voice     = "Short voice notes"
    case timeline  = "Private timeline"
    case recall    = "Try private AI recall"
    case export    = "Export anytime"
    case delete    = "Delete anytime"
}
