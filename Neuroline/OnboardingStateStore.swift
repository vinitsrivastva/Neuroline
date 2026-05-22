import Foundation
import SwiftUI

enum OnboardingStateStore {
    static let key = "hasCompletedOnboarding"
    /// User chose "Skip setup, explore first" on the welcome step (before paywall).
    static let skippedMemorySeedSetupKey = "neuroline.skippedMemorySeedSetup"
    /// After onboarding, open Capture tab (voice) on first app entry.
    static let openCaptureOnLaunchKey = "neuroline.openCaptureAfterOnboarding"
}

enum NotificationOnboardingStore {
    static let notificationsOnboardingSeen = "notifications_onboarding_seen"
    static let dailyThoughtReminderEnabled = "daily_thought_reminder_enabled"
    static let dailyThoughtReminderHour = "daily_thought_reminder_hour"
    static let dailyThoughtReminderMinute = "daily_thought_reminder_minute"
}
