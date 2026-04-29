import Foundation

protocol EmbeddingBackfillServiceProtocol {
    func countMissingEmbeddingsForCurrentModel() async throws -> Int
    func backfillMissingEmbeddings(limit: Int) async
}

actor EmbeddingBackfillService: EmbeddingBackfillServiceProtocol {
    private let thoughtRepository: ThoughtRepository
    private let embeddingRepository: ThoughtEmbeddingRepository
    private let embeddingService: LocalEmbeddingService

    init(
        thoughtRepository: ThoughtRepository,
        embeddingRepository: ThoughtEmbeddingRepository,
        embeddingService: LocalEmbeddingService
    ) {
        self.thoughtRepository = thoughtRepository
        self.embeddingRepository = embeddingRepository
        self.embeddingService = embeddingService
    }

    func countMissingEmbeddingsForCurrentModel() async throws -> Int {
        let thoughts = try await thoughtRepository.fetchRecentThoughts(limit: 250)
        var missing = 0

        for thought in thoughts {
            guard !thought.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { continue }
            let embedding = try await embeddingRepository.fetchEmbedding(thoughtId: thought.id)
            if embedding == nil || embedding?.model != embeddingService.modelIdentifier {
                missing += 1
            }
        }

        return missing
    }

    // Backfills in small local batches to avoid UI blocking and battery spikes.
    // Existing placeholder embeddings are overwritten when we write the current model.
    func backfillMissingEmbeddings(limit: Int) async {
        guard limit > 0 else { return }

        do {
            try await embeddingService.prepare()
            let thoughts = try await thoughtRepository.fetchRecentThoughts(limit: max(limit * 3, limit))

            var processed = 0
            for thought in thoughts {
                if processed >= limit { break }
                let content = thought.content.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !content.isEmpty else { continue }

                let existing = try await embeddingRepository.fetchEmbedding(thoughtId: thought.id)
                if existing?.model == embeddingService.modelIdentifier {
                    continue
                }

                let vector = try await embeddingService.embed(text: content)
                guard vector.count == embeddingService.dimensions else { continue }

                let embedding = ThoughtEmbedding(
                    thoughtId: thought.id,
                    vector: vector,
                    model: embeddingService.modelIdentifier,
                    dimensions: embeddingService.dimensions,
                    createdAt: Date()
                )
                try await embeddingRepository.upsertEmbedding(embedding)
                processed += 1
            }

            #if DEBUG
            print("🛠️ Embedding backfill complete: \(processed)")
            #endif
        } catch {
            #if DEBUG
            print("🛠️ Embedding backfill failed: \(error.localizedDescription)")
            #endif
        }
    }
}
