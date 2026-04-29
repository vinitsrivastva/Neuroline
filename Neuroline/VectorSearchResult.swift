import Foundation

struct VectorSearchResult: Identifiable, Equatable {
    let thought: Thought
    let score: Float

    var id: String { thought.id }

    #if DEBUG
    var formattedScore: String {
        String(format: "%.2f", score)
    }
    #endif
}
