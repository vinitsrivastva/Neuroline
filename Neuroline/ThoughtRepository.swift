import Foundation

struct VoiceNoteDraft: Equatable {
    let localAudioPath: String?
    let durationSeconds: Double
}

protocol ThoughtRepository {
    func createThought(
        content: String,
        source: ThoughtSource,
        type: ThoughtType,
        tags: [String],
        summary: String?,
        voiceNote: VoiceNoteDraft?
    ) async throws -> Thought

    func fetchThought(id: String) async throws -> Thought?
    func fetchRecentThoughts(limit: Int) async throws -> [Thought]
    func fetchThoughts(from startDate: Date, to endDate: Date) async throws -> [Thought]
    func updateThought(_ thought: Thought) async throws
    func deleteThought(id: String) async throws
}
