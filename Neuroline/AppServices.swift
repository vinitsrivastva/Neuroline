import Foundation

final class AppServices {
    static let shared = AppServices()

    let database: LocalDatabase
    let thoughtRepository: ThoughtRepository

    private init() {
        do {
            let database = try LocalDatabase()
            self.database = database
            self.thoughtRepository = SQLiteThoughtRepository(dbQueue: database.dbQueue)
        } catch {
            fatalError("Failed to initialize local SQLite database: \(error)")
        }
    }
}
