import Foundation

/// Parses reminder/intention scheduling hints from thought content for timeline display.
enum ThoughtScheduleFormatter {
    struct TimestampDisplay {
        let text: String
        let isOverdue: Bool
    }

    static func capsuleTimestamp(for thought: Thought, now: Date = Date()) -> TimestampDisplay {
        if shouldUseScheduledDisplay(for: thought) {
            return scheduledTimestamp(for: thought, now: now)
        }
        return TimestampDisplay(text: relativeTimestamp(for: thought.createdAt, now: now), isOverdue: false)
    }

    static func parseScheduledDate(from content: String, reference: Date) -> Date? {
        let lower = content.lowercased()
        let calendar = Calendar.current
        var day = calendar.startOfDay(for: reference)
        var hasDayHint = false

        if lower.contains("tomorrow") {
            day = calendar.date(byAdding: .day, value: 1, to: day) ?? day
            hasDayHint = true
        } else if lower.contains("today") {
            hasDayHint = true
        } else if lower.contains("tonight") {
            hasDayHint = true
            return combine(day: day, hour: 20, minute: 0, calendar: calendar)
        } else if lower.contains("this morning") {
            hasDayHint = true
            return combine(day: day, hour: 9, minute: 0, calendar: calendar)
        } else if lower.contains("morning") && !lower.contains("every morning") {
            hasDayHint = true
            return combine(day: day, hour: 9, minute: 0, calendar: calendar)
        } else if lower.contains("this evening") || lower.contains("evening") {
            hasDayHint = true
            return combine(day: day, hour: 18, minute: 0, calendar: calendar)
        } else if lower.contains("afternoon") {
            hasDayHint = true
            return combine(day: day, hour: 14, minute: 0, calendar: calendar)
        } else if lower.contains("next week") {
            day = calendar.date(byAdding: .day, value: 7, to: day) ?? day
            hasDayHint = true
        } else if lower.contains("weekend") {
            hasDayHint = true
            day = nextWeekendDay(from: reference, calendar: calendar) ?? day
        }

        if let parsedTime = extractClockTime(from: lower) {
            if !hasDayHint {
                day = calendar.startOfDay(for: reference)
                if let todayAtTime = combine(day: day, hour: parsedTime.hour, minute: parsedTime.minute, calendar: calendar),
                   todayAtTime <= reference {
                    day = calendar.date(byAdding: .day, value: 1, to: day) ?? day
                }
            }
            return combine(day: day, hour: parsedTime.hour, minute: parsedTime.minute, calendar: calendar)
        }

        guard hasDayHint else { return nil }
        return combine(day: day, hour: 9, minute: 0, calendar: calendar)
    }

    // MARK: - Private

    private static func shouldUseScheduledDisplay(for thought: Thought) -> Bool {
        switch thought.type {
        case .reminder, .intention:
            return true
        default:
            break
        }
        if thought.tags.contains(where: { ["reminder", "intention"].contains($0.lowercased()) }) {
            return true
        }
        return looksLikeScheduledReminderContent(thought.content)
    }

    private static func looksLikeScheduledReminderContent(_ content: String) -> Bool {
        let lower = content.lowercased()
        let reminderPhrases = [
            "remind me", "remind ", "remember to", "don't forget", "dont forget",
            "need to", "have to", "call ", "text ", "email ", "pick up", "buy "
        ]
        guard reminderPhrases.contains(where: { lower.contains($0) }) else {
            return false
        }
        return extractClockTime(from: lower) != nil
            || lower.contains("tomorrow")
            || lower.contains("today")
            || lower.contains("tonight")
            || lower.contains("morning")
            || lower.contains("evening")
            || lower.contains("afternoon")
            || lower.contains("next week")
            || lower.contains("weekend")
    }

    private static func scheduledTimestamp(for thought: Thought, now: Date) -> TimestampDisplay {
        if let scheduled = parseScheduledDate(from: thought.content, reference: thought.createdAt) {
            if scheduled < now {
                return TimestampDisplay(text: "Overdue", isOverdue: true)
            }
            return TimestampDisplay(text: formatScheduled(scheduled, now: now), isOverdue: false)
        }
        return TimestampDisplay(text: formatAbsolute(thought.createdAt, now: now), isOverdue: false)
    }

    private static func relativeTimestamp(for date: Date, now: Date) -> String {
        if abs(date.timeIntervalSince(now)) < 90 {
            return formatAbsolute(date, now: now)
        }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        let relative = formatter.localizedString(for: date, relativeTo: now)
        if relative.lowercased().contains("0 sec") {
            return formatAbsolute(date, now: now)
        }
        return relative
    }

    private static func formatScheduled(_ date: Date, now: Date) -> String {
        let calendar = Calendar.current
        let time = timeFormatter.string(from: date)

        if calendar.isDateInToday(date) {
            return "Today \(time)"
        }
        if calendar.isDateInTomorrow(date) {
            return "Tomorrow \(time)"
        }
        if calendar.isDateInYesterday(date) {
            return "Yesterday \(time)"
        }

        let dayFormatter = DateFormatter()
        dayFormatter.locale = Locale.current
        dayFormatter.dateFormat = calendar.isDate(date, equalTo: now, toGranularity: .year)
            ? "EEEE"
            : "MMM d"
        return "\(dayFormatter.string(from: date)) \(time)"
    }

    private static func formatAbsolute(_ date: Date, now: Date) -> String {
        let calendar = Calendar.current
        let formatter = DateFormatter()
        formatter.locale = Locale.current
        if calendar.isDateInToday(date) {
            formatter.dateFormat = "Today h:mm a"
        } else if calendar.isDateInTomorrow(date) {
            formatter.dateFormat = "Tomorrow h:mm a"
        } else if calendar.isDate(date, equalTo: now, toGranularity: .year) {
            formatter.dateFormat = "MMM d h:mm a"
        } else {
            formatter.dateFormat = "MMM d, yyyy h:mm a"
        }
        return formatter.string(from: date)
    }

    private static func extractClockTime(from lower: String) -> (hour: Int, minute: Int)? {
        let pattern = #"\b(\d{1,2})(?::(\d{2}))?\s*(a\.?m\.?|p\.?m\.?)\b"#
        guard let match = lower.range(of: pattern, options: .regularExpression) else { return nil }

        let token = String(lower[match])
        let digits = token
            .replacingOccurrences(of: #"[^0-9:]"#, with: "", options: .regularExpression)
            .split(separator: ":")
            .map(String.init)

        guard let hourRaw = Int(digits.first ?? "") else { return nil }
        let minute = digits.count > 1 ? (Int(digits[1]) ?? 0) : 0
        let isPM = token.contains("pm")
        let isAM = token.contains("am")
        var hour = hourRaw % 12
        if isPM { hour += 12 }
        if isAM && hourRaw == 12 { hour = 0 }
        if !isAM && !isPM && hourRaw > 12 { return (hourRaw, minute) }
        return (hour, minute)
    }

    private static func combine(day: Date, hour: Int, minute: Int, calendar: Calendar) -> Date? {
        var components = calendar.dateComponents([.year, .month, .day], from: day)
        components.hour = hour
        components.minute = minute
        components.second = 0
        return calendar.date(from: components)
    }

    private static func nextWeekendDay(from reference: Date, calendar: Calendar) -> Date? {
        let weekday = calendar.component(.weekday, from: reference)
        let daysUntilSaturday = (7 - weekday + 7) % 7
        let offset = daysUntilSaturday == 0 ? 7 : daysUntilSaturday
        return calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: reference))
    }

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale.current
        formatter.dateFormat = "h:mm a"
        return formatter
    }()
}
