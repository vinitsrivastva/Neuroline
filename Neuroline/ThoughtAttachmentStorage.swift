import Foundation
import UIKit

/// Persists imported images and documents under Application Support (local only).
enum ThoughtAttachmentStorage {
    private static let folderName = "ThoughtAttachments"

    static func applicationSupportBase() throws -> URL {
        let urls = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
        guard let base = urls.first else {
            throw NSError(domain: "ThoughtAttachmentStorage", code: 1, userInfo: [NSLocalizedDescriptionKey: "Missing Application Support directory"])
        }
        let neuroline = base.appendingPathComponent("Neuroline", isDirectory: true)
        if !FileManager.default.fileExists(atPath: neuroline.path) {
            try FileManager.default.createDirectory(at: neuroline, withIntermediateDirectories: true)
        }
        return neuroline
    }

    /// Full file URL from a DB-relative path (e.g. `ThoughtAttachments/<id>/file.png`).
    static func resolvedFileURL(relativePath: String) throws -> URL {
        try applicationSupportBase().appendingPathComponent(relativePath)
    }

    /// Copies a file into `ThoughtAttachments/<thoughtId>/` and returns the path relative to Application Support `Neuroline/`.
    static func copyIntoThoughtFolder(from sourceURL: URL, thoughtId: String, preferredFileName: String) throws -> String {
        let base = try applicationSupportBase()
        let destDir = base.appendingPathComponent("\(folderName)/\(thoughtId)", isDirectory: true)
        if !FileManager.default.fileExists(atPath: destDir.path) {
            try FileManager.default.createDirectory(at: destDir, withIntermediateDirectories: true)
        }
        let safeName = sanitizeFileName(preferredFileName)
        var dest = destDir.appendingPathComponent(safeName)
        if FileManager.default.fileExists(atPath: dest.path) {
            let stem = (safeName as NSString).deletingPathExtension
            let ext = (safeName as NSString).pathExtension
            dest = destDir.appendingPathComponent("\(stem)-\(UUID().uuidString.prefix(6)).\(ext)")
        }
        try? FileManager.default.removeItem(at: dest)
        try FileManager.default.copyItem(at: sourceURL, to: dest)
        let rel = "\(folderName)/\(thoughtId)/\(dest.lastPathComponent)"
        return rel
    }

    static func removeFileIfExists(relativePath: String) {
        guard let url = try? resolvedFileURL(relativePath: relativePath) else { return }
        try? FileManager.default.removeItem(at: url)
        let parent = url.deletingLastPathComponent()
        if parent.lastPathComponent != folderName,
           FileManager.default.fileExists(atPath: parent.path) {
            let contents = (try? FileManager.default.contentsOfDirectory(atPath: parent.path)) ?? []
            if contents.isEmpty {
                try? FileManager.default.removeItem(at: parent)
            }
        }
    }

    static func loadUIImage(relativePath: String) -> UIImage? {
        guard let url = try? resolvedFileURL(relativePath: relativePath) else { return nil }
        return UIImage(contentsOfFile: url.path)
    }

    private static func sanitizeFileName(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "imported-\(UUID().uuidString.prefix(8))" }
        return (trimmed as NSString).lastPathComponent
    }
}
