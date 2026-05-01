import Foundation

struct VectorSearchResult: Identifiable, Equatable {
    let thought: Thought
    let score: Float
    /// When multiple retrieved rows share identical or near-identical text, Recall folds them into one card and counts merges.
    var mergedDuplicateCount: Int = 1

    var id: String { thought.id }

    #if DEBUG
    var formattedScore: String {
        String(format: "%.2f", score)
    }
    #endif
}
