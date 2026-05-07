import Foundation
import UserNotifications

enum NeurolineNotificationType: String, CaseIterable, Codable {
    case dailyReflection
    case morningCheckIn
    case forgottenThoughtReminder
    case weeklyMemoryReview

    var identifier: String {
        switch self {
        case .dailyReflection: return "neuroline.notification.dailyReflection"
        case .morningCheckIn: return "neuroline.notification.morningCheckIn"
        case .forgottenThoughtReminder: return "neuroline.notification.forgottenThoughtReminder"
        case .weeklyMemoryReview: return "neuroline.notification.weeklyMemoryReview"
        }
    }

    var route: NotificationRouteTarget {
        switch self {
        case .dailyReflection, .morningCheckIn:
            return .reflection
        case .forgottenThoughtReminder, .weeklyMemoryReview:
            return .timeline
        }
    }

    var content: (title: String, body: String) {
        switch self {
        case .dailyReflection:
            return ("Evening Reflection", "Your evening reflection is ready.")
        case .morningCheckIn:
            return ("Morning Mind Check-in", "Your mind left a thread unfinished.")
        case .forgottenThoughtReminder:
            return ("Forgotten Thought Reminder", "One thought from yesterday is fading. Want to reconnect it?")
        case .weeklyMemoryReview:
            return ("Weekly Memory Review", "Neuroline found a pattern across your recent thoughts.")
        }
    }
}

struct NotificationRoutePayload {
    let type: NeurolineNotificationType

    init?(userInfo: [AnyHashable: Any]) {
        guard let raw = userInfo["neuroline_notification_type"] as? String,
              let type = NeurolineNotificationType(rawValue: raw) else {
            return nil
        }
        self.type = type
    }
}

struct NeurolineNotificationSettings: Codable, Equatable {
    var dailyReflectionEnabled: Bool
    var dailyReflectionTimeMinutes: Int

    var morningCheckInEnabled: Bool
    var morningCheckInTimeMinutes: Int

    var forgottenThoughtEnabled: Bool
    var forgottenThoughtTimeMinutes: Int

    var weeklyReviewEnabled: Bool
    var weeklyReviewWeekday: Int
    var weeklyReviewTimeMinutes: Int

    static let `default` = NeurolineNotificationSettings(
        dailyReflectionEnabled: false,
        dailyReflectionTimeMinutes: 20 * 60,
        morningCheckInEnabled: false,
        morningCheckInTimeMinutes: 8 * 60,
        forgottenThoughtEnabled: false,
        forgottenThoughtTimeMinutes: 19 * 60,
        weeklyReviewEnabled: false,
        weeklyReviewWeekday: 1,
        weeklyReviewTimeMinutes: 18 * 60
    )

    var hasAnyEnabled: Bool {
        dailyReflectionEnabled || morningCheckInEnabled || forgottenThoughtEnabled || weeklyReviewEnabled
    }

    func dateFromMinutes(_ totalMinutes: Int) -> Date {
        let hour = max(0, min(23, totalMinutes / 60))
        let minute = max(0, min(59, totalMinutes % 60))
        var components = DateComponents()
        components.hour = hour
        components.minute = minute
        return Calendar.current.date(from: components) ?? Date()
    }

    func minutesFromDate(_ date: Date) -> Int {
        let components = Calendar.current.dateComponents([.hour, .minute], from: date)
        let hour = max(0, min(23, components.hour ?? 0))
        let minute = max(0, min(59, components.minute ?? 0))
        return hour * 60 + minute
    }
}

@MainActor
final class NotificationManager {
    static let shared = NotificationManager()

    private let center: UNUserNotificationCenter
    private let defaults: UserDefaults
    private let settingsKey = "neuroline.notification.settings.v1"

    init(center: UNUserNotificationCenter = .current(), defaults: UserDefaults = .standard) {
        self.center = center
        self.defaults = defaults
    }

    func loadSettings() -> NeurolineNotificationSettings {
        guard let data = defaults.data(forKey: settingsKey),
              let settings = try? JSONDecoder().decode(NeurolineNotificationSettings.self, from: data) else {
            return .default
        }
        return settings
    }

    func saveSettings(_ settings: NeurolineNotificationSettings) {
        if let data = try? JSONEncoder().encode(settings) {
            defaults.set(data, forKey: settingsKey)
        }
    }

    func requestPermissionIfNeeded() async -> Bool {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .denied:
            return false
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        @unknown default:
            return false
        }
    }

    func scheduleDailyReflection(_ time: Date) async {
        await scheduleDailyNotification(type: .dailyReflection, at: time)
    }

    func scheduleMorningCheckIn(_ time: Date) async {
        await scheduleDailyNotification(type: .morningCheckIn, at: time)
    }

    func scheduleForgottenThoughtReminder(_ time: Date) async {
        await scheduleDailyNotification(type: .forgottenThoughtReminder, at: time)
    }

    func scheduleWeeklyReview(day: Int, time: Date) async {
        let normalizedDay = max(1, min(7, day))
        let components = Calendar.current.dateComponents([.hour, .minute], from: time)
        var dateComponents = DateComponents()
        dateComponents.weekday = normalizedDay
        dateComponents.hour = components.hour
        dateComponents.minute = components.minute

        let content = makeContent(for: .weeklyMemoryReview)
        let request = UNNotificationRequest(
            identifier: NeurolineNotificationType.weeklyMemoryReview.identifier,
            content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
        )
        try? await center.add(request)
    }

    func cancelNotification(identifier: String) {
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        center.removeDeliveredNotifications(withIdentifiers: [identifier])
    }

    func cancelAllNeurolineNotifications() {
        let ids = NeurolineNotificationType.allCases.map(\.identifier)
        center.removePendingNotificationRequests(withIdentifiers: ids)
        center.removeDeliveredNotifications(withIdentifiers: ids)
    }

    func rescheduleAllFromSettings() async {
        let settings = loadSettings()
        cancelAllNeurolineNotifications()
        guard settings.hasAnyEnabled else { return }

        if settings.dailyReflectionEnabled {
            await scheduleDailyReflection(settings.dateFromMinutes(settings.dailyReflectionTimeMinutes))
        }
        if settings.morningCheckInEnabled {
            await scheduleMorningCheckIn(settings.dateFromMinutes(settings.morningCheckInTimeMinutes))
        }
        if settings.forgottenThoughtEnabled {
            await scheduleForgottenThoughtReminder(settings.dateFromMinutes(settings.forgottenThoughtTimeMinutes))
        }
        if settings.weeklyReviewEnabled {
            await scheduleWeeklyReview(
                day: settings.weeklyReviewWeekday,
                time: settings.dateFromMinutes(settings.weeklyReviewTimeMinutes)
            )
        }
    }

    private func scheduleDailyNotification(type: NeurolineNotificationType, at time: Date) async {
        let components = Calendar.current.dateComponents([.hour, .minute], from: time)
        var dateComponents = DateComponents()
        dateComponents.hour = components.hour
        dateComponents.minute = components.minute

        let content = makeContent(for: type)
        let request = UNNotificationRequest(
            identifier: type.identifier,
            content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
        )
        try? await center.add(request)
    }

    private func makeContent(for type: NeurolineNotificationType) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = type.content.title
        content.body = type.content.body
        content.sound = .default
        content.userInfo = [
            "neuroline_notification_type": type.rawValue
        ]
        return content
    }
}
