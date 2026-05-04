import Foundation
import GRDB

final class SQLiteMemoryLinkRepository: MemoryLinkRepository {
    private let dbQueue: DatabaseQueue
    private let jsonDecoder = JSONDecoder()

    init(dbQueue: DatabaseQueue) {
        self.dbQueue = dbQueue
    }

    func createLinks(_ links: [MemoryLink]) async throws {
        guard !links.isEmpty else { return }

        try await dbQueue.write { db in
            for link in links where link.sourceThoughtId != link.targetThoughtId {
                try db.execute(
                    sql: """
                    INSERT INTO memory_links (id, source_thought_id, target_thought_id, reason, confidence, created_at)
                    VALUES (?, ?, ?, ?, ?, ?)
                    ON CONFLICT(source_thought_id, target_thought_id) DO UPDATE SET
                        reason = excluded.reason,
                        confidence = excluded.confidence,
                        created_at = excluded.created_at
                    """,
                    arguments: [
                        link.id,
                        link.sourceThoughtId,
                        link.targetThoughtId,
                        link.reason,
                        link.confidence,
                        Int64((link.createdAt.timeIntervalSince1970 * 1000).rounded())
                    ]
                )
            }
        }
    }

    func fetchLinks(for sourceThoughtId: String) async throws -> [MemoryLink] {
        try await dbQueue.read { db in
            let rows = try Row.fetchAll(
                db,
                sql: """
                SELECT id, source_thought_id, target_thought_id, reason, confidence, created_at
                FROM memory_links
                WHERE source_thought_id = ?
                ORDER BY confidence DESC, created_at DESC
                """,
                arguments: [sourceThoughtId]
            )
            return rows.map(Self.makeLink(from:))
        }
    }

    func fetchLinkedThoughts(for sourceThoughtId: String) async throws -> [Thought] {
        try await dbQueue.read { db in
            let rows = try Row.fetchAll(
                db,
                sql: """
                SELECT t.id, t.content, t.source, t.type, t.summary, t.tags, t.created_at, t.updated_at, t.memory_processing_state
                FROM memory_links l
                INNER JOIN thoughts t ON t.id = l.target_thought_id
                WHERE l.source_thought_id = ?
                ORDER BY l.confidence DESC, l.created_at DESC
                """,
                arguments: [sourceThoughtId]
            )
            return rows.map(self.makeThought(from:))
        }
    }

    func countLinks(for sourceThoughtId: String) async throws -> Int {
        try await dbQueue.read { db in
            try Int.fetchOne(
                db,
                sql: "SELECT COUNT(*) FROM memory_links WHERE source_thought_id = ?",
                arguments: [sourceThoughtId]
            ) ?? 0
        }
    }

    func deleteLinks(for sourceThoughtId: String) async throws {
        try await dbQueue.write { db in
            try db.execute(
                sql: "DELETE FROM memory_links WHERE source_thought_id = ?",
                arguments: [sourceThoughtId]
            )
        }
    }

    func countAllLinks() async throws -> Int {
        try await dbQueue.read { db in
            try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM memory_links") ?? 0
        }
    }

    func deleteAllLinks() async throws {
        try await dbQueue.write { db in
            try db.execute(sql: "DELETE FROM memory_links")
        }
    }

    private static func makeLink(from row: Row) -> MemoryLink {
        MemoryLink(
            id: row["id"],
            sourceThoughtId: row["source_thought_id"],
            targetThoughtId: row["target_thought_id"],
            reason: row["reason"],
            confidence: row["confidence"],
            createdAt: Date(timeIntervalSince1970: TimeInterval((row["created_at"] as Int64)) / 1000.0)
        )
    }

    private func makeThought(from row: Row) -> Thought {
        let stateColumn: String = (row["memory_processing_state"] as String?) ??
            ThoughtMemoryProcessingState.complete.rawValue
        let memoryState = ThoughtMemoryProcessingState(rawValue: stateColumn) ?? .complete
        let attachmentRel: String? = row["attachment_local_relative_path"]
        let attachmentKindStr: String? = row["attachment_kind"]
        let attachmentKind = attachmentKindStr.flatMap { ThoughtAttachmentKind(rawValue: $0) }
        return Thought(
            id: row["id"],
            content: row["content"],
            source: ThoughtSource(rawValue: row["source"]) ?? .text,
            type: ThoughtType(rawValue: row["type"]) ?? .thought,
            summary: row["summary"],
            tags: decodeTags(row["tags"]),
            createdAt: Date(timeIntervalSince1970: TimeInterval((row["created_at"] as Int64)) / 1000.0),
            updatedAt: Date(timeIntervalSince1970: TimeInterval((row["updated_at"] as Int64)) / 1000.0),
            memoryProcessingState: memoryState,
            attachmentLocalRelativePath: attachmentRel,
            attachmentKind: attachmentKind
        )
    }

    private func decodeTags(_ value: String) -> [String] {
        guard let data = value.data(using: .utf8),
              let tags = try? jsonDecoder.decode([String].self, from: data) else {
            return []
        }
        return tags
    }
}
