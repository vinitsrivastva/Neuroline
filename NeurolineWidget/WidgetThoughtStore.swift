import Foundation

struct WidgetThought: Codable, Equatable, Identifiable {
    let id: String
    let text: String
    let updatedAt: Date
    let isPrivate: Bool

    private enum CodingKeys: String, CodingKey {
        case id, text, updatedAt, isPrivate
    }

    init(id: String, text: String, updatedAt: Date, isPrivate: Bool) {
        self.id = id
        self.text = text
        self.updatedAt = updatedAt
        self.isPrivate = isPrivate
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        text = try container.decode(String.self, forKey: .text)
        updatedAt = try container.decode(Date.self, forKey: .updatedAt)
        isPrivate = try container.decodeIfPresent(Bool.self, forKey: .isPrivate) ?? false
    }
}

enum WidgetSharedStorage {
    static let suiteName = "group.app.neuroline.mobile"
    static let pinnedThoughtsKey = "neuroline.widget.pinnedThoughts"
    static let widgetKind = "NeurolinePinnedThoughts"
}

enum WidgetThoughtStore {
    static func loadPinnedThoughts() -> [WidgetThought] {
        guard let defaults = UserDefaults(suiteName: WidgetSharedStorage.suiteName),
              let data = defaults.data(forKey: WidgetSharedStorage.pinnedThoughtsKey) else {
            return []
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .millisecondsSince1970
        if let thoughts = try? decoder.decode([WidgetThought].self, from: data) {
            return thoughts
        }
        return []
    }

    static func excerpt(_ text: String, limit: Int) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > limit else { return trimmed }
        let end = trimmed.index(trimmed.startIndex, offsetBy: limit)
        var snippet = String(trimmed[..<end]).trimmingCharacters(in: .whitespacesAndNewlines)
        if let lastSpace = snippet.lastIndex(of: " "), snippet.count > 24 {
            snippet = String(snippet[..<lastSpace])
        }
        return snippet + "…"
    }

    static func thoughtURL(_ id: String) -> URL? {
        URL(string: "neuroline://thought/\(id)")
    }

    static func displayText(for thought: WidgetThought, limit: Int) -> String {
        if thought.isPrivate {
            return "You asked yourself to remember something."
        }
        return excerpt(thought.text, limit: limit)
    }
}
