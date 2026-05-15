import Foundation
import UIKit
import UserNotifications

enum NotificationAuthorizationStatus: Equatable {
    case notDetermined
    case authorized
    case denied
}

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

    static let dailyThoughtReminderIdentifier = "daily_thought_reminder"
    private static let testNotificationIdentifierPrefix = "neuroline.test.notification"

    private let center: UNUserNotificationCenter
    private let defaults: UserDefaults
    private let settingsKey = "neuroline.notification.settings.v1"

    init(center: UNUserNotificationCenter = .current(), defaults: UserDefaults = .standard) {
        self.center = center
        self.defaults = defaults
        registerReminderDefaults()
    }

    private func registerReminderDefaults() {
        defaults.register(defaults: [
            NotificationOnboardingStore.notificationsOnboardingSeen: false,
            NotificationOnboardingStore.dailyThoughtReminderEnabled: false,
            NotificationOnboardingStore.dailyThoughtReminderHour: 20,
            NotificationOnboardingStore.dailyThoughtReminderMinute: 30
        ])
    }

    // MARK: - Onboarding persistence

    var hasSeenNotificationsOnboarding: Bool {
        defaults.bool(forKey: NotificationOnboardingStore.notificationsOnboardingSeen)
    }

    func markNotificationsOnboardingSeen() {
        defaults.set(true, forKey: NotificationOnboardingStore.notificationsOnboardingSeen)
    }

    var isDailyThoughtReminderEnabled: Bool {
        defaults.bool(forKey: NotificationOnboardingStore.dailyThoughtReminderEnabled)
    }

    var dailyThoughtReminderHour: Int {
        max(0, min(23, defaults.integer(forKey: NotificationOnboardingStore.dailyThoughtReminderHour)))
    }

    var dailyThoughtReminderMinute: Int {
        max(0, min(59, defaults.integer(forKey: NotificationOnboardingStore.dailyThoughtReminderMinute)))
    }

    func setDailyThoughtReminderEnabled(_ enabled: Bool) {
        defaults.set(enabled, forKey: NotificationOnboardingStore.dailyThoughtReminderEnabled)
    }

    func setDailyThoughtReminderTime(hour: Int, minute: Int) {
        defaults.set(max(0, min(23, hour)), forKey: NotificationOnboardingStore.dailyThoughtReminderHour)
        defaults.set(max(0, min(59, minute)), forKey: NotificationOnboardingStore.dailyThoughtReminderMinute)
    }

    // MARK: - Authorization

    func checkAuthorizationStatus() async -> NotificationAuthorizationStatus {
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

    func requestAuthorization() async -> Bool {
        await requestPermissionIfNeeded()
    }

    func openAppSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url, options: [:], completionHandler: nil)
    }

    // MARK: - Daily thought reminder

    func scheduleDailyReminder(hour: Int, minute: Int) async {
        let normalizedHour = max(0, min(23, hour))
        let normalizedMinute = max(0, min(59, minute))
        setDailyThoughtReminderTime(hour: normalizedHour, minute: normalizedMinute)
        setDailyThoughtReminderEnabled(true)

        cancelDailyReminder(persistEnabledFlag: false)

        var dateComponents = DateComponents()
        dateComponents.hour = normalizedHour
        dateComponents.minute = normalizedMinute

        let content = UNMutableNotificationContent()
        content.title = "Capture what matters"
        content.body = "Take a moment to save the thought you don't want to lose."
        content.sound = .default
        content.userInfo = [
            "neuroline_notification_type": "dailyThoughtReminder"
        ]

        let request = UNNotificationRequest(
            identifier: Self.dailyThoughtReminderIdentifier,
            content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
        )
        try? await center.add(request)
    }

    func cancelDailyReminder(persistEnabledFlag: Bool = true) {
        center.removePendingNotificationRequests(withIdentifiers: [Self.dailyThoughtReminderIdentifier])
        center.removeDeliveredNotifications(withIdentifiers: [Self.dailyThoughtReminderIdentifier])
        if persistEnabledFlag {
            setDailyThoughtReminderEnabled(false)
        }
    }

    #if DEBUG
    @discardableResult
    func scheduleTestNotification() async -> Bool {
        guard await checkAuthorizationStatus() == .authorized else { return false }

        let content = UNMutableNotificationContent()
        content.title = "Neuroline reminder"
        content.body = "This is how your private reminder will feel."
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 3, repeats: false)
        let request = UNNotificationRequest(
            identifier: "\(Self.testNotificationIdentifierPrefix).\(UUID().uuidString)",
            content: content,
            trigger: trigger
        )
        try? await center.add(request)
        return true
    }
    #endif

    func rescheduleDailyThoughtReminderFromPersistence() async {
        guard isDailyThoughtReminderEnabled else {
            cancelDailyReminder()
            return
        }
        guard await checkAuthorizationStatus() == .authorized else {
            setDailyThoughtReminderEnabled(false)
            cancelDailyReminder(persistEnabledFlag: false)
            return
        }
        await scheduleDailyReminder(hour: dailyThoughtReminderHour, minute: dailyThoughtReminderMinute)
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
        var ids = NeurolineNotificationType.allCases.map(\.identifier)
        ids.append(Self.dailyThoughtReminderIdentifier)
        center.removePendingNotificationRequests(withIdentifiers: ids)
        center.removeDeliveredNotifications(withIdentifiers: ids)
    }

    /// Cancels legacy typed reminders only (preserves daily thought reminder when enabled).
    private func cancelLegacyNeurolineNotifications() {
        let ids = NeurolineNotificationType.allCases.map(\.identifier)
        center.removePendingNotificationRequests(withIdentifiers: ids)
        center.removeDeliveredNotifications(withIdentifiers: ids)
    }

    func rescheduleAllFromSettings() async {
        let settings = loadSettings()
        cancelLegacyNeurolineNotifications()
        if isDailyThoughtReminderEnabled {
            await rescheduleDailyThoughtReminderFromPersistence()
        }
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
