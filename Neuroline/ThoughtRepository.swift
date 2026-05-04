import Foundation

struct VoiceNoteDraft: Equatable {
    let localAudioPath: String?
    let durationSeconds: Double
}

struct ThoughtAttachmentDraft: Equatable {
    /// Relative to Application Support base (see `ThoughtAttachmentStorage`).
    let localRelativePath: String
    let kind: ThoughtAttachmentKind
}

protocol ThoughtRepository {
    func createThought(
        content: String,
        source: ThoughtSource,
        type: ThoughtType,
        tags: [String],
        summary: String?,
        voiceNote: VoiceNoteDraft?,
        attachment: ThoughtAttachmentDraft?
    ) async throws -> Thought

    func fetchThought(id: String) async throws -> Thought?
    func fetchThoughts(ids: [String]) async throws -> [Thought]
    func countThoughts() async throws -> Int
    func fetchRecentThoughts(limit: Int) async throws -> [Thought]
    func fetchThoughts(from startDate: Date, to endDate: Date) async throws -> [Thought]
    func searchThoughts(query: String, limit: Int) async throws -> [Thought]
    func fetchThoughtsByTag(_ tag: String, limit: Int) async throws -> [Thought]
    func fetchThoughtsByType(_ type: ThoughtType, limit: Int) async throws -> [Thought]
    func updateThought(
        id: String,
        content: String,
        type: ThoughtType,
        tags: [String]
    ) async throws -> Thought
    func updateThoughtType(id: String, type: ThoughtType) async throws
    func updateThoughtTags(id: String, tags: [String]) async throws
    func updateThoughtTypeAndTags(
        id: String,
        type: ThoughtType,
        tags: [String]
    ) async throws
    func updateThoughtMemoryProcessingState(id: String, state: ThoughtMemoryProcessingState) async throws
    func fetchThoughtIdsPendingMemoryWork(limit: Int) async throws -> [String]
    func updateThought(_ thought: Thought) async throws
    func deleteThought(id: String) async throws
}
