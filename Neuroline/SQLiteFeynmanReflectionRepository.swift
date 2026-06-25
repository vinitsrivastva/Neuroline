import Foundation
import GRDB

final class SQLiteFeynmanReflectionRepository: FeynmanReflectionRepository {
    private let dbQueue: DatabaseQueue
    private let jsonEncoder = JSONEncoder()
    private let jsonDecoder = JSONDecoder()

    init(dbQueue: DatabaseQueue) {
        self.dbQueue = dbQueue
    }

    func fetchQuestions(forInsightId insightId: String) async throws -> [FeynmanQuestion]? {
        try await dbQueue.read { db in
            guard let row = try Row.fetchOne(
                db,
                sql: """
                SELECT questions_json
                FROM feynman_question_sets
                WHERE insight_id = ?
                """,
                arguments: [insightId]
            ) else {
                return nil
            }
            let json: String = row["questions_json"]
            guard let data = json.data(using: .utf8),
                  let questions = try? self.jsonDecoder.decode([FeynmanQuestion].self, from: data) else {
                return nil
            }
            return questions
        }
    }

    func saveQuestions(_ questions: [FeynmanQuestion], insightId: String, providerName: String) async throws {
        let json = String(data: try jsonEncoder.encode(questions), encoding: .utf8) ?? "[]"
        let nowMs = Int64((Date().timeIntervalSince1970 * 1000).rounded())
        try await dbQueue.write { db in
            try db.execute(
                sql: """
                INSERT INTO feynman_question_sets (id, insight_id, questions_json, provider_name, created_at)
                VALUES (?, ?, ?, ?, ?)
                ON CONFLICT(insight_id) DO UPDATE SET
                    questions_json = excluded.questions_json,
                    provider_name = excluded.provider_name,
                    created_at = excluded.created_at
                """,
                arguments: [insightId, insightId, json, providerName, nowMs]
            )
        }
    }

    func fetchAnswers(forInsightId insightId: String) async throws -> [FeynmanAnswerRecord] {
        try await dbQueue.read { db in
            let rows = try Row.fetchAll(
                db,
                sql: """
                SELECT id, insight_id, question_text, answer_thought_id, created_at
                FROM feynman_answers
                WHERE insight_id = ?
                ORDER BY created_at ASC
                """,
                arguments: [insightId]
            )
            return rows.map(Self.makeAnswer(from:))
        }
    }

    func saveAnswer(_ record: FeynmanAnswerRecord) async throws {
        let nowMs = Int64((record.createdAt.timeIntervalSince1970 * 1000).rounded())
        try await dbQueue.write { db in
            try db.execute(
                sql: """
                INSERT INTO feynman_answers (id, insight_id, question_text, answer_thought_id, created_at)
                VALUES (?, ?, ?, ?, ?)
                ON CONFLICT(insight_id, question_text) DO UPDATE SET
                    answer_thought_id = excluded.answer_thought_id,
                    created_at = excluded.created_at
                """,
                arguments: [
                    record.id,
                    record.insightId,
                    record.questionText,
                    record.answerThoughtId,
                    nowMs
                ]
            )
        }
    }

    private static func makeAnswer(from row: Row) -> FeynmanAnswerRecord {
        let createdAtMs: Int64 = row["created_at"]
        return FeynmanAnswerRecord(
            id: row["id"],
            insightId: row["insight_id"],
            questionText: row["question_text"],
            answerThoughtId: row["answer_thought_id"],
            createdAt: Date(timeIntervalSince1970: TimeInterval(createdAtMs) / 1000)
        )
    }
}
