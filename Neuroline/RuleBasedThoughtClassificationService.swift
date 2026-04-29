import Foundation

final class RuleBasedThoughtClassificationService: ThoughtClassificationService {
    func classify(content: String) async throws -> ThoughtClassificationResult {
        let normalized = normalize(content)
        guard !normalized.isEmpty else {
            return ThoughtClassificationResult(
                type: .thought,
                confidence: 0.45,
                reason: "fallback: empty input",
                engine: .ruleBased
            )
        }

        // Priority 1: reminder
        if let phrase = firstMatch(normalized, reminderPhrases) {
            return ThoughtClassificationResult(
                type: .reminder,
                confidence: confidence(forMatchCount: matchCount(normalized, reminderPhrases), strongPhrase: phrase),
                reason: "matched reminder phrase: \(phrase)",
                engine: .ruleBased
            )
        }

        // Priority 2: decision
        if let phrase = firstMatch(normalized, decisionPhrases) {
            return ThoughtClassificationResult(
                type: .decision,
                confidence: confidence(forMatchCount: matchCount(normalized, decisionPhrases), strongPhrase: phrase),
                reason: "matched decision phrase: \(phrase)",
                engine: .ruleBased
            )
        }

        // Reflection override for strong emotional openings unless reminder/decision already matched.
        let startsWithEmotionalReflection = normalized.hasPrefix("i feel") || normalized.hasPrefix("i felt")
        if startsWithEmotionalReflection, let phrase = firstMatch(normalized, reflectionPhrases) {
            return ThoughtClassificationResult(
                type: .reflection,
                confidence: confidence(forMatchCount: matchCount(normalized, reflectionPhrases), strongPhrase: phrase),
                reason: "matched reflection phrase: \(phrase)",
                engine: .ruleBased
            )
        }

        // Prefer idea when strong idea signals are present with intention phrasing (e.g. "I want to build an app").
        if let phrase = firstMatch(normalized, ["build", "app", "startup", "product", "what if", "maybe we can"]) {
            return ThoughtClassificationResult(
                type: .idea,
                confidence: confidence(forMatchCount: matchCount(normalized, ideaPhrases), strongPhrase: phrase),
                reason: "matched idea keyword: \(phrase)",
                engine: .ruleBased
            )
        }

        // Priority 3: intention
        if let phrase = firstMatch(normalized, intentionPhrases) {
            return ThoughtClassificationResult(
                type: .intention,
                confidence: confidence(forMatchCount: matchCount(normalized, intentionPhrases), strongPhrase: phrase),
                reason: "matched intention phrase: \(phrase)",
                engine: .ruleBased
            )
        }

        // Priority 4: idea
        if let phrase = firstMatch(normalized, ideaPhrases) {
            return ThoughtClassificationResult(
                type: .idea,
                confidence: confidence(forMatchCount: matchCount(normalized, ideaPhrases), strongPhrase: phrase),
                reason: "matched idea keyword: \(phrase)",
                engine: .ruleBased
            )
        }

        // Priority 5: reflection
        if let phrase = firstMatch(normalized, reflectionPhrases) {
            return ThoughtClassificationResult(
                type: .reflection,
                confidence: confidence(forMatchCount: matchCount(normalized, reflectionPhrases), strongPhrase: phrase),
                reason: "matched reflection phrase: \(phrase)",
                engine: .ruleBased
            )
        }

        return ThoughtClassificationResult(
            type: .thought,
            confidence: 0.45,
            reason: "fallback: no strong rule matched",
            engine: .ruleBased
        )
    }

    private var reminderPhrases: [String] {
        ["remind", "remember to", "need to", "should call", "call mom", "call dad", "buy", "pick up", "tomorrow", "weekend", "later", "tonight", "next week", "appointment"]
    }

    private var reflectionPhrases: [String] {
        ["i feel", "i felt", "feeling", "tired", "rest", "break", "pause", "negative thoughts", "disconnect", "overwhelmed", "anxious", "lighter", "heavy", "calm", "clear", "clarity", "energy"]
    }

    private var ideaPhrases: [String] {
        ["idea", "build", "create", "launch", "product", "app", "startup", "feature", "design", "concept", "maybe we can", "what if"]
    }

    private var decisionPhrases: [String] {
        ["decide", "decided", "decision", "choose", "choosing", "whether", "i will not", "i won't", "i should not", "final call"]
    }

    private var intentionPhrases: [String] {
        ["i will", "i want to", "i plan to", "going to", "start", "commit", "from tomorrow", "every morning", "daily", "routine"]
    }

    private func firstMatch(_ text: String, _ phrases: [String]) -> String? {
        phrases.first { text.contains($0) }
    }

    private func matchCount(_ text: String, _ phrases: [String]) -> Int {
        phrases.filter { text.contains($0) }.count
    }

    private func confidence(forMatchCount count: Int, strongPhrase: String) -> Double {
        let strongExact = [
            "call mom", "call dad", "remember to", "i feel", "i felt", "what if", "final call", "i will", "every morning", "appointment"
        ]
        if strongExact.contains(strongPhrase) { return 0.80 }
        if count >= 2 { return 0.70 }
        return 0.60
    }

    private func normalize(_ content: String) -> String {
        content
            .lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
    }
}
