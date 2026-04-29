import Foundation

protocol ReflectionSummaryService {
    func refineInsight(
        type: MemoryInsightType,
        draftTitle: String,
        draftSummary: String,
        evidenceThoughts: [Thought]
    ) async throws -> MemoryInsightDraft
}

struct MemoryInsightDraft: Equatable {
    let title: String
    let summary: String
    let engine: LocalIntelligenceEngine
}
