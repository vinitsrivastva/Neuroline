import Foundation

final class IntentionDetectionService {
    private let thoughtRepository: ThoughtRepository
    private let memoryLinkRepository: MemoryLinkRepository
    private let intentionRepository: IntentionRepository
    private let thoughtEnrichmentEngine: ThoughtEnrichmentEngine
    private let primaryProvider: IntentionDetectionProvider
    private let fallbackProvider: IntentionDetectionProvider

    init(
        thoughtRepository: ThoughtRepository,
        memoryLinkRepository: MemoryLinkRepository,
        intentionRepository: IntentionRepository,
        thoughtEnrichmentEngine: ThoughtEnrichmentEngine,
        primaryProvider: IntentionDetectionProvider = AppleFoundationIntentionDetectionProvider(),
        fallbackProvider: IntentionDetectionProvider = TemplateIntentionDetectionProvider()
    ) {
        self.thoughtRepository = thoughtRepository
        self.memoryLinkRepository = memoryLinkRepository
        self.intentionRepository = intentionRepository
        self.thoughtEnrichmentEngine = thoughtEnrichmentEngine
        self.primaryProvider = primaryProvider
        self.fallbackProvider = fallbackProvider
    }

    func detectFromNewMemory(_ thought: Thought) async {
        let content = thought.content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard content.count >= IntentionDetectionValidation.minTextLength else { return }
        guard thought.type != .reflection else { return }

        do {
            if try await intentionRepository.fetchIntention(forMemoryId: thought.id) != nil {
                return
            }
        } catch {
            #if DEBUG
            print("[Intention] existing_lookup_failed thoughtId=\(thought.id) error=\(error)")
            #endif
            return
        }

        let input = IntentionDetectionInput(memoryText: content, capturedAt: thought.createdAt)
        guard let result = await detectIntention(from: input) else { return }

        let intention = DetectedIntention(
            originalMemoryId: thought.id,
            intentionText: result.intentionText,
            createdAt: thought.createdAt,
            suggestedFollowUpDate: result.suggestedFollowUpDate,
            status: .open
        )

        do {
            try await intentionRepository.saveIntention(intention)
            if thought.type != .intention {
                try? await thoughtRepository.updateThoughtType(id: thought.id, type: .intention)
            }
            #if DEBUG
            print("[Intention] detected thoughtId=\(thought.id) text=\(result.intentionText)")
            #endif
            NotificationCenter.default.post(
                name: .thoughtsDidChange,
                object: nil,
                userInfo: [ThoughtListReloadNotificationKey.lightweight: true]
            )
        } catch {
            #if DEBUG
            print("[Intention] save_failed thoughtId=\(thought.id) error=\(error)")
            #endif
        }
    }

    func fetchOpenIntentions() async throws -> [DetectedIntention] {
        try await intentionRepository.fetchIntentions(status: .open)
    }

    func markCompleted(id: String) async throws {
        try await intentionRepository.updateStatus(id: id, status: .completed)
    }

    func markDismissed(id: String) async throws {
        try await intentionRepository.updateStatus(id: id, status: .dismissed)
    }

    func followUpPrompt(for intention: DetectedIntention) -> String {
        IntentionFollowUpPrompt.message(for: intention)
    }

    func saveReflection(
        intention: DetectedIntention,
        answerText: String
    ) async throws -> Thought {
        let trimmed = answerText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw IntentionDetectionError.emptyReflection
        }

        let prompt = followUpPrompt(for: intention)
        let content = """
        \(prompt)

        \(trimmed)
        """

        let savedThought = try await thoughtRepository.createThought(
            content: content,
            source: .text,
            type: .reflection,
            tags: ["intention", "follow-through"],
            summary: intention.intentionText,
            voiceNote: nil,
            attachment: nil
        )

        let link = MemoryLink(
            id: UUID().uuidString,
            sourceThoughtId: savedThought.id,
            targetThoughtId: intention.originalMemoryId,
            reason: "intention follow-through",
            confidence: 0.9,
            createdAt: Date()
        )
        try await memoryLinkRepository.createLinks([link])
        thoughtEnrichmentEngine.scheduleBackgroundMemoryProcessing(thoughtId: savedThought.id)

        return savedThought
    }

    private func detectIntention(from input: IntentionDetectionInput) async -> IntentionDetectionResult? {
        do {
            if let detected = try await primaryProvider.detectIntention(from: input) {
                #if DEBUG
                print("[Intention] provider=\(primaryProvider.providerName) detected=\(detected.intentionText)")
                #endif
                return detected
            }
        } catch {
            #if DEBUG
            print("[Intention] primary_failed=\(error) falling_back=template")
            #endif
        }

        do {
            if let detected = try await fallbackProvider.detectIntention(from: input) {
                #if DEBUG
                print("[Intention] provider=\(fallbackProvider.providerName) detected=\(detected.intentionText)")
                #endif
                return detected
            }
        } catch {
            #if DEBUG
            print("[Intention] fallback_failed=\(error)")
            #endif
        }

        return nil
    }
}

enum IntentionDetectionError: LocalizedError {
    case emptyReflection

    var errorDescription: String? {
        switch self {
        case .emptyReflection:
            return "Write a short reflection before saving."
        }
    }
}
