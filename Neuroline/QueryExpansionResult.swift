import Foundation

struct QueryExpansionResult {
    let originalQuery: String
    let expandedQuery: String
    let relatedTerms: [String]
    let engine: LocalIntelligenceEngine
}
