import Foundation

final class LlamaQueryExpansionService: QueryExpansionService {
    private let generationService: LocalGenerationService
    private let fallback = RuleBasedQueryExpansionService()

    init(generationService: LocalGenerationService) {
        self.generationService = generationService
    }

    func expand(query: String) async throws -> QueryExpansionResult {
        let original = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !original.isEmpty else {
            return QueryExpansionResult(originalQuery: "", expandedQuery: "", relatedTerms: [], engine: .llamaLocal)
        }

        let prompt = """
        Expand this short memory search query into related personal-memory terms.

        Return only JSON:
        {
          "expandedQuery": "...",
          "relatedTerms": ["...", "..."]
        }

        Rules:
        - keep original meaning
        - max 8 related terms
        - no explanations
        - no diagnosis
        - personal memory context only

        Query: \(original)
        """
        do {
            try await generationService.prepare()
            let raw = try await generationService.generate(prompt: prompt, maxTokens: 80, temperature: 0.1)
            guard let data = raw.data(using: .utf8),
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                throw LocalGenerationError.generationFailed
            }
            let expandedQuery = (json["expandedQuery"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? original
            let terms = ((json["relatedTerms"] as? [String]) ?? [])
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
                .prefix(8)
            guard !terms.isEmpty else { throw LocalGenerationError.emptyOutput }
            let expanded = expandedQuery.isEmpty ? ([original] + terms).joined(separator: " ") : expandedQuery
            return QueryExpansionResult(
                originalQuery: original,
                expandedQuery: expanded,
                relatedTerms: Array(terms),
                engine: .llamaLocal
            )
        } catch {
            let fallbackResult = try await fallback.expand(query: original)
            return QueryExpansionResult(
                originalQuery: fallbackResult.originalQuery,
                expandedQuery: fallbackResult.expandedQuery,
                relatedTerms: fallbackResult.relatedTerms,
                engine: .ruleBased
            )
        }
    }
}
