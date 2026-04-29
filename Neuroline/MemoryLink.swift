import Foundation

struct MemoryLink: Identifiable, Codable, Equatable {
    let id: String
    let sourceThoughtId: String
    let targetThoughtId: String
    let reason: String?
    let confidence: Double
    let createdAt: Date
}
