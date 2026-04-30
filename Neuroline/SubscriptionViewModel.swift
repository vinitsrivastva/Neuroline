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

    var monthlyPrice: String = "$5.99"
    var yearlyPrice:  String = "$49.99"
    var yearlySavingsLabel: String? = "Best value"
    var yearlyPerMonthNote: String? = "≈ $4.17 / month"

    // MARK: - Purchase Actions (plug in StoreKit / RevenueCat)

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
        case .aiAnswers:     return "Private AI answers"
        case .linked:        return "Linked memories across time"
        case .reflections:   return "Deeper reflection patterns"
        case .memoryWindows: return "Longer memory windows"
        case .importNotes:   return "Import old notes"
        case .onDevice:      return "Private on-device intelligence"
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

// MARK: - Free Features

enum FreeFeature: String, CaseIterable {
    case capture    = "Capture up to 20 thoughts"
    case voice      = "Voice capture"
    case timeline   = "Private timeline"
    case recall     = "1 recall per day"
    case reflection = "1 reflection per week"
    case exportDel  = "Export or delete anytime"
}
