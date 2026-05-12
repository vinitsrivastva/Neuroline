import Foundation
import UIKit

@MainActor
final class VersionUpdateService {
    static let shared = VersionUpdateService()

    // Keep this as the single configurable fallback in-app update URL.
    static let appStoreURLString = "https://apps.apple.com/app/id0000000000"

    private init() {}

    func evaluateUpdateState() async -> AppUpdateState {
        await RemoteConfigService.shared.fetchAndActivate()
        let remote = RemoteConfigService.shared.config

        let currentRaw = currentAppVersion()
        guard let currentVersion = SemanticVersion(raw: currentRaw) else {
            #if DEBUG
            print("[AppUpdate] invalid current app version: \(currentRaw)")
            #endif
            return .none
        }

        let updateConfig = AppUpdateConfig(
            title: resolvedTitle(remote.appUpdateTitle),
            message: resolvedMessage(remote.appUpdateMessage),
            whatsNewItems: parseWhatsNewItems(remote.appUpdateWhatsNewItems),
            latestVersion: remote.appLatestVersion,
            minSupportedVersion: remote.appMinSupportedVersion,
            isForceEnabled: remote.appForceUpdateEnabled,
            isSoftEnabled: remote.appSoftUpdateEnabled
        )

        if remote.appForceUpdateEnabled,
           let minSupportedVersion = SemanticVersion(raw: remote.appMinSupportedVersion),
           currentVersion < minSupportedVersion {
            #if DEBUG
            print("[AppUpdate] state=force current=\(currentRaw) min=\(remote.appMinSupportedVersion) latest=\(remote.appLatestVersion)")
            #endif
            return .force(config: updateConfig)
        }

        if remote.appSoftUpdateEnabled,
           let latestVersion = SemanticVersion(raw: remote.appLatestVersion),
           currentVersion < latestVersion {
            #if DEBUG
            print("[AppUpdate] state=soft current=\(currentRaw) min=\(remote.appMinSupportedVersion) latest=\(remote.appLatestVersion)")
            #endif
            return .soft(config: updateConfig)
        }

        #if DEBUG
        print("[AppUpdate] state=none current=\(currentRaw) min=\(remote.appMinSupportedVersion) latest=\(remote.appLatestVersion) force=\(remote.appForceUpdateEnabled) soft=\(remote.appSoftUpdateEnabled)")
        #endif
        return .none
    }

    func openAppStore() {
        let remoteURL = RemoteConfigService.shared.config.appStoreURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let fallbackURL = Self.appStoreURLString
        let target = remoteURL.isEmpty ? fallbackURL : remoteURL
        guard let url = URL(string: target) else { return }
        UIApplication.shared.open(url, options: [:], completionHandler: nil)
    }

    private func currentAppVersion() -> String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    private func resolvedTitle(_ raw: String) -> String {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? "Neuroline update available" : value
    }

    private func resolvedMessage(_ raw: String) -> String {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? "Update to continue using the latest Neuroline experience." : value
    }

    private func parseWhatsNewItems(_ raw: String) -> [String] {
        guard let data = raw.data(using: .utf8) else { return [] }
        guard let parsed = try? JSONDecoder().decode([String].self, from: data) else { return [] }
        return parsed
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }
}
