import Foundation

enum ReflectionGenerationProvider: String, Codable {
    case appleFoundation
    case smolLM2
}

struct ReflectionGenerationConfig: Codable {
    var provider: ReflectionGenerationProvider = .appleFoundation
    var enableFallbackCompletedCards: Bool = false
    var enableSmolLM2Provider: Bool = false

    static var current: ReflectionGenerationConfig {
        #if DEBUG
        let enableSmolLM2 = UserDefaults.standard.bool(forKey: "neuroline.reflection.enableSmolLM2Provider")
        if let raw = UserDefaults.standard.string(forKey: "neuroline.reflection.provider"),
           let provider = ReflectionGenerationProvider(rawValue: raw) {
            return ReflectionGenerationConfig(
                provider: provider,
                enableFallbackCompletedCards: false,
                enableSmolLM2Provider: enableSmolLM2
            )
        }
        #endif
        return ReflectionGenerationConfig()
    }
}

/// Product policy: reflection cards shown as “complete” must come from the on-device generative model, not deterministic templates.
enum ReflectionGenerationPolicy {
    /// When false, rule-/theme-based fallback cards are never shown as completed reflections; the UI shows a pending memory-build state instead.
    static var enableReflectionFallbackCards: Bool {
        ReflectionGenerationConfig.current.enableFallbackCompletedCards
    }
}

/// Blocks repeated model attempts on the same evidence bundle within the app session when reflection fallbacks are disabled.
enum ReflectionSessionRetryGate {
    private static var failedEvidenceHashes: Set<String> = []
    private static let lock = NSLock()

    static func hash(for evidenceThoughtIds: [String], providerName: String) -> String {
        let ids = evidenceThoughtIds.sorted().joined(separator: "-")
        return "\(providerName.lowercased())-\(ids)"
    }

    static func isBlocked(evidenceThoughtIds: [String], providerName: String) -> Bool {
        let h = hash(for: evidenceThoughtIds, providerName: providerName)
        lock.lock()
        defer { lock.unlock() }
        return failedEvidenceHashes.contains(h)
    }

    static func registerFailure(for evidenceThoughtIds: [String], providerName: String) {
        let h = hash(for: evidenceThoughtIds, providerName: providerName)
        lock.lock()
        failedEvidenceHashes.insert(h)
        lock.unlock()
    }

    #if DEBUG
    static func _resetForTesting() {
        lock.lock()
        failedEvidenceHashes.removeAll()
        lock.unlock()
    }
    #endif
}
