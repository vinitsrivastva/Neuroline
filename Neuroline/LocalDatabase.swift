import Foundation
import GRDB

final class LocalDatabase {
    let dbQueue: DatabaseQueue

    init() throws {
        // Local-first private SQLite storage.
        // No cloud sync and no server calls are used.
        let appSupport = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let directory = appSupport.appendingPathComponent("Neuroline", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let dbURL = directory.appendingPathComponent("neuroline.sqlite")

        dbQueue = try DatabaseQueue(path: dbURL.path)
        try NeurolineDatabaseMigrator.makeMigrator().migrate(dbQueue)
    }
}
