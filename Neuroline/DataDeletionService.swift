import Foundation
import GRDB

final class DataDeletionService {
    private let dbQueue: DatabaseQueue

    init(dbQueue: DatabaseQueue = AppServices.shared.database.dbQueue) {
        self.dbQueue = dbQueue
    }

    func deleteAllUserData() async throws {
        await AppServices.shared.thoughtRemindMeService.clearAllRemindersAndPins()
        try await dbQueue.write { db in
            try db.execute(sql: "DELETE FROM memory_insights")
            try db.execute(sql: "DELETE FROM memory_links")
            try db.execute(sql: "DELETE FROM thought_embeddings")
            try db.execute(sql: "DELETE FROM voice_notes")
            try db.execute(sql: "DELETE FROM thought_reminders")
            try db.execute(sql: "DELETE FROM widget_pins")
            try db.execute(sql: "DELETE FROM thought_live_reminders")
            try db.execute(sql: "DELETE FROM thoughts")
        }
        KeyboardIndexManager.shared.fullRebuild(thoughts: [])
        clearTemporaryVoiceFiles()
        NotificationCenter.default.post(name: .thoughtsDidChange, object: nil)
    }

    private func clearTemporaryVoiceFiles() {
        let temp = FileManager.default.temporaryDirectory
        guard let files = try? FileManager.default.contentsOfDirectory(at: temp, includingPropertiesForKeys: nil) else { return }
        for file in files where file.lastPathComponent.hasPrefix("mindline_voice_") && file.pathExtension == "wav" {
            try? FileManager.default.removeItem(at: file)
        }
    }
}
