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
        return dynamicTitleFromSignals(tags: normalized, repeatedWords: [], evidenceCount: max(2, normalized.count))
    }

    static func summaryForTopTags(_ tags: [String]) -> String {
        let normalized = tags.map { $0.lowercased() }
        return dynamicSummaryFromSignals(tags: normalized, repeatedWords: [], snippets: [], evidenceCount: max(2, normalized.count))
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
                "Family check-ins keep resurfacing",
                "Several recent thoughts mention family reminders or follow-ups."
            )
        case .rest:
            return (
                "Rest and slowing down repeat",
                "A few recent thoughts mention fatigue, rest, or needing more space."
            )
        case .clarity:
            return (
                "Quiet moments bring clarity",
                "Recent entries connect quiet moments or movement with clearer thinking."
            )
        case .work:
            return (
                "Work follow-ups keep appearing",
                "Several entries point to unfinished work items and follow-ups."
            )
        case .startup:
            return (
                "Planning and building keep returning",
                "A few recent thoughts revisit ideas, planning, and next steps."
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
                "A gentle pattern is forming",
                "A few recent thoughts appear related and may be worth revisiting."
            )
        }
    }

    static func dynamicTitleFromSignals(
        tags: [String],
        repeatedWords: [String],
        evidenceCount: Int
    ) -> String {
        let merged = tags + repeatedWords
        if has(merged, "family", "mom", "dad", "parents", "home") {
            return evidenceCount >= 3 ? "Family check-ins keep resurfacing" : "Family reminders are resurfacing"
        }
        if has(merged, "work", "career", "job", "meeting", "deadline", "followup", "follow-up") {
            return "Work follow-ups are clustering"
        }
        if has(merged, "rest", "sleep", "tired", "break", "slow", "pause", "recovery") {
            return "Rest and slowing down repeat"
        }
        if has(merged, "health", "recovery", "energy") {
            return "A thread around recovery"
        }
        if has(merged, "walk", "walking", "clarity", "quiet", "focus") {
            return "Quiet moments bring clarity"
        }
        if has(merged, "plan", "planning", "followup", "follow-up", "todo", "next") {
            return "Planning and follow-up keep returning"
        }
        if evidenceCount >= 3 {
            return "Several thoughts point to a thread"
        }
        return "A gentle pattern is forming"
    }

    static func dynamicSummaryFromSignals(
        tags: [String],
        repeatedWords: [String],
        snippets: [String],
        evidenceCount: Int
    ) -> String {
        let merged = tags + repeatedWords
        let topSignals = Array(Set(merged)).prefix(3)
        if !topSignals.isEmpty {
            let label = topSignals.joined(separator: ", ")
            return "Several recent thoughts mention \(label), suggesting a recurring thread."
        }
        if let snippet = snippets.first, !snippet.isEmpty {
            return "Recent entries repeatedly point toward \(snippet)."
        }
        if evidenceCount >= 3 {
            return "Several recent entries point toward a recurring thread."
        }
        return "A few related entries suggest an emerging pattern."
    }
}
