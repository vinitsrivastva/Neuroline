import Foundation

// Dup of main-app ``SharedImportPayload`` JSON (keep aligned when changing schema).

enum SharedImportConstants {
    /// Must match `com.apple.security.application-groups` in Neuroline.entitlements and NeurolineShareExtension.entitlements.
    static let appGroupIdentifier = "group.app.neuroline.mobile"
    static let pendingFolder = "shared_imports/pending"
    static let filesFolder = "shared_imports/files"
    static let maxBytesPerFile: Int64 = 50 * 1024 * 1024
    /// Fallback when Share Extension URL handoff fails; must match Neuroline main app.
    static let pendingPayloadUserDefaultsKey = "nl.shareImport.pendingPayloadId"
}

enum SharedImportItemType: String, Codable, Equatable {
    case text
    case url
    case image
    case pdf
    case document
    case html
    case markdown
    case unknown
}

struct SharedImportItem: Codable, Identifiable, Equatable {
    let id: UUID
    var type: SharedImportItemType
    var title: String?
    var text: String?
    var url: String?
    var fileName: String?
    var localFilePath: String?
    var utiType: String?
    var mimeType: String?
    var byteSize: Int?
    var originalSource: String?
}

struct SharedImportPayload: Codable, Equatable {
    let id: UUID
    var createdAt: TimeInterval
    var sourceApp: String?
    var userContextNote: String?
    var items: [SharedImportItem]
}

enum SharedImportPayloadCoder {
    static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.outputFormatting = [.sortedKeys]
        return e
    }()
}

enum ShareExtensionCleaner {
    static func purgeStaging(payloadId: UUID) {
        guard let root = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SharedImportConstants.appGroupIdentifier) else {
            return
        }
        let pendingJson = root
            .appendingPathComponent("shared_imports")
            .appendingPathComponent("pending")
            .appendingPathComponent("\(payloadId.uuidString).json")
        try? FileManager.default.removeItem(at: pendingJson)

        let files = root
            .appendingPathComponent("shared_imports")
            .appendingPathComponent("files")
            .appendingPathComponent(payloadId.uuidString)
        try? FileManager.default.removeItem(at: files)

        if let defs = UserDefaults(suiteName: SharedImportConstants.appGroupIdentifier),
           defs.string(forKey: SharedImportConstants.pendingPayloadUserDefaultsKey) == payloadId.uuidString {
            defs.removeObject(forKey: SharedImportConstants.pendingPayloadUserDefaultsKey)
            defs.synchronize()
        }
    }
}

enum ShareExtensionWriter {
    static func persist(_ payload: SharedImportPayload) throws {
        guard let root = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SharedImportConstants.appGroupIdentifier) else {
            throw NSError(domain: "ShareExtensionWriter", code: 1, userInfo: [NSLocalizedDescriptionKey: "App Group unavailable"])
        }
        let pending = root
            .appendingPathComponent("shared_imports")
            .appendingPathComponent("pending")
        try FileManager.default.createDirectory(at: pending, withIntermediateDirectories: true)
        let url = pending.appendingPathComponent("\(payload.id.uuidString).json")
        let data = try SharedImportPayloadCoder.encoder.encode(payload)
        try data.write(to: url, options: [.atomic])

        if let defs = UserDefaults(suiteName: SharedImportConstants.appGroupIdentifier) {
            defs.set(payload.id.uuidString, forKey: SharedImportConstants.pendingPayloadUserDefaultsKey)
            defs.synchronize()
        }
    }

    static func allocateFilesFolder(payloadId: UUID) throws -> URL {
        guard let root = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SharedImportConstants.appGroupIdentifier) else {
            throw NSError(domain: "ShareExtensionWriter", code: 2, userInfo: [NSLocalizedDescriptionKey: "App Group unavailable"])
        }
        let folder = root
            .appendingPathComponent("shared_imports")
            .appendingPathComponent("files")
            .appendingPathComponent(payloadId.uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    /// Returns path relative to the app group container root.
    static func relativeFilesPath(payloadId: UUID, fileName: String) -> String {
        "\(SharedImportConstants.filesFolder)/\(payloadId.uuidString)/\(fileName)"
    }
}
