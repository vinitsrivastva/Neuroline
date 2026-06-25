import Foundation

struct FeynmanReflectionInput: Equatable {
    let memoryText: String
    let reflectionText: String
    let relatedMemoryTexts: [String]
}

struct FeynmanQuestion: Identifiable, Codable, Equatable {
    let id: String
    let text: String

    init(id: String = UUID().uuidString, text: String) {
        self.id = id
        self.text = text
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
    static let minCount = 3
    static let maxCount = 5
    static let maxQuestionLength = 220

    static func sanitize(_ questions: [FeynmanQuestion]) -> [FeynmanQuestion] {
        var seen = Set<String>()
        var cleaned: [FeynmanQuestion] = []
        for question in questions {
            let text = question.text
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: "\n", with: " ")
            guard !text.isEmpty, text.count <= maxQuestionLength else { continue }
            let key = text.lowercased()
            guard !seen.contains(key) else { continue }
            seen.insert(key)
            cleaned.append(FeynmanQuestion(id: question.id, text: text))
            if cleaned.count >= maxCount { break }
        }
        return cleaned
    }

    static func isValid(_ questions: [FeynmanQuestion]) -> Bool {
        let cleaned = sanitize(questions)
        return cleaned.count >= minCount
    }
}
