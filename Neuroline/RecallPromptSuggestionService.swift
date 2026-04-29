import Foundation

protocol RecallPromptSuggestionService {
    func generateSuggestions(limit: Int) async throws -> [RecallPromptSuggestion]
}

struct RecallPromptSuggestion: Identifiable, Equatable {
    let id: String
    let title: String
    let query: String
    let reason: String?
    let source: RecallPromptSuggestionSource
}

enum RecallPromptSuggestionSource: String, Codable, Equatable {
    case generic
    case tag
    case reminder
    case reflectionInsight
    case memoryLink
    case thoughtType
}
