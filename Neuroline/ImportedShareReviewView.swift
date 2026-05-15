import SwiftUI

private struct ShareImportDraftRow: Identifiable {
    let itemId: UUID
    let originalType: SharedImportItemType
    var headline: String
    var editableText: String
    var localFileRelativePath: String?
    var attachmentPreviewKind: ThoughtAttachmentKind?
    var selected: Bool
    var id: UUID { itemId }
}

/// Full-screen review for items handed off from the Neuroline Share Extension.
struct ImportedShareReviewView: View {
    let payloadId: UUID

    @ObservedObject private var rc = RemoteConfigService.shared

    private let thoughtRepository: ThoughtRepository
    private let thoughtEnrichmentEngine: ThoughtEnrichmentEngine

    @Environment(\.dismiss) private var dismiss

    @State private var payload: SharedImportPayload?
    @State private var rows: [ShareImportDraftRow] = []
    @State private var editingEnabled = false
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var committed = false
    @State private var showProUpgrade = false

    init(
        payloadId: UUID,
        thoughtRepository: ThoughtRepository = AppServices.shared.thoughtRepository,
        thoughtEnrichmentEngine: ThoughtEnrichmentEngine = AppServices.shared.thoughtEnrichmentEngine
    ) {
        self.payloadId = payloadId
        self.thoughtRepository = thoughtRepository
        self.thoughtEnrichmentEngine = thoughtEnrichmentEngine
    }

    var body: some View {
        NavigationStack {
            ZStack {
                FluidicMemoryBackground()

                ScrollView {
                    VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.lg) {
                        Text("Import into Neuroline")
                            .font(NeurolineMemoryOS.Typography.screenTitle())
                            .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)

                        Text("Review what you’re adding to your private memory.")
                            .font(NeurolineMemoryOS.Typography.body())
                            .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)

                        if payload?.userContextNote?.isEmpty == false,
                           let note = payload?.userContextNote?.trimmingCharacters(in: .whitespacesAndNewlines), !note.isEmpty {
                            SoftCardGlass {
                                Text("Your note")
                                    .font(NeurolineMemoryOS.Typography.micro())
                                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                                Text(note)
                                    .font(NeurolineMemoryOS.Typography.caption())
                                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }

                        if let errorMessage {
                            InlineErrorView(message: errorMessage)
                        }

                        if committed {
                            SuccessShareImportBanner(onDismiss: { dismiss() })
                        } else {
                            ForEach($rows) { $row in
                                shareDraftCard($row)
                            }

                            footerActions
                                .padding(.top, NeurolineMemoryOS.Spacing.md)
                        }
                    }
                    .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                    .padding(.vertical, NeurolineMemoryOS.Spacing.xl)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        dismiss()
                    }
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                }
            }
            .task { loadPayload() }
            .sheet(isPresented: $showProUpgrade) {
                NeurolineProView(
                    onDismiss: { showProUpgrade = false },
                    mode: .inAppUpgrade,
                    upgradeSource: .importLimit
                )
            }
        }
    }

    @ViewBuilder
    private func shareDraftCard(_ row: Binding<ShareImportDraftRow>) -> some View {
        let r = row.wrappedValue
        SoftCardGlass {
            VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
                HStack {
                    Toggle(isOn: row.selected) {
                        Text(r.headline)
                            .font(NeurolineMemoryOS.Typography.cardTitle())
                            .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .tint(NeurolineMemoryOS.Colors.neuralViolet)
                }

                if let rel = r.localFileRelativePath,
                   let url = SharedImportPayloadStore.resolveFileURL(relativePath: rel),
                   let ui = UIImage(contentsOfFile: url.path),
                   r.originalType == .image || r.attachmentPreviewKind == .image {
                    Image(uiImage: ui)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 180)
                        .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous))
                }

                if r.attachmentPreviewKind != nil || r.localFileRelativePath != nil {
                    if r.originalType == .pdf || r.attachmentPreviewKind == .pdf {
                        Text(r.editableText)
                            .font(NeurolineMemoryOS.Typography.caption())
                            .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                if editingEnabled && r.attachmentPreviewKind == nil {
                    TextEditor(text: row.editableText)
                        .frame(minHeight: 100)
                        .font(NeurolineMemoryOS.Typography.body())
                        .scrollContentBackground(.hidden)
                        .padding(8)
                        .background(NeurolineMemoryOS.Colors.surfaceTinted.opacity(0.35))
                        .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous))
                } else if r.attachmentPreviewKind == nil {
                    Text(r.editableText)
                        .font(NeurolineMemoryOS.Typography.body())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var footerActions: some View {
        VStack(spacing: NeurolineMemoryOS.Spacing.sm) {
            Button {
                Task { await commitSelected() }
            } label: {
                Text("Save to memory")
                    .font(NeurolineMemoryOS.Typography.sectionTitle())
                    .foregroundStyle(Color.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        LinearGradient(
                            colors: [NeurolineMemoryOS.Colors.neuralViolet, NeurolineMemoryOS.Colors.memoryBlue],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous))
            }
            .buttonStyle(MemoryButtonStyle())
            .disabled(isSaving || selectedRows.isEmpty || !gatesImport())

            Button {
                editingEnabled = true
            } label: {
                Text("Edit before saving")
                    .font(NeurolineMemoryOS.Typography.bodyMedium())
                    .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .buttonStyle(MemoryButtonStyle())
            .disabled(committed || isSaving)
        }
    }

    private var selectedRows: [ShareImportDraftRow] {
        rows.filter(\.selected)
    }

    private func gatesImport() -> Bool {
        rc.config.featureImportEnabled && !rc.config.killImportProcessing
    }

    private func loadPayload() {
        guard let p = SharedImportPayloadStore.loadPendingPayload(id: payloadId) else {
            errorMessage =
                "This import didn't load yet. Return to Neuroline from the Home Screen or app switcher (not only the share preview) — the handoff retries automatically. Or share again once Neuroline has fully opened."
            return
        }
        payload = p
        rows = p.items.map { mapItem($0, userNote: p.userContextNote) }
        if SharedImportPayloadStore.containerURL() == nil {
            errorMessage = "Neuroline could not import this item yet."
        }
    }

    private func mapItem(_ item: SharedImportItem, userNote: String?) -> ShareImportDraftRow {
        let note = userNote?.trimmingCharacters(in: .whitespacesAndNewlines)
        let noteSuffix = (note.flatMap { $0.isEmpty ? nil : $0 }).map { "\n\nNote from you:\n\($0)" } ?? ""

        switch item.type {
        case .url:
            var lines: [String] = []
            if let t = item.title, !t.isEmpty { lines.append(t) }
            if let u = item.url ?? item.text {
                lines.append(u)
            }
            let base = lines.joined(separator: "\n")
            let body = base + noteSuffix
            return ShareImportDraftRow(
                itemId: item.id,
                originalType: item.type,
                headline: item.title.flatMap { $0.isEmpty ? nil : $0 } ?? "Shared link",
                editableText: body,
                localFileRelativePath: item.localFilePath,
                attachmentPreviewKind: nil,
                selected: true
            )

        case .text, .markdown:
            let t = item.text ?? ""
            return ShareImportDraftRow(
                itemId: item.id,
                originalType: item.type,
                headline: "Text",
                editableText: t + noteSuffix,
                localFileRelativePath: nil,
                attachmentPreviewKind: nil,
                selected: true
            )

        case .html:
            let plain = Self.stripHTML(item.text ?? "")
            return ShareImportDraftRow(
                itemId: item.id,
                originalType: item.type,
                headline: "Text",
                editableText: plain + noteSuffix,
                localFileRelativePath: nil,
                attachmentPreviewKind: nil,
                selected: true
            )

        case .image:
            let name = item.fileName ?? "Image"
            var chunks = ["Image memory — \(name)", "", "Imported from Share Sheet.", ""]
            if let note, !note.isEmpty {
                chunks.append(contentsOf: ["Note from you:", note, "", ""])
            }
            chunks.append(contentsOf: [
                "OCR or text extraction is pending.",
                "",
                "Stored privately on this device."
            ])
            let body = chunks.joined(separator: "\n")

            let previewKind: ThoughtAttachmentKind? = item.localFilePath == nil ? nil : .image
            return ShareImportDraftRow(
                itemId: item.id,
                originalType: item.type,
                headline: "Screenshot or image",
                editableText: body,
                localFileRelativePath: item.localFilePath,
                attachmentPreviewKind: previewKind,
                selected: true
            )

        case .pdf:
            let name = item.fileName ?? "PDF"
            var chunks = ["PDF document — \(name)", "", "Imported from Share Sheet.", ""]
            if let note, !note.isEmpty {
                chunks.append(contentsOf: ["Note from you:", note, "", ""])
            }
            chunks.append(contentsOf: [
                "Document import pending: text extraction.",
                "",
                "Stored privately on this device."
            ])
            let body = chunks.joined(separator: "\n")
            return ShareImportDraftRow(
                itemId: item.id,
                originalType: item.type,
                headline: "PDF",
                editableText: body,
                localFileRelativePath: item.localFilePath,
                attachmentPreviewKind: item.localFilePath == nil ? nil : .pdf,
                selected: true
            )

        case .document, .unknown:
            let name = item.fileName ?? "Document"
            let body = """
            Document — \(name)

            Imported from Share Sheet.

            \(note.flatMap { $0.isEmpty ? nil : "Note from you:\n\($0)\n\n" } ?? "")Document import pending when supported.

            Stored privately on this device.
            """
            return ShareImportDraftRow(
                itemId: item.id,
                originalType: item.type,
                headline: name,
                editableText: body,
                localFileRelativePath: item.localFilePath,
                attachmentPreviewKind: item.localFilePath == nil ? nil : .document,
                selected: true
            )
        }
    }

    private func commitSelected() async {
        isSaving = true
        defer { isSaving = false }
        errorMessage = nil

        guard let payload else {
            errorMessage = "This import expired or was interrupted. Share again once Neuroline has fully opened."
            return
        }

        guard rc.config.featureImportEnabled, !rc.config.killImportProcessing else {
            errorMessage = "This feature is temporarily unavailable. Please update Neuroline or try again later."
            return
        }

        let toSave = selectedRows
        guard !toSave.isEmpty else {
            errorMessage = "Choose at least one item to save."
            return
        }

        let isPro = UserDefaults.standard.bool(forKey: "neuroline.isPro")
        do {
            let existingCount = try await thoughtRepository.countThoughts()
            guard PlanLimitsProvider.canCommitImport(
                existingThoughtCount: existingCount,
                importCount: toSave.count,
                isPro: isPro,
                config: rc.config
            ) else {
                errorMessage = "You’ve reached the Free Starter memory space. Upgrade to import more thoughts."
                showProUpgrade = true
                return
            }

            var savedCount = 0
            for row in toSave {
                let outcome = try await persistRow(row)
                switch outcome {
                case .saved, .savedWithoutAttachment:
                    savedCount += 1
                case .skippedEmpty:
                    break
                }
            }

            guard savedCount > 0 else {
                errorMessage = "Nothing was saved. Check that each item has text or try sharing again."
                return
            }

            NotificationCenter.default.post(name: .thoughtsDidChange, object: nil)
            SharedImportPayloadStore.purgePayload(id: payloadId)
            let toastMessage = savedCount == 1 ? "Saved to memory." : "Saved \(savedCount) memories."
            MemoryToastCenter.shared.showSuccess(toastMessage)
            dismiss()
        } catch {
            errorMessage = "Neuroline could not import this item yet."
            CrashReportingService.shared.recordNonFatal(error, context: ["feature": "share_import", "payload": payload.id.uuidString])
        }
    }

    private enum ShareImportPersistOutcome {
        case saved
        case savedWithoutAttachment
        case skippedEmpty
    }

    /// Saves immediately with import defaults; classification and embeddings run in the background.
    private func persistRow(_ row: ShareImportDraftRow) async throws -> ShareImportPersistOutcome {
        let trimmed = row.editableText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty || row.localFileRelativePath != nil else { return .skippedEmpty }

        var body = trimmed
        if body.isEmpty {
            body = "Imported content — \(row.headline)"
        }

        let tags = [String]().mergeSuggestedShareImportTags(original: row.originalType)
        let saved = try await thoughtRepository.createThought(
            content: body,
            source: .importSource,
            type: .thought,
            tags: tags,
            summary: nil,
            voiceNote: nil,
            attachment: nil
        )

        var attachmentWarning = false
        if let relPath = row.localFileRelativePath,
           let groupURL = SharedImportPayloadStore.resolveFileURL(relativePath: relPath),
           FileManager.default.fileExists(atPath: groupURL.path) {
            let kind = row.attachmentPreviewKind ?? .unknown
            do {
                let rel = try ThoughtAttachmentStorage.copyIntoThoughtFolder(
                    from: groupURL,
                    thoughtId: saved.id,
                    preferredFileName: groupURL.lastPathComponent
                )
                let migrated = Thought(
                    id: saved.id,
                    content: body,
                    source: saved.source,
                    type: saved.type,
                    summary: saved.summary,
                    tags: tags,
                    createdAt: saved.createdAt,
                    updatedAt: Date(),
                    memoryProcessingState: saved.memoryProcessingState,
                    attachmentLocalRelativePath: rel,
                    attachmentKind: kind
                )
                try await thoughtRepository.updateThought(migrated)
            } catch {
                attachmentWarning = true
                #if DEBUG
                print("[ShareImport] attachment copy failed thoughtId=\(saved.id) error=\(error.localizedDescription)")
                #endif
            }
        } else if row.localFileRelativePath != nil {
            attachmentWarning = true
            #if DEBUG
            print("[ShareImport] staged file missing for thoughtId=\(saved.id) path=\(row.localFileRelativePath ?? "nil")")
            #endif
        }

        thoughtEnrichmentEngine.scheduleBackgroundMemoryProcessing(thoughtId: saved.id)
        return attachmentWarning ? .savedWithoutAttachment : .saved
    }

    private static func stripHTML(_ raw: String) -> String {
        guard let data = raw.data(using: .utf8) else {
            return raw.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
        }
        if let attributed = try? NSAttributedString(
            data: data,
            options: [.documentType: NSAttributedString.DocumentType.html, .characterEncoding: String.Encoding.utf8.rawValue],
            documentAttributes: nil
        ) {
            return attributed.string.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return raw.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
    }
}

private struct SuccessShareImportBanner: View {
    let onDismiss: () -> Void

    var body: some View {
        SoftCardGlass {
            VStack(alignment: .leading, spacing: 10) {
                Text("Saved to your memory.")
                    .font(NeurolineMemoryOS.Typography.cardTitle())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                Text("Your import stays on this device. You can revisit it anytime from Timeline.")
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                Button("Done") { onDismiss() }
                    .font(NeurolineMemoryOS.Typography.bodyMedium())
                    .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
            }
        }
    }
}

/// Glass card styling aligned with existing soft surfaces (Memory OS palette).
private struct SoftCardGlass<Content: View>: View {
    @ViewBuilder let content: () -> Content
    init(@ViewBuilder content: @escaping () -> Content) { self.content = content }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content() }
            .padding(NeurolineMemoryOS.Spacing.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(NeurolineMemoryOS.Colors.surfaceElevated.opacity(0.72))
            .overlay(
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                    .strokeBorder(NeurolineMemoryOS.Colors.border, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous))
            .shadow(color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.08), radius: 14, x: 0, y: 4)
    }
}

private extension [String] {
    func mergeSuggestedShareImportTags(original: SharedImportItemType) -> [String] {
        var t = self
        if !t.contains(where: { $0.caseInsensitiveCompare("share-import") == .orderedSame }) {
            t.append("share-import")
        }
        switch original {
        case .image:
            if !t.contains(where: { $0.caseInsensitiveCompare("image-memory") == .orderedSame }) {
                t.append("image-memory")
            }
        case .pdf:
            if !t.contains(where: { $0.caseInsensitiveCompare("pdf-memory") == .orderedSame }) {
                t.append("pdf-memory")
            }
        default:
            break
        }
        return t
    }
}
