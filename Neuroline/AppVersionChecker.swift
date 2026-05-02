import Foundation
import UIKit

enum AppVersionChecker {
    private static func marketingVersionString() -> String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "0"
    }

    /// True when `lhs` should be strictly before `rhs` semantically (`1.0.2 < 1.0.10`).
    static func isVersion(_ lhs: String, lessThan rhs: String) -> Bool {
        lhsTokens(lhs).lexicographicallyPrecedes(rhsTokens(rhs)) { $0 < $1 }
    }

    /// Force update gate: enforced version must satisfy minimum when flag is on.
    static func shouldForceUpdate(config: AppRemoteConfig) -> Bool {
        guard config.appForceUpdateEnabled else { return false }
        guard !config.appMinSupportedVersion.isEmpty else { return false }
        let current = marketingVersionString()
        guard !current.isEmpty else { return false }
        return isVersion(current, lessThan: config.appMinSupportedVersion)
    }

    /// Soft-update gate: newer `app_latest_version` published and flag on.
    static func shouldOfferSoftUpdate(config: AppRemoteConfig) -> Bool {
        guard config.appSoftUpdateEnabled else { return false }
        guard !config.appLatestVersion.isEmpty else { return false }
        let current = marketingVersionString()
        guard !current.isEmpty else { return false }
        return isVersion(current, lessThan: config.appLatestVersion)
    }

    private static func lhsTokens(_ s: String) -> [Int] {
        sanitize(s).split(separator: ".").map { fragment in Int(fragment) ?? -1 }.filter { $0 >= 0 }
    }

    private static func rhsTokens(_ s: String) -> [Int] {
        sanitize(s).split(separator: ".").map { fragment in Int(fragment) ?? Int.max }.filter { $0 >= 0 }
    }

    private static func sanitize(_ s: String) -> String {
        s.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "vV"))
    }

    /// Open App Store URL; falls back gracefully when missing or malformed.
    static func openStore(urlString configURL: String) {
        // TODO(privacy-policy): Mention crash diagnostics in your App Store privacy details when Crashlytics is enabled.
        let trimmed = configURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if let url = URL(string: trimmed), !trimmed.isEmpty, url.scheme == "https" || url.scheme == "itms-apps" || url.scheme == "itms" {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
            return
        }
        guard let slug = Bundle.main.object(forInfoDictionaryKey: "AppStoreSlug") as? String, let url = URL(string: "https://apps.apple.com/app/\(slug)") else {
            #if DEBUG
            print("[AppVersionChecker] Missing app_store_url — add AppStoreSlug to Info or set URL in Firebase.")
            #endif
            CrashReportingService.shared.log("app_store_open_skipped_missing_url")
            return
        }
        UIApplication.shared.open(url)
    }

    static var bundleMarketingVersionForAnalytics: String { marketingVersionString() }

    static var bundleBuildNumber: String {
        (Bundle.main.infoDictionary?["CFBundleVersion"] as? String) ?? ""
    }

    /// `true` if Remote Config versioning looks unusable — never crash; optional non-fatal.
    static func isLikelyMalformedVersionTriple(_ raw: String) -> Bool {
        let t = sanitize(raw.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !t.isEmpty else { return true }
        let parts = t.split(separator: ".")
        guard !parts.isEmpty, parts.allSatisfy({ Int($0) != nil }) else { return true }
        return false
    }
}
