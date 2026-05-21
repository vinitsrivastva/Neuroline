import Foundation

#if canImport(FirebaseCore)
import FirebaseCore
#endif
#if canImport(FirebaseAnalytics)
import FirebaseAnalytics
#endif

/// Privacy-safe Firebase Analytics — screen names and app lifecycle only (no thought content).
final class AnalyticsService {
    static let shared = AnalyticsService()

    private var isEnabled = false

    private init() {}

    func configure(firebaseIsConfigured: Bool) {
        guard firebaseIsConfigured, !isEnabled else { return }

        #if canImport(FirebaseAnalytics)
        #if canImport(FirebaseCore)
        guard FirebaseApp.app() != nil else { return }
        #endif
        Analytics.setAnalyticsCollectionEnabled(true)
        isEnabled = true
        #if DEBUG
        print("[Analytics] collection enabled")
        #endif
        #endif
    }

    func logAppOpen() {
        #if canImport(FirebaseAnalytics)
        guard isEnabled else { return }
        Analytics.logEvent(AnalyticsEventAppOpen, parameters: nil)
        #endif
    }

    func logScreen(_ screenName: String) {
        #if canImport(FirebaseAnalytics)
        guard isEnabled else { return }
        Analytics.logEvent(
            AnalyticsEventScreenView,
            parameters: [
                AnalyticsParameterScreenName: screenName,
                AnalyticsParameterScreenClass: screenName,
            ]
        )
        #endif
    }
}
