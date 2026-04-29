import Foundation

protocol ThoughtTaggingService {
    func generateTags(content: String, type: ThoughtType) async throws -> ThoughtTaggingResult
}

struct ThoughtTaggingResult: Equatable {
    let tags: [String]
    let confidence: Double
    let engine: LocalIntelligenceEngine
}
