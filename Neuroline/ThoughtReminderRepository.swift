import Foundation

protocol ThoughtReminderRepository {
    func fetchReminder(forThoughtId thoughtId: String) async throws -> ThoughtReminder?
    func fetchAllReminders() async throws -> [ThoughtReminder]
    func saveReminder(_ reminder: ThoughtReminder) async throws
    func deleteReminder(thoughtId: String) async throws

    func isPinnedToHomeScreen(thoughtId: String) async throws -> Bool
    func fetchHomeScreenPinIds() async throws -> [String]
    func pinToHomeScreen(id: String, privacyMode: ReminderPrivacyMode, at date: Date) async throws
    func unpinFromHomeScreen(id: String) async throws
    func updateHomeScreenPrivacy(_ privacyMode: ReminderPrivacyMode, thoughtId: String) async throws

    func fetchLiveReminder() async throws -> LiveReminderRecord?
    func isOnLockScreen(thoughtId: String) async throws -> Bool
    func replaceLiveReminder(_ record: LiveReminderRecord) async throws
    func clearLiveReminder() async throws
}
