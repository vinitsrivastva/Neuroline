import UIKit

enum RemindMeHaptics {
    static func saved() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func pinned() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func removed() {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
    }
}
