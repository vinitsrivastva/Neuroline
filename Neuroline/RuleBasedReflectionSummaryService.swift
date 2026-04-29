import Foundation

final class RuleBasedReflectionSummaryService: ReflectionSummaryService {
    func refineInsight(
        type: MemoryInsightType,
        draftTitle: String,
        draftSummary: String,
        evidenceThoughts: [Thought]
    ) async throws -> MemoryInsightDraft {
        return MemoryInsightDraft(
            title: clean(draftTitle),
            summary: clean(draftSummary),
            engine: .ruleBased
        )
    }

    private func clean(_ text: String) -> String {
        text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
    }
}
