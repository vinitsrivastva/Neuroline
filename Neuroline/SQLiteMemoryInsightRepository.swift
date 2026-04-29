import Foundation
import GRDB

final class SQLiteMemoryInsightRepository: MemoryInsightRepository {
    private let dbQueue: DatabaseQueue
    private let jsonEncoder = JSONEncoder()
    private let jsonDecoder = JSONDecoder()

    init(dbQueue: DatabaseQueue) {
        self.dbQueue = dbQueue
    }

    func createInsights(_ insights: [MemoryInsight]) async throws {
        guard !insights.isEmpty else { return }
        try await dbQueue.write { db in
            for insight in insights {
                try db.execute(
                    sql: """
                    INSERT INTO memory_insights (id, insight_type, title, summary, evidence_thought_ids, confidence, created_at)
                    VALUES (?, ?, ?, ?, ?, ?, ?)
                    ON CONFLICT(id) DO UPDATE SET
                        insight_type = excluded.insight_type,
                        title = excluded.title,
                        summary = excluded.summary,
                        evidence_thought_ids = excluded.evidence_thought_ids,
                        confidence = excluded.confidence,
                        created_at = excluded.created_at
                    """,
                    arguments: [
                        insight.id,
                        insight.insightType.rawValue,
                        insight.title,
                        insight.summary,
                        self.encodeEvidence(insight.evidenceThoughtIds),
                        insight.confidence,
                        Int64((insight.createdAt.timeIntervalSince1970 * 1000).rounded())
                    ]
                )
            }
        }
    }

    func fetchRecentInsights(limit: Int) async throws -> [MemoryInsight] {
        try await dbQueue.read { db in
            let rows = try Row.fetchAll(
                db,
                sql: """
                SELECT id, insight_type, title, summary, evidence_thought_ids, confidence, created_at
                FROM memory_insights
                ORDER BY created_at DESC
                LIMIT ?
                """,
                arguments: [limit]
            )
            return rows.map(self.makeInsight(from:))
        }
    }

    func deleteOldInsights(before date: Date) async throws {
        try await dbQueue.write { db in
            try db.execute(
                sql: "DELETE FROM memory_insights WHERE created_at < ?",
                arguments: [Int64((date.timeIntervalSince1970 * 1000).rounded())]
            )
        }
    }

    func replaceRecentInsights(_ insights: [MemoryInsight]) async throws {
        let cutoff = Date().addingTimeInterval(-24 * 60 * 60)
        let cutoffMs = Int64((cutoff.timeIntervalSince1970 * 1000).rounded())
        try await dbQueue.write { db in
            try db.execute(
                sql: "DELETE FROM memory_insights WHERE created_at >= ?",
                arguments: [cutoffMs]
            )

            guard !insights.isEmpty else { return }
            for insight in insights {
                try db.execute(
                    sql: """
                    INSERT INTO memory_insights (id, insight_type, title, summary, evidence_thought_ids, confidence, created_at)
                    VALUES (?, ?, ?, ?, ?, ?, ?)
                    """,
                    arguments: [
                        insight.id,
                        insight.insightType.rawValue,
                        insight.title,
                        insight.summary,
                        self.encodeEvidence(insight.evidenceThoughtIds),
                        insight.confidence,
                        Int64((insight.createdAt.timeIntervalSince1970 * 1000).rounded())
                    ]
                )
            }
        }
    }

    private func makeInsight(from row: Row) -> MemoryInsight {
        MemoryInsight(
            id: row["id"],
            insightType: MemoryInsightType(rawValue: row["insight_type"]) ?? .gentleReminder,
            title: row["title"],
            summary: row["summary"],
            evidenceThoughtIds: decodeEvidence(row["evidence_thought_ids"]),
            confidence: row["confidence"],
            createdAt: Date(timeIntervalSince1970: TimeInterval((row["created_at"] as Int64)) / 1000.0)
        )
    }

    private func encodeEvidence(_ ids: [String]) -> String {
        guard let data = try? jsonEncoder.encode(ids), let value = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return value
    }

    private func decodeEvidence(_ value: String) -> [String] {
        guard let data = value.data(using: .utf8), let ids = try? jsonDecoder.decode([String].self, from: data) else {
            return []
        }
        return ids
    }
}
