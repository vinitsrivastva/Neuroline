import Foundation

enum IntentionStatus: String, Codable, Equatable, CaseIterable {
    case open
    case completed
    case dismissed
}

struct DetectedIntention: Identifiable, Equatable {
    let id: String
    let originalMemoryId: String
    let intentionText: String
    let createdAt: Date
    let suggestedFollowUpDate: Date
    let status: IntentionStatus

    init(
        id: String = UUID().uuidString,
        originalMemoryId: String,
        intentionText: String,
        createdAt: Date,
        suggestedFollowUpDate: Date,
        status: IntentionStatus = .open
    ) {
        self.id = id
        self.originalMemoryId = originalMemoryId
        self.intentionText = intentionText
        self.createdAt = createdAt
        self.suggestedFollowUpDate = suggestedFollowUpDate
        self.status = status
    }
}

enum IntentionFollowUpPrompt {
    static let defaultFollowUpDays = 14

    static func message(for intention: DetectedIntention, now: Date = Date()) -> String {
        let days = max(
            1,
            Calendar.current.dateComponents([.day], from: intention.createdAt, to: now).day ?? defaultFollowUpDays
        )
        if days >= defaultFollowUpDays {
            return "You mentioned this \(days) days ago. What happened?"
        }
        if now >= intention.suggestedFollowUpDate {
            return "You wanted to \(intention.intentionText). How is it going?"
        }
        return "What progress have you made on \"\(intention.intentionText)\"?"
    }
}
