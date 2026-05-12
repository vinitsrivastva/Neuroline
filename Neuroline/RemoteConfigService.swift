import Foundation
import Combine

#if canImport(FirebaseCore)
import FirebaseCore
#endif
#if canImport(FirebaseRemoteConfig)
import FirebaseRemoteConfig
#endif

@MainActor
final class RemoteConfigService: ObservableObject {
    static let shared = RemoteConfigService()

    @Published private(set) var config: AppRemoteConfig = .bundledDefaults
    @Published private(set) var isLoaded: Bool = false

    private let defaultsBaseline = AppRemoteConfig.bundledDefaults
    private let lastFetchKey = "neuroline.remoteConfig.lastSuccessfulFetch"

    private init() {}

    func configureLocalDefaultsOnly() {
        config = defaultsBaseline
        isLoaded = true
        #if DEBUG
        print("[RemoteConfig] Defaults loaded locally (bundled)")
        print("[RemoteConfig] Feature flags: recall=\(config.featureMemoryRecallEnabled) reflection=\(config.featureReflectionEnabled) import=\(config.featureImportEnabled) voice=\(config.featureVoiceCaptureEnabled) search=\(config.featureTimelineSearchEnabled)")
        print("[RemoteConfig] Kill switches: localGen=\(config.killLocalGeneration) reflectionGen=\(config.killReflectionGeneration) recallGen=\(config.killRecallGeneration) import=\(config.killImportProcessing)")
        #endif
        CrashReportingService.shared.applyRemoteConfigFlags(config)
    }

    func configureFirebaseSubsystemIfAvailable() {
        #if canImport(FirebaseRemoteConfig)
        guard FirebaseApp.app() != nil else {
            #if DEBUG
            print("[RemoteConfig] Firebase not configured — bundled defaults only.")
            #endif
            CrashReportingService.shared.setRemoteConfigLoaded(false)
            return
        }

        let rc = RemoteConfig.remoteConfig()
        let settings = RemoteConfigSettings()
        #if DEBUG
        settings.minimumFetchInterval = 0
        #else
        settings.minimumFetchInterval = 43200
        #endif
        rc.configSettings = settings
        rc.setDefaults(Self.plistDefaultsDictionary())

        config = Self.appConfig(from: rc)
        CrashReportingService.shared.applyRemoteConfigFlags(config)
        CrashReportingService.shared.setRemoteConfigLoaded(true)

        #if DEBUG
        print("[RemoteConfig] Firebase defaults applied to bridge")
        logValuesSummary(config)
        #endif
        #endif
    }

    func fetchAndActivate() async {
        #if canImport(FirebaseRemoteConfig)
        guard FirebaseApp.app() != nil else {
            #if DEBUG
            print("[RemoteConfig] fetch skipped — Firebase not configured.")
            #endif
            CrashReportingService.shared.log("remote_config_fetch_skipped_firebase_missing")
            return
        }

        let rc = RemoteConfig.remoteConfig()
        #if DEBUG
        print("[RemoteConfig] fetch started")
        #endif
        CrashReportingService.shared.log("remote_config_fetch_started")

        do {
            try await Self.fetchAndActivate(on: rc)
            config = Self.appConfig(from: rc)
            CrashReportingService.shared.applyRemoteConfigFlags(config)
            UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: lastFetchKey)
            CrashReportingService.shared.setRemoteConfigLoaded(true)
            isLoaded = true
            auditVersionKeys()
            #if DEBUG
            print("[RemoteConfig] fetch success · values refreshed")
            logValuesSummary(config)
            #endif
            CrashReportingService.shared.log("remote_config_fetch_success")
        } catch {
            CrashReportingService.shared.recordNonFatal(error, context: ["feature": "remote_config"])
            CrashReportingService.shared.log("remote_config_fetch_failed")
            #if DEBUG
            print("[RemoteConfig] fetch failure: \(error.localizedDescription)")
            #endif
        }
        #endif
    }

    func refreshIfStaleForForeground() async {
        let minInterval: TimeInterval
        #if DEBUG
        minInterval = 60
        #else
        minInterval = 7200
        #endif
        let last = UserDefaults.standard.double(forKey: lastFetchKey)
        guard last > 0, Date().timeIntervalSince1970 - last >= minInterval else { return }
        await fetchAndActivate()
    }

    private func auditVersionKeys() {
        if AppVersionChecker.isLikelyMalformedVersionTriple(config.appMinSupportedVersion) {
            CrashReportingService.shared.recordNonFatalMessage(
                "remote_config_malformed_version",
                context: ["key": "app_min_supported_version"]
            )
        }
        if AppVersionChecker.isLikelyMalformedVersionTriple(config.appLatestVersion) {
            CrashReportingService.shared.recordNonFatalMessage(
                "remote_config_malformed_version",
                context: ["key": "app_latest_version"]
            )
        }
    }

    private static func plistDefaultsDictionary() -> [String: NSObject] {
        let b = AppRemoteConfig.bundledDefaults
        return [
            "app_min_supported_version": b.appMinSupportedVersion as NSString,
            "app_latest_version": b.appLatestVersion as NSString,
            "app_force_update_enabled": NSNumber(value: b.appForceUpdateEnabled),
            "app_soft_update_enabled": NSNumber(value: b.appSoftUpdateEnabled),
            "app_store_url": b.appStoreURL as NSString,
            "app_update_title": b.appUpdateTitle as NSString,
            "app_update_message": b.appUpdateMessage as NSString,
            "app_update_whats_new_items": b.appUpdateWhatsNewItems as NSString,
            "feature_memory_recall_enabled": NSNumber(value: b.featureMemoryRecallEnabled),
            "feature_reflection_enabled": NSNumber(value: b.featureReflectionEnabled),
            "feature_import_enabled": NSNumber(value: b.featureImportEnabled),
            "feature_voice_capture_enabled": NSNumber(value: b.featureVoiceCaptureEnabled),
            "feature_timeline_search_enabled": NSNumber(value: b.featureTimelineSearchEnabled),
            "kill_local_generation": NSNumber(value: b.killLocalGeneration),
            "kill_reflection_generation": NSNumber(value: b.killReflectionGeneration),
            "kill_recall_generation": NSNumber(value: b.killRecallGeneration),
            "kill_import_processing": NSNumber(value: b.killImportProcessing),
            "free_starter_enabled": NSNumber(value: b.freeStarterEnabled),
            "free_max_thoughts": NSNumber(value: b.freeMaxThoughts),
            "free_recall_per_day": NSNumber(value: b.freeRecallPerDay),
            "free_reflection_per_week": NSNumber(value: b.freeReflectionPerWeek),
            "show_pro_badge": NSNumber(value: b.showProBadge),
            "show_yearly_plan": NSNumber(value: b.showYearlyPlan),
        ]
    }

    #if canImport(FirebaseRemoteConfig)
    private static func fetchAndActivate(on rc: RemoteConfig) async throws {
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            rc.fetchAndActivate { _, error in
                if let error {
                    cont.resume(throwing: error)
                } else {
                    cont.resume()
                }
            }
        }
    }

    private static func appConfig(from rc: RemoteConfig) -> AppRemoteConfig {
        let b = AppRemoteConfig.bundledDefaults

        func string(_ key: String, fallback: String) -> String {
            let raw = rc.configValue(forKey: key).stringValue ?? ""
            let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            return t.isEmpty ? fallback : t
        }

        func bool(forKey key: String) -> Bool {
            rc.configValue(forKey: key).boolValue
        }

        func intValue(_ key: String, fallback: Int) -> Int {
            let val = rc.configValue(forKey: key)
            let trimmed = val.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty, let parsed = Int(trimmed) {
                return max(0, parsed)
            }
            let n = val.numberValue.intValue
            if n == 0 {
                return max(0, fallback)
            }
            return max(0, n)
        }

        return AppRemoteConfig(
            appMinSupportedVersion: string("app_min_supported_version", fallback: b.appMinSupportedVersion),
            appLatestVersion: string("app_latest_version", fallback: b.appLatestVersion),
            appForceUpdateEnabled: bool(forKey: "app_force_update_enabled"),
            appSoftUpdateEnabled: bool(forKey: "app_soft_update_enabled"),
            appStoreURL: string("app_store_url", fallback: b.appStoreURL),
            appUpdateTitle: string("app_update_title", fallback: b.appUpdateTitle),
            appUpdateMessage: string("app_update_message", fallback: b.appUpdateMessage),
            appUpdateWhatsNewItems: string("app_update_whats_new_items", fallback: b.appUpdateWhatsNewItems),
            featureMemoryRecallEnabled: bool(forKey: "feature_memory_recall_enabled"),
            featureReflectionEnabled: bool(forKey: "feature_reflection_enabled"),
            featureImportEnabled: bool(forKey: "feature_import_enabled"),
            featureVoiceCaptureEnabled: bool(forKey: "feature_voice_capture_enabled"),
            featureTimelineSearchEnabled: bool(forKey: "feature_timeline_search_enabled"),
            killLocalGeneration: bool(forKey: "kill_local_generation"),
            killReflectionGeneration: bool(forKey: "kill_reflection_generation"),
            killRecallGeneration: bool(forKey: "kill_recall_generation"),
            killImportProcessing: bool(forKey: "kill_import_processing"),
            freeStarterEnabled: bool(forKey: "free_starter_enabled"),
            freeMaxThoughts: intValue("free_max_thoughts", fallback: b.freeMaxThoughts),
            freeRecallPerDay: intValue("free_recall_per_day", fallback: b.freeRecallPerDay),
            freeReflectionPerWeek: intValue("free_reflection_per_week", fallback: b.freeReflectionPerWeek),
            showProBadge: bool(forKey: "show_pro_badge"),
            showYearlyPlan: bool(forKey: "show_yearly_plan")
        )
    }
    #endif

    #if DEBUG
    private func logValuesSummary(_ c: AppRemoteConfig) {
        print("[RemoteConfig] app_min_supported_version=\(c.appMinSupportedVersion) app_latest_version=\(c.appLatestVersion)")
        print("[RemoteConfig] force_update=\(c.appForceUpdateEnabled) soft_update=\(c.appSoftUpdateEnabled)")
    }
    #endif
}
