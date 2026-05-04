import Foundation
import GRDB

final class EmbeddingDebugService {
    private let dbQueue: DatabaseQueue
    private let jsonDecoder = JSONDecoder()

    init(dbQueue: DatabaseQueue) {
        self.dbQueue = dbQueue
    }

    func countThoughts() async throws -> Int {
        try await dbQueue.read { db in
            try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM thoughts") ?? 0
        }
    }

    func countEmbeddings() async throws -> Int {
        try await dbQueue.read { db in
            try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM thought_embeddings") ?? 0
        }
    }

    func findThoughtsMissingEmbeddings() async throws -> [Thought] {
        try await dbQueue.read { db in
            let rows = try Row.fetchAll(
                db,
                sql: """
                SELECT t.* FROM thoughts t
                LEFT JOIN thought_embeddings e ON e.thought_id = t.id
                WHERE e.thought_id IS NULL
                ORDER BY t.created_at DESC
                """
            )
            return rows.map { row in
                let stateColumn: String = (row["memory_processing_state"] as String?) ?? ThoughtMemoryProcessingState.complete.rawValue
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
                    tags: self.decodeTags(row["tags"]),
                    createdAt: Date(timeIntervalSince1970: TimeInterval((row["created_at"] as Int64)) / 1000.0),
                    updatedAt: Date(timeIntervalSince1970: TimeInterval((row["updated_at"] as Int64)) / 1000.0),
                    memoryProcessingState: memoryState,
                    attachmentLocalRelativePath: attachmentRel,
                    attachmentKind: attachmentKind
                )
            }
        }
    }

    func fetchLatestEmbeddingInfo() async throws -> String {
        try await dbQueue.read { db in
            guard let row = try Row.fetchOne(
                db,
                sql: """
                SELECT thought_id, model, dimensions, created_at
                FROM thought_embeddings
                ORDER BY created_at DESC
                LIMIT 1
                """
            ) else {
                return "No embeddings stored yet."
            }

            let thoughtId: String = row["thought_id"]
            let model: String = row["model"]
            let dimensions: Int = row["dimensions"]
            return "Latest embedding: thoughtId=\(thoughtId), model=\(model), dimensions=\(dimensions)"
        }
    }

    private func decodeTags(_ value: String) -> [String] {
        guard let data = value.data(using: .utf8), let tags = try? jsonDecoder.decode([String].self, from: data) else {
            return []
        }
        return tags
    }
}
