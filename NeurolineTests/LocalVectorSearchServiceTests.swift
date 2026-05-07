import Foundation
import Testing
@testable import Neuroline

struct LocalVectorSearchServiceTests {
    @Test
    func queryReturnsHighestScoreFirst() async throws {
        let service = LocalVectorSearchService(
            embeddingService: FakeEmbeddingService(),
            embeddingRepository: FakeEmbeddingRepository(embeddings: [
                ThoughtEmbedding(thoughtId: "a", vector: [1, 0], model: "placeholder-hash-embedding-v1", dimensions: 2, createdAt: Date()),
                ThoughtEmbedding(thoughtId: "b", vector: [0.8, 0.2], model: "placeholder-hash-embedding-v1", dimensions: 2, createdAt: Date())
            ]),
            thoughtRepository: FakeThoughtRepository(thoughts: [
                Thought(id: "a", content: "Walk in morning", source: .text, type: .thought, summary: nil, tags: ["thought"], createdAt: Date(), updatedAt: Date()),
                Thought(id: "b", content: "Call mom", source: .text, type: .reminder, summary: nil, tags: ["reminder"], createdAt: Date(), updatedAt: Date())
            ])
        )

        let results = try await service.searchSimilar(query: "walk", limit: 2, minimumScore: 0)
        #expect(results.count == 2)
        #expect(results.first?.thought.id == "a")
    }

    @Test
    func emptyQueryReturnsNoResults() async throws {
        let service = LocalVectorSearchService(
            embeddingService: FakeEmbeddingService(),
            embeddingRepository: FakeEmbeddingRepository(embeddings: []),
            thoughtRepository: FakeThoughtRepository(thoughts: [])
        )
        let results = try await service.searchSimilar(query: "   ", limit: 5, minimumScore: 0)
        #expect(results.isEmpty)
    }

    @Test
    func missingEmbeddingsReturnsNoResults() async throws {
        let service = LocalVectorSearchService(
            embeddingService: FakeEmbeddingService(),
            embeddingRepository: FakeEmbeddingRepository(embeddings: []),
            thoughtRepository: FakeThoughtRepository(thoughts: [])
        )
        let results = try await service.searchSimilar(query: "walk", limit: 5, minimumScore: 0.1)
        #expect(results.isEmpty)
    }

    @Test
    func similarToThoughtExcludesSourceThought() async throws {
        let service = LocalVectorSearchService(
            embeddingService: FakeEmbeddingService(),
            embeddingRepository: FakeEmbeddingRepository(embeddings: [
                ThoughtEmbedding(thoughtId: "source", vector: [1, 0], model: "placeholder-hash-embedding-v1", dimensions: 2, createdAt: Date()),
                ThoughtEmbedding(thoughtId: "other", vector: [0.9, 0.1], model: "placeholder-hash-embedding-v1", dimensions: 2, createdAt: Date())
            ]),
            thoughtRepository: FakeThoughtRepository(thoughts: [
                Thought(id: "source", content: "Source", source: .text, type: .thought, summary: nil, tags: ["thought"], createdAt: Date(), updatedAt: Date()),
                Thought(id: "other", content: "Other", source: .text, type: .thought, summary: nil, tags: ["thought"], createdAt: Date(), updatedAt: Date())
            ])
        )

        let results = try await service.searchSimilarToThought(thoughtId: "source", limit: 5, minimumScore: 0)
        #expect(results.count == 1)
        #expect(results.first?.thought.id == "other")
    }
}

private actor FakeEmbeddingService: LocalEmbeddingService {
    let modelIdentifier = "placeholder-hash-embedding-v1"
    let dimensions = 2

    func prepare() async throws {}

    func embed(text: String) async throws -> [Float] {
        if text.lowercased().contains("walk") {
            return [1, 0]
        }
        return [0, 1]
    }
}

private struct FakeEmbeddingRepository: ThoughtEmbeddingRepository {
    let embeddings: [ThoughtEmbedding]

    func upsertEmbedding(_ embedding: ThoughtEmbedding) async throws {}

    func fetchEmbedding(thoughtId: String) async throws -> ThoughtEmbedding? {
        embeddings.first { $0.thoughtId == thoughtId }
    }

    func fetchAllEmbeddings(model: String?) async throws -> [ThoughtEmbedding] {
        if let model {
            return embeddings.filter { $0.model == model }
        }
        return embeddings
    }

    func fetchEmbeddings(thoughtIds: [String], model: String?) async throws -> [ThoughtEmbedding] {
        let idSet = Set(thoughtIds)
        let scoped = embeddings.filter { idSet.contains($0.thoughtId) }
        if let model {
            return scoped.filter { $0.model == model }
        }
        return scoped
    }

    func deleteEmbedding(thoughtId: String) async throws {}
}

private struct FakeThoughtRepository: ThoughtRepository {
    let thoughts: [Thought]

    func createThought(content: String, source: ThoughtSource, type: ThoughtType, tags: [String], summary: String?, voiceNote: VoiceNoteDraft?, attachment: ThoughtAttachmentDraft?) async throws -> Thought {
        throw NSError(domain: "not-implemented", code: 0)
    }

    func fetchThought(id: String) async throws -> Thought? {
        thoughts.first { $0.id == id }
    }

    func fetchThoughts(ids: [String]) async throws -> [Thought] {
        let map = Dictionary(uniqueKeysWithValues: thoughts.map { ($0.id, $0) })
        return ids.compactMap { map[$0] }
    }

    func countThoughts() async throws -> Int {
        thoughts.count
    }

    func fetchRecentThoughts(limit: Int) async throws -> [Thought] {
        Array(thoughts.prefix(limit))
    }

    func fetchThoughts(from startDate: Date, to endDate: Date) async throws -> [Thought] {
        thoughts
    }

    func searchThoughts(query: String, limit: Int) async throws -> [Thought] {
        thoughts
    }

    func fetchThoughtsByTag(_ tag: String, limit: Int) async throws -> [Thought] {
        thoughts
    }

    func fetchThoughtsByType(_ type: ThoughtType, limit: Int) async throws -> [Thought] {
        thoughts
    }

    func updateThought(id: String, content: String, type: ThoughtType, tags: [String]) async throws -> Thought {
        Thought(id: id, content: content, source: .text, type: type, summary: nil, tags: tags, createdAt: Date(), updatedAt: Date())
    }
    func updateThoughtType(id: String, type: ThoughtType) async throws {}
    func updateThoughtTags(id: String, tags: [String]) async throws {}
    func updateThoughtTypeAndTags(id: String, type: ThoughtType, tags: [String]) async throws {}
    func updateThoughtMemoryProcessingState(id: String, state: ThoughtMemoryProcessingState) async throws {}
    func fetchThoughtIdsPendingMemoryWork(limit: Int) async throws -> [String] { [] }
    func updateThought(_ thought: Thought) async throws {}
    func deleteThought(id: String) async throws {}
}
