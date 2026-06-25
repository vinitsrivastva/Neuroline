import Foundation
import GRDB

final class SQLiteIntentionRepository: IntentionRepository {
    private let dbQueue: DatabaseQueue

    init(dbQueue: DatabaseQueue) {
        self.dbQueue = dbQueue
    }

    func fetchIntention(forMemoryId memoryId: String) async throws -> DetectedIntention? {
        try await dbQueue.read { db in
            guard let row = try Row.fetchOne(
                db,
                sql: """
                SELECT id, original_memory_id, intention_text, created_at, suggested_follow_up_date, status
                FROM detected_intentions
                WHERE original_memory_id = ?
                """,
                arguments: [memoryId]
            ) else {
                return nil
            }
            return Self.makeIntention(from: row)
        }
    }

    func fetchIntentions(status: IntentionStatus?) async throws -> [DetectedIntention] {
        try await dbQueue.read { db in
            let rows: [Row]
            if let status {
                rows = try Row.fetchAll(
                    db,
                    sql: """
                    SELECT id, original_memory_id, intention_text, created_at, suggested_follow_up_date, status
                    FROM detected_intentions
                    WHERE status = ?
                    ORDER BY suggested_follow_up_date ASC, created_at DESC
                    """,
                    arguments: [status.rawValue]
                )
            } else {
                rows = try Row.fetchAll(
                    db,
                    sql: """
                    SELECT id, original_memory_id, intention_text, created_at, suggested_follow_up_date, status
                    FROM detected_intentions
                    ORDER BY created_at DESC
                    """
                )
            }
            return rows.map(Self.makeIntention(from:))
        }
    }

    func saveIntention(_ intention: DetectedIntention) async throws {
        let createdAtMs = Self.milliseconds(intention.createdAt)
        let followUpMs = Self.milliseconds(intention.suggestedFollowUpDate)
        try await dbQueue.write { db in
            try db.execute(
                sql: """
                INSERT INTO detected_intentions (
                    id, original_memory_id, intention_text, created_at, suggested_follow_up_date, status
                )
                VALUES (?, ?, ?, ?, ?, ?)
                ON CONFLICT(original_memory_id) DO UPDATE SET
                    intention_text = excluded.intention_text,
                    suggested_follow_up_date = excluded.suggested_follow_up_date,
                    status = excluded.status
                """,
                arguments: [
                    intention.id,
                    intention.originalMemoryId,
                    intention.intentionText,
                    createdAtMs,
                    followUpMs,
                    intention.status.rawValue
                ]
            )
        }
    }

    func updateStatus(id: String, status: IntentionStatus) async throws {
        try await dbQueue.write { db in
            try db.execute(
                sql: "UPDATE detected_intentions SET status = ? WHERE id = ?",
                arguments: [status.rawValue, id]
            )
        }
    }

    private static func makeIntention(from row: Row) -> DetectedIntention {
        let createdAtMs: Int64 = row["created_at"]
        let followUpMs: Int64 = row["suggested_follow_up_date"]
        let statusRaw: String = row["status"]
        return DetectedIntention(
            id: row["id"],
            originalMemoryId: row["original_memory_id"],
            intentionText: row["intention_text"],
            createdAt: date(fromMilliseconds: createdAtMs),
            suggestedFollowUpDate: date(fromMilliseconds: followUpMs),
            status: IntentionStatus(rawValue: statusRaw) ?? .open
        )
    }

    private static func milliseconds(_ date: Date) -> Int64 {
        Int64((date.timeIntervalSince1970 * 1000).rounded())
    }

    private static func date(fromMilliseconds ms: Int64) -> Date {
        Date(timeIntervalSince1970: TimeInterval(ms) / 1000)
    }
}
