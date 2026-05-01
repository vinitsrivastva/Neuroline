import Foundation

#if DEBUG

/// DEBUG-only Recall pipeline instrumentation (never shown in the user UI).
enum RecallPipelineDebugLogging {
    static func logRecallQuery(
        original: String,
        expanded: String,
        expansionEngine: String
    ) {
        print("[Recall] Recall query original: \(ReflectionPipelineDebugLogging.safePreview(original, maxLength: 200))")
        print("[Recall] Recall query expanded: \(ReflectionPipelineDebugLogging.safePreview(expanded, maxLength: 200))")
        print("[Recall] Recall query expansion engine: \(expansionEngine)")
    }

    static func logRecallEmbeddingTelemetry(
        embeddingEngine: String,
        dimensions: Int,
        storedEmbeddingsCount: Int,
        vectorSearchUsed: Bool
    ) {
        print("[Recall] Recall embedding engine: \(embeddingEngine)")
        print("[Recall] Recall embedding dimensions: \(dimensions)")
        print("[Recall] Recall stored embeddings count: \(storedEmbeddingsCount)")
        print("[Recall] Recall vector search used: \(vectorSearchUsed)")
    }

    static func logRecallVectorOutcome(
        vectorResultsRawCount: Int,
        topScores: [Float],
        filteredStrongCount: Int,
        filteredPossibleCount: Int
    ) {
        let scoresFormatted = topScores.prefix(10).map { String(format: "%.3f", $0) }.joined(separator: ", ")
        print("[Recall] Recall vector results count: \(vectorResultsRawCount)")
        print("[Recall] Recall top similarity scores: [\(scoresFormatted)]")
        print("[Recall] Recall filtered strong count: \(filteredStrongCount)")
        print("[Recall] Recall filtered possible count: \(filteredPossibleCount)")
    }

    static func logRecallRetrieval(
        retrievedMemoryCount: Int,
        memoryIds: [String],
        previews40: [String]
    ) {
        print("[Recall] Recall retrieved memory count: \(retrievedMemoryCount)")
        print("[Recall] Recall retrieved memory IDs: \(memoryIds)")
        print("[Recall] Recall retrieved memory short previews: \(previews40)")
    }

    static func logRecallLinkedMemoriesRendered(strongCount: Int, possibleCount: Int) {
        print("[Recall] Recall linked memories rendered count: \(strongCount + possibleCount) (strong=\(strongCount), possible=\(possibleCount))")
    }

    static func logRecallDedupPhase(rawCount: Int, duplicatesRemoved: Int) {
        print("[Recall] Recall vector results before dedupe: \(rawCount)")
        print("[Recall] Recall duplicate memories removed: \(duplicatesRemoved)")
    }

    static func logRecallEvidencePassedToGeneration(count: Int, previews: [String]) {
        print("[Recall] Recall evidence memories passed to generation: \(count)")
        print("[Recall] Recall evidence previews: \(previews)")
    }

    static func logRecallDedupCardsRemoved(count: Int) {
        print("[Recall] Recall duplicate connected memories merged in UI payload: \(count)")
    }
}

#else

enum RecallPipelineDebugLogging {
    @inline(__always)
    static func logRecallQuery(original: String, expanded: String, expansionEngine: String) {}

    @inline(__always)
    static func logRecallEmbeddingTelemetry(
        embeddingEngine: String,
        dimensions: Int,
        storedEmbeddingsCount: Int,
        vectorSearchUsed: Bool
    ) {}

    @inline(__always)
    static func logRecallVectorOutcome(
        vectorResultsRawCount: Int,
        topScores: [Float],
        filteredStrongCount: Int,
        filteredPossibleCount: Int
    ) {}

    @inline(__always)
    static func logRecallRetrieval(retrievedMemoryCount: Int, memoryIds: [String], previews40: [String]) {}

    @inline(__always)
    static func logRecallLinkedMemoriesRendered(strongCount: Int, possibleCount: Int) {}

    @inline(__always)
    static func logRecallDedupPhase(rawCount: Int, duplicatesRemoved: Int) {}

    @inline(__always)
    static func logRecallEvidencePassedToGeneration(count: Int, previews: [String]) {}

    @inline(__always)
    static func logRecallDedupCardsRemoved(count: Int) {}
}

#endif
