import Foundation
import SwiftUI

enum OnboardingStateStore {
    static let key = "hasCompletedOnboarding"
}

enum NotificationOnboardingStore {
    static let notificationsOnboardingSeen = "notifications_onboarding_seen"
    static let dailyThoughtReminderEnabled = "daily_thought_reminder_enabled"
    static let dailyThoughtReminderHour = "daily_thought_reminder_hour"
    static let dailyThoughtReminderMinute = "daily_thought_reminder_minute"
}
