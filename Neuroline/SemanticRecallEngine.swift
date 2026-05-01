import Foundation

enum RecallMatchQuality {
    case strong
    case possible
    case none
}

struct SemanticRecallResult {
    let query: String
    let answer: String
    let answerEngine: LocalIntelligenceEngine
    let memories: [VectorSearchResult]
    let possibleMemories: [VectorSearchResult]
    let matchQuality: RecallMatchQuality
}

/// Optional hooks so Recall can log embedding / index health (DEBUG only). Does not alter search behavior.
struct RecallPipelineTelemetryContext {
    let embeddingService: LocalEmbeddingService
    let embeddingRepository: ThoughtEmbeddingRepository
}

protocol SemanticRecallEngineProtocol: Sendable {
    func recall(query: String, limit: Int) async throws -> SemanticRecallResult
}

final class SemanticRecallEngine: SemanticRecallEngineProtocol, @unchecked Sendable {
    private let vectorSearchService: VectorSearchService
    private let groundedAnswerService: GroundedRecallAnswerService
    private let queryExpansionService: QueryExpansionService
    private let telemetry: RecallPipelineTelemetryContext?

    init(
        vectorSearchService: VectorSearchService,
        groundedAnswerService: GroundedRecallAnswerService,
        queryExpansionService: QueryExpansionService,
        telemetry: RecallPipelineTelemetryContext? = nil
    ) {
        self.vectorSearchService = vectorSearchService
        self.groundedAnswerService = groundedAnswerService
        self.queryExpansionService = queryExpansionService
        self.telemetry = telemetry
    }

    func recall(query: String, limit: Int = 5) async throws -> SemanticRecallResult {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            #if DEBUG
            RecallPipelineDebugLogging.logRecallLinkedMemoriesRendered(strongCount: 0, possibleCount: 0)
            #endif
            return SemanticRecallResult(
                query: "",
                answer: "I couldn’t find enough related memories yet.",
                answerEngine: .ruleBased,
                memories: [],
                possibleMemories: [],
                matchQuality: .none
            )
        }

        let expansion: QueryExpansionResult
        do {
            expansion = try await queryExpansionService.expand(query: trimmed)
        } catch {
            expansion = QueryExpansionResult(
                originalQuery: trimmed,
                expandedQuery: trimmed,
                relatedTerms: [],
                engine: .ruleBased
            )
        }

        #if DEBUG
        RecallPipelineDebugLogging.logRecallQuery(
            original: expansion.originalQuery,
            expanded: expansion.expandedQuery,
            expansionEngine: expansion.engine.rawValue
        )
        await logRecallEmbeddingTelemetryIfNeeded()
        #endif

        let strongInitial = try await vectorSearchService.searchSimilar(
            query: expansion.expandedQuery,
            limit: limit,
            minimumScore: 0.60
        )

        var relaxedInitial: [VectorSearchResult] = []
        var possibleCandidates: [VectorSearchResult] = []
        if strongInitial.count < 2 {
            relaxedInitial = try await vectorSearchService.searchSimilar(
                query: expansion.expandedQuery,
                limit: max(limit, 8),
                minimumScore: 0.50
            )
            possibleCandidates = relaxedInitial.filter { $0.score < 0.60 }
        }

        let strongFiltered = strongInitial.filter { !isLowValueRecallCandidate($0.thought, score: $0.score) }
        let possibleFiltered = possibleCandidates.filter { !isLowValueRecallCandidate($0.thought, score: $0.score) }

        #if DEBUG
        let mergedForScores = strongInitial + possibleCandidates
        let scoreSample = mergedForScores.prefix(10).map(\.score)
        RecallPipelineDebugLogging.logRecallVectorOutcome(
            vectorResultsRawCount: strongInitial.count,
            topScores: scoreSample,
            filteredStrongCount: strongFiltered.count,
            filteredPossibleCount: possibleFiltered.count
        )
        if !relaxedInitial.isEmpty, strongInitial.count < 2 {
            print("[Recall] Recall vector results count (relaxed query pass): \(relaxedInitial.count)")
        }
        #endif

        let (dedupedStrong, strongDupRemoved) = RecallEvidenceProcessor.dedupeVectorResults(strongFiltered)
        #if DEBUG
        RecallPipelineDebugLogging.logRecallDedupPhase(rawCount: strongFiltered.count, duplicatesRemoved: strongDupRemoved)
        RecallPipelineDebugLogging.logRecallDedupCardsRemoved(count: strongDupRemoved)
        #endif

        let rankedStrong = RecallEvidenceProcessor.prioritizeForRecall(
            query: expansion.originalQuery,
            results: dedupedStrong
        )
        let evidenceStrong = Array(rankedStrong.prefix(5))

        if !evidenceStrong.isEmpty {
            let memorySlice = evidenceStrong
            #if DEBUG
            logRecallRetrievedMemories(memorySlice)
            RecallPipelineDebugLogging.logRecallEvidencePassedToGeneration(
                count: memorySlice.count,
                previews: memorySlice.map { ReflectionPipelineDebugLogging.safePreview($0.thought.content, maxLength: 40) }
            )
            #endif
            let grounded: GroundedRecallAnswer
            do {
                grounded = try await groundedAnswerService.generateAnswer(
                    query: expansion.originalQuery,
                    memories: memorySlice
                )
            } catch {
                #if DEBUG
                print("[Recall] Recall orchestration error (strong path): \(error.localizedDescription)")
                #endif
                grounded = groundedAnswerService.evidenceBackedAnswer(
                    query: expansion.originalQuery,
                    memories: memorySlice,
                    fallbackReason: "orchestration_error"
                )
            }
            #if DEBUG
            RecallPipelineDebugLogging.logRecallLinkedMemoriesRendered(
                strongCount: memorySlice.count,
                possibleCount: 0
            )
            #endif
            return SemanticRecallResult(
                query: expansion.originalQuery,
                answer: grounded.answer,
                answerEngine: grounded.engine,
                memories: memorySlice,
                possibleMemories: [],
                matchQuality: .strong
            )
        }

        let (dedupedPossible, possibleDupRemoved) = RecallEvidenceProcessor.dedupeVectorResults(possibleFiltered)
        #if DEBUG
        RecallPipelineDebugLogging.logRecallDedupPhase(rawCount: possibleFiltered.count, duplicatesRemoved: possibleDupRemoved)
        RecallPipelineDebugLogging.logRecallDedupCardsRemoved(count: possibleDupRemoved)
        #endif

        let rankedPossible = RecallEvidenceProcessor.prioritizeForRecall(
            query: expansion.originalQuery,
            results: dedupedPossible
        )
        let possibleDisplay = Array(rankedPossible.prefix(5))

        if !possibleDisplay.isEmpty {
            let cand = possibleDisplay
            #if DEBUG
            logRecallRetrievedMemories(cand)
            RecallPipelineDebugLogging.logRecallEvidencePassedToGeneration(
                count: cand.count,
                previews: cand.map { ReflectionPipelineDebugLogging.safePreview($0.thought.content, maxLength: 40) }
            )
            #endif
            let grounded: GroundedRecallAnswer
            do {
                grounded = try await groundedAnswerService.generateAnswer(
                    query: expansion.originalQuery,
                    memories: cand
                )
            } catch {
                #if DEBUG
                print("[Recall] Recall orchestration error (possible path): \(error.localizedDescription)")
                #endif
                grounded = groundedAnswerService.evidenceBackedAnswer(
                    query: expansion.originalQuery,
                    memories: cand,
                    fallbackReason: "orchestration_error_possible"
                )
            }
            #if DEBUG
            RecallPipelineDebugLogging.logRecallLinkedMemoriesRendered(
                strongCount: 0,
                possibleCount: cand.count
            )
            #endif
            return SemanticRecallResult(
                query: expansion.originalQuery,
                answer: grounded.answer,
                answerEngine: grounded.engine,
                memories: [],
                possibleMemories: possibleDisplay,
                matchQuality: .possible
            )
        }

        #if DEBUG
        RecallPipelineDebugLogging.logRecallRetrieval(retrievedMemoryCount: 0, memoryIds: [], previews40: [])
        RecallPipelineDebugLogging.logRecallLinkedMemoriesRendered(strongCount: 0, possibleCount: 0)
        #endif
        return SemanticRecallResult(
            query: expansion.originalQuery,
            answer: "I couldn’t find enough related memories yet.",
            answerEngine: .ruleBased,
            memories: [],
            possibleMemories: [],
            matchQuality: .none
        )
    }

    #if DEBUG
    private func logRecallEmbeddingTelemetryIfNeeded() async {
        guard let t = telemetry else {
            print("[Recall] Recall embedding engine: unavailable (telemetry not configured)")
            print("[Recall] Recall embedding dimensions: 0")
            print("[Recall] Recall stored embeddings count: 0")
            print("[Recall] Recall vector search used: false")
            return
        }
        do {
            try await t.embeddingService.prepare()
        } catch {
            print("[Recall] Recall embedding prepare failed: \(error.localizedDescription)")
        }
        let label = ReflectionPipelineDebugLogging.embeddingEngineLabel(forStoredModel: t.embeddingService.modelIdentifier)
        var count = (try? await t.embeddingRepository.fetchAllEmbeddings(model: t.embeddingService.modelIdentifier))?.count ?? 0
        if count == 0 {
            count = (try? await t.embeddingRepository.fetchAllEmbeddings(model: nil))?.count ?? 0
        }
        let dims = t.embeddingService.dimensions
        RecallPipelineDebugLogging.logRecallEmbeddingTelemetry(
            embeddingEngine: label,
            dimensions: dims,
            storedEmbeddingsCount: count,
            vectorSearchUsed: count > 0
        )
    }

    private func logRecallRetrievedMemories(_ memories: [VectorSearchResult]) {
        let ids = memories.map { $0.thought.id }
        let previews = memories.map { ReflectionPipelineDebugLogging.safePreview($0.thought.content, maxLength: 40) }
        RecallPipelineDebugLogging.logRecallRetrieval(
            retrievedMemoryCount: memories.count,
            memoryIds: ids,
            previews40: previews
        )
    }
    #endif

    private func isLowValueRecallCandidate(_ thought: Thought, score: Float) -> Bool {
        let text = thought.content.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        let words = text.split { !$0.isLetter && !$0.isNumber }
        if words.count < 4, score < 0.70 { return true }
        let greetings = ["hey", "hello", "how is it going", "how's it going", "hi"]
        if greetings.contains(where: { text.contains($0) }), score < 0.75 { return true }
        return false
    }
}
