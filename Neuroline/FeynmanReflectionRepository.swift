import Foundation

protocol FeynmanReflectionRepository {
    func fetchQuestions(forInsightId insightId: String) async throws -> [FeynmanQuestion]?
    func saveQuestions(_ questions: [FeynmanQuestion], insightId: String, providerName: String) async throws
    func fetchAnswers(forInsightId insightId: String) async throws -> [FeynmanAnswerRecord]
    func saveAnswer(_ record: FeynmanAnswerRecord) async throws
}
