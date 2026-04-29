import Foundation

enum ThoughtSource: String, Codable, Equatable {
    case text
    case voice
    case importSource = "import"
}

enum ThoughtType: String, Codable, Equatable {
    case thought
    case reflection
    case decision
    case reminder
    case idea
    case intention
}

struct Thought: Codable, Identifiable, Equatable {
    let id: String
    let content: String
    let source: ThoughtSource
    let type: ThoughtType
    let summary: String?
    let tags: [String]
    let createdAt: Date
    let updatedAt: Date
}
