import Foundation
import GRDB

final class SQLiteThoughtReminderRepository: ThoughtReminderRepository {
    private let dbQueue: DatabaseQueue

    init(dbQueue: DatabaseQueue) {
        self.dbQueue = dbQueue
    }

    func fetchReminder(forThoughtId thoughtId: String) async throws -> ThoughtReminder? {
        try await dbQueue.read { db in
            guard let row = try Row.fetchOne(
                db,
                sql: """
                SELECT id, thought_id, notification_id, scheduled_at, privacy_mode, created_at, updated_at
                FROM thought_reminders
                WHERE thought_id = ?
                """,
                arguments: [thoughtId]
            ) else {
                return nil
            }
            return Self.makeReminder(from: row)
        }
    }

    func fetchAllReminders() async throws -> [ThoughtReminder] {
        try await dbQueue.read { db in
            let rows = try Row.fetchAll(
                db,
                sql: """
                SELECT id, thought_id, notification_id, scheduled_at, privacy_mode, created_at, updated_at
                FROM thought_reminders
                ORDER BY scheduled_at ASC
                """
            )
            return rows.map(Self.makeReminder(from:))
        }
    }

    func saveReminder(_ reminder: ThoughtReminder) async throws {
        try await dbQueue.write { db in
            try db.execute(
                sql: """
                INSERT INTO thought_reminders (
                    id, thought_id, notification_id, scheduled_at, priority, privacy_mode, created_at, updated_at
                )
                VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT(thought_id) DO UPDATE SET
                    id = excluded.id,
                    notification_id = excluded.notification_id,
                    scheduled_at = excluded.scheduled_at,
                    priority = excluded.priority,
                    privacy_mode = excluded.privacy_mode,
                    updated_at = excluded.updated_at
                """,
                arguments: [
                    reminder.id,
                    reminder.thoughtId,
                    reminder.notificationId,
                    Self.milliseconds(reminder.scheduledAt),
                    "normal",
                    reminder.privacyMode.rawValue,
                    Self.milliseconds(reminder.createdAt),
                    Self.milliseconds(reminder.updatedAt)
                ]
            )
        }
    }

    func deleteReminder(thoughtId: String) async throws {
        try await dbQueue.write { db in
            try db.execute(
                sql: "DELETE FROM thought_reminders WHERE thought_id = ?",
                arguments: [thoughtId]
            )
        }
    }

    func isPinnedToHomeScreen(thoughtId: String) async throws -> Bool {
        try await dbQueue.read { db in
            try Int.fetchOne(
                db,
                sql: "SELECT COUNT(*) FROM widget_pins WHERE thought_id = ?",
                arguments: [thoughtId]
            ) ?? 0 > 0
        }
    }

    func fetchHomeScreenPinIds() async throws -> [String] {
        try await dbQueue.read { db in
            try String.fetchAll(
                db,
                sql: """
                SELECT thought_id
                FROM widget_pins
                ORDER BY pinned_at DESC
                """
            )
        }
    }

    func pinToHomeScreen(id: String, privacyMode: ReminderPrivacyMode, at date: Date) async throws {
        try await dbQueue.write { db in
            try db.execute(
                sql: """
                INSERT INTO widget_pins (thought_id, pinned_at, privacy_mode)
                VALUES (?, ?, ?)
                ON CONFLICT(thought_id) DO UPDATE SET
                    pinned_at = excluded.pinned_at,
                    privacy_mode = excluded.privacy_mode
                """,
                arguments: [id, Self.milliseconds(date), privacyMode.rawValue]
            )
        }
    }

    func unpinFromHomeScreen(id: String) async throws {
        try await dbQueue.write { db in
            try db.execute(
                sql: "DELETE FROM widget_pins WHERE thought_id = ?",
                arguments: [id]
            )
        }
    }

    func updateHomeScreenPrivacy(_ privacyMode: ReminderPrivacyMode, thoughtId: String) async throws {
        try await dbQueue.write { db in
            try db.execute(
                sql: "UPDATE widget_pins SET privacy_mode = ? WHERE thought_id = ?",
                arguments: [privacyMode.rawValue, thoughtId]
            )
        }
    }

    func fetchLiveReminder() async throws -> LiveReminderRecord? {
        try await dbQueue.read { db in
            guard let row = try Row.fetchOne(
                db,
                sql: """
                SELECT thought_id, activity_id, privacy_mode, started_at
                FROM thought_live_reminders
                ORDER BY started_at DESC
                LIMIT 1
                """
            ) else {
                return nil
            }
            return Self.makeLiveReminder(from: row)
        }
    }

    func isOnLockScreen(thoughtId: String) async throws -> Bool {
        try await dbQueue.read { db in
            try Int.fetchOne(
                db,
                sql: "SELECT COUNT(*) FROM thought_live_reminders WHERE thought_id = ?",
                arguments: [thoughtId]
            ) ?? 0 > 0
        }
    }

    func replaceLiveReminder(_ record: LiveReminderRecord) async throws {
        try await dbQueue.write { db in
            try db.execute(sql: "DELETE FROM thought_live_reminders")
            try db.execute(
                sql: """
                INSERT INTO thought_live_reminders (thought_id, activity_id, privacy_mode, started_at)
                VALUES (?, ?, ?, ?)
                """,
                arguments: [
                    record.thoughtId,
                    record.activityId,
                    record.privacyMode.rawValue,
                    Self.milliseconds(record.startedAt)
                ]
            )
        }
    }

    func clearLiveReminder() async throws {
        try await dbQueue.write { db in
            try db.execute(sql: "DELETE FROM thought_live_reminders")
        }
    }

    nonisolated private static func makeReminder(from row: Row) -> ThoughtReminder {
        let scheduledMs: Int64 = row["scheduled_at"]
        let createdMs: Int64 = row["created_at"]
        let updatedMs: Int64 = row["updated_at"]
        let privacyRaw: String = row["privacy_mode"]
        return ThoughtReminder(
            id: row["id"],
            thoughtId: row["thought_id"],
            notificationId: row["notification_id"],
            scheduledAt: date(fromMilliseconds: scheduledMs),
            privacyMode: ReminderPrivacyMode(rawValue: privacyRaw) ?? .hideText,
            createdAt: date(fromMilliseconds: createdMs),
            updatedAt: date(fromMilliseconds: updatedMs)
        )
    }

    nonisolated private static func makeLiveReminder(from row: Row) -> LiveReminderRecord {
        let startedMs: Int64 = row["started_at"]
        let privacyRaw: String = (row["privacy_mode"] as String?) ?? ReminderPrivacyMode.hideText.rawValue
        return LiveReminderRecord(
            thoughtId: row["thought_id"],
            activityId: row["activity_id"],
            privacyMode: ReminderPrivacyMode(rawValue: privacyRaw) ?? .hideText,
            startedAt: date(fromMilliseconds: startedMs)
        )
    }

    nonisolated private static func milliseconds(_ date: Date) -> Int64 {
        Int64((date.timeIntervalSince1970 * 1000).rounded())
    }

    nonisolated private static func date(fromMilliseconds ms: Int64) -> Date {
        Date(timeIntervalSince1970: TimeInterval(ms) / 1000)
    }
}
