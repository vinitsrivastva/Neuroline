import Foundation

final class RuleBasedQueryExpansionService: QueryExpansionService {
    private let expansions: [String: [String]] = [
        "disconnect": ["rest", "pause", "take a break", "step away", "slow down"],
        "tired": ["rest", "energy", "sleep", "exhausted", "break"],
        "clear": ["clarity", "calm", "lighter", "focused", "quiet morning"],
        "family": ["mom", "dad", "parents", "wife", "kid", "home"],
        "work": ["job", "career", "office", "role", "interview"],
        "idea": ["build", "create", "app", "product", "concept"],
        "money": ["cost", "expense", "revenue", "funding"],
        "reminder": ["call", "buy", "remember", "appointment"]
    ]

    func expand(query: String) async throws -> QueryExpansionResult {
        let original = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let lowered = original.lowercased()
        guard !lowered.isEmpty else {
            return QueryExpansionResult(
                originalQuery: original,
                expandedQuery: original,
                relatedTerms: [],
                engine: .ruleBased
            )
        }

        var related: [String] = []
        for (key, values) in expansions {
            if lowered.contains(key) {
                related.append(contentsOf: values)
            }
        }

        var deduped: [String] = []
        var seen = Set<String>()
        for term in related {
            let normalized = term.lowercased()
            guard !seen.contains(normalized) else { continue }
            seen.insert(normalized)
            deduped.append(term)
        }

        let expanded = deduped.isEmpty ? original : ([original] + deduped).joined(separator: " ")
        return QueryExpansionResult(
            originalQuery: original,
            expandedQuery: expanded,
            relatedTerms: deduped,
            engine: .ruleBased
        )
    }
}
