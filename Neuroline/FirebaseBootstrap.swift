import Foundation

#if canImport(FirebaseCore)
import FirebaseCore
#endif

enum FirebaseBootstrap {
    /// Runs `FirebaseApp.configure()` exactly when `GoogleService-Info.plist` is present — avoids crashing when the plist is not in the repo yet.
    @discardableResult
    static func configureIfPlistPresent() -> Bool {
        #if canImport(FirebaseCore)
        guard Bundle.main.url(forResource: "GoogleService-Info", withExtension: "plist") != nil else {
            #if DEBUG
            print("[Firebase] Configured=false (GoogleService-Info.plist missing). Remote Config + Crashlytics use safe local defaults.")
            #endif
            return false
        }
        FirebaseApp.configure()
        #if DEBUG
        print("[Firebase] Configured=true")
        #endif
        return true
        #else
        return false
        #endif
    }
}
