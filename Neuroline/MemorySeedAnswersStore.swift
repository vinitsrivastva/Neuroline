import Foundation

struct MemorySeedAnswerRecord: Codable, Equatable {
    let questionId: String
    let optionId: String
    let categoryLabel: String
    let text: String
}

enum MemorySeedAnswersStore {
    static let answersKey = "neuroline.memorySeedAnswers"

    static func save(_ answers: [MemorySeedAnswerRecord]) {
        guard let data = try? JSONEncoder().encode(answers) else { return }
        UserDefaults.standard.set(data, forKey: answersKey)
    }

    static func load() -> [MemorySeedAnswerRecord] {
        guard let data = UserDefaults.standard.data(forKey: answersKey),
              let decoded = try? JSONDecoder().decode([MemorySeedAnswerRecord].self, from: data) else {
            return []
        }
        return decoded
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: answersKey)
    }
}
