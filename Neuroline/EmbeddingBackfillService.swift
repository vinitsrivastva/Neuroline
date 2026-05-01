import Foundation

protocol EmbeddingBackfillServiceProtocol {
    func countMissingEmbeddingsForCurrentModel() async throws -> Int
    func backfillMissingEmbeddings(limit: Int) async
    #if DEBUG
    func debugBackfillAndRebuildExistingThoughts(
        memoryLinkBackfillService: MemoryLinkBackfillService,
        thoughtScanLimit: Int
    ) async
    #endif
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
            let pendingHints = Set(try await thoughtRepository.fetchThoughtIdsPendingMemoryWork(limit: 250))
            let prioritized = thoughts.sorted { a, b in
                let aP = pendingHints.contains(a.id)
                let bP = pendingHints.contains(b.id)
                if aP != bP { return aP && !bP }
                return a.createdAt > b.createdAt
            }

            var processed = 0
            for thought in prioritized {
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

    #if DEBUG
    func debugBackfillAndRebuildExistingThoughts(
        memoryLinkBackfillService: MemoryLinkBackfillService,
        thoughtScanLimit: Int = 2_000
    ) async {
        let placeholderModel = "placeholder-hash-embedding-v1"
        do {
            let thoughts = try await thoughtRepository.fetchRecentThoughts(limit: max(1, thoughtScanLimit))
            var missingEmbeddings = 0
            var placeholderEmbeddings = 0
            var currentModelEmbeddings = 0
            var backfilledCount = 0

            try await embeddingService.prepare()

            for thought in thoughts {
                let content = thought.content.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !content.isEmpty else { continue }

                let existing = try await embeddingRepository.fetchEmbedding(thoughtId: thought.id)
                if existing == nil {
                    missingEmbeddings += 1
                } else if existing?.model == placeholderModel {
                    placeholderEmbeddings += 1
                } else if existing?.model == embeddingService.modelIdentifier {
                    currentModelEmbeddings += 1
                }

                if existing?.model != embeddingService.modelIdentifier {
                    let vector = try await embeddingService.embed(text: content)
                    guard vector.count == embeddingService.dimensions else { continue }
                    let replacement = ThoughtEmbedding(
                        thoughtId: thought.id,
                        vector: vector,
                        model: embeddingService.modelIdentifier,
                        dimensions: embeddingService.dimensions,
                        createdAt: Date()
                    )
                    try await embeddingRepository.upsertEmbedding(replacement)
                    backfilledCount += 1
                }
            }

            let linksRebuiltCount = await memoryLinkBackfillService.debugRebuildAllLinks(limit: max(1, thoughtScanLimit))
            print("🛠️ DEBUG total thoughts scanned: \(thoughts.count)")
            print("🛠️ DEBUG missing embeddings: \(missingEmbeddings)")
            print("🛠️ DEBUG placeholder embeddings: \(placeholderEmbeddings)")
            print("🛠️ DEBUG current BGE embeddings (\(embeddingService.modelIdentifier)): \(currentModelEmbeddings)")
            print("🛠️ DEBUG embedding backfilled count: \(backfilledCount)")
            print("🛠️ DEBUG links rebuilt count: \(linksRebuiltCount)")
        } catch {
            print("🛠️ DEBUG embedding backfill + link rebuild failed: \(error.localizedDescription)")
        }
    }
    #endif
}
