import Foundation
import ActivityKit

struct NeurolineReminderAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var title: String
        var noteText: String

        enum CodingKeys: String, CodingKey {
            case title, noteText, excerpt
        }

        init(title: String, noteText: String) {
            self.title = title
            self.noteText = noteText
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            title = try container.decode(String.self, forKey: .title)
            if let noteText = try container.decodeIfPresent(String.self, forKey: .noteText), !noteText.isEmpty {
                self.noteText = noteText
            } else {
                noteText = try container.decodeIfPresent(String.self, forKey: .excerpt) ?? title
            }
        }

        func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(title, forKey: .title)
            try container.encode(noteText, forKey: .noteText)
        }
    }

    let thoughtId: String
}

enum LiveReminderSharedState {
    static let suiteName = "group.app.neuroline.mobile"
    static let pendingCompleteKey = "neuroline.liveReminder.pendingCompleteThoughtId"
    static let pendingRemindLaterKey = "neuroline.liveReminder.pendingRemindLaterThoughtId"

    static func markCompleted(thoughtId: String) {
        defaults?.set(thoughtId, forKey: pendingCompleteKey)
    }

    static func markRemindLater(thoughtId: String) {
        defaults?.set(thoughtId, forKey: pendingRemindLaterKey)
    }

    static func consumePendingComplete() -> String? {
        consume(pendingCompleteKey)
    }

    static func consumePendingRemindLater() -> String? {
        consume(pendingRemindLaterKey)
    }

    private static var defaults: UserDefaults? {
        UserDefaults(suiteName: suiteName)
    }

    private static func consume(_ key: String) -> String? {
        guard let defaults, let value = defaults.string(forKey: key), !value.isEmpty else {
            return nil
        }
        defaults.removeObject(forKey: key)
        return value
    }
}

enum LiveReminderActivityRuntime {
    static func endAll(forThoughtId thoughtId: String) async {
        for activity in Activity<NeurolineReminderAttributes>.activities where activity.attributes.thoughtId == thoughtId {
            await end(activity)
        }
    }

    static func endAll() async {
        for activity in Activity<NeurolineReminderAttributes>.activities {
            await end(activity)
        }
    }

    static func end(_ activity: Activity<NeurolineReminderAttributes>) async {
        let content = ActivityContent(state: activity.content.state, staleDate: Date())
        await activity.end(content, dismissalPolicy: .immediate)
    }
}

enum LiveReminderCopy {
    static func presentation(content: String, isPrivate: Bool) -> (title: String, noteText: String) {
        if isPrivate {
            return ("Important thought", "Open Neuroline to view it.")
        }
        let noteText = content.trimmingCharacters(in: .whitespacesAndNewlines)
        return (title(from: noteText), noteText)
    }

    static func title(from text: String, limit: Int = 48) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let firstLine = trimmed.split(whereSeparator: \.isNewline).first.map(String.init) ?? trimmed
        let sentence = firstLine.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: true).first.map(String.init) ?? firstLine
        let compact = sentence.trimmingCharacters(in: .whitespacesAndNewlines)
        guard compact.count > limit else { return compact }
        let end = compact.index(compact.startIndex, offsetBy: limit)
        var snippet = String(compact[..<end]).trimmingCharacters(in: .whitespacesAndNewlines)
        if let lastSpace = snippet.lastIndex(of: " "), snippet.count > 20 {
            snippet = String(snippet[..<lastSpace])
        }
        return snippet + "…"
    }

    static func compactTitle(from title: String) -> String {
        Self.title(from: title, limit: 16)
    }
}
