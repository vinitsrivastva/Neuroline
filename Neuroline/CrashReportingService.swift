import Foundation
#if canImport(FirebaseCore)
import FirebaseCore
#endif
#if canImport(FirebaseCrashlytics)
import FirebaseCrashlytics
#endif

/// Centralized, privacy-safe crash reporting. Never log thought content, queries, transcripts, or model output.
///
/// TODO: Update your App Store privacy policy to mention that Neuroline may collect crash diagnostics
/// (without thought content) to improve stability.
final class CrashReportingService {
    static let shared = CrashReportingService()

    private var didConfigure = false
    private var isCrashlyticsEnabled = false

    private init() {}

    /// Call only after `FirebaseBootstrap.configureIfPlistPresent()` succeeds.
    func configure(firebaseIsConfigured: Bool) {
        guard !didConfigure else { return }
        didConfigure = true

        guard firebaseIsConfigured else {
            #if DEBUG
            print("[CrashReporting] skipped — Firebase not configured")
            #endif
            return
        }

        #if canImport(FirebaseCrashlytics)
        #if canImport(FirebaseCore)
        guard FirebaseApp.app() != nil else {
            #if DEBUG
            print("[CrashReporting] skipped — FirebaseApp is nil")
            #endif
            return
        }
        #endif
        #if DEBUG
        let force = ProcessInfo.processInfo.environment["NEUROLINE_FORCE_CRASHLYTICS_DEBUG"] == "1"
        Crashlytics.crashlytics().setCrashlyticsCollectionEnabled(force)
        #else
        Crashlytics.crashlytics().setCrashlyticsCollectionEnabled(true)
        #endif
        isCrashlyticsEnabled = true
        #endif

        setStaticDeviceContext()

        #if DEBUG
        print("[CrashReporting] configured=true collectionEnabled=\(isCollectionEnabledForDebugLog())")
        #endif
    }

    private func isCollectionEnabledForDebugLog() -> Bool {
        #if canImport(FirebaseCrashlytics)
        #if DEBUG
        return ProcessInfo.processInfo.environment["NEUROLINE_FORCE_CRASHLYTICS_DEBUG"] == "1"
        #else
        return true
        #endif
        #else
        return false
        #endif
    }

    private func setStaticDeviceContext() {
        setKey("app_version", AppVersionChecker.bundleMarketingVersionForAnalytics)
        setKey("build_number", AppVersionChecker.bundleBuildNumber)
    }

    func setUserPlan(_ plan: String) {
        setKey("plan_state", plan)
    }

    func setAppState(_ state: String) {
        setKey("app_state", state)
    }

    func setFeatureContext(_ feature: String) {
        setKey("feature_context", feature)
    }

    func setLastScreen(_ screen: String) {
        setKey("last_screen", screen)
    }

    func setLastFeatureAction(_ action: String) {
        setKey("last_feature_action", action)
    }

    func setOnboardingCompleted(_ completed: Bool) {
        setKey("onboarding_completed", completed ? "true" : "false")
    }

    func setRemoteConfigLoaded(_ loaded: Bool) {
        setKey("remote_config_loaded", loaded ? "true" : "false")
    }

    func setMemoryWarningSeen(_ seen: Bool) {
        setKey("memory_warning_seen", seen ? "true" : "false")
    }

    func applyRemoteConfigFlags(_ config: AppRemoteConfig) {
        setKey("recall_enabled", config.featureMemoryRecallEnabled ? "true" : "false")
        setKey("reflection_enabled", config.featureReflectionEnabled ? "true" : "false")
        setKey("import_enabled", config.featureImportEnabled ? "true" : "false")
        setKey("local_generation_killed", config.killLocalGeneration ? "true" : "false")
        setKey("recall_generation_killed", config.killRecallGeneration ? "true" : "false")
        setKey("reflection_generation_killed", config.killReflectionGeneration ? "true" : "false")
    }

    func log(_ message: String) {
        #if DEBUG
        print("[CrashReporting] \(message)")
        #endif
        #if canImport(FirebaseCrashlytics)
        guard isCrashlyticsEnabled else { return }
        Crashlytics.crashlytics().log(message)
        #endif
    }

    func recordNonFatal(_ error: Error, context: [String: String] = [:]) {
        #if canImport(FirebaseCrashlytics)
        guard isCrashlyticsEnabled else { return }
        for (k, v) in context.prefix(64) {
            Crashlytics.crashlytics().setCustomValue(v, forKey: sanitizeKey(k))
        }
        Crashlytics.crashlytics().record(error: error)
        #elseif DEBUG
        print("[CrashReporting][nonfatal] \(error.localizedDescription) \(context)")
        #endif
    }

    func recordNonFatalMessage(_ message: String, context: [String: String] = [:]) {
        recordNonFatal(NSError(domain: "Neuroline", code: -1, userInfo: [NSLocalizedDescriptionKey: message]), context: context)
    }

    private func setKey(_ key: String, _ value: String) {
        #if canImport(FirebaseCrashlytics)
        guard isCrashlyticsEnabled else { return }
        Crashlytics.crashlytics().setCustomValue(value, forKey: sanitizeKey(key))
        #endif
    }

    private func sanitizeKey(_ key: String) -> String {
        key.replacingOccurrences(of: " ", with: "_")
            .replacingOccurrences(of: "/", with: "_")
    }
}
