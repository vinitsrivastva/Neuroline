import Foundation

final class LlamaReflectionSummaryService: ReflectionSummaryService {
    private let generationService: LocalGenerationService
    private let fallback: ReflectionSummaryService

    init(
        generationService: LocalGenerationService,
        fallback: ReflectionSummaryService = RuleBasedReflectionSummaryService()
    ) {
        self.generationService = generationService
        self.fallback = fallback
    }

    func refineInsight(
        type: MemoryInsightType,
        draftTitle: String,
        draftSummary: String,
        evidenceThoughts: [Thought]
    ) async throws -> MemoryInsightDraft {
        let evidence = evidenceThoughts.prefix(3).map { "- \($0.content)" }.joined(separator: "\n")
        let prompt = """
        You are helping summarize private personal reflections on-device.

        Create a gentle insight from the evidence thoughts.

        Return only JSON:
        {
          "title": "...",
          "summary": "..."
        }

        Rules:
        - title max 8 words
        - summary max 24 words
        - no diagnosis
        - no medical or mental health claims
        - no certainty beyond evidence
        - personal and calm tone
        - use only evidence thoughts

        Insight type:
        \(type.rawValue)

        Draft title:
        \(draftTitle)

        Draft summary:
        \(draftSummary)

        Evidence:
        \(evidence)
        """

        do {
            try await generationService.prepare()
            let response = try await generationService.generate(
                prompt: prompt,
                maxTokens: 120,
                temperature: 0.2
            )
            if let parsed = parse(response) {
                return parsed
            }
            return try await fallback.refineInsight(type: type, draftTitle: draftTitle, draftSummary: draftSummary, evidenceThoughts: evidenceThoughts)
        } catch {
            return try await fallback.refineInsight(type: type, draftTitle: draftTitle, draftSummary: draftSummary, evidenceThoughts: evidenceThoughts)
        }
    }

    private func parse(_ raw: String) -> MemoryInsightDraft? {
        guard let data = raw.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let title = json["title"] as? String,
              let summary = json["summary"] as? String else {
            return nil
        }
        let finalTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalSummary = summary.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !finalTitle.isEmpty, !finalSummary.isEmpty else { return nil }
        return MemoryInsightDraft(title: finalTitle, summary: finalSummary, engine: .llamaLocal)
    }
}
