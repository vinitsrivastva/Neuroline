import Foundation
import Testing
@testable import Neuroline

struct ThoughtEnrichmentEngineTests {
    @Test
    func generatesEmbeddingWithAnyEmbeddingService() async throws {
        let engine = ThoughtEnrichmentEngine(
            embeddingService: FakeLocalEmbeddingService(),
            embeddingRepository: NoopEmbeddingRepository()
        )
        let thought = Thought(
            id: UUID().uuidString,
            content: "I felt clear after a morning walk.",
            source: .text,
            type: .reflection,
            summary: nil,
            tags: ["reflection"],
            createdAt: Date(),
            updatedAt: Date()
        )

        let embedding = try await engine.generateEmbedding(for: thought)
        #expect(embedding.vector.count == 4)
        #expect(embedding.model == "fake-embedding-service")
        #expect(embedding.dimensions == 4)
    }
}

private actor FakeLocalEmbeddingService: LocalEmbeddingService {
    let modelIdentifier = "fake-embedding-service"
    let dimensions = 4
    func prepare() async throws {}
    func embed(text: String) async throws -> [Float] { [1, 0, 0, 0] }
}

private struct NoopEmbeddingRepository: ThoughtEmbeddingRepository {
    func upsertEmbedding(_ embedding: ThoughtEmbedding) async throws {}
    func fetchEmbedding(thoughtId: String) async throws -> ThoughtEmbedding? { nil }
    func fetchAllEmbeddings(model: String?) async throws -> [ThoughtEmbedding] { [] }
    func fetchEmbeddings(thoughtIds: [String], model: String?) async throws -> [ThoughtEmbedding] { [] }
    func deleteEmbedding(thoughtId: String) async throws {}
}
