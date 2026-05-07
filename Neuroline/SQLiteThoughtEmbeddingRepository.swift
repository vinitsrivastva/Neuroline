import Foundation
import GRDB

final class SQLiteThoughtEmbeddingRepository: ThoughtEmbeddingRepository {
    private let dbQueue: DatabaseQueue

    init(dbQueue: DatabaseQueue) {
        self.dbQueue = dbQueue
    }

    func upsertEmbedding(_ embedding: ThoughtEmbedding) async throws {
        let data = ThoughtEmbedding.vectorToData(embedding.vector)
        try await dbQueue.write { db in
            try db.execute(
                sql: """
                INSERT INTO thought_embeddings (thought_id, embedding, model, dimensions, created_at)
                VALUES (?, ?, ?, ?, ?)
                ON CONFLICT(thought_id) DO UPDATE SET
                    embedding = excluded.embedding,
                    model = excluded.model,
                    dimensions = excluded.dimensions,
                    created_at = excluded.created_at
                """,
                arguments: [
                    embedding.thoughtId,
                    data,
                    embedding.model,
                    embedding.dimensions,
                    Int64((embedding.createdAt.timeIntervalSince1970 * 1000).rounded())
                ]
            )
        }
    }

    func fetchEmbedding(thoughtId: String) async throws -> ThoughtEmbedding? {
        try await dbQueue.read { db in
            guard let row = try Row.fetchOne(
                db,
                sql: """
                SELECT thought_id, embedding, model, dimensions, created_at
                FROM thought_embeddings
                WHERE thought_id = ?
                """,
                arguments: [thoughtId]
            ) else {
                return nil
            }
            return try self.makeEmbedding(from: row)
        }
    }

    func fetchAllEmbeddings(model: String?) async throws -> [ThoughtEmbedding] {
        try await dbQueue.read { db in
            let rows: [Row]
            if let model {
                rows = try Row.fetchAll(
                    db,
                    sql: """
                    SELECT thought_id, embedding, model, dimensions, created_at
                    FROM thought_embeddings
                    WHERE model = ?
                    ORDER BY created_at DESC
                    """,
                    arguments: [model]
                )
            } else {
                rows = try Row.fetchAll(
                    db,
                    sql: """
                    SELECT thought_id, embedding, model, dimensions, created_at
                    FROM thought_embeddings
                    ORDER BY created_at DESC
                    """
                )
            }
            return try rows.map(self.makeEmbedding(from:))
        }
    }

    func fetchEmbeddings(thoughtIds: [String], model: String?) async throws -> [ThoughtEmbedding] {
        let ids = Array(Set(thoughtIds)).sorted()
        guard !ids.isEmpty else { return [] }
        return try await dbQueue.read { db in
            let placeholders = ids.map { _ in "?" }.joined(separator: ",")
            let rows: [Row]
            if let model {
                var arguments: [DatabaseValueConvertible] = [model]
                arguments.append(contentsOf: ids)
                rows = try Row.fetchAll(
                    db,
                    sql: """
                    SELECT thought_id, embedding, model, dimensions, created_at
                    FROM thought_embeddings
                    WHERE model = ? AND thought_id IN (\(placeholders))
                    ORDER BY created_at DESC
                    """,
                    arguments: StatementArguments(arguments)
                )
            } else {
                rows = try Row.fetchAll(
                    db,
                    sql: """
                    SELECT thought_id, embedding, model, dimensions, created_at
                    FROM thought_embeddings
                    WHERE thought_id IN (\(placeholders))
                    ORDER BY created_at DESC
                    """,
                    arguments: StatementArguments(ids)
                )
            }
            return try rows.map(self.makeEmbedding(from:))
        }
    }

    func deleteEmbedding(thoughtId: String) async throws {
        try await dbQueue.write { db in
            try db.execute(sql: "DELETE FROM thought_embeddings WHERE thought_id = ?", arguments: [thoughtId])
        }
    }

    private func makeEmbedding(from row: Row) throws -> ThoughtEmbedding {
        let data: Data = row["embedding"]
        let vector = ThoughtEmbedding.dataToVector(data)
        guard !vector.isEmpty else {
            throw ThoughtEmbeddingRepositoryError.malformedEmbeddingData
        }

        let dimensions: Int = row["dimensions"]
        guard vector.count == dimensions else {
            throw ThoughtEmbeddingRepositoryError.dimensionsMismatch
        }

        let createdMillis: Int64 = row["created_at"]
        return ThoughtEmbedding(
            thoughtId: row["thought_id"],
            vector: vector,
            model: row["model"],
            dimensions: dimensions,
            createdAt: Date(timeIntervalSince1970: TimeInterval(createdMillis) / 1000.0)
        )
    }
}
