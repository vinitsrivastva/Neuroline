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

    func clear() {
        pendingIntent = nil
    }
}
