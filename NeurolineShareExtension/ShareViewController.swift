import SwiftUI
import UIKit

final class ShareViewController: UIViewController {
    private var hosting: UIHostingController<ShareExtensionRootView>?

    /// `NSExtensionContext.open` often returns false on iOS 18+ share extensions; fallback uses `UIApplication.open` via the responder chain.
    private func openContainingApp(url: URL, completion: @escaping (Bool) -> Void) {
        if let ctx = extensionContext {
            ctx.open(url, completionHandler: { opened in
                if opened {
                    completion(true)
                } else {
                    self.openHostAppViaUIApplicationIfAvailable(url: url, completion: completion)
                }
            })
        } else {
            openHostAppViaUIApplicationIfAvailable(url: url, completion: completion)
        }
    }

    private func openHostAppViaUIApplicationIfAvailable(url: URL, completion: @escaping (Bool) -> Void) {
        var responder: UIResponder? = self
        while let r = responder {
            if let app = r as? UIApplication {
                app.open(url, options: [:], completionHandler: completion)
                return
            }
            responder = r.next
        }
        completion(false)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 250 / 255, green: 248 / 255, blue: 253 / 255, alpha: 1)

        let root = ShareExtensionRootView(
            context: extensionContext,
            openHostApp: { [weak self] url, done in
                self?.openContainingApp(url: url, completion: done)
            },
            onCancel: { [weak self] in self?.finishCancel() },
            onComplete: { [weak self] in self?.finishSuccess() }
        )
        let host = UIHostingController(rootView: root)
        hosting = host
        addChild(host)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        host.didMove(toParent: self)
    }

    private func finishCancel() {
        extensionContext?.completeRequest(returningItems: [], completionHandler: nil)
    }

    private func finishSuccess() {
        extensionContext?.completeRequest(returningItems: [], completionHandler: nil)
    }
}

// MARK: - SwiftUI

@MainActor
private struct ShareExtensionRootView: View {
    let context: NSExtensionContext?
    let openHostApp: (URL, @escaping (Bool) -> Void) -> Void
    let onCancel: () -> Void
    let onComplete: () -> Void

    @State private var payloadId = UUID()
    @State private var userNote: String = ""
    @State private var statusText: String = ""
    @State private var previewItems: [SharedImportItem] = []
    @State private var isWorking = false
    @State private var loadError: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Save to Neuroline")
                        .font(.system(size: 22, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color(red: 0.11, green: 0.09, blue: 0.16))

                    Text("Turn this into private memory.")
                        .font(.system(size: 14, weight: .regular, design: .rounded))
                        .foregroundStyle(Color(red: 0.46, green: 0.43, blue: 0.57))

                    if let loadError {
                        Text(loadError)
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundStyle(.red.opacity(0.85))
                    }

                    sharePreviewCard

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Add a note")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(Color(red: 0.46, green: 0.43, blue: 0.57))
                        TextField("Optional", text: $userNote, axis: .vertical)
                            .lineLimit(3...6)
                            .textFieldStyle(.roundedBorder)
                    }

                    if !statusText.isEmpty {
                        Text(statusText)
                            .font(.system(size: 12, weight: .regular, design: .rounded))
                            .foregroundStyle(Color(red: 0.46, green: 0.43, blue: 0.57))
                    }

                    HStack(spacing: 12) {
                        Button("Cancel") {
                            ShareExtensionCleaner.purgeStaging(payloadId: payloadId)
                            onCancel()
                        }
                        .buttonStyle(.bordered)

                        Spacer()

                        Button {
                            Task { await commitImport() }
                        } label: {
                            if isWorking {
                                ProgressView().tint(.white)
                            } else {
                                Text("Import to Neuroline")
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Color(red: 0.478, green: 0.357, blue: 0.922))
                        .disabled(isWorking || previewItems.isEmpty)
                    }
                    .padding(.top, 8)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 20)
            }
            .background(Color(red: 250 / 255, green: 248 / 255, blue: 253 / 255))
        }
        .task {
            await loadSharedContent()
        }
    }

    @ViewBuilder
    private var sharePreviewCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            if previewItems.isEmpty && loadError == nil {
                ProgressView("Preparing preview…")
            } else {
                Text(previewSummary)
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(Color(red: 0.21, green: 0.18, blue: 0.31))
                    .fixedSize(horizontal: false, vertical: true)

                ForEach(previewItems.prefix(6)) { item in
                    HStack(spacing: 8) {
                        Image(systemName: icon(for: item))
                            .foregroundStyle(Color(red: 0.478, green: 0.357, blue: 0.922))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(itemPreviewTitle(item))
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                            if let subtitle = itemPreviewSubtitle(item) {
                                Text(subtitle)
                                    .font(.system(size: 11, weight: .regular, design: .rounded))
                                    .foregroundStyle(Color(red: 0.46, green: 0.43, blue: 0.57))
                                    .lineLimit(3)
                            }
                        }
                        Spacer()
                    }
                    .padding(10)
                    .background(Color.white.opacity(0.65))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Color(red: 0.89, green: 0.88, blue: 0.94), lineWidth: 1)
                    )
                }
                if previewItems.count > 6 {
                    Text("+\(previewItems.count - 6) more")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(Color(red: 0.46, green: 0.43, blue: 0.57))
                }
            }
        }
        .padding(14)
        .background(Color.white.opacity(0.55))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color(red: 0.89, green: 0.88, blue: 0.94), lineWidth: 1)
        )
    }

    private var previewSummary: String {
        if previewItems.isEmpty { return "No supported content found." }
        if previewItems.count == 1 { return "1 item ready to import" }
        return "\(previewItems.count) items in this batch"
    }

    private func icon(for item: SharedImportItem) -> String {
        switch item.type {
        case .url: return "link"
        case .image: return "photo"
        case .pdf: return "doc.richtext"
        case .text, .html, .markdown: return "text.alignleft"
        case .document, .unknown: return "doc"
        }
    }

    private func itemPreviewTitle(_ item: SharedImportItem) -> String {
        switch item.type {
        case .url: return item.title ?? "Link"
        case .image: return item.fileName ?? "Image"
        case .pdf: return item.fileName ?? "PDF"
        case .text, .html, .markdown: return "Text"
        case .document, .unknown: return item.fileName ?? "Document"
        }
    }

    private func itemPreviewSubtitle(_ item: SharedImportItem) -> String? {
        switch item.type {
        case .url: return item.url ?? item.text
        case .text, .html, .markdown: return item.text.flatMap { String($0.prefix(220)) }
        default: return nil
        }
    }

    private func loadSharedContent() async {
        guard FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SharedImportConstants.appGroupIdentifier) != nil else {
            await MainActor.run { loadError = "Neuroline could not import this item yet." }
            return
        }

        guard let ctx = context else {
            await MainActor.run { loadError = "No supported content found." }
            return
        }

        var collected: [SharedImportItem] = []
        let maxItems = 20
        let currentPayloadId = payloadId

        outer: for raw in ctx.inputItems {
            guard let item = raw as? NSExtensionItem else { continue }
            let attachments = item.attachments ?? []
            let itemTitle = item.attributedTitle?.string

            var foundForThisItem = false
            inner: for provider in attachments {
                if collected.count >= maxItems { break outer }

                if let maybe = await ShareExtensionExtractor.importItem(
                    from: provider,
                    payloadId: currentPayloadId,
                    suggestedTitle: itemTitle
                ) {
                    collected.append(maybe)
                    foundForThisItem = true
                    continue inner
                }
            }

            if !foundForThisItem, collected.count < maxItems,
               let attributed = ShareExtensionExtractor.plainAttributedBody(from: item)?.trimmingCharacters(in: .whitespacesAndNewlines),
               !attributed.isEmpty {
                collected.append(
                    SharedImportItem(
                        id: UUID(),
                        type: .text,
                        title: nil,
                        text: attributed,
                        url: nil,
                        fileName: nil,
                        localFilePath: nil,
                        utiType: "public.plain-text",
                        mimeType: "text/plain",
                        byteSize: attributed.count,
                        originalSource: itemTitle
                    )
                )
            }
            if collected.count >= maxItems { break outer }
        }

        await MainActor.run {
            previewItems = collected
            if collected.isEmpty {
                loadError = "No supported content found."
            }
        }
    }

    private func commitImport() async {
        guard !previewItems.isEmpty else {
            await MainActor.run { loadError = "No supported content found." }
            return
        }

        await MainActor.run {
            isWorking = true
            statusText = ""
            loadError = nil
        }

        let note = userNote.trimmingCharacters(in: .whitespacesAndNewlines)
        let payload = SharedImportPayload(
            id: payloadId,
            createdAt: Date().timeIntervalSince1970,
            sourceApp: Bundle.main.bundleIdentifier,
            userContextNote: note.isEmpty ? nil : note,
            items: previewItems
        )

        do {
            try ShareExtensionWriter.persist(payload)
        } catch {
            await MainActor.run {
                isWorking = false
                loadError = "Neuroline could not import this item yet."
            }
            return
        }

        var link = URLComponents()
        link.scheme = "neuroline"
        link.host = "import"
        link.queryItems = [URLQueryItem(name: "payloadId", value: payloadId.uuidString)]
        guard let openURL = link.url else {
            await MainActor.run { isWorking = false }
            return
        }

        await MainActor.run {
            openHostApp(openURL) { opened in
                Task { @MainActor in
                    isWorking = false
                    if opened {
                        statusText = "Opening Neuroline…"
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                            onComplete()
                        }
                    } else {
                        // URL handoff sometimes fails even though the payload is queued in the shared App Group.
                        statusText = "Switch to Neuroline — your import should open automatically."
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                            onComplete()
                        }
                    }
                }
            }
        }
    }
}
