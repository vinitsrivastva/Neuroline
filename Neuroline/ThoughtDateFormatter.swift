import Foundation

enum ThoughtDateFormatter {
    static func relativeString(for date: Date) -> String {
        let now = Date()
        let seconds = max(0, now.timeIntervalSince(date))
        if seconds < 45 { return "Just now" }
        if Calendar.current.isDateInToday(date) { return "Today" }
        if Calendar.current.isDateInYesterday(date) { return "Yesterday" }
        let days = Calendar.current.dateComponents([.day], from: date, to: now).day ?? 0
        if days > 1 && days < 7 { return "\(days) days ago" }
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }

    static func detailString(for date: Date) -> String {
        if Calendar.current.isDateInToday(date) {
            let timeFormatter = DateFormatter()
            timeFormatter.timeStyle = .short
            timeFormatter.dateStyle = .none
            return "Today, \(timeFormatter.string(from: date))"
        }
        if Calendar.current.isDateInYesterday(date) {
            let timeFormatter = DateFormatter()
            timeFormatter.timeStyle = .short
            timeFormatter.dateStyle = .none
            return "Yesterday, \(timeFormatter.string(from: date))"
        }
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}
