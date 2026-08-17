import Foundation

struct ThoughtRemindMeState: Equatable {
    var reminder: ThoughtReminder?
    var isPinnedToHomeScreen: Bool
    var isOnLockScreen: Bool
    var lockScreenPrivacy: ReminderPrivacyMode
}

final class ThoughtRemindMeService {
    private let thoughtRepository: ThoughtRepository
    private let reminderRepository: ThoughtReminderRepository
    private let notificationService: ReminderNotificationService
    private let widgetService: WidgetThoughtService
    private let liveActivityManager: LiveReminderActivityManager

    init(
        thoughtRepository: ThoughtRepository,
        reminderRepository: ThoughtReminderRepository,
        notificationService: ReminderNotificationService,
        widgetService: WidgetThoughtService,
        liveActivityManager: LiveReminderActivityManager = LiveReminderActivityManager()
    ) {
        self.thoughtRepository = thoughtRepository
        self.reminderRepository = reminderRepository
        self.notificationService = notificationService
        self.widgetService = widgetService
        self.liveActivityManager = liveActivityManager
    }

    func loadState(for thoughtId: String) async throws -> ThoughtRemindMeState {
        async let reminder = reminderRepository.fetchReminder(forThoughtId: thoughtId)
        async let homePinned = reminderRepository.isPinnedToHomeScreen(thoughtId: thoughtId)
        async let live = reminderRepository.fetchLiveReminder()
        let liveRecord = try await live
        return ThoughtRemindMeState(
            reminder: try await reminder,
            isPinnedToHomeScreen: try await homePinned,
            isOnLockScreen: liveRecord?.thoughtId == thoughtId,
            lockScreenPrivacy: liveRecord?.privacyMode ?? .preferredDefault
        )
    }

    func setHomeScreenPinned(_ pinned: Bool, thought: Thought, privacyMode: ReminderPrivacyMode) async throws {
        if pinned {
            try await reminderRepository.pinToHomeScreen(id: thought.id, privacyMode: privacyMode, at: Date())
        } else {
            try await reminderRepository.unpinFromHomeScreen(id: thought.id)
        }
        try await synchronizeHomeScreenSnapshots()
    }

    func requestLockScreen(
        for thought: Thought,
        privacyMode: ReminderPrivacyMode
    ) async throws -> LockScreenRequestResult {
        guard liveActivityManager.areActivitiesEnabled else {
            return .activitiesDisabled
        }
        if let existing = try await reminderRepository.fetchLiveReminder() {
            if existing.thoughtId == thought.id {
                try await liveActivityManager.update(thought: thought, privacyMode: privacyMode)
                try await reminderRepository.replaceLiveReminder(
                    LiveReminderRecord(
                        thoughtId: thought.id,
                        activityId: existing.activityId,
                        privacyMode: privacyMode,
                        startedAt: existing.startedAt
                    )
                )
                return .alreadyEnabled
            }
            if let current = try await thoughtRepository.fetchThought(id: existing.thoughtId) {
                return .needsReplacement(current: current)
            }
        }
        try await applyLockScreen(thought, privacyMode: privacyMode)
        return .enabled
    }

    func replaceLockScreen(with thought: Thought, privacyMode: ReminderPrivacyMode) async throws {
        try await applyLockScreen(thought, privacyMode: privacyMode)
    }

    func updateLockScreenPrivacy(_ privacyMode: ReminderPrivacyMode, thought: Thought) async throws {
        guard try await reminderRepository.isOnLockScreen(thoughtId: thought.id) else { return }
        try await liveActivityManager.update(thought: thought, privacyMode: privacyMode)
        if var record = try await reminderRepository.fetchLiveReminder() {
            record.privacyMode = privacyMode
            try await reminderRepository.replaceLiveReminder(record)
        }
    }

    func removeLockScreen() async throws {
        if let record = try await reminderRepository.fetchLiveReminder() {
            await liveActivityManager.end(thoughtId: record.thoughtId)
        } else {
            await liveActivityManager.endAll()
        }
        try await reminderRepository.clearLiveReminder()
    }

    func saveReminder(
        for thought: Thought,
        at date: Date,
        privacyMode: ReminderPrivacyMode
    ) async throws -> ThoughtReminder {
        let existing = try await reminderRepository.fetchReminder(forThoughtId: thought.id)
        if let existing {
            try await notificationService.cancelReminder(identifier: existing.notificationId)
        }

        let now = Date()
        let reminder = ThoughtReminder(
            id: existing?.id ?? UUID().uuidString,
            thoughtId: thought.id,
            notificationId: ReminderNotificationService.notificationIdentifier(forThoughtId: thought.id),
            scheduledAt: date,
            privacyMode: privacyMode,
            createdAt: existing?.createdAt ?? now,
            updatedAt: now
        )
        try await notificationService.scheduleReminder(thought: thought, reminder: reminder)
        try await reminderRepository.saveReminder(reminder)
        return reminder
    }

    func removeReminder(for thoughtId: String) async throws {
        if let existing = try await reminderRepository.fetchReminder(forThoughtId: thoughtId) {
            try await notificationService.cancelReminder(identifier: existing.notificationId)
        }
        try await reminderRepository.deleteReminder(thoughtId: thoughtId)
    }

    func handleDone(thoughtId: String) async {
        do {
            try await removeReminder(for: thoughtId)
        } catch {
            #if DEBUG
            print("[RemindMe] done_failed thoughtId=\(thoughtId)")
            #endif
        }
    }

    func handleSnooze(thoughtId: String) async {
        do {
            guard let thought = try await thoughtRepository.fetchThought(id: thoughtId),
                  let reminder = try await reminderRepository.fetchReminder(forThoughtId: thoughtId) else {
                return
            }
            let updated = try await notificationService.snoozeReminder(thought: thought, reminder: reminder)
            try await reminderRepository.saveReminder(updated)
        } catch {
            #if DEBUG
            print("[RemindMe] snooze_failed thoughtId=\(thoughtId)")
            #endif
        }
    }

    func handleLiveActivityCompleted(thoughtId: String) async {
        if let record = try? await reminderRepository.fetchLiveReminder(), record.thoughtId == thoughtId {
            try? await reminderRepository.clearLiveReminder()
        }
        await liveActivityManager.end(thoughtId: thoughtId)
    }

    func prepareForDeletedThought(id: String) async {
        if let existing = try? await reminderRepository.fetchReminder(forThoughtId: id) {
            try? await notificationService.cancelReminder(identifier: existing.notificationId)
        }
        try? await reminderRepository.deleteReminder(thoughtId: id)
        try? await reminderRepository.unpinFromHomeScreen(id: id)
        if let live = try? await reminderRepository.fetchLiveReminder(), live.thoughtId == id {
            await liveActivityManager.end(thoughtId: id)
            try? await reminderRepository.clearLiveReminder()
        }
        try? await synchronizeHomeScreenSnapshots()
    }

    func clearAllRemindersAndPins() async {
        let reminders = (try? await reminderRepository.fetchAllReminders()) ?? []
        notificationService.cancelReminders(identifiers: reminders.map(\.notificationId))
        await liveActivityManager.endAll()
        try? await reminderRepository.clearLiveReminder()
        widgetService.removeAll()
    }

    func refreshHomeScreenSnapshot(for thought: Thought) async {
        let pinned = (try? await reminderRepository.isPinnedToHomeScreen(thoughtId: thought.id)) ?? false
        guard pinned else { return }
        try? await synchronizeHomeScreenSnapshots()
    }

    func refreshLockScreen(for thought: Thought) async {
        guard (try? await reminderRepository.isOnLockScreen(thoughtId: thought.id)) == true else { return }
        let privacy = (try? await reminderRepository.fetchLiveReminder())?.privacyMode ?? .hideText
        await liveActivityManager.update(thought: thought, privacyMode: privacy)
    }

    func refreshScheduledNotification(for thought: Thought) async {
        guard let reminder = try? await reminderRepository.fetchReminder(forThoughtId: thought.id) else { return }
        guard reminder.scheduledAt > Date().addingTimeInterval(5) else { return }
        try? await notificationService.scheduleReminder(thought: thought, reminder: reminder)
    }

    func consumePendingCompletedLiveActivity() async {
        if let completedId = LiveReminderSharedState.consumePendingComplete() {
            await handleLiveActivityCompleted(thoughtId: completedId)
        }
    }

    func consumePendingRemindLater() async -> String? {
        guard let remindLaterId = LiveReminderSharedState.consumePendingRemindLater() else { return nil }
        await handleLiveActivityCompleted(thoughtId: remindLaterId)
        return remindLaterId
    }

    func reconcileOnLaunch() async {
        let reminders = (try? await reminderRepository.fetchAllReminders()) ?? []
        let pendingIds = await notificationService.pendingReminderIdentifiers()
        var staleNotificationIds: [String] = []

        for reminder in reminders {
            let thought = try? await thoughtRepository.fetchThought(id: reminder.thoughtId)
            if thought == nil {
                staleNotificationIds.append(reminder.notificationId)
                try? await reminderRepository.deleteReminder(thoughtId: reminder.thoughtId)
                continue
            }
            if reminder.scheduledAt < Date().addingTimeInterval(-60), !pendingIds.contains(reminder.notificationId) {
                try? await reminderRepository.deleteReminder(thoughtId: reminder.thoughtId)
            }
        }

        if !staleNotificationIds.isEmpty {
            notificationService.cancelReminders(identifiers: staleNotificationIds)
        }

        let pinnedIds = (try? await reminderRepository.fetchHomeScreenPinIds()) ?? []
        for id in pinnedIds {
            if (try? await thoughtRepository.fetchThought(id: id)) == nil {
                try? await reminderRepository.unpinFromHomeScreen(id: id)
            }
        }

        await reconcileLiveActivities()
        await consumePendingCompletedLiveActivity()
        try? await synchronizeHomeScreenSnapshots()
    }

    func reconcileLiveActivities() async {
        let activeIds = liveActivityManager.activeThoughtIds()
        if let record = try? await reminderRepository.fetchLiveReminder() {
            if !activeIds.contains(record.thoughtId) {
                try? await reminderRepository.clearLiveReminder()
            } else if (try? await thoughtRepository.fetchThought(id: record.thoughtId)) == nil {
                await liveActivityManager.end(thoughtId: record.thoughtId)
                try? await reminderRepository.clearLiveReminder()
            }
        }
    }

    private func applyLockScreen(_ thought: Thought, privacyMode: ReminderPrivacyMode) async throws {
        let activityId = try await liveActivityManager.start(for: thought, privacyMode: privacyMode)
        try await reminderRepository.replaceLiveReminder(
            LiveReminderRecord(
                thoughtId: thought.id,
                activityId: activityId,
                privacyMode: privacyMode,
                startedAt: Date()
            )
        )
    }

    private func synchronizeHomeScreenSnapshots() async throws {
        let pinnedIds = try await reminderRepository.fetchHomeScreenPinIds()
        let thoughts = try await thoughtRepository.fetchThoughts(ids: pinnedIds)
        let thoughtsById = Dictionary(uniqueKeysWithValues: thoughts.map { ($0.id, $0) })
        var snapshots: [WidgetThought] = []
        for id in pinnedIds {
            guard let thought = thoughtsById[id] else { continue }
            snapshots.append(
                WidgetThought(
                    id: thought.id,
                    text: thought.content,
                    updatedAt: thought.updatedAt,
                    isPrivate: false
                )
            )
        }
        widgetService.savePinnedThoughts(snapshots)
    }
}
