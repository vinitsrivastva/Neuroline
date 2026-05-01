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

/// Tracks asynchronous local memory connection work (tags, similarity links) after the thought row is saved.
enum ThoughtMemoryProcessingState: String, Codable, Equatable {
    case pending
    case complete
    case failed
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
    let memoryProcessingState: ThoughtMemoryProcessingState

    init(
        id: String,
        content: String,
        source: ThoughtSource,
        type: ThoughtType,
        summary: String?,
        tags: [String],
        createdAt: Date,
        updatedAt: Date,
        memoryProcessingState: ThoughtMemoryProcessingState = .complete
    ) {
        self.id = id
        self.content = content
        self.source = source
        self.type = type
        self.summary = summary
        self.tags = tags
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.memoryProcessingState = memoryProcessingState
    }

    /// Whether the timeline should show a subtle “connecting” footnote before links exist.
    var showsMemoryConnectionPendingInTimeline: Bool {
        memoryProcessingState == .pending
    }
}
