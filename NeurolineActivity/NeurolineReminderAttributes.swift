import Foundation
import ActivityKit

struct NeurolineReminderAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var title: String
        var excerpt: String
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
    static func presentation(content: String, isPrivate: Bool) -> (title: String, excerpt: String) {
        if isPrivate {
            return ("Important thought", "Open Neuroline to view it.")
        }
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        return (title(from: trimmed), excerpt(from: trimmed))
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

    static func excerpt(from text: String, limit: Int = 90) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = title(from: trimmed)
        var remainder = trimmed
        if remainder.hasPrefix(title.replacingOccurrences(of: "…", with: "")) {
            remainder = String(remainder.dropFirst(min(title.count, remainder.count))).trimmingCharacters(in: .whitespacesAndNewlines)
            if remainder.hasPrefix(".") { remainder.removeFirst() }
            remainder = remainder.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let source = remainder.isEmpty ? trimmed : remainder
        guard source.count > limit else { return source }
        let end = source.index(source.startIndex, offsetBy: limit)
        var snippet = String(source[..<end]).trimmingCharacters(in: .whitespacesAndNewlines)
        if let lastSpace = snippet.lastIndex(of: " "), snippet.count > 40 {
            snippet = String(snippet[..<lastSpace])
        }
        return snippet + "…"
    }

    static func compactTitle(from title: String) -> String {
        Self.title(from: title, limit: 16)
    }
}
