import Foundation
import Combine

enum NotificationRouteTarget: Equatable {
    case reflection
    case timeline
}

enum NotificationNavigationIntent: Equatable {
    case openPaid(target: NotificationRouteTarget)
    case openFreePreview
    case openThought(id: String)
}

@MainActor
final class NotificationRoutingStore: ObservableObject {
    static let shared = NotificationRoutingStore()

    @Published var pendingIntent: NotificationNavigationIntent?
    @Published var pendingThoughtId: String?
    @Published var pendingRemindAction = false

    private init() {}

    func handleNotificationPayload(_ payload: NotificationRoutePayload, isPro: Bool) {
        if isPro {
            pendingIntent = .openPaid(target: payload.type.route)
        } else {
            pendingIntent = .openFreePreview
        }
    }

    func handleThoughtOpen(id: String, action: String? = nil) {
        pendingThoughtId = id
        pendingRemindAction = action == "remind"
        pendingIntent = .openThought(id: id)
    }

    func consumePendingThoughtNavigation() -> (id: String, openRemindMe: Bool)? {
        guard let id = pendingThoughtId else { return nil }
        pendingThoughtId = nil
        let openRemindMe = pendingRemindAction
        pendingRemindAction = false
        return (id, openRemindMe)
    }

    func clear() {
        pendingIntent = nil
    }
}
