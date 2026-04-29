import Foundation

enum LocalIntelligenceRuntimeConfig {
    // bge-small-en-v1.5-q8_0 is an embedding model only.
    // A local generative llama model will be added later for text-generation tasks.
    // Rule-based services are the current production-safe fallback.
    static let useGenerativeLlama = true
    static let allowRuleBasedFallback = true
}
