import Foundation
import SQLite3

final class KeyboardMemoryRepository {

    private var db: OpaquePointer?
    private var isOpen = false

    func openIfNeeded() -> Bool {
        if isOpen { return true }
        guard let path = SharedContainer.databasePath,
              FileManager.default.fileExists(atPath: path) else { return false }

        if sqlite3_open_v2(path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK {
            isOpen = true
            return true
        }
        return false
    }

    func close() {
        if isOpen, let db {
            sqlite3_close(db)
            self.db = nil
            isOpen = false
        }
    }

    deinit { close() }

    func searchMemories(query: String, limit: Int = 8) -> [KeyboardMemory] {
        guard openIfNeeded(), let db else { return [] }

        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return recentMemories(limit: limit) }

        let ftsAvailable = tableExists("keyboard_memories_fts")
        var results: [KeyboardMemory] = []

        if ftsAvailable {
            let ftsQuery = trimmed.split(separator: " ").map { "\($0)*" }.joined(separator: " ")
            let sql = """
                SELECT m.id, m.text, m.title, m.summary, m.created_at, m.updated_at, m.type, m.source
                FROM keyboard_memories_fts f
                JOIN keyboard_memories m ON f.id = m.id
                WHERE keyboard_memories_fts MATCH ?
                ORDER BY rank
                LIMIT ?
                """
            results = executeQuery(sql, params: [ftsQuery, String(limit)])
        }

        if results.isEmpty {
            let sql = """
                SELECT id, text, title, summary, created_at, updated_at, type, source
                FROM keyboard_memories
                WHERE text LIKE ? OR title LIKE ? OR summary LIKE ?
                ORDER BY created_at DESC
                LIMIT ?
                """
            let like = "%\(trimmed)%"
            results = executeQuery(sql, params: [like, like, like, String(limit)])
        }

        return results
    }

    func recentMemories(limit: Int = 10) -> [KeyboardMemory] {
        guard openIfNeeded(), let db else { return [] }
        let sql = """
            SELECT id, text, title, summary, created_at, updated_at, type, source
            FROM keyboard_memories
            ORDER BY created_at DESC
            LIMIT ?
            """
        return executeQuery(sql, params: [String(limit)])
    }

    func saveCapture(text: String) -> Bool {
        guard let path = SharedContainer.databasePath else { return false }

        var writeDb: OpaquePointer?
        guard sqlite3_open_v2(path, &writeDb, SQLITE_OPEN_READWRITE, nil) == SQLITE_OK,
              let writeDb else { return false }
        defer { sqlite3_close(writeDb) }

        let id = UUID().uuidString
        let now = Date().timeIntervalSince1970 * 1000

        let sql = """
            INSERT INTO keyboard_captures (id, text, created_at)
            VALUES (?, ?, ?)
            """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(writeDb, sql, -1, &stmt, nil) == SQLITE_OK else { return false }
        defer { sqlite3_finalize(stmt) }

        sqlite3_bind_text(stmt, 1, (id as NSString).utf8String, -1, nil)
        sqlite3_bind_text(stmt, 2, (text as NSString).utf8String, -1, nil)
        sqlite3_bind_double(stmt, 3, now)

        return sqlite3_step(stmt) == SQLITE_DONE
    }

    private func tableExists(_ name: String) -> Bool {
        guard let db else { return false }
        let sql = "SELECT count(*) FROM sqlite_master WHERE type='table' AND name=?"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return false }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_text(stmt, 1, (name as NSString).utf8String, -1, nil)
        if sqlite3_step(stmt) == SQLITE_ROW {
            return sqlite3_column_int(stmt, 0) > 0
        }
        return false
    }

    private func executeQuery(_ sql: String, params: [String]) -> [KeyboardMemory] {
        guard let db else { return [] }
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }
        defer { sqlite3_finalize(stmt) }

        for (i, p) in params.enumerated() {
            sqlite3_bind_text(stmt, Int32(i + 1), (p as NSString).utf8String, -1, nil)
        }

        var results: [KeyboardMemory] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            let id = String(cString: sqlite3_column_text(stmt, 0))
            let text = String(cString: sqlite3_column_text(stmt, 1))
            let title = columnText(stmt, 2)
            let summary = columnText(stmt, 3)
            let createdMs = sqlite3_column_double(stmt, 4)
            let updatedMs = sqlite3_column_double(stmt, 5)
            let type = columnText(stmt, 6)
            let source = columnText(stmt, 7)

            results.append(KeyboardMemory(
                id: id,
                text: text,
                title: title,
                summary: summary,
                createdAt: Date(timeIntervalSince1970: createdMs / 1000),
                updatedAt: updatedMs > 0 ? Date(timeIntervalSince1970: updatedMs / 1000) : nil,
                type: type,
                source: source
            ))
        }
        return results
    }

    private func columnText(_ stmt: OpaquePointer?, _ index: Int32) -> String? {
        guard let cStr = sqlite3_column_text(stmt, index) else { return nil }
        return String(cString: cStr)
    }
}
