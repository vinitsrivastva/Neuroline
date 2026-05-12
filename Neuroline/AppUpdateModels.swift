import Foundation

struct AppUpdateConfig: Equatable {
    let title: String
    let message: String
    let whatsNewItems: [String]
    let latestVersion: String
    let minSupportedVersion: String
    let isForceEnabled: Bool
    let isSoftEnabled: Bool
}

enum AppUpdateState: Equatable {
    case none
    case soft(config: AppUpdateConfig)
    case force(config: AppUpdateConfig)
}
