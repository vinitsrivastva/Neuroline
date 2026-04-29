import Foundation

final class RuleBasedThoughtTaggingService: ThoughtTaggingService {
    func generateTags(content: String, type: ThoughtType) async throws -> ThoughtTaggingResult {
        let text = normalizeInput(content)
        guard !text.isEmpty else {
            let fallback = type == .thought ? ["thought"] : [type.rawValue]
            return ThoughtTaggingResult(tags: dedupeAndLimitTags(fallback), confidence: 0.45, engine: .ruleBased)
        }

        var candidateTags: [String] = []
        var strongMatchCount = 0

        // A) Reflection / inner state
        let reflectionHits = matchCount(text, ["i feel", "i felt", "feeling", "thoughts", "negative thoughts", "heavy", "lighter", "overwhelmed", "anxious", "calm", "clear", "clarity", "disconnect"])
        if reflectionHits > 0 {
            candidateTags.append("reflection")
            strongMatchCount += 1
            if containsAny(text, ["clear", "clarity", "lighter", "calm"]) {
                candidateTags.append("clarity")
            }
        }

        // B) Rest / energy
        if containsAny(text, ["tired", "rest", "break", "pause", "sleep", "energy", "exhausted", "burnout", "slow down", "slowing down"]) {
            candidateTags.append(contentsOf: ["rest", "energy"])
            strongMatchCount += 1
        }

        // C) Family
        if containsAny(text, ["mom", "mother", "dad", "father", "parents", "wife", "kid", "child", "family", "home"]) {
            candidateTags.append("family")
            strongMatchCount += 1
        }

        // D) Reminder
        if containsAny(text, ["call", "remind", "remember", "buy", "pick up", "groceries", "appointment", "tomorrow", "weekend", "tonight", "next week"]) {
            candidateTags.append("reminder")
            strongMatchCount += 1
        }

        // E) Walking / movement
        if containsAny(text, ["walk", "walking", "morning walk", "run", "running", "exercise"]) {
            candidateTags.append("walking")
            strongMatchCount += 1
            if containsAny(text, ["clear", "calm", "lighter"]) {
                candidateTags.append("clarity")
            }
        }

        // F) Idea / creativity
        if containsAny(text, ["idea", "build", "create", "design", "launch", "app", "product", "concept", "feature", "what if"]) {
            candidateTags.append(contentsOf: ["idea", "creativity"])
            strongMatchCount += 1
        }

        // G) Work / career
        if containsAny(text, ["work", "job", "career", "office", "interview", "role", "full time", "manager", "company"]) {
            candidateTags.append("work")
            if containsAny(text, ["career", "role", "interview"]) {
                candidateTags.append("career")
            }
            strongMatchCount += 1
        }

        // H) Startup / money
        if containsAny(text, ["startup", "founder", "funding", "investor", "revenue", "pricing", "business", "entrepreneurship"]) {
            candidateTags.append("startup")
            strongMatchCount += 1
        }
        if containsAny(text, ["money", "expense", "cost", "revenue", "funding", "investor"]) {
            candidateTags.append("money")
            strongMatchCount += 1
        }

        // I) Decision
        if containsAny(text, ["decide", "decided", "decision", "choose", "whether", "final call", "should i"]) {
            candidateTags.append("decision")
            strongMatchCount += 1
        }

        // J) Intention / routine
        if containsAny(text, ["i will", "i want to", "i plan to", "going to", "start", "commit", "every morning", "daily", "routine"]) {
            candidateTags.append("intention")
            if containsAny(text, ["every morning", "daily", "routine"]) {
                candidateTags.append("routine")
            }
            strongMatchCount += 1
        }

        // K) Health
        if containsAny(text, ["health", "body", "sleep", "stress", "fitness", "food", "diet", "energy", "inflammation", "triglycerides"]) {
            candidateTags.append("health")
            strongMatchCount += 1
        }

        // Type-based fallback/addition
        if let typeTag = typeTag(for: type), !candidateTags.contains(typeTag) {
            if type != .thought || candidateTags.isEmpty {
                candidateTags.append(typeTag)
            }
        }

        let finalTags = dedupeAndLimitTags(candidateTags)
        let confidence: Double
        if strongMatchCount >= 2 {
            confidence = 0.80
        } else if strongMatchCount == 1 && type != .thought {
            confidence = 0.70
        } else if strongMatchCount == 0 && type != .thought && !finalTags.isEmpty {
            confidence = 0.60
        } else {
            confidence = 0.45
        }

        return ThoughtTaggingResult(tags: finalTags, confidence: confidence, engine: .ruleBased)
    }

    private func normalizeInput(_ text: String) -> String {
        text
            .lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
    }

    private func containsAny(_ text: String, _ phrases: [String]) -> Bool {
        phrases.contains { text.contains($0) }
    }

    private func matchCount(_ text: String, _ phrases: [String]) -> Int {
        phrases.filter { text.contains($0) }.count
    }

    private func typeTag(for type: ThoughtType) -> String? {
        switch type {
        case .reflection: return "reflection"
        case .reminder: return "reminder"
        case .idea: return "idea"
        case .decision: return "decision"
        case .intention: return "intention"
        case .thought: return "thought"
        }
    }

    private func normalizeTag(_ tag: String) -> String {
        let normalized = tag
            .lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "^#+", with: "", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: "-", options: .regularExpression)
            .replacingOccurrences(of: "[^a-z0-9-]", with: "", options: .regularExpression)
            .replacingOccurrences(of: "-{2,}", with: "-", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        return normalized
    }

    private func dedupeAndLimitTags(_ tags: [String], limit: Int = 3) -> [String] {
        var seen = Set<String>()
        var output: [String] = []
        for tag in tags {
            let normalized = normalizeTag(tag)
            guard !normalized.isEmpty, !seen.contains(normalized) else { continue }
            seen.insert(normalized)
            output.append(normalized)
            if output.count >= limit { break }
        }
        return output
    }
}
