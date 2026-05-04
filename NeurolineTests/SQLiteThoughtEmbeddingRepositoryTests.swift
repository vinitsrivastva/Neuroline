import Foundation
import GRDB
import Testing
@testable import Neuroline

struct SQLiteThoughtEmbeddingRepositoryTests {
    @Test
    func saveAndFetchEmbedding() async throws {
        let dbQueue = try makeInMemoryDatabase()
        let repository = SQLiteThoughtEmbeddingRepository(dbQueue: dbQueue)
        let thoughtId = try await insertThought(dbQueue: dbQueue, content: "I feel calm after writing this")

        let embedding = ThoughtEmbedding(
            thoughtId: thoughtId,
            vector: [Float](repeating: 0.25, count: 128),
            model: "placeholder-hash-embedding-v1",
            dimensions: 128,
            createdAt: Date()
        )

        try await repository.upsertEmbedding(embedding)
        let fetched = try await repository.fetchEmbedding(thoughtId: thoughtId)

        #expect(fetched != nil)
        #expect(fetched?.vector.count == 128)
        #expect(fetched?.model == "placeholder-hash-embedding-v1")
        #expect(fetched?.dimensions == 128)
    }

    @Test
    func upsertReplacesExistingEmbedding() async throws {
        let dbQueue = try makeInMemoryDatabase()
        let repository = SQLiteThoughtEmbeddingRepository(dbQueue: dbQueue)
        let thoughtId = try await insertThought(dbQueue: dbQueue, content: "I need to remember this idea")

        let first = ThoughtEmbedding(
            thoughtId: thoughtId,
            vector: [Float](repeating: 0.1, count: 128),
            model: "placeholder-hash-embedding-v1",
            dimensions: 128,
            createdAt: Date()
        )
        let second = ThoughtEmbedding(
            thoughtId: thoughtId,
            vector: [Float](repeating: 0.2, count: 128),
            model: "placeholder-hash-embedding-v1",
            dimensions: 128,
            createdAt: Date().addingTimeInterval(1)
        )

        try await repository.upsertEmbedding(first)
        try await repository.upsertEmbedding(second)

        let fetched = try await repository.fetchEmbedding(thoughtId: thoughtId)
        #expect(fetched?.vector.first == 0.2)
    }

    @Test
    func deleteRemovesEmbedding() async throws {
        let dbQueue = try makeInMemoryDatabase()
        let repository = SQLiteThoughtEmbeddingRepository(dbQueue: dbQueue)
        let thoughtId = try await insertThought(dbQueue: dbQueue, content: "A thought to remove")

        let embedding = ThoughtEmbedding(
            thoughtId: thoughtId,
            vector: [Float](repeating: 0.33, count: 128),
            model: "placeholder-hash-embedding-v1",
            dimensions: 128,
            createdAt: Date()
        )

        try await repository.upsertEmbedding(embedding)
        try await repository.deleteEmbedding(thoughtId: thoughtId)
        let fetched = try await repository.fetchEmbedding(thoughtId: thoughtId)

        #expect(fetched == nil)
    }
}

private func makeInMemoryDatabase() throws -> DatabaseQueue {
    let dbQueue = try DatabaseQueue(path: ":memory:")
    try NeurolineDatabaseMigrator.makeMigrator().migrate(dbQueue)
    return dbQueue
}

private func insertThought(dbQueue: DatabaseQueue, content: String) async throws -> String {
    let id = UUID().uuidString
    let now = Int64((Date().timeIntervalSince1970 * 1000).rounded())
    let tags = "[\"thought\"]"

    try await dbQueue.write { db in
        try db.execute(
            sql: """
            INSERT INTO thoughts (id, content, source, type, summary, tags, created_at, updated_at,
                memory_processing_state, attachment_local_relative_path, attachment_kind)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            arguments: [
                id, content, "text", "thought", nil, tags, now, now,
                ThoughtMemoryProcessingState.complete.rawValue, nil, nil
            ]
        )
    }
    return id
}
