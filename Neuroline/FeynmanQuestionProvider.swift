import Foundation

/// Guided reflection lens — one personalized question per category.
enum GuidedReflectionCategory: String, Codable, CaseIterable, Equatable {
    case clarify
    case emotion
    case assumption
    case reframe
    case action

    var displayName: String {
        switch self {
        case .clarify: return "Clarify"
        case .emotion: return "Emotion"
        case .assumption: return "Assumption"
        case .reframe: return "Reframe"
        case .action: return "Action"
        }
    }

    var defaultQuestion: String {
        switch self {
        case .clarify: return "What exactly happened?"
        case .emotion: return "How did that make you feel?"
        case .assumption: return "What belief is behind this?"
        case .reframe: return "Is there another way to view this?"
        case .action: return "What's the smallest next step?"
        }
    }
}

struct FeynmanReflectionInput: Equatable {
    let memoryText: String
    let reflectionText: String
    let relatedMemoryTexts: [String]
}

struct FeynmanQuestion: Identifiable, Codable, Equatable {
    let id: String
    let text: String
    let category: GuidedReflectionCategory

    init(
        id: String = UUID().uuidString,
        text: String,
        category: GuidedReflectionCategory
    ) {
        self.id = id
        self.text = text
        self.category = category
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        text = try container.decode(String.self, forKey: .text)
        category = try container.decodeIfPresent(GuidedReflectionCategory.self, forKey: .category) ?? .clarify
    }
}

struct FeynmanAnswerRecord: Identifiable, Codable, Equatable {
    let id: String
    let insightId: String
    let questionText: String
    let answerThoughtId: String
    let createdAt: Date
}

protocol FeynmanQuestionProvider {
    var providerName: String { get }
    func generateQuestions(from input: FeynmanReflectionInput) async throws -> [FeynmanQuestion]
}

enum FeynmanQuestionValidation {
    static let requiredCount = GuidedReflectionCategory.allCases.count
    static let maxQuestionLength = 220

    static func sanitizeText(_ text: String) -> String? {
        let cleaned = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\n", with: " ")
        guard !cleaned.isEmpty, cleaned.count <= maxQuestionLength else { return nil }
        return cleaned
    }

    static func sanitize(_ questions: [FeynmanQuestion]) -> [FeynmanQuestion] {
        var byCategory: [GuidedReflectionCategory: FeynmanQuestion] = [:]
        var seenText = Set<String>()

        for question in questions {
            let text = question.text
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: "\n", with: " ")
            guard !text.isEmpty, text.count <= maxQuestionLength else { continue }
            let key = text.lowercased()
            guard !seenText.contains(key) else { continue }
            guard byCategory[question.category] == nil else { continue }
            seenText.insert(key)
            byCategory[question.category] = FeynmanQuestion(
                id: question.id,
                text: text,
                category: question.category
            )
        }

        for category in GuidedReflectionCategory.allCases where byCategory[category] == nil {
            byCategory[category] = FeynmanQuestion(
                text: category.defaultQuestion,
                category: category
            )
        }

        return GuidedReflectionCategory.allCases.compactMap { byCategory[$0] }
    }

    static func isValid(_ questions: [FeynmanQuestion]) -> Bool {
        let cleaned = sanitize(questions)
        guard cleaned.count == requiredCount else { return false }
        let categories = Set(cleaned.map(\.category))
        return categories.count == requiredCount
    }

    static func isCompleteSet(_ questions: [FeynmanQuestion]) -> Bool {
        guard questions.count == requiredCount else { return false }
        let categories = Set(questions.map(\.category))
        return categories.count == requiredCount
    }
}
