import Foundation

enum SharedContainer {
    static let appGroupIdentifier = "group.app.neuroline.mobile"

    static var containerURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupIdentifier)
    }

    static var databasePath: String? {
        containerURL?.appendingPathComponent("keyboard_index.sqlite").path
    }

    static var indexExists: Bool {
        guard let path = databasePath else { return false }
        return FileManager.default.fileExists(atPath: path)
    }
}
