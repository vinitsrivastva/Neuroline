import Foundation
import os.log

#if canImport(FirebaseCore)
import FirebaseCore
#endif

enum FirebaseBootstrap {
    private static let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "app.neuroline", category: "Firebase")

    /// Runs `FirebaseApp.configure()` using the environment-specific GoogleService plist in the app bundle.
    /// Production: `GoogleService-Info.plist` · Development: `GoogleService-Info-Dev.plist`
    @discardableResult
    static func configureIfPlistPresent() -> Bool {
        #if canImport(FirebaseCore)
        if FirebaseApp.app() != nil {
            return true
        }

        guard let url = resolveGoogleServicePlistURL() else {
            log.error("Configured=false (no GoogleService-Info plist in app bundle).")
            return false
        }

        guard let options = FirebaseOptions(contentsOfFile: url.path) else {
            log.error("Configured=false (invalid plist at \(url.lastPathComponent, privacy: .public)).")
            return false
        }

        FirebaseApp.configure(options: options)
        log.info("Configured=true env=\(AppEnvironment.current.rawValue, privacy: .public) plist=\(url.lastPathComponent, privacy: .public)")
        return true
        #else
        return false
        #endif
    }

    private static func resolveGoogleServicePlistURL() -> URL? {
        let resourceName = AppEnvironment.current == .development
            ? "GoogleService-Info-Dev"
            : "GoogleService-Info"
        return Bundle.main.url(forResource: resourceName, withExtension: "plist")
    }
}
