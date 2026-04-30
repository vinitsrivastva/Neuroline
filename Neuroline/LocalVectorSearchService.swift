import Foundation

final class LocalVectorSearchService: VectorSearchService {
    private let embeddingService: LocalEmbeddingService
    private let embeddingRepository: ThoughtEmbeddingRepository
    private let thoughtRepository: ThoughtRepository
    private let pipeline = LocalAIPipeline.shared

    init(
        embeddingService: LocalEmbeddingService,
        embeddingRepository: ThoughtEmbeddingRepository,
        thoughtRepository: ThoughtRepository
    ) {
        self.embeddingService = embeddingService
        self.embeddingRepository = embeddingRepository
        self.thoughtRepository = thoughtRepository
    }

    func searchSimilar(
        query: String,
        limit: Int,
        minimumScore: Float
    ) async throws -> [VectorSearchResult] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        try await embeddingService.prepare()
        let queryVector = try await embeddingService.embed(text: trimmed)

        var embeddings = try await embeddingRepository.fetchAllEmbeddings(model: embeddingService.modelIdentifier)
        if embeddings.isEmpty {
            embeddings = try await embeddingRepository.fetchAllEmbeddings(model: nil)
        }
        // Placeholder embeddings do not provide true semantic understanding.
        // Similar-meaning recall will improve after replacing PlaceholderEmbeddingService
        // with a real local embedding model.
        guard !embeddings.isEmpty else { return [] }

        let scored = try await pipeline.runVectorSearch {
            self.rank(embeddings: embeddings, sourceVector: queryVector, minimumScore: minimumScore, limit: limit, excludingThoughtId: nil)
        }
        #if DEBUG
        print("🔎 Vector search query: \(trimmed)")
        print("🧠 Embeddings count: \(embeddings.count)")
        print("✅ Vector results: \(scored.count)")
        print("🏁 Top score: \(scored.first?.score ?? 0)")
        #endif
        return try await hydrateResults(scored)
    }

    func searchSimilarToThought(
        thoughtId: String,
        limit: Int,
        minimumScore: Float
    ) async throws -> [VectorSearchResult] {
        guard let sourceEmbedding = try await embeddingRepository.fetchEmbedding(thoughtId: thoughtId) else {
            return []
        }

        let embeddings = try await embeddingRepository.fetchAllEmbeddings(model: sourceEmbedding.model)
        guard !embeddings.isEmpty else { return [] }

        let scored = try await pipeline.runVectorSearch {
            self.rank(
                embeddings: embeddings,
                sourceVector: sourceEmbedding.vector,
                minimumScore: minimumScore,
                limit: limit,
                excludingThoughtId: thoughtId
            )
        }
        return try await hydrateResults(scored)
    }

    private func rank(
        embeddings: [ThoughtEmbedding],
        sourceVector: [Float],
        minimumScore: Float,
        limit: Int,
        excludingThoughtId: String?
    ) -> [(thoughtId: String, score: Float)] {
        let scored = embeddings
            .filter { $0.vector.count == sourceVector.count }
            .filter { embedding in
                guard let excludingThoughtId else { return true }
                return embedding.thoughtId != excludingThoughtId
            }
            .map { embedding in
                (thoughtId: embedding.thoughtId, score: EmbeddingMath.cosineSimilarity(sourceVector, embedding.vector))
            }
            .filter { $0.score >= minimumScore }
            .sorted { $0.score > $1.score }

        return Array(scored.prefix(limit))
    }

    private func hydrateResults(_ scored: [(thoughtId: String, score: Float)]) async throws -> [VectorSearchResult] {
        guard !scored.isEmpty else { return [] }
        let orderedIds = scored.map(\.thoughtId)
        let thoughts = try await thoughtRepository.fetchThoughts(ids: orderedIds)
        let scoreById = Dictionary(uniqueKeysWithValues: scored.map { ($0.thoughtId, $0.score) })
        return thoughts.compactMap { thought in
            guard let score = scoreById[thought.id] else { return nil }
            return VectorSearchResult(thought: thought, score: score)
        }
    }
}
