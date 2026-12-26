import Foundation
import ActivityKit

enum LiveReminderError: LocalizedError {
    case activitiesDisabled
    case requestFailed

    var errorDescription: String? {
        switch self {
        case .activitiesDisabled:
            return "Live Activities are off"
        case .requestFailed:
            return "I couldn't keep this thought on the Lock Screen."
        }
    }
}

final class LiveReminderActivityManager {
    var areActivitiesEnabled: Bool {
        ActivityAuthorizationInfo().areActivitiesEnabled
    }

    var activeThoughtId: String? {
        Activity<NeurolineReminderAttributes>.activities.first?.attributes.thoughtId
    }

    func start(for thought: Thought, privacyMode: ReminderPrivacyMode) async throws -> String {
        guard areActivitiesEnabled else { throw LiveReminderError.activitiesDisabled }
        await LiveReminderActivityRuntime.endAll()

        let presentation = LiveReminderCopy.presentation(
            content: thought.content,
            isPrivate: privacyMode == .hideText
        )
        let attributes = NeurolineReminderAttributes(thoughtId: thought.id)
        let state = NeurolineReminderAttributes.ContentState(
            title: presentation.title,
            noteText: presentation.noteText
        )
        let content = ActivityContent(state: state, staleDate: nil)
        do {
            let activity = try Activity.request(attributes: attributes, content: content, pushType: nil)
            return activity.id
        } catch {
            throw LiveReminderError.requestFailed
        }
    }

    func update(thought: Thought, privacyMode: ReminderPrivacyMode) async {
        let presentation = LiveReminderCopy.presentation(
            content: thought.content,
            isPrivate: privacyMode == .hideText
        )
        let state = NeurolineReminderAttributes.ContentState(
            title: presentation.title,
            noteText: presentation.noteText
        )
        let content = ActivityContent(state: state, staleDate: nil)
        for activity in Activity<NeurolineReminderAttributes>.activities where activity.attributes.thoughtId == thought.id {
            await activity.update(content)
        }
    }

    func end(thoughtId: String) async {
        await LiveReminderActivityRuntime.endAll(forThoughtId: thoughtId)
    }

    func endAll() async {
        await LiveReminderActivityRuntime.endAll()
    }

    func activeThoughtIds() -> Set<String> {
        Set(Activity<NeurolineReminderAttributes>.activities.map(\.attributes.thoughtId))
    }
}
