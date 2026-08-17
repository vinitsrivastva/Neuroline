import Foundation
import UserNotifications

enum ReminderNotificationError: LocalizedError {
    case permissionDenied
    case invalidDate

    var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "Notifications are off"
        case .invalidDate:
            return "Choose a time in the future."
        }
    }
}

final class ReminderNotificationService {
    static let categoryIdentifier = "NEUROLINE_REMINDER"
    static let doneActionIdentifier = "DONE"
    static let snoozeActionIdentifier = "SNOOZE_30"
    static let thoughtIdKey = "thoughtId"
    static let notificationTypeKey = "neuroline_notification_type"
    static let thoughtReminderType = "thoughtReminder"

    static func notificationIdentifier(forThoughtId thoughtId: String) -> String {
        "neuroline.thought.reminder.\(thoughtId)"
    }

    private let center: UNUserNotificationCenter

    init(center: UNUserNotificationCenter = .current()) {
        self.center = center
    }

    func registerNotificationCategories() {
        let done = UNNotificationAction(
            identifier: Self.doneActionIdentifier,
            title: "Done",
            options: []
        )
        let snooze = UNNotificationAction(
            identifier: Self.snoozeActionIdentifier,
            title: "Remind in 30m",
            options: []
        )
        let category = UNNotificationCategory(
            identifier: Self.categoryIdentifier,
            actions: [done, snooze],
            intentIdentifiers: [],
            options: [.customDismissAction]
        )
        center.setNotificationCategories([category])
    }

    func requestAuthorizationIfNeeded() async -> NotificationAuthorizationStatus {
        let current = await authorizationStatus()
        if current != .notDetermined {
            return current
        }
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            return granted ? .authorized : .denied
        } catch {
            return .denied
        }
    }

    func authorizationStatus() async -> NotificationAuthorizationStatus {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .notDetermined:
            return .notDetermined
        case .denied:
            return .denied
        case .authorized, .provisional, .ephemeral:
            return .authorized
        @unknown default:
            return .denied
        }
    }

    func scheduleReminder(
        thought: Thought,
        reminder: ThoughtReminder
    ) async throws {
        guard reminder.scheduledAt > Date().addingTimeInterval(5) else {
            throw ReminderNotificationError.invalidDate
        }

        let content = UNMutableNotificationContent()
        content.categoryIdentifier = Self.categoryIdentifier
        content.sound = .default
        content.userInfo = [
            Self.thoughtIdKey: thought.id,
            Self.notificationTypeKey: Self.thoughtReminderType
        ]
        content.threadIdentifier = thought.id

        if reminder.privacyMode == .hideText {
            content.title = "Neuroline Reminder"
            content.body = "You asked Neuroline to remind you about something."
        } else {
            content.title = "Neuroline"
            content.body = "Remember: \(ThoughtReminderFormatting.excerpt(thought.content))"
        }

        content.interruptionLevel = .active

        let components = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute],
            from: reminder.scheduledAt
        )
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let request = UNNotificationRequest(
            identifier: reminder.notificationId,
            content: content,
            trigger: trigger
        )

        try await cancelReminder(identifier: reminder.notificationId)
        try await center.add(request)

        #if DEBUG
        print("[RemindMe] scheduled id=\(reminder.notificationId)")
        #endif
    }

    func cancelReminder(identifier: String) async throws {
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        center.removeDeliveredNotifications(withIdentifiers: [identifier])
    }

    func cancelReminders(identifiers: [String]) {
        guard !identifiers.isEmpty else { return }
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
        center.removeDeliveredNotifications(withIdentifiers: identifiers)
    }

    func snoozeReminder(
        thought: Thought,
        reminder: ThoughtReminder,
        minutes: Int = 30
    ) async throws -> ThoughtReminder {
        var updated = reminder
        updated.scheduledAt = Date().addingTimeInterval(TimeInterval(minutes * 60))
        updated.updatedAt = Date()
        try await scheduleReminder(thought: thought, reminder: updated)
        return updated
    }

    func pendingReminderIdentifiers() async -> Set<String> {
        let requests = await center.pendingNotificationRequests()
        return Set(requests.map(\.identifier))
    }

    func thoughtId(from userInfo: [AnyHashable: Any]) -> String? {
        userInfo[Self.thoughtIdKey] as? String
    }
}
