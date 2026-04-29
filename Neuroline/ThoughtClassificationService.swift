import Foundation

protocol ThoughtClassificationService {
    func classify(content: String) async throws -> ThoughtClassificationResult
}

struct ThoughtClassificationResult: Equatable {
    let type: ThoughtType
    let confidence: Double
    let reason: String?
    let engine: LocalIntelligenceEngine
}
