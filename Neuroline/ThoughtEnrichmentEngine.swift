import Foundation

private final class ThoughtEnrichmentInflightTracker {
    static let shared = ThoughtEnrichmentInflightTracker()
    private let lock = NSLock()
    private var ids = Set<String>()

    func tryAcquire(_ id: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard !ids.contains(id) else { return false }
        ids.insert(id)
        return true
    }

    func release(_ id: String) {
        lock.lock()
        defer { lock.unlock() }
        ids.remove(id)
    }
}

final class ThoughtEnrichmentEngine {
    private let embeddingService: LocalEmbeddingService
    private let embeddingRepository: ThoughtEmbeddingRepository
    private let memoryLinkingEngine: MemoryLinkingEngine?
    private let thoughtRepository: ThoughtRepository?
    private let classificationService: ThoughtClassificationService
    private let taggingService: ThoughtTaggingService
    private var intentionDetectionService: IntentionDetectionService?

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

    func attachIntentionDetectionService(_ service: IntentionDetectionService) {
        intentionDetectionService = service
    }

    /// Enqueue full memory work off the caller’s actor; safe to call from `MainActor` views.
    func scheduleBackgroundMemoryProcessing(thoughtId: String) {
        #if DEBUG
        print("background memory processing queued thoughtId=\(thoughtId) main_thread=\(Thread.isMainThread)")
        #endif
        let engine = self
        Task.detached(priority: .utility) {
            await engine.performBackgroundMemoryWork(thoughtId: thoughtId)
        }
    }

    func performBackgroundMemoryWork(thoughtId: String) async {
        guard ThoughtEnrichmentInflightTracker.shared.tryAcquire(thoughtId) else {
            #if DEBUG
            print("background memory processing skipped duplicate in-flight thoughtId=\(thoughtId) main_thread=\(Thread.isMainThread)")
            #endif
            return
        }
        defer {
            ThoughtEnrichmentInflightTracker.shared.release(thoughtId)
            #if DEBUG
            print("background processing completed thoughtId=\(thoughtId) main_thread=\(Thread.isMainThread)")
            #endif
        }

        guard let thoughtRepository else { return }
        guard let thought = try? await thoughtRepository.fetchThought(id: thoughtId) else { return }

        #if DEBUG
        print("background memory pipeline using thought snapshot id=\(thoughtId) main_thread=\(Thread.isMainThread)")
        #endif

        await runFullEnrichment(
            thought: thought,
            preserveUserMetadata: false,
            updateProcessingStateOnOutcome: true,
            notifyCaptureFlow: true
        )
    }

    // Embeddings are generated locally and stored in local SQLite only.
    // No thought content is sent to any server.
    func enrichThought(_ thought: Thought, preserveUserMetadata: Bool = false) async {
        guard ThoughtEnrichmentInflightTracker.shared.tryAcquire(thought.id) else {
            #if DEBUG
            print("enrichment skipped duplicate in-flight id=\(thought.id) main_thread=\(Thread.isMainThread)")
            #endif
            return
        }
        defer { ThoughtEnrichmentInflightTracker.shared.release(thought.id) }

        await runFullEnrichment(
            thought: thought,
            preserveUserMetadata: preserveUserMetadata,
            updateProcessingStateOnOutcome: true,
            notifyCaptureFlow: false
        )
    }

    private func runFullEnrichment(
        thought: Thought,
        preserveUserMetadata: Bool,
        updateProcessingStateOnOutcome: Bool,
        notifyCaptureFlow: Bool
    ) async {
        let content = thought.content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !content.isEmpty else { return }

        var enrichedThought = thought

        if let thoughtRepository, !preserveUserMetadata {
            var targetType = thought.type
            var targetTags = thought.tags

            do {
                let classification = try await classificationService.classify(content: content)
                #if DEBUG
                print("🧠 Classification: \(classification.type.rawValue) engine=\(classification.engine.rawValue) confidence=\(String(format: "%.2f", classification.confidence)) reason=\(classification.reason ?? "n/a") main_thread=\(Thread.isMainThread)")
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
                print("🏷️ Tags: \(targetTags.joined(separator: ", ")) engine=\(tagging.engine.rawValue) confidence=\(String(format: "%.2f", tagging.confidence)) main_thread=\(Thread.isMainThread)")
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
                    updatedAt: Date(),
                    memoryProcessingState: enrichedThought.memoryProcessingState,
                    attachmentLocalRelativePath: enrichedThought.attachmentLocalRelativePath,
                    attachmentKind: enrichedThought.attachmentKind
                )
                #if DEBUG
                print("✅ Thought tags updated id=\(thought.id) tags=\(targetTags.joined(separator: ",")) main_thread=\(Thread.isMainThread)")
                #endif
                NotificationCenter.default.post(
                    name: .thoughtsDidChange,
                    object: nil,
                    userInfo: [ThoughtListReloadNotificationKey.lightweight: true]
                )
            } catch {
                #if DEBUG
                print("🧠 Thought metadata update skipped for id=\(thought.id), error=\(error.localizedDescription)")
                #endif
            }
        }

        if let intentionDetectionService {
            await intentionDetectionService.detectFromNewMemory(enrichedThought)
        }

        do {
            #if DEBUG
            print("embedding started thoughtId=\(enrichedThought.id) main_thread=\(Thread.isMainThread)")
            #endif

            let embedding = try await generateEmbedding(for: enrichedThought)
            try await embeddingRepository.upsertEmbedding(embedding)

            #if DEBUG
            print("embedding completed thoughtId=\(enrichedThought.id) main_thread=\(Thread.isMainThread)")
            print("linked-memory search started thoughtId=\(enrichedThought.id) main_thread=\(Thread.isMainThread)")
            #endif

            await memoryLinkingEngine?.linkSimilarMemories(for: enrichedThought)

            #if DEBUG
            print("linked-memory search completed thoughtId=\(enrichedThought.id) main_thread=\(Thread.isMainThread)")
            print("Thought enrichment succeeded for id=\(enrichedThought.id), dimensions=\(embedding.dimensions)")
            #endif

            if updateProcessingStateOnOutcome {
                try? await thoughtRepository?.updateThoughtMemoryProcessingState(id: enrichedThought.id, state: .complete)
            }
            NotificationCenter.default.post(
                name: .thoughtsDidChange,
                object: nil,
                userInfo: [ThoughtListReloadNotificationKey.lightweight: true]
            )
            if notifyCaptureFlow {
                NotificationCenter.default.post(
                    name: .thoughtMemoryProcessingFinished,
                    object: nil,
                    userInfo: [ThoughtMemoryProcessingNotificationKey.thoughtId: enrichedThought.id, ThoughtMemoryProcessingNotificationKey.success: true]
                )
            }
        } catch {
            #if DEBUG
            print("Thought enrichment failed for id=\(enrichedThought.id), error=\(error.localizedDescription) main_thread=\(Thread.isMainThread)")
            #endif
            if updateProcessingStateOnOutcome {
                try? await thoughtRepository?.updateThoughtMemoryProcessingState(id: enrichedThought.id, state: .failed)
            }
            if notifyCaptureFlow {
                NotificationCenter.default.post(
                    name: .thoughtMemoryProcessingFinished,
                    object: nil,
                    userInfo: [ThoughtMemoryProcessingNotificationKey.thoughtId: enrichedThought.id, ThoughtMemoryProcessingNotificationKey.success: false]
                )
            }
        }
    }

    func generateEmbedding(for thought: Thought) async throws -> ThoughtEmbedding {
        let trimmed = thought.content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw LocalEmbeddingError.emptyInput
        }

        try await embeddingService.prepare()
        let vector = try await embeddingService.embed(text: trimmed)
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
