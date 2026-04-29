import Foundation

final class ThoughtEnrichmentEngine {
    private let embeddingService: LocalEmbeddingService
    private let embeddingRepository: ThoughtEmbeddingRepository
    private let memoryLinkingEngine: MemoryLinkingEngine?
    private let thoughtRepository: ThoughtRepository?
    private let classificationService: ThoughtClassificationService
    private let taggingService: ThoughtTaggingService

    init(
        embeddingService: LocalEmbeddingService,
        embeddingRepository: ThoughtEmbeddingRepository,
        memoryLinkingEngine: MemoryLinkingEngine? = nil,
        thoughtRepository: ThoughtRepository? = nil,
        classificationService: ThoughtClassificationService = RuleBasedThoughtClassificationService(),
        taggingService: ThoughtTaggingService = RuleBasedThoughtTaggingService()
    ) {
        self.embeddingService = embeddingService
        self.embeddingRepository = embeddingRepository
        self.memoryLinkingEngine = memoryLinkingEngine
        self.thoughtRepository = thoughtRepository
        self.classificationService = classificationService
        self.taggingService = taggingService
    }

    // Embeddings are generated locally and stored in local SQLite only.
    // No thought content is sent to any server.
    func enrichThought(_ thought: Thought, preserveUserMetadata: Bool = false) async {
        let content = thought.content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !content.isEmpty else { return }

        var enrichedThought = thought

        if let thoughtRepository, !preserveUserMetadata {
            var targetType = thought.type
            var targetTags = thought.tags

            do {
                let classification = try await classificationService.classify(content: content)
                #if DEBUG
                print("🧠 Classification: \(classification.type.rawValue) engine=\(classification.engine.rawValue) confidence=\(String(format: "%.2f", classification.confidence)) reason=\(classification.reason ?? "n/a")")
                #endif

                if classification.confidence >= 0.60 {
                    targetType = classification.type
                }
            } catch {
                #if DEBUG
                print("🧠 Classification/update fallback for id=\(thought.id), error=\(error.localizedDescription)")
                #endif
            }

            do {
                let tagging = try await taggingService.generateTags(content: content, type: targetType)
                if !tagging.tags.isEmpty {
                    targetTags = tagging.tags
                }
                #if DEBUG
                print("🏷️ Tags: \(targetTags.joined(separator: ", ")) engine=\(tagging.engine.rawValue) confidence=\(String(format: "%.2f", tagging.confidence))")
                #endif
            } catch {
                #if DEBUG
                print("🏷️ Tagging fallback for id=\(thought.id), error=\(error.localizedDescription)")
                #endif
            }

            do {
                try await thoughtRepository.updateThoughtTypeAndTags(id: thought.id, type: targetType, tags: targetTags)
                enrichedThought = Thought(
                    id: enrichedThought.id,
                    content: enrichedThought.content,
                    source: enrichedThought.source,
                    type: targetType,
                    summary: enrichedThought.summary,
                    tags: targetTags,
                    createdAt: enrichedThought.createdAt,
                    updatedAt: Date()
                )
                #if DEBUG
                print("✅ Thought tags updated id=\(thought.id) tags=\(targetTags.joined(separator: ","))")
                #endif
                NotificationCenter.default.post(name: .thoughtsDidChange, object: nil)
            } catch {
                #if DEBUG
                print("🧠 Thought metadata update skipped for id=\(thought.id), error=\(error.localizedDescription)")
                #endif
            }
        }

        do {
            #if DEBUG
            print("🧠 Starting enrichment for thought id: \(thought.id)")
            if preserveUserMetadata {
                print("🧠 Enrichment preserving user metadata for id: \(thought.id)")
            }
            #endif
            let embedding = try await generateEmbedding(for: enrichedThought)
            try await embeddingRepository.upsertEmbedding(embedding)
            #if DEBUG
            print("📐 Embedding generated for thought id: \(thought.id)")
            #endif
            await memoryLinkingEngine?.linkSimilarMemories(for: enrichedThought)
            #if DEBUG
            print("🔗 Memory links created for thought id: \(thought.id)")
            #endif
            #if DEBUG
            print("✅ Saved embedding for thought id: \(thought.id)")
            print("Thought enrichment succeeded for id=\(thought.id), model=\(embedding.model), dimensions=\(embedding.dimensions)")
            #endif
        } catch {
            #if DEBUG
            print("Thought enrichment skipped for id=\(thought.id), error=\(error.localizedDescription)")
            #endif
        }
    }

    func generateEmbedding(for thought: Thought) async throws -> ThoughtEmbedding {
        let content = thought.content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !content.isEmpty else {
            throw LocalEmbeddingError.emptyInput
        }

        try await embeddingService.prepare()
        #if DEBUG
        print("🧠 Running llama embedding")
        #endif
        let vector = try await embeddingService.embed(text: content)
        guard vector.count == embeddingService.dimensions else {
            throw LocalEmbeddingError.invalidDimensions
        }

        return ThoughtEmbedding(
            thoughtId: thought.id,
            vector: vector,
            model: embeddingService.modelIdentifier,
            dimensions: embeddingService.dimensions,
            createdAt: Date()
        )
    }
}
