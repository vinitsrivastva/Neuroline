import Foundation

enum ReflectionTitleBuilder {
    private static let mechanicalTagWords: Set<String> = [
        "thought", "reflection", "reminder", "idea", "decision", "intention",
        "family", "rest", "energy", "clarity", "walking", "work", "career",
        "startup", "creativity", "health", "money", "focus", "routine", "sleep",
        "misc", "random", "note", "and"
    ]

    static func titleForTopTags(_ tags: [String]) -> String {
        let normalized = tags.map { $0.lowercased() }
        if has(normalized, "family", "mom") {
            return "Family has been on your mind"
        }
        if has(normalized, "rest", "energy", "sleep") {
            return "Rest keeps returning"
        }
        if has(normalized, "walking", "clarity", "quiet", "focus") {
            return "Clarity after movement"
        }
        if has(normalized, "startup", "creativity", "idea", "build") {
            return "Building keeps returning"
        }
        if has(normalized, "work", "career") {
            return "Work is taking space"
        }
        return "A few early signals"
    }

    static func summaryForTopTags(_ tags: [String]) -> String {
        let normalized = tags.map { $0.lowercased() }
        if has(normalized, "family", "mom") {
            return "A few recent thoughts include family-related reminders and follow-ups."
        }
        if has(normalized, "rest", "energy", "sleep") {
            return "Several related thoughts point toward taking a break, slowing down, or needing more space."
        }
        if has(normalized, "walking", "clarity", "quiet", "focus") {
            return "A few memories connect walking or quiet mornings with feeling clearer."
        }
        if has(normalized, "startup", "creativity", "idea", "build") {
            return "Recent thoughts point toward building, creating, or exploring new ideas."
        }
        if has(normalized, "work", "career") {
            return "Work and career-related thoughts have appeared more than once recently."
        }
        return "Your recent thoughts are starting to form a private memory trail."
    }

    private static func has(_ tags: [String], _ words: String...) -> Bool {
        words.contains { tags.contains($0) }
    }

    static func isMechanicalTagTitle(_ title: String) -> Bool {
        let cleaned = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return true }
        let words = cleaned.lowercased().split { !$0.isLetter }.map(String.init).filter { !$0.isEmpty }
        guard !words.isEmpty else { return true }
        let knownCount = words.filter { mechanicalTagWords.contains($0) }.count
        let mostlyKnownTags = Double(knownCount) / Double(words.count) >= 0.7
        let repeatedAnd = cleaned.components(separatedBy: " And ").count >= 3 || cleaned.components(separatedBy: " and ").count >= 3
        return repeatedAnd || mostlyKnownTags
    }

    static func fallbackForTheme(_ theme: ReflectionTheme) -> (title: String, summary: String) {
        switch theme {
        case .family:
            return (
                "Family has been on your mind",
                "A few recent memories include family-related reminders and follow-ups."
            )
        case .rest:
            return (
                "Rest keeps returning",
                "Several related thoughts point toward taking a break, slowing down, or needing more space."
            )
        case .clarity:
            return (
                "Quiet moments bring clarity",
                "A few memories connect walking or quiet mornings with feeling clearer."
            )
        case .work:
            return (
                "Work is taking space",
                "Work and career-related thoughts have appeared more than once recently."
            )
        case .startup:
            return (
                "Building keeps returning",
                "Recent thoughts point toward building, creating, or exploring new ideas."
            )
        case .reminder:
            return (
                "A small reminder",
                "A recent reminder appears connected to a few related memories."
            )
        case .decision:
            return (
                "A decision is still active",
                "A few connected thoughts point to a decision you may still be working through."
            )
        case .unknown:
            return (
                "A connected thread",
                "A few recent thoughts appear closely related."
            )
        }
    }
}
