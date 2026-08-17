import AppIntents
import ActivityKit

struct CompleteLiveReminderIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Done"
    static var openAppWhenRun = false
    static var isDiscoverable = false

    @Parameter(title: "Thought ID")
    var thoughtId: String

    init() {
        thoughtId = ""
    }

    init(thoughtId: String) {
        self.thoughtId = thoughtId
    }

    func perform() async throws -> some IntentResult {
        await LiveReminderActivityRuntime.endAll(forThoughtId: thoughtId)
        LiveReminderSharedState.markCompleted(thoughtId: thoughtId)
        return .result()
    }
}

struct RemindLaterLiveReminderIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Remind Later"
    static var openAppWhenRun = true
    static var isDiscoverable = false

    @Parameter(title: "Thought ID")
    var thoughtId: String

    init() {
        thoughtId = ""
    }

    init(thoughtId: String) {
        self.thoughtId = thoughtId
    }

    func perform() async throws -> some IntentResult {
        await LiveReminderActivityRuntime.endAll(forThoughtId: thoughtId)
        LiveReminderSharedState.markRemindLater(thoughtId: thoughtId)
        return .result()
    }
}
