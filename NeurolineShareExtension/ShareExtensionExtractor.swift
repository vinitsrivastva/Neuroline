import UIKit
import UniformTypeIdentifiers

private extension String {
    var nl_trimmedNonEmpty: String? {
        let t = trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    }
}

enum ShareExtensionExtractor {

    static func plainAttributedBody(from item: NSExtensionItem) -> String? {
        item.attributedContentText?.string.nl_trimmedNonEmpty
    }

    static func importItem(from provider: NSItemProvider, payloadId: UUID, suggestedTitle: String?) async -> SharedImportItem? {
        if provider.hasItemConformingToTypeIdentifier(UTType.pdf.identifier) {
            return await persistPDF(provider: provider, payloadId: payloadId, suggestedTitle: suggestedTitle)
        }

        let imageIds = [
            UTType.image.identifier,
            UTType.jpeg.identifier,
            UTType.png.identifier,
            UTType.heic.identifier,
            UTType.gif.identifier,
            UTType.webP.identifier,
        ]
        for typeId in imageIds where provider.hasItemConformingToTypeIdentifier(typeId) {
            if let item = await persistImage(provider: provider, payloadId: payloadId, typeId: typeId, suggestedTitle: suggestedTitle) {
                return item
            }
        }

        // Apple Notes attaches public.url alongside rich/plain text — prefer readable body before link-only import.
        let attributedTypeIdentifiers = sharedAttributedStringTypeIdentifiers()
        for attrId in attributedTypeIdentifiers where provider.hasItemConformingToTypeIdentifier(attrId) {
            guard let att = await loadNSAttributedString(provider: provider, typeId: attrId),
                  let txt = att.string.nl_trimmedNonEmpty
            else { continue }
            return SharedImportItem(
                id: UUID(),
                type: .text,
                title: suggestedTitle,
                text: txt,
                url: nil,
                fileName: nil,
                localFilePath: nil,
                utiType: attrId,
                mimeType: nil,
                byteSize: txt.utf8.count,
                originalSource: suggestedTitle
            )
        }

        if provider.hasItemConformingToTypeIdentifier(UTType.html.identifier),
           let html = await loadBridgedPlainText(provider: provider, typeId: UTType.html.identifier),
           let body = stripHTML(html).nl_trimmedNonEmpty {
            return SharedImportItem(
                id: UUID(),
                type: .html,
                title: suggestedTitle,
                text: body,
                url: nil,
                fileName: nil,
                localFilePath: nil,
                utiType: UTType.html.identifier,
                mimeType: "text/html",
                byteSize: body.utf8.count,
                originalSource: suggestedTitle
            )
        }

        let textIds: [String] = [
            UTType.plainText.identifier,
            UTType.utf8PlainText.identifier,
            UTType.text.identifier,
            "net.daringfireball.markdown",
        ]
        for typeId in textIds where provider.hasItemConformingToTypeIdentifier(typeId) {
            guard let s = await loadBridgedPlainText(provider: provider, typeId: typeId)?.nl_trimmedNonEmpty else { continue }
            let isMd = typeId == "net.daringfireball.markdown"
            return SharedImportItem(
                id: UUID(),
                type: isMd ? .markdown : .text,
                title: suggestedTitle,
                text: s,
                url: nil,
                fileName: nil,
                localFilePath: nil,
                utiType: typeId,
                mimeType: isMd ? "text/markdown" : "text/plain",
                byteSize: s.utf8.count,
                originalSource: suggestedTitle
            )
        }

        if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier),
           let link = await loadURL(provider: provider, suggestedTitle: suggestedTitle) {
            return link
        }

        let fileIds = [
            UTType.data.identifier,
            UTType.item.identifier,
            UTType.content.identifier,
            UTType.fileURL.identifier
        ]
        for fid in fileIds where provider.hasItemConformingToTypeIdentifier(fid) {
            guard let src = await loadAsURL(provider: provider, typeId: fid) else { continue }
            if let imported = try? await copyGenericFile(url: src, payloadId: payloadId, suggestedTitle: suggestedTitle) {
                return imported
            }
        }

        return nil
    }

    // MARK: - Small helpers

    private static func stripHTML(_ raw: String) -> String {
        raw.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
    }

    /// Utis Notes commonly uses (`flat-rtfd`) plus standard RTF/RTFD — try in roughly best-for-Notes order.
    private static func sharedAttributedStringTypeIdentifiers() -> [String] {
        [
            "com.apple.flat-rtfd",
            UTType.rtf.identifier,
            UTType.rtfd.identifier,
        ]
    }

    /// Text providers often vend `NSData` or a sandbox `NSURL` reference — not only NSString.
    private static func loadBridgedPlainText(provider: NSItemProvider, typeId: String) async -> String? {
        await withCheckedContinuation { cont in
            provider.loadItem(forTypeIdentifier: typeId, options: nil) { item, _ in
                if let s = item as? String {
                    cont.resume(returning: s)
                    return
                }
                if let s = item as? NSString {
                    cont.resume(returning: String(s))
                    return
                }
                if let data = item as? Data {
                    let decoded =
                        String(data: data, encoding: .utf8)
                        ?? String(data: data, encoding: .utf16)
                        ?? String(decoding: data, as: UTF8.self)
                    cont.resume(returning: decoded)
                    return
                }
                if let url = item as? URL {
                    let started = url.startAccessingSecurityScopedResource()
                    defer { if started { url.stopAccessingSecurityScopedResource() } }
                    guard let data = try? Data(contentsOf: url) else {
                        cont.resume(returning: nil)
                        return
                    }
                    let decoded =
                        String(data: data, encoding: .utf8)
                        ?? String(data: data, encoding: .utf16)
                    cont.resume(returning: decoded)
                    return
                }
                cont.resume(returning: nil)
            }
        }
    }

    private static func attributedStringFromFlexData(_ data: Data) -> NSAttributedString? {
        let docOrders: [[NSAttributedString.DocumentReadingOptionKey: Any]] = [
            [.documentType: NSAttributedString.DocumentType.rtf],
            [.documentType: NSAttributedString.DocumentType.rtfd],
        ]
        for opts in docOrders {
            if let a = try? NSAttributedString(data: data, options: opts, documentAttributes: nil),
               a.string.nl_trimmedNonEmpty != nil {
                return a
            }
        }
        return nil
    }

    private static func loadURL(provider: NSItemProvider, suggestedTitle: String?) async -> SharedImportItem? {
        await withCheckedContinuation { cont in
            provider.loadItem(forTypeIdentifier: UTType.url.identifier, options: nil) { item, _ in
                if let url = item as? URL {
                    let s = url.absoluteString
                    cont.resume(
                        returning: SharedImportItem(
                            id: UUID(),
                            type: .url,
                            title: suggestedTitle ?? url.host ?? "Link",
                            text: nil,
                            url: s,
                            fileName: nil,
                            localFilePath: nil,
                            utiType: UTType.url.identifier,
                            mimeType: nil,
                            byteSize: s.utf8.count,
                            originalSource: suggestedTitle
                        )
                    )
                    return
                }
                if let s = (item as? String)?.nl_trimmedNonEmpty {
                    cont.resume(
                        returning: SharedImportItem(
                            id: UUID(),
                            type: .url,
                            title: suggestedTitle ?? "Link",
                            text: nil,
                            url: s,
                            fileName: nil,
                            localFilePath: nil,
                            utiType: UTType.url.identifier,
                            mimeType: nil,
                            byteSize: s.utf8.count,
                            originalSource: suggestedTitle
                        )
                    )
                    return
                }
                cont.resume(returning: nil)
            }
        }
    }

    private static func loadNSAttributedString(provider: NSItemProvider, typeId: String) async -> NSAttributedString? {
        await withCheckedContinuation { (cont: CheckedContinuation<NSAttributedString?, Never>) in
            provider.loadItem(forTypeIdentifier: typeId, options: nil) { item, _ in
                if let a = item as? NSAttributedString {
                    cont.resume(returning: a)
                    return
                }
                if let d = item as? Data {
                    if let a = attributedStringFromFlexData(d) {
                        cont.resume(returning: a)
                    } else {
                        cont.resume(returning: nil)
                    }
                    return
                }
                if let url = item as? URL {
                    let started = url.startAccessingSecurityScopedResource()
                    defer { if started { url.stopAccessingSecurityScopedResource() } }
                    let fromPackage: NSAttributedString? = {
                        for opts: [NSAttributedString.DocumentReadingOptionKey: Any] in [
                            [.documentType: NSAttributedString.DocumentType.rtfd],
                            [.documentType: NSAttributedString.DocumentType.rtf],
                        ] {
                            if let a = try? NSAttributedString(url: url, options: opts, documentAttributes: nil),
                               a.string.nl_trimmedNonEmpty != nil {
                                return a
                            }
                        }
                        return nil
                    }()
                    if let fromPackage {
                        cont.resume(returning: fromPackage)
                        return
                    }
                    if let raw = try? Data(contentsOf: url), let a = attributedStringFromFlexData(raw) {
                        cont.resume(returning: a)
                    } else {
                        cont.resume(returning: nil)
                    }
                    return
                }
                cont.resume(returning: nil)
            }
        }
    }

    private static func loadAsURL(provider: NSItemProvider, typeId: String) async -> URL? {
        await withCheckedContinuation { cont in
            provider.loadItem(forTypeIdentifier: typeId, options: nil) { item, _ in
                if let u = item as? URL {
                    cont.resume(returning: u)
                } else {
                    cont.resume(returning: nil)
                }
            }
        }
    }

    private static func persistPDF(provider: NSItemProvider, payloadId: UUID, suggestedTitle: String?) async -> SharedImportItem? {
        if let url = await loadAsURL(provider: provider, typeId: UTType.pdf.identifier) {
            return try? await copyGenericFile(url: url, payloadId: payloadId, suggestedTitle: suggestedTitle, hintType: .pdf)
        }
        if let data = await loadData(provider: provider, typeId: UTType.pdf.identifier) {
            let stem = (suggestedTitle ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let base = stem.isEmpty ? "document" : stem
            return try? persistDataBlob(
                data: data,
                payloadId: payloadId,
                fileName: "\(base).pdf",
                type: .pdf,
                uti: UTType.pdf.identifier
            )
        }
        return nil
    }

    private static func persistImage(
        provider: NSItemProvider,
        payloadId: UUID,
        typeId: String,
        suggestedTitle: String?
    ) async -> SharedImportItem? {
        if let url = await loadAsURL(provider: provider, typeId: typeId) {
            return try? await copyGenericFile(url: url, payloadId: payloadId, suggestedTitle: suggestedTitle, hintType: .image)
        }
        let image: UIImage? = await withCheckedContinuation { cont in
            DispatchQueue.main.async {
                provider.loadObject(ofClass: UIImage.self) { obj, _ in
                    cont.resume(returning: obj as? UIImage)
                }
            }
        }
        guard let ui = image else { return nil }
        guard let data = ui.jpegData(compressionQuality: 0.9) ?? ui.pngData() else { return nil }
        guard UInt64(data.count) <= UInt64(max(1, SharedImportConstants.maxBytesPerFile)) else { return nil }

        let name: String
        if let t = suggestedTitle?.nl_trimmedNonEmpty {
            name = safeFileName(from: "\(t).jpg", fallback: "photo-\(UUID().uuidString.prefix(6)).jpg")
        } else {
            name = "photo-\(UUID().uuidString.prefix(6)).jpg"
        }
        do {
            let folder = try ShareExtensionWriter.allocateFilesFolder(payloadId: payloadId)
            let dest = folder.appendingPathComponent(name)
            try data.write(to: dest)
            let rel = ShareExtensionWriter.relativeFilesPath(payloadId: payloadId, fileName: name)
            return SharedImportItem(
                id: UUID(),
                type: .image,
                title: suggestedTitle,
                text: nil,
                url: nil,
                fileName: name,
                localFilePath: rel,
                utiType: typeId,
                mimeType: "image/jpeg",
                byteSize: data.count,
                originalSource: suggestedTitle
            )
        } catch {
            return nil
        }
    }

    private static func loadData(provider: NSItemProvider, typeId: String) async -> Data? {
        await withCheckedContinuation { cont in
            provider.loadItem(forTypeIdentifier: typeId, options: nil) { item, _ in
                if let d = item as? Data {
                    cont.resume(returning: d)
                } else if let u = item as? URL {
                    let started = u.startAccessingSecurityScopedResource()
                    let data = try? Data(contentsOf: u)
                    if started { u.stopAccessingSecurityScopedResource() }
                    cont.resume(returning: data)
                } else {
                    cont.resume(returning: nil)
                }
            }
        }
    }

    private static func copyGenericFile(
        url: URL,
        payloadId: UUID,
        suggestedTitle: String?,
        hintType: SharedImportItemType = .document
    ) async throws -> SharedImportItem {
        let started = url.startAccessingSecurityScopedResource()
        defer { if started { url.stopAccessingSecurityScopedResource() } }

        let size = try fileByteCount(at: url)
        try checkPayloadSize(UInt64(max(0, size)))

        let folder = try ShareExtensionWriter.allocateFilesFolder(payloadId: payloadId)

        let ext = url.pathExtension.isEmpty ? nil : url.pathExtension
        var baseName = url.lastPathComponent
        if baseName.isEmpty { baseName = "shared-file-\(UUID().uuidString.prefix(6))" }
        if let ext {
            switch ext.lowercased() {
            case "pdf":
                let destName = safeFileName(from: baseName, fallback: "document.pdf")
                let dest = folder.appendingPathComponent(destName)
                try FileManager.default.copyItem(at: url, to: dest)
                let rel = ShareExtensionWriter.relativeFilesPath(payloadId: payloadId, fileName: destName)
                return SharedImportItem(
                    id: UUID(),
                    type: .pdf,
                    title: suggestedTitle ?? destName,
                    text: nil,
                    url: nil,
                    fileName: destName,
                    localFilePath: rel,
                    utiType: UTType.pdf.identifier,
                    mimeType: "application/pdf",
                    byteSize: Int(size),
                    originalSource: suggestedTitle
                )

            case "jpg", "jpeg", "png", "heic", "gif", "webp":
                let destName = safeFileName(from: baseName, fallback: "image.\(ext)")
                let dest = folder.appendingPathComponent(destName)
                try FileManager.default.copyItem(at: url, to: dest)
                let rel = ShareExtensionWriter.relativeFilesPath(payloadId: payloadId, fileName: destName)
                return SharedImportItem(
                    id: UUID(),
                    type: .image,
                    title: suggestedTitle ?? destName,
                    text: nil,
                    url: nil,
                    fileName: destName,
                    localFilePath: rel,
                    utiType: UTType(filenameExtension: ext)?.identifier ?? UTType.image.identifier,
                    mimeType: nil,
                    byteSize: Int(size),
                    originalSource: suggestedTitle
                )

            default:
                break
            }
        }

        let destName = safeFileName(from: baseName, fallback: "document.bin")
        let dest = folder.appendingPathComponent(destName)
        try FileManager.default.copyItem(at: url, to: dest)
        let rel = ShareExtensionWriter.relativeFilesPath(payloadId: payloadId, fileName: destName)
        return SharedImportItem(
            id: UUID(),
            type: hintType == .pdf ? .pdf : hintType == .image ? .image : .document,
            title: suggestedTitle ?? destName,
            text: nil,
            url: nil,
            fileName: destName,
            localFilePath: rel,
            utiType: ext.flatMap { UTType(filenameExtension: $0)?.identifier },
            mimeType: nil,
            byteSize: Int(size),
            originalSource: suggestedTitle
        )
    }

    private static func persistDataBlob(data: Data, payloadId: UUID, fileName: String, type: SharedImportItemType, uti: String) throws -> SharedImportItem {
        try checkPayloadSize(UInt64(data.count))
        let folder = try ShareExtensionWriter.allocateFilesFolder(payloadId: payloadId)
        let safe = safeFileName(from: fileName, fallback: "file.bin")
        let dest = folder.appendingPathComponent(safe)
        try data.write(to: dest)
        let rel = ShareExtensionWriter.relativeFilesPath(payloadId: payloadId, fileName: safe)
        return SharedImportItem(
            id: UUID(),
            type: type,
            title: fileName,
            text: nil,
            url: nil,
            fileName: safe,
            localFilePath: rel,
            utiType: uti,
            mimeType: nil,
            byteSize: data.count,
            originalSource: nil
        )
    }

    private static func fileByteCount(at url: URL) throws -> Int64 {
        let vals = try url.resourceValues(forKeys: [.fileSizeKey])
        if let n = vals.fileSize { return Int64(n) }
        return Int64((try Data(contentsOf: url)).count)
    }

    private static func checkPayloadSize(_ bytes: UInt64) throws {
        guard bytes <= UInt64(max(1, SharedImportConstants.maxBytesPerFile)) else {
            throw NSError(domain: "ShareExtensionExtractor", code: 413, userInfo: [NSLocalizedDescriptionKey: "Too large"])
        }
    }

    private static func safeFileName(from suggested: String, fallback: String) -> String {
        let trimmed = suggested.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return fallback }
        return (trimmed as NSString).replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
    }
}
