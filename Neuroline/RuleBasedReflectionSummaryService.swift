import Foundation

final class RuleBasedReflectionSummaryService: ReflectionSummaryService {
    func refineInsight(
        type: MemoryInsightType,
        draftTitle: String,
        draftSummary: String,
        evidenceThoughts: [Thought]
    ) async throws -> MemoryInsightDraft {
        #if DEBUG
        print("[Reflection] Reflection rule-based refinement (draft cleanup; evidence=\(evidenceThoughts.count)) main_thread=\(Thread.isMainThread)")
        #endif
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
