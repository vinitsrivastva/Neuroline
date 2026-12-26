import Foundation

struct KeyboardMemory: Codable {
    let id: String
    let text: String
    let title: String?
    let summary: String?
    let createdAt: Date
    let updatedAt: Date?
    let type: String?
    let source: String?

    var displayTitle: String {
        if let t = title, !t.isEmpty { return t }
        if let s = summary, !s.isEmpty { return s }
        let firstLine = text.components(separatedBy: .newlines).first ?? text
        if firstLine.count > 80 {
            return String(firstLine.prefix(77)) + "..."
        }
        return firstLine
    }

    var displayExcerpt: String {
        let lines = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        let joined = lines.prefix(3).joined(separator: " ")
        if joined.count > 120 {
            return String(joined.prefix(117)) + "..."
        }
        return joined
    }

    var relativeTime: String {
        let interval = Date().timeIntervalSince(createdAt)
        if interval < 60 { return "just now" }
        if interval < 3600 { return "\(Int(interval / 60))m ago" }
        if interval < 86400 { return "\(Int(interval / 3600))h ago" }
        let days = Int(interval / 86400)
        if days == 1 { return "yesterday" }
        if days < 7 { return "\(days)d ago" }
        let f = DateFormatter()
        f.dateFormat = "MMM d"
        return f.string(from: createdAt)
    }

    var sourceIcon: String {
        switch source {
        case "voice": return "🎙"
        case "import": return "📥"
        default: return "✏️"
        }
    }
}
