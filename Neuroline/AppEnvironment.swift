import Foundation

enum AppEnvironment: String {
    case development = "DEVELOPMENT"
    case production = "PRODUCTION"

    static var current: AppEnvironment {
        let value = Bundle.main.object(forInfoDictionaryKey: "APP_ENVIRONMENT") as? String ?? "PRODUCTION"
        return value == "DEVELOPMENT" ? .development : .production
    }

    var isDevelopment: Bool {
        self == .development
    }
}
