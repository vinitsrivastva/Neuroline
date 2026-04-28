import Foundation
import GRDB

final class SQLiteThoughtRepository: ThoughtRepository {
    private let dbQueue: DatabaseQueue
    private let jsonEncoder = JSONEncoder()
    private let jsonDecoder = JSONDecoder()

    init(dbQueue: DatabaseQueue) {
        self.dbQueue = dbQueue
    }

    func createThought(
        content: String,
        source: ThoughtSource,
        type: ThoughtType,
        tags: [String],
        summary: String?,
        voiceNote: VoiceNoteDraft?
    ) async throws -> Thought {
        let now = Date()
        let thought = Thought(
            id: UUID().uuidString,
            content: content,
            source: source,
            type: type,
            summary: summary,
            tags: tags,
            createdAt: now,
            updatedAt: now
        )

        try await runWrite { db in
            try db.execute(
                sql: """
                INSERT INTO thoughts (id, content, source, type, summary, tags, created_at, updated_at)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                """,
                arguments: [
                    thought.id,
                    thought.content,
                    thought.source.rawValue,
                    thought.type.rawValue,
                    thought.summary,
                    self.encodeTags(thought.tags),
                    Self.toUnixMillis(thought.createdAt),
                    Self.toUnixMillis(thought.updatedAt)
                ]
            )

            if let voiceNote {
                try db.execute(
                    sql: """
                    INSERT INTO voice_notes (id, thought_id, local_audio_path, duration_seconds, created_at)
                    VALUES (?, ?, ?, ?, ?)
                    """,
                    arguments: [
                        UUID().uuidString,
                        thought.id,
                        voiceNote.localAudioPath,
                        voiceNote.durationSeconds,
                        Self.toUnixMillis(now)
                    ]
                )
            }
        }

        return thought
    }

    func fetchThought(id: String) async throws -> Thought? {
        try await runRead { db in
            guard let row = try Row.fetchOne(db, sql: "SELECT * FROM thoughts WHERE id = ?", arguments: [id]) else {
                return nil
            }
            return self.makeThought(from: row)
        }
    }

    func fetchRecentThoughts(limit: Int) async throws -> [Thought] {
        try await runRead { db in
            let rows = try Row.fetchAll(
                db,
                sql: "SELECT * FROM thoughts ORDER BY created_at DESC LIMIT ?",
                arguments: [limit]
            )
            return rows.map(self.makeThought(from:))
        }
    }

    func fetchThoughts(from startDate: Date, to endDate: Date) async throws -> [Thought] {
        try await runRead { db in
            let rows = try Row.fetchAll(
                db,
                sql: """
                SELECT * FROM thoughts
                WHERE created_at >= ? AND created_at <= ?
                ORDER BY created_at DESC
                """,
                arguments: [Self.toUnixMillis(startDate), Self.toUnixMillis(endDate)]
            )
            return rows.map(self.makeThought(from:))
        }
    }

    func updateThought(_ thought: Thought) async throws {
        try await runWrite { db in
            try db.execute(
                sql: """
                UPDATE thoughts
                SET content = ?, source = ?, type = ?, summary = ?, tags = ?, updated_at = ?
                WHERE id = ?
                """,
                arguments: [
                    thought.content,
                    thought.source.rawValue,
                    thought.type.rawValue,
                    thought.summary,
                    self.encodeTags(thought.tags),
                    Self.toUnixMillis(thought.updatedAt),
                    thought.id
                ]
            )
        }
    }

    func deleteThought(id: String) async throws {
        try await runWrite { db in
            try db.execute(sql: "DELETE FROM thoughts WHERE id = ?", arguments: [id])
        }
    }

    private func makeThought(from row: Row) -> Thought {
        Thought(
            id: row["id"],
            content: row["content"],
            source: ThoughtSource(rawValue: row["source"]) ?? .voice,
            type: ThoughtType(rawValue: row["type"]) ?? .thought,
            summary: row["summary"],
            tags: decodeTags(row["tags"]),
            createdAt: Self.fromUnixMillis(row["created_at"]),
            updatedAt: Self.fromUnixMillis(row["updated_at"])
        )
    }

    private func encodeTags(_ tags: [String]) -> String {
        guard let data = try? jsonEncoder.encode(tags), let value = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return value
    }

    private func decodeTags(_ value: String) -> [String] {
        guard let data = value.data(using: .utf8), let tags = try? jsonDecoder.decode([String].self, from: data) else {
            return []
        }
        return tags
    }

    private func runRead<T>(_ block: @escaping (Database) throws -> T) async throws -> T {
        try await dbQueue.read(block)
    }

    private func runWrite<T>(_ block: @escaping (Database) throws -> T) async throws -> T {
        try await dbQueue.write(block)
    }

    private static func toUnixMillis(_ date: Date) -> Int64 {
        Int64((date.timeIntervalSince1970 * 1000.0).rounded())
    }

    private static func fromUnixMillis(_ value: Int64) -> Date {
        Date(timeIntervalSince1970: TimeInterval(value) / 1000.0)
    }
}
