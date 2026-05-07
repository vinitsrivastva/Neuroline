import Foundation

/// Shown as a separate, non-insight card — not persisted as `MemoryInsight`, not counted in reflection dedupe.
struct ReflectionPendingMemoryDisplay: Equatable, Sendable {
    let title: String
    let summary: String
    let prompt: String
    /// Evidence used for the failed generation attempt (debug / future use; not shown as “based on N thoughts” completed copy).
    let evidenceThoughtIds: [String]
}

struct ReflectionInsightsGenerationOutcome: Sendable {
    let insights: [MemoryInsight]
    let pendingMemoryBuild: ReflectionPendingMemoryDisplay?
}

/// Thrown when only the local generative model may produce user-visible reflection copy and it did not yield an acceptable result.
struct ReflectionModelPathFailedError: Error {
    let evidenceThoughtIds: [String]
}
