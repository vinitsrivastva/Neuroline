import Foundation
#if canImport(CryptoKit)
import CryptoKit
#endif

enum ReflectionRefreshMode: String, Codable {
    case normal
    case forceRegenerate
    case afterNewThought
    case debug
}

struct ReflectionCacheKey: Hashable, Codable {
    let providerName: String
    let promptVersion: String
    let modelVersion: String
    let timeWindow: String
    let insightType: String
    let dominantTheme: String
    let evidenceIDs: [String]
    let evidenceContentHashes: [String]
}

struct CachedReflectionCard: Codable {
    let cacheKey: String
    let card: ModelReflectionOutput
    let generatedAt: Date
    let evidenceThoughtIDs: [String]
    let providerName: String
    let promptVersion: String
    let modelVersion: String
}

typealias ReflectionInsightType = MemoryInsightType

struct ReflectionEvidence {
    let insightType: MemoryInsightType
    let draftTitle: String
    let draftSummary: String
    let thoughts: [Thought]
    let dominantTheme: String?
}

enum ReflectionCacheKeyFactory {
    static func makeReflectionCacheKey(
        providerName: String,
        promptVersion: String,
        modelVersion: String,
        timeWindow: String,
        insightType: ReflectionInsightType,
        evidence: ReflectionEvidence
    ) -> String {
        let sortedThoughts = evidence.thoughts.sorted { lhs, rhs in
            if lhs.id != rhs.id { return lhs.id < rhs.id }
            if lhs.updatedAt != rhs.updatedAt { return lhs.updatedAt < rhs.updatedAt }
            return lhs.createdAt < rhs.createdAt
        }
        let key = ReflectionCacheKey(
            providerName: providerName,
            promptVersion: promptVersion,
            modelVersion: modelVersion,
            timeWindow: timeWindow,
            insightType: insightType.rawValue,
            dominantTheme: evidence.dominantTheme ?? "unknown",
            evidenceIDs: sortedThoughts.map(\.id),
            evidenceContentHashes: sortedThoughts.map(contentHash)
        )
        return stableHash(of: key)
    }

    static func thoughtsRevision(_ thoughts: [Thought]) -> String {
        let parts = thoughts
            .sorted { $0.id < $1.id }
            .map { thought in
                let tags = thought.tags.map { $0.lowercased() }.sorted().joined(separator: ",")
                return "\(thought.id)|\(contentHash(thought))|\(thought.createdAt.timeIntervalSince1970)|\(thought.updatedAt.timeIntervalSince1970)|\(tags)"
            }
            .joined(separator: "||")
        return stableHash(of: parts)
    }

    static func contentHash(_ thought: Thought) -> String {
        let normalized = thought.content.trimmingCharacters(in: .whitespacesAndNewlines)
        return stableHash(of: normalized)
    }

    private static func stableHash<T: Encodable>(of value: T) -> String {
        guard let data = try? JSONEncoder().encode(value) else { return "hash_encode_failed" }
        return stableHash(ofData: data)
    }

    private static func stableHash(of value: String) -> String {
        stableHash(ofData: Data(value.utf8))
    }

    private static func stableHash(ofData data: Data) -> String {
        #if canImport(CryptoKit)
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
        #else
        return data.base64EncodedString()
        #endif
    }
}

final class ReflectionCardCacheStore {
    static let shared = ReflectionCardCacheStore()

    private let defaults = UserDefaults.standard
    private let cardsKey = "neuroline.reflection.cachedCards.v1"
    private let failedAttemptsKey = "neuroline.reflection.failedAttempts.v1"
    private let lock = NSLock()

    private init() {}

    func card(for cacheKey: String) -> CachedReflectionCard? {
        lock.lock()
        defer { lock.unlock() }
        return loadCards()[cacheKey]
    }

    func store(_ card: CachedReflectionCard, refreshMode: ReflectionRefreshMode) {
        lock.lock()
        defer { lock.unlock() }
        var cards = loadCards()
        if cards[card.cacheKey] != nil && refreshMode != .forceRegenerate {
            #if DEBUG
            print("[ReflectionCache] overwriteBlocked=true reason=same_cache_key")
            #endif
            return
        }
        cards[card.cacheKey] = card
        persistCards(cards)
    }

    func markFailedAttempt(cacheKey: String) {
        lock.lock()
        defer { lock.unlock() }
        var attempts = loadFailedAttempts()
        attempts.insert(cacheKey)
        persistFailedAttempts(attempts)
    }

    func hasFailedAttempt(cacheKey: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return loadFailedAttempts().contains(cacheKey)
    }

    private func loadCards() -> [String: CachedReflectionCard] {
        guard let data = defaults.data(forKey: cardsKey),
              let decoded = try? JSONDecoder().decode([String: CachedReflectionCard].self, from: data) else {
            return [:]
        }
        return decoded
    }

    private func persistCards(_ cards: [String: CachedReflectionCard]) {
        if let data = try? JSONEncoder().encode(cards) {
            defaults.set(data, forKey: cardsKey)
        }
    }

    private func loadFailedAttempts() -> Set<String> {
        guard let values = defaults.array(forKey: failedAttemptsKey) as? [String] else { return [] }
        return Set(values)
    }

    private func persistFailedAttempts(_ values: Set<String>) {
        defaults.set(Array(values).sorted(), forKey: failedAttemptsKey)
    }
}

struct ModelReflectionOutputDTO: Codable {
    let title: String
    let summary: String
    let reflect: String
    let typeLabel: String
}

struct ModelReflectionOutput: Codable {
    let title: String
    let summary: String
    let reflect: String
    let typeLabel: ReflectionInsightType
}

enum ReflectionProviderError: Error {
    case providerUnavailable(String)
    case generationFailed(String)
    case malformedOutput(String)
    case validationFailed(String)
}

protocol ReflectionModelProvider {
    var providerName: String { get }
    var promptVersion: String { get }
    var modelVersion: String { get }
    func generateReflection(from evidence: ReflectionEvidence) async throws -> ModelReflectionOutput
    func repairTitle(
        currentTitle: String,
        summary: String,
        dominantTheme: String,
        evidence: ReflectionEvidence
    ) async throws -> String?
    func repairTemporalWording(
        title: String,
        summary: String,
        reflect: String,
        evidence: ReflectionEvidence
    ) async throws -> ModelReflectionOutput?
    func repairToneWording(
        title: String,
        summary: String,
        reflect: String,
        evidence: ReflectionEvidence
    ) async throws -> ModelReflectionOutput?
}

extension ReflectionModelProvider {
    var promptVersion: String { "v1" }
    var modelVersion: String { "unknown" }
    func repairTitle(
        currentTitle: String,
        summary: String,
        dominantTheme: String,
        evidence: ReflectionEvidence
    ) async throws -> String? { nil }
    func repairTemporalWording(
        title: String,
        summary: String,
        reflect: String,
        evidence: ReflectionEvidence
    ) async throws -> ModelReflectionOutput? { nil }
    func repairToneWording(
        title: String,
        summary: String,
        reflect: String,
        evidence: ReflectionEvidence
    ) async throws -> ModelReflectionOutput? { nil }
}

extension ModelReflectionOutputDTO {
    func toModelOutput(fallbackType: MemoryInsightType) throws -> ModelReflectionOutput {
        let lower = typeLabel.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let mapped: MemoryInsightType?
        switch lower {
        case "toptheme", "top_theme", "top theme": mapped = .topTheme
        case "connectedthread", "connected_thread", "connected thread": mapped = .connectedThread
        case "unfinishedloop", "unfinished_loop", "unfinished loop": mapped = .unfinishedLoop
        case "recurringpattern", "recurring_pattern", "recurring pattern": mapped = .recurringPattern
        case "gentlereminder", "gentle_reminder", "gentle reminder": mapped = .gentleReminder
        default: mapped = nil
        }
        return ModelReflectionOutput(
            title: title,
            summary: summary,
            reflect: reflect,
            typeLabel: mapped ?? fallbackType
        )
    }
}
