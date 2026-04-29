import Foundation

enum MemoryInsightType: String, Codable, Equatable {
    case topTheme
    case recurringPattern
    case unfinishedLoop
    case gentleReminder
}

struct MemoryInsight: Identifiable, Codable, Equatable {
    let id: String
    let insightType: MemoryInsightType
    let title: String
    let summary: String
    let evidenceThoughtIds: [String]
    let confidence: Double
    let createdAt: Date
}
