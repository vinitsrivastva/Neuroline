import Foundation

/// Snapshot of Firebase Remote Config — safe defaults used until fetch succeeds.
/// Internal parameter names mirror Firebase Remote Config keys.
struct AppRemoteConfig: Equatable, Sendable {
    let appMinSupportedVersion: String
    let appLatestVersion: String
    let appForceUpdateEnabled: Bool
    let appSoftUpdateEnabled: Bool
    let appStoreURL: String
    let appUpdateTitle: String
    let appUpdateMessage: String
    let appUpdateWhatsNewItems: String

    let featureMemoryRecallEnabled: Bool
    let featureReflectionEnabled: Bool
    let featureImportEnabled: Bool
    let featureVoiceCaptureEnabled: Bool
    let featureTimelineSearchEnabled: Bool

    let killLocalGeneration: Bool
    let killReflectionGeneration: Bool
    let killRecallGeneration: Bool
    let killImportProcessing: Bool

    let freeStarterEnabled: Bool
    let freeMaxThoughts: Int
    let freeRecallPerDay: Int
    let freeReflectionPerWeek: Int

    let showProBadge: Bool
    let showYearlyPlan: Bool

    static let bundledDefaults = AppRemoteConfig(
        appMinSupportedVersion: "1.0.0",
        appLatestVersion: "1.0.0",
        appForceUpdateEnabled: false,
        appSoftUpdateEnabled: false,
        appStoreURL: "",
        appUpdateTitle: "",
        appUpdateMessage: "",
        appUpdateWhatsNewItems: "[]",
        featureMemoryRecallEnabled: true,
        featureReflectionEnabled: true,
        featureImportEnabled: true,
        featureVoiceCaptureEnabled: true,
        featureTimelineSearchEnabled: true,
        killLocalGeneration: false,
        killReflectionGeneration: false,
        killRecallGeneration: false,
        killImportProcessing: false,
        freeStarterEnabled: true,
        freeMaxThoughts: 20,
        freeRecallPerDay: 1,
        freeReflectionPerWeek: 1,
        showProBadge: true,
        showYearlyPlan: true
    )
}
