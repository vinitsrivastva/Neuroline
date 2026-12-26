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
        voiceNote: VoiceNoteDraft?,
        attachment: ThoughtAttachmentDraft?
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
            updatedAt: now,
            memoryProcessingState: .pending,
            attachmentLocalRelativePath: attachment?.localRelativePath,
            attachmentKind: attachment?.kind
        )

        try await runWrite { db in
            try db.execute(
                sql: """
                INSERT INTO thoughts (id, content, source, type, summary, tags, created_at, updated_at, memory_processing_state,
                    attachment_local_relative_path, attachment_kind)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                arguments: [
                    thought.id,
                    thought.content,
                    thought.source.rawValue,
                    thought.type.rawValue,
                    thought.summary,
                    self.encodeTags(thought.tags),
                    Self.toUnixMillis(thought.createdAt),
                    Self.toUnixMillis(thought.updatedAt),
                    ThoughtMemoryProcessingState.pending.rawValue,
                    thought.attachmentLocalRelativePath,
                    thought.attachmentKind?.rawValue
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

        KeyboardIndexManager.shared.syncThought(
            id: thought.id, content: thought.content,
            summary: thought.summary, type: thought.type.rawValue,
            source: thought.source.rawValue, tags: thought.tags,
            createdAt: thought.createdAt, updatedAt: thought.updatedAt
        )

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

    func fetchThoughts(ids: [String]) async throws -> [Thought] {
        guard !ids.isEmpty else { return [] }

        let placeholders = Array(repeating: "?", count: ids.count).joined(separator: ", ")
        var statementArgs = StatementArguments()
        for id in ids {
            statementArgs += [id]
        }

        let thoughts = try await runRead { db in
            let rows = try Row.fetchAll(
                db,
                sql: "SELECT * FROM thoughts WHERE id IN (\(placeholders))",
                arguments: statementArgs
            )
            return rows.map(self.makeThought(from:))
        }

        let byId = Dictionary(uniqueKeysWithValues: thoughts.map { ($0.id, $0) })
        return ids.compactMap { byId[$0] }
    }

    func countThoughts() async throws -> Int {
        try await runRead { db in
            try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM thoughts") ?? 0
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

    func searchThoughts(query: String, limit: Int) async throws -> [Thought] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return try await fetchRecentThoughts(limit: limit)
        }

        let wildcard = "%\(trimmed.lowercased())%"
        return try await runRead { db in
            // TODO: Upgrade to SQLite FTS5 after basic local search is stable.
            let rows = try Row.fetchAll(
                db,
                sql: """
                SELECT * FROM thoughts
                WHERE lower(content) LIKE ?
                   OR lower(COALESCE(summary, '')) LIKE ?
                   OR lower(tags) LIKE ?
                   OR lower(type) LIKE ?
                ORDER BY created_at DESC
                LIMIT ?
                """,
                arguments: [wildcard, wildcard, wildcard, wildcard, limit]
            )
            return rows.map(self.makeThought(from:))
        }
    }

    func fetchThoughtsByTag(_ tag: String, limit: Int) async throws -> [Thought] {
        let trimmed = tag.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        let wildcard = "%\(trimmed.lowercased())%"

        return try await runRead { db in
            let rows = try Row.fetchAll(
                db,
                sql: """
                SELECT * FROM thoughts
                WHERE lower(tags) LIKE ?
                ORDER BY created_at DESC
                LIMIT ?
                """,
                arguments: [wildcard, limit]
            )
            return rows.map(self.makeThought(from:))
        }
    }

    func fetchThoughtsByType(_ type: ThoughtType, limit: Int) async throws -> [Thought] {
        try await runRead { db in
            let rows = try Row.fetchAll(
                db,
                sql: """
                SELECT * FROM thoughts
                WHERE type = ?
                ORDER BY created_at DESC
                LIMIT ?
                """,
                arguments: [type.rawValue, limit]
            )
            return rows.map(self.makeThought(from:))
        }
    }

    func updateThought(_ thought: Thought) async throws {
        try await runWrite { db in
            try db.execute(
                sql: """
                UPDATE thoughts
                SET content = ?, source = ?, type = ?, summary = ?, tags = ?, updated_at = ?, memory_processing_state = ?,
                    attachment_local_relative_path = ?, attachment_kind = ?
                WHERE id = ?
                """,
                arguments: [
                    thought.content,
                    thought.source.rawValue,
                    thought.type.rawValue,
                    thought.summary,
                    self.encodeTags(thought.tags),
                    Self.toUnixMillis(thought.updatedAt),
                    thought.memoryProcessingState.rawValue,
                    thought.attachmentLocalRelativePath,
                    thought.attachmentKind?.rawValue,
                    thought.id
                ]
            )
        }
        KeyboardIndexManager.shared.syncThought(
            id: thought.id, content: thought.content,
            summary: thought.summary, type: thought.type.rawValue,
            source: thought.source.rawValue, tags: thought.tags,
            createdAt: thought.createdAt, updatedAt: thought.updatedAt
        )
    }

    func updateThought(
        id: String,
        content: String,
        type: ThoughtType,
        tags: [String]
    ) async throws -> Thought {
        let now = Date()
        try await runWrite { db in
            try db.execute(
                sql: """
                UPDATE thoughts
                SET content = ?, type = ?, tags = ?, updated_at = ?, memory_processing_state = ?
                WHERE id = ?
                """,
                arguments: [
                    content,
                    type.rawValue,
                    self.encodeTags(tags),
                    Self.toUnixMillis(now),
                    ThoughtMemoryProcessingState.pending.rawValue,
                    id
                ]
            )
        }
        guard let updated = try await fetchThought(id: id) else {
            throw NSError(domain: "SQLiteThoughtRepository", code: 404, userInfo: [NSLocalizedDescriptionKey: "Updated thought not found"])
        }
        return updated
    }

    func updateThoughtType(id: String, type: ThoughtType) async throws {
        try await runWrite { db in
            try db.execute(
                sql: """
                UPDATE thoughts
                SET type = ?, updated_at = ?
                WHERE id = ?
                """,
                arguments: [
                    type.rawValue,
                    Self.toUnixMillis(Date()),
                    id
                ]
            )
        }
    }

    func updateThoughtTags(id: String, tags: [String]) async throws {
        try await runWrite { db in
            try db.execute(
                sql: """
                UPDATE thoughts
                SET tags = ?, updated_at = ?
                WHERE id = ?
                """,
                arguments: [
                    self.encodeTags(tags),
                    Self.toUnixMillis(Date()),
                    id
                ]
            )
        }
    }

    func updateThoughtTypeAndTags(
        id: String,
        type: ThoughtType,
        tags: [String]
    ) async throws {
        try await runWrite { db in
            try db.execute(
                sql: """
                UPDATE thoughts
                SET type = ?, tags = ?, updated_at = ?
                WHERE id = ?
                """,
                arguments: [
                    type.rawValue,
                    self.encodeTags(tags),
                    Self.toUnixMillis(Date()),
                    id
                ]
            )
        }
    }

    func deleteThought(id: String) async throws {
        KeyboardIndexManager.shared.removeThought(id: id)
        await AppServices.shared.thoughtRemindMeService.prepareForDeletedThought(id: id)
        if let existing = try await fetchThought(id: id), let rel = existing.attachmentLocalRelativePath {
            ThoughtAttachmentStorage.removeFileIfExists(relativePath: rel)
        }
        try await runWrite { db in
            try db.execute(
                sql: """
                DELETE FROM memory_links
                WHERE source_thought_id = ? OR target_thought_id = ?
                """,
                arguments: [id, id]
            )
            try db.execute(sql: "DELETE FROM thoughts WHERE id = ?", arguments: [id])
        }
    }

    func updateThoughtMemoryProcessingState(id: String, state: ThoughtMemoryProcessingState) async throws {
        try await runWrite { db in
            try db.execute(
                sql: """
                UPDATE thoughts
                SET memory_processing_state = ?, updated_at = ?
                WHERE id = ?
                """,
                arguments: [state.rawValue, Self.toUnixMillis(Date()), id]
            )
        }
    }

    func fetchThoughtIdsPendingMemoryWork(limit: Int) async throws -> [String] {
        guard limit > 0 else { return [] }
        return try await runRead { db in
            try String.fetchAll(
                db,
                sql: """
                SELECT id FROM thoughts
                WHERE memory_processing_state IN (?, ?)
                ORDER BY created_at DESC
                LIMIT ?
                """,
                arguments: [
                    ThoughtMemoryProcessingState.pending.rawValue,
                    ThoughtMemoryProcessingState.failed.rawValue,
                    limit
                ]
            )
        }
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
            source: ThoughtSource(rawValue: row["source"]) ?? .voice,
            type: ThoughtType(rawValue: row["type"]) ?? .thought,
            summary: row["summary"],
            tags: decodeTags(row["tags"]),
            createdAt: Self.fromUnixMillis(row["created_at"]),
            updatedAt: Self.fromUnixMillis(row["updated_at"]),
            memoryProcessingState: memoryState,
            attachmentLocalRelativePath: attachmentRel,
            attachmentKind: attachmentKind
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
