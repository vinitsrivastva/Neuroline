import Foundation

/// Reads and cleans up payloads written by Neuroline Share Extension via the shared App Group.
enum SharedImportPayloadStore {
    static func containerURL() -> URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SharedImportConstants.appGroupIdentifier)
    }

    static func pendingJSONURL(payloadId: UUID) -> URL? {
        guard let root = containerURL() else { return nil }
        return root
            .appendingPathComponent("shared_imports")
            .appendingPathComponent("pending")
            .appendingPathComponent("\(payloadId.uuidString).json")
    }

    static func filesDirectory(payloadId: UUID) -> URL? {
        guard let root = containerURL() else { return nil }
        return root
            .appendingPathComponent("shared_imports")
            .appendingPathComponent("files")
            .appendingPathComponent(payloadId.uuidString)
    }

    static func loadPendingPayload(id: UUID) -> SharedImportPayload? {
        guard let url = pendingJSONURL(payloadId: id),
              FileManager.default.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        return try? SharedImportPayloadCoder.decoder.decode(SharedImportPayload.self, from: data)
    }

    static func resolveFileURL(relativePath: String) -> URL? {
        guard let root = containerURL() else { return nil }
        let trimmed = relativePath.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        var url = root
        for segment in trimmed.split(separator: "/").map(String.init) where !segment.isEmpty {
            url = url.appendingPathComponent(segment)
        }
        return url
    }

    /// After successful import, remove JSON and staged files from the shared container.
    static func purgePayload(id: UUID) {
        guard let root = containerURL() else { return }

        if let json = pendingJSONURL(payloadId: id) {
            try? FileManager.default.removeItem(at: json)
        }

        let done = root
            .appendingPathComponent("shared_imports")
            .appendingPathComponent("completed")
            .appendingPathComponent("\(id.uuidString).json")
        try? FileManager.default.removeItem(at: done)

        filesDirectory(payloadId: id).map { try? FileManager.default.removeItem(at: $0) }
    }

    static func movePendingToCompleted(id: UUID) {
        guard let pending = pendingJSONURL(payloadId: id),
              let data = try? Data(contentsOf: pending),
              let root = containerURL() else {
            return
        }
        let completedDir = root
            .appendingPathComponent("shared_imports")
            .appendingPathComponent("completed")
        try? FileManager.default.createDirectory(at: completedDir, withIntermediateDirectories: true)
        let dest = completedDir.appendingPathComponent("\(id.uuidString).json")
        try? data.write(to: dest)
        try? FileManager.default.removeItem(at: pending)
    }
}
