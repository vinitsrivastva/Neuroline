import Foundation

#if canImport(FirebaseCore)
import FirebaseCore
#endif

enum FirebaseBootstrap {
    /// Runs `FirebaseApp.configure()` when the environment-specific plist is present.
    @discardableResult
    static func configureIfPlistPresent() -> Bool {
        #if canImport(FirebaseCore)
        let fileName: String = {
            switch AppEnvironment.current {
            case .development:
                return "GoogleService-Info-Dev"
            case .production:
                return "GoogleService-Info-Prod"
            }
        }()

        guard let url = Bundle.main.url(forResource: fileName, withExtension: "plist") else {
            #if DEBUG
            print("[Firebase] Configured=false (\(fileName).plist missing). Remote Config + Crashlytics use safe local defaults.")
            #endif
            return false
        }

        guard let options = FirebaseOptions(contentsOfFile: url.path) else {
            #if DEBUG
            print("[Firebase] Configured=false (\(fileName).plist invalid).")
            #endif
            return false
        }

        FirebaseApp.configure(options: options)
        #if DEBUG
        print("[Firebase] Configured=true (\(fileName).plist)")
        #endif
        return true
        #else
        return false
        #endif
    }
}
