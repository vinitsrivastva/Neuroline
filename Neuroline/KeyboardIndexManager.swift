import Foundation
import SQLite3

final class KeyboardIndexManager {
    static let shared = KeyboardIndexManager()

    private let appGroupId = SharedImportConstants.appGroupIdentifier
    private var db: OpaquePointer?

    private init() {}

    private var databasePath: String? {
        FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: appGroupId
        )?.appendingPathComponent("keyboard_index.sqlite").path
    }

    func openDatabase() -> Bool {
        if db != nil { return true }
        guard let path = databasePath else { return false }
        guard sqlite3_open_v2(path, &db, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE, nil) == SQLITE_OK else {
            return false
        }
        createTablesIfNeeded()
        return true
    }

    func close() {
        if let db {
            sqlite3_close(db)
            self.db = nil
        }
    }

    private func createTablesIfNeeded() {
        guard let db else { return }
        let createMemories = """
            CREATE TABLE IF NOT EXISTS keyboard_memories (
                id TEXT PRIMARY KEY,
                text TEXT NOT NULL,
                title TEXT,
                summary TEXT,
                created_at REAL NOT NULL,
                updated_at REAL,
                type TEXT,
                source TEXT
            );
            """
        sqlite3_exec(db, createMemories, nil, nil, nil)

        let createFTS = """
            CREATE VIRTUAL TABLE IF NOT EXISTS keyboard_memories_fts
            USING fts5(id UNINDEXED, text, title, summary, content=keyboard_memories, content_rowid=rowid);
            """
        sqlite3_exec(db, createFTS, nil, nil, nil)

        let createCaptures = """
            CREATE TABLE IF NOT EXISTS keyboard_captures (
                id TEXT PRIMARY KEY,
                text TEXT NOT NULL,
                created_at REAL NOT NULL
            );
            """
        sqlite3_exec(db, createCaptures, nil, nil, nil)

        let createIndex = """
            CREATE INDEX IF NOT EXISTS idx_km_created_at ON keyboard_memories(created_at);
            """
        sqlite3_exec(db, createIndex, nil, nil, nil)
    }

    func syncThought(id: String, content: String, summary: String?, type: String, source: String, tags: [String], createdAt: Date, updatedAt: Date) {
        guard openDatabase(), let db else { return }

        let title = tags.isEmpty ? nil : tags.joined(separator: ", ")
        let createdMs = createdAt.timeIntervalSince1970 * 1000
        let updatedMs = updatedAt.timeIntervalSince1970 * 1000

        let upsert = """
            INSERT INTO keyboard_memories (id, text, title, summary, created_at, updated_at, type, source)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
                text = excluded.text,
                title = excluded.title,
                summary = excluded.summary,
                updated_at = excluded.updated_at,
                type = excluded.type,
                source = excluded.source
            """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, upsert, -1, &stmt, nil) == SQLITE_OK else { return }
        defer { sqlite3_finalize(stmt) }

        sqlite3_bind_text(stmt, 1, (id as NSString).utf8String, -1, nil)
        sqlite3_bind_text(stmt, 2, (content as NSString).utf8String, -1, nil)
        if let title { sqlite3_bind_text(stmt, 3, (title as NSString).utf8String, -1, nil) }
        else { sqlite3_bind_null(stmt, 3) }
        if let summary { sqlite3_bind_text(stmt, 4, (summary as NSString).utf8String, -1, nil) }
        else { sqlite3_bind_null(stmt, 4) }
        sqlite3_bind_double(stmt, 5, createdMs)
        sqlite3_bind_double(stmt, 6, updatedMs)
        sqlite3_bind_text(stmt, 7, (type as NSString).utf8String, -1, nil)
        sqlite3_bind_text(stmt, 8, (source as NSString).utf8String, -1, nil)

        sqlite3_step(stmt)

        rebuildFTSEntry(id: id)
    }

    func removeThought(id: String) {
        guard openDatabase(), let db else { return }

        let deleteFTS = "DELETE FROM keyboard_memories_fts WHERE id = ?"
        var ftsStmt: OpaquePointer?
        if sqlite3_prepare_v2(db, deleteFTS, -1, &ftsStmt, nil) == SQLITE_OK {
            sqlite3_bind_text(ftsStmt, 1, (id as NSString).utf8String, -1, nil)
            sqlite3_step(ftsStmt)
        }
        sqlite3_finalize(ftsStmt)

        let deleteMemory = "DELETE FROM keyboard_memories WHERE id = ?"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, deleteMemory, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, (id as NSString).utf8String, -1, nil)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    func fullRebuild(thoughts: [(id: String, content: String, summary: String?, type: String, source: String, tags: [String], createdAt: Date, updatedAt: Date)]) {
        guard openDatabase(), let db else { return }

        sqlite3_exec(db, "DELETE FROM keyboard_memories_fts", nil, nil, nil)
        sqlite3_exec(db, "DELETE FROM keyboard_memories", nil, nil, nil)

        sqlite3_exec(db, "BEGIN TRANSACTION", nil, nil, nil)
        for t in thoughts {
            syncThought(id: t.id, content: t.content, summary: t.summary, type: t.type, source: t.source, tags: t.tags, createdAt: t.createdAt, updatedAt: t.updatedAt)
        }
        sqlite3_exec(db, "COMMIT", nil, nil, nil)
    }

    func consumeCaptures() -> [(id: String, text: String, createdAt: Date)] {
        guard openDatabase(), let db else { return [] }

        var results: [(id: String, text: String, createdAt: Date)] = []
        let sql = "SELECT id, text, created_at FROM keyboard_captures ORDER BY created_at DESC"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW {
                let id = String(cString: sqlite3_column_text(stmt, 0))
                let text = String(cString: sqlite3_column_text(stmt, 1))
                let ms = sqlite3_column_double(stmt, 2)
                results.append((id: id, text: text, createdAt: Date(timeIntervalSince1970: ms / 1000)))
            }
        }
        sqlite3_finalize(stmt)

        if !results.isEmpty {
            sqlite3_exec(db, "DELETE FROM keyboard_captures", nil, nil, nil)
        }

        return results
    }

    var indexExists: Bool {
        guard let path = databasePath else { return false }
        return FileManager.default.fileExists(atPath: path)
    }

    var memoryCount: Int {
        guard openDatabase(), let db else { return 0 }
        let sql = "SELECT count(*) FROM keyboard_memories"
        var stmt: OpaquePointer?
        defer { sqlite3_finalize(stmt) }
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK,
              sqlite3_step(stmt) == SQLITE_ROW else { return 0 }
        return Int(sqlite3_column_int(stmt, 0))
    }

    private func rebuildFTSEntry(id: String) {
        guard let db else { return }

        let deleteFTS = "DELETE FROM keyboard_memories_fts WHERE id = ?"
        var delStmt: OpaquePointer?
        if sqlite3_prepare_v2(db, deleteFTS, -1, &delStmt, nil) == SQLITE_OK {
            sqlite3_bind_text(delStmt, 1, (id as NSString).utf8String, -1, nil)
            sqlite3_step(delStmt)
        }
        sqlite3_finalize(delStmt)

        let insertFTS = """
            INSERT INTO keyboard_memories_fts (id, text, title, summary)
            SELECT id, text, title, summary FROM keyboard_memories WHERE id = ?
            """
        var insStmt: OpaquePointer?
        if sqlite3_prepare_v2(db, insertFTS, -1, &insStmt, nil) == SQLITE_OK {
            sqlite3_bind_text(insStmt, 1, (id as NSString).utf8String, -1, nil)
            sqlite3_step(insStmt)
        }
        sqlite3_finalize(insStmt)
    }
}
