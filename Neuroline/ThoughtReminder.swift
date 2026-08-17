import Foundation

enum ReminderPrivacyMode: String, Codable, Equatable, CaseIterable {
    case showExcerpt
    case hideText

    var title: String {
        switch self {
        case .showExcerpt: return "Show thought"
        case .hideText: return "Private"
        }
    }

    var subtitle: String {
        switch self {
        case .showExcerpt: return "Shows the actual thought excerpt"
        case .hideText: return "Hides the actual thought text"
        }
    }

    static var preferredDefault: ReminderPrivacyMode {
        if let raw = UserDefaults.standard.string(forKey: WidgetSharedStorage.lastPrivacyModeKey),
           let stored = ReminderPrivacyMode(rawValue: raw) {
            return stored
        }
        return .hideText
    }
}

struct ThoughtReminder: Codable, Identifiable, Equatable {
    let id: String
    let thoughtId: String
    let notificationId: String
    var scheduledAt: Date
    var privacyMode: ReminderPrivacyMode
    let createdAt: Date
    var updatedAt: Date
}

struct WidgetThought: Codable, Equatable, Identifiable {
    let id: String
    let text: String
    let updatedAt: Date
    let isPrivate: Bool
}

struct LiveReminderRecord: Equatable {
    let thoughtId: String
    let activityId: String
    var privacyMode: ReminderPrivacyMode
    let startedAt: Date
}

enum ThoughtReminderFormatting {
    static func excerpt(_ text: String, limit: Int = 90) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > limit else { return trimmed }
        let end = trimmed.index(trimmed.startIndex, offsetBy: limit)
        var snippet = String(trimmed[..<end]).trimmingCharacters(in: .whitespacesAndNewlines)
        if let lastSpace = snippet.lastIndex(of: " "), snippet.count > 40 {
            snippet = String(snippet[..<lastSpace])
        }
        return snippet + "…"
    }

    static func relativeDateTime(_ date: Date, now: Date = Date()) -> String {
        let calendar = Calendar.current
        let time = timeFormatter.string(from: date)
        if calendar.isDateInToday(date) {
            return "Today · \(time)"
        }
        if calendar.isDateInTomorrow(date) {
            return "Tomorrow · \(time)"
        }
        if calendar.isDate(date, equalTo: now, toGranularity: .year) {
            return "\(dayFormatter.string(from: date)) · \(time)"
        }
        return "\(fullDayFormatter.string(from: date)) · \(time)"
    }

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale.current
        formatter.dateFormat = "h:mm a"
        return formatter
    }()

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale.current
        formatter.dateFormat = "EEE d"
        return formatter
    }()

    private static let fullDayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale.current
        formatter.dateFormat = "MMM d, yyyy"
        return formatter
    }()
}

enum ThoughtDeepLink {
    static let scheme = "neuroline"
    static let thoughtHost = "thought"

    static func url(forThoughtId thoughtId: String, action: String? = nil) -> URL? {
        var url = URL(string: "\(scheme)://\(thoughtHost)/\(thoughtId)")
        if let action, !action.isEmpty {
            url = URL(string: "\(scheme)://\(thoughtHost)/\(thoughtId)?action=\(action)")
        }
        return url
    }

    static func thoughtId(from url: URL) -> String? {
        guard url.scheme == scheme, url.host == thoughtHost else { return nil }
        let id = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        return id.isEmpty ? nil : id
    }

    static func action(from url: URL) -> String? {
        URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?
            .first(where: { $0.name == "action" })?
            .value
    }
}

enum WidgetSharedStorage {
    static let suiteName = SharedImportConstants.appGroupIdentifier
    static let persistentReminderKey = "neuroline.widget.persistentReminder"
    static let pinnedThoughtsKey = "neuroline.widget.pinnedThoughts"
    static let widgetKind = "NeurolinePinnedThoughts"
    static let homeScreenHintShownKey = "neuroline.widget.homeScreenHintShown"
    static let lastPrivacyModeKey = "neuroline.reminder.lockScreenPrivacy"
}

enum LockScreenRequestResult: Equatable {
    case enabled
    case alreadyEnabled
    case needsReplacement(current: Thought)
    case activitiesDisabled
}
