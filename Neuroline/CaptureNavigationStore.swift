import Foundation
import Combine

enum CaptureNavigationIntent: Equatable {
    case voice
    case write
}

@MainActor
final class CaptureNavigationStore: ObservableObject {
    static let shared = CaptureNavigationStore()

    @Published private(set) var pendingIntent: CaptureNavigationIntent?

    private init() {}

    func open(_ intent: CaptureNavigationIntent) {
        pendingIntent = intent
    }

    func handleDeepLink(_ url: URL) -> Bool {
        guard url.scheme == "neuroline" else { return false }
        let host = url.host?.lowercased()
        if host == "capture" {
            open(.voice)
            return true
        }
        return false
    }

    func markPendingKeyboardCapture() {
        UserDefaults(suiteName: "group.app.neuroline.mobile")?
            .set(true, forKey: Self.pendingKeyboardCaptureKey)
    }

    func consumePendingKeyboardCapture() {
        let defaults = UserDefaults(suiteName: "group.app.neuroline.mobile")
        guard defaults?.bool(forKey: Self.pendingKeyboardCaptureKey) == true else { return }
        defaults?.set(false, forKey: Self.pendingKeyboardCaptureKey)
        open(.voice)
    }

    private static let pendingKeyboardCaptureKey = "neuroline.keyboard.pendingCapture"

    func clear() {
        pendingIntent = nil
    }
}
