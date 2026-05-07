import Foundation
import Combine

enum NotificationRouteTarget: Equatable {
    case reflection
    case timeline
}

enum NotificationNavigationIntent: Equatable {
    case openPaid(target: NotificationRouteTarget)
    case openFreePreview
}

@MainActor
final class NotificationRoutingStore: ObservableObject {
    static let shared = NotificationRoutingStore()

    @Published var pendingIntent: NotificationNavigationIntent?

    private init() {}

    func handleNotificationPayload(_ payload: NotificationRoutePayload, isPro: Bool) {
        if isPro {
            pendingIntent = .openPaid(target: payload.type.route)
        } else {
            pendingIntent = .openFreePreview
        }
    }

    func clear() {
        pendingIntent = nil
    }
}
