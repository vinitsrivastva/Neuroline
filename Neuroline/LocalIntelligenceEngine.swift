import Foundation

enum LocalIntelligenceEngine: String, Codable, Equatable {
    case ruleBased = "rule-based"
    case llamaLocal = "llama-local"
    case templateFallback = "template-fallback"
}
