import Foundation

enum ReflectionInsightValidator {
    static let meaningfulThemeWords: Set<String> = [
        "family", "rest", "energy", "clarity", "walking", "work", "career",
        "startup", "creativity", "health", "money", "focus", "routine", "sleep",
        "break", "slow", "disconnect", "mom", "decision", "idea"
    ]

    private static let bannedPlaceholders: Set<String> = [
        "...", "insight", "pattern", "summary", "reflection"
    ]

    private static let genericSummaryLines: Set<String> = [
        "this is a reflection insight.",
        "here is the summary.",
        "based on the evidence."
    ]

    private static let bannedTechnicalTerms: [String] = [
        "embedding", "vector", "cluster", "score", "model", "llama", "smollm", "bge", "gguf"
    ]

    private static let bannedGenericSummaryFragments: [String] = [
        "around thought",
        "circle around thought",
        "linked memories circle",
        "several linked memories",
        "thoughts appeared",
        "this insight",
        "this pattern",
        "this theme",
        "based on thoughts"
    ]

    private static let genericWeakTitles: Set<String> = [
        "a connected thread",
        "recurring pattern",
        "top theme",
        "something keeps coming back",
        "family is on your mind",
        "family has been on your mind",
        "work is on your mind",
        "work is taking space"
    ]

    static func isValidTitle(_ title: String) -> Bool {
        let cleaned = cleanTitle(title)
        guard cleaned.count >= 4 else { return false }
        guard cleaned.split(separator: " ").count <= 10 else { return false }
        guard !looksLikePlaceholder(cleaned) else { return false }
        guard !containsRawJSON(cleaned), !containsCodeFence(cleaned) else { return false }
        guard !containsTechnicalTerms(cleaned) else { return false }
        return true
    }

    static func isValidSummary(_ summary: String) -> Bool {
        isValidSummary(summary, type: nil)
    }

    static func isValidSummary(_ summary: String, type: MemoryInsightType?) -> Bool {
        let cleaned = cleanSummary(summary)
        guard cleaned.count >= 8 else { return false }
        guard cleaned.split(separator: " ").count <= 40 else { return false }
        guard !looksLikePlaceholder(cleaned) else { return false }
        guard !containsRawJSON(cleaned), !containsCodeFence(cleaned) else { return false }
        guard !containsTechnicalTerms(cleaned) else { return false }
        guard !genericSummaryLines.contains(cleaned.lowercased()) else { return false }
        guard !containsBannedGenericSummaryFragment(cleaned) else { return false }
        if type != .gentleReminder && !containsMeaningfulThemeWord(cleaned) {
            return false
        }
        return true
    }

    static func isValidTitle(
        _ title: String,
        summary: String,
        type: MemoryInsightType?
    ) -> Bool {
        guard isValidTitle(title) else { return false }
        let cleanedTitle = cleanTitle(title).lowercased()
        if cleanedTitle.contains("is on your mind") {
            return false
        }
        if genericWeakTitles.contains(cleanedTitle) {
            return containsMeaningfulThemeWord(summary) || type == .gentleReminder
        }
        return true
    }

    static func isOverlyGenericTitle(_ title: String) -> Bool {
        let cleanedTitle = cleanTitle(title).lowercased()
        if cleanedTitle.contains("is on your mind") { return true }
        if cleanedTitle == "a connected thread" || cleanedTitle == "thoughts are connected" { return true }
        return genericWeakTitles.contains(cleanedTitle)
    }

    static func cleanTitle(_ title: String) -> String {
        var cleaned = clean(title)
        cleaned = removeTrailingPeriods(from: cleaned)
        return cleaned
    }

    static func cleanSummary(_ summary: String) -> String {
        clean(summary)
    }

    private static func clean(_ text: String) -> String {
        text
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```swift", with: "")
            .replacingOccurrences(of: "```text", with: "")
            .replacingOccurrences(of: "```", with: "")
            .replacingOccurrences(of: #"^["']+|["']+$"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"^\s*[-*•]\s+"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
    }

    private static func removeTrailingPeriods(from text: String) -> String {
        text.replacingOccurrences(of: #"\.+$"#, with: "", options: .regularExpression)
    }

    private static func looksLikePlaceholder(_ text: String) -> Bool {
        let lowered = text.lowercased()
        if bannedPlaceholders.contains(lowered) { return true }
        let meaningful = lowered.filter { $0.isLetter || $0.isNumber }
        if meaningful.count < 4 { return true }
        return false
    }

    private static func containsRawJSON(_ text: String) -> Bool {
        text.contains("{") || text.contains("}") || text.contains("\"title\"") || text.contains("\"summary\"")
    }

    private static func containsCodeFence(_ text: String) -> Bool {
        text.contains("```")
    }

    private static func containsTechnicalTerms(_ text: String) -> Bool {
        let lowered = text.lowercased()
        return bannedTechnicalTerms.contains { lowered.contains($0) }
    }

    private static func containsBannedGenericSummaryFragment(_ text: String) -> Bool {
        let lowered = text.lowercased()
        if lowered.contains("your thoughts are connected") && !containsMeaningfulThemeWord(lowered) {
            return true
        }
        return bannedGenericSummaryFragments.contains { lowered.contains($0) }
    }

    static func containsMeaningfulThemeWord(_ text: String) -> Bool {
        let lowered = text.lowercased()
        return meaningfulThemeWords.contains { lowered.contains($0) }
    }
}
