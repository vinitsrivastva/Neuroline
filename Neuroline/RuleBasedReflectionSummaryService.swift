import Foundation

final class RuleBasedReflectionSummaryService: ReflectionSummaryService {
    func refineInsight(
        type: MemoryInsightType,
        draftTitle: String,
        draftSummary: String,
        evidenceThoughts: [Thought],
        refreshMode: ReflectionRefreshMode
    ) async throws -> MemoryInsightDraft {
        #if DEBUG
        print("[Reflection] Reflection rule-based refinement (draft cleanup; evidence=\(evidenceThoughts.count)) main_thread=\(Thread.isMainThread)")
        #endif
        return MemoryInsightDraft(
            title: clean(draftTitle),
            summary: clean(draftSummary),
            engine: .ruleBased,
            cacheKey: nil
        )
    }

    private func clean(_ text: String) -> String {
        text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
    }
}
