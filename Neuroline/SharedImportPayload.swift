import Foundation

// MARK: - Share handoff (main app + Share Extension; keep JSON fields in sync)

enum SharedImportConstants {
    /// Must match `com.apple.security.application-groups` in Neuroline.entitlements and NeurolineShareExtension.entitlements.
    static let appGroupIdentifier = "group.app.neuroline.mobile"
    static let pendingFolder = "shared_imports/pending"
    static let completedFolder = "shared_imports/completed"
    static let filesFolder = "shared_imports/files"
    static let maxBytesPerFile: Int64 = 50 * 1024 * 1024
    /// Fallback when Share Extension URL handoff fails; must match NeurolineShareExtension.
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
    /// Path relative to the app group container root.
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

enum ShareImportDeepLink {
    static func payloadId(from url: URL) -> UUID? {
        if url.scheme == "neuroline", url.host == "import" {
            return queryPayloadId(from: url)
        }
        if url.scheme == "https", url.host == "neuroline.app",
           url.path == "/import" || url.path.hasPrefix("/import") {
            return queryPayloadId(from: url)
        }
        return nil
    }

    private static func queryPayloadId(from url: URL) -> UUID? {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        let queryItems = components.queryItems ?? []
        let pid = queryItems.first(where: { $0.name.lowercased() == "payloadid" })?.value
        guard let pid, let uuid = UUID(uuidString: pid) else { return nil }
        return uuid
    }
}

enum SharedImportPayloadCoder {
    static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.outputFormatting = [.sortedKeys]
        return e
    }()

    static let decoder = JSONDecoder()
}
