import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct ImportNotesView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @ObservedObject private var rc = RemoteConfigService.shared
    @StateObject private var appearanceManager = AppearanceManager.shared
    @State private var preview: ImportPreviewResult?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showFileImporter = false
    @State private var importResult: ImportCommitResult?
    @State private var drafts: [ImportedThoughtDraft] = []
    @State private var showProUpgrade = false
    @State private var instructionDestination: ImportDestination?

    private let importService: ImportService

    init(importService: ImportService = AppServices.shared.importService) {
        self.importService = importService
    }

    var body: some View {
        Group {
            if !rc.config.featureImportEnabled || rc.config.killImportProcessing {
                NavigationStack {
                    ZStack {
                        FluidicMemoryBackground()
                        FeatureTemporarilyUnavailableView()
                            .padding(.top, NeurolineMemoryOS.Spacing.md)
                    }
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Done", role: .cancel) {
                                dismiss()
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                    .toolbarBackground(.automatic, for: .navigationBar)
                    .preferredColorScheme(appearanceManager.currentMode.colorScheme)
                }
            } else {
                NavigationStack {
                    ZStack {
                        FluidicMemoryBackground()

                        ScrollView {
                            VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.lg) {
                                VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
                                    Text("Import into memory")
                                        .font(NeurolineMemoryOS.Typography.screenTitle())
                                        .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)

                                    Text("Bring notes in from other apps using Share, or use the options below. Everything stays on this device.")
                                        .font(NeurolineMemoryOS.Typography.caption())
                                        .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }

                                VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
                                    Text("OPEN AN APP TO SHARE")
                                        .font(NeurolineMemoryOS.Typography.micro())
                                        .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                                        .kerning(0.8)

                                    ForEach(ImportDestination.builtIn) { destination in
                                        ImportDestinationRow(destination: destination) {
                                            openDestination(destination)
                                        }
                                    }
                                }

                                VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
                                    Text("OTHER WAYS")
                                        .font(NeurolineMemoryOS.Typography.micro())
                                        .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                                        .kerning(0.8)

                                    quickActionRow(
                                        icon: "doc.on.clipboard",
                                        title: "Paste from clipboard",
                                        subtitle: "Import text you already copied"
                                    ) {
                                        Task { await importFromClipboard() }
                                    }

                                    quickActionRow(
                                        icon: "doc.text",
                                        title: "Import .txt or .md file",
                                        subtitle: "Pick a file from Files or iCloud"
                                    ) {
                                        showFileImporter = true
                                    }
                                }

                                if let errorMessage {
                                    InlineErrorView(message: errorMessage)
                                }

                                if let preview {
                                    previewSection(preview)
                                }

                                if let importResult {
                                    importResultSection(importResult)
                                }
                            }
                            .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                            .padding(.top, 16)
                            .padding(.bottom, 24)
                        }
                    }
                    .navigationTitle("Import")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Done", role: .cancel) {
                                dismiss()
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                    .toolbarBackground(.automatic, for: .navigationBar)
                }
                .preferredColorScheme(appearanceManager.currentMode.colorScheme)
                .fileImporter(
                    isPresented: $showFileImporter,
                    allowedContentTypes: allowedTypes,
                    allowsMultipleSelection: false
                ) { result in
                    Task { await handleFileImport(result) }
                }
                .sheet(isPresented: $showProUpgrade) {
                    NeurolineProView(
                        onDismiss: { showProUpgrade = false },
                        mode: .inAppUpgrade,
                        upgradeSource: .importLimit
                    )
                }
                .sheet(item: $instructionDestination) { destination in
                    ImportDestinationInstructionsSheet(destination: destination)
                }
            }
        }
    }

    @ViewBuilder
    private func previewSection(_ preview: ImportPreviewResult) -> some View {
        SoftCard(tone: .inset) {
            Text("We found \(preview.drafts.count) possible thoughts.")
                .font(.neurolineRounded(12, weight: .medium))
                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
        }

        HStack {
            Button("Select all") { setAllSelected(true) }
                .buttonStyle(.plain)
            Spacer()
            Button("Deselect all") { setAllSelected(false) }
                .buttonStyle(.plain)
        }
        .font(.neurolineRounded(12, weight: .medium))
        .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)

        VStack(spacing: 8) {
            ForEach(Array(drafts.enumerated()), id: \.element.id) { index, draft in
                SoftCard(tone: .white) {
                    VStack(alignment: .leading, spacing: 6) {
                        Toggle(isOn: Binding(
                            get: { drafts[index].selected },
                            set: { drafts[index].selected = $0 }
                        )) {
                            Text(draft.content)
                                .font(.neurolineRounded(12, weight: .medium))
                                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                                .lineLimit(3)
                        }

                        HStack {
                            if let type = draft.suggestedType {
                                Text(type.rawValue.capitalized)
                                    .font(.neurolineRounded(11, weight: .semibold))
                                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                            }
                            if !draft.suggestedTags.isEmpty {
                                Text(draft.suggestedTags.prefix(3).map { "#\($0)" }.joined(separator: " "))
                                    .font(.neurolineRounded(11, weight: .medium))
                                    .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.85))
                            }
                        }
                    }
                }
            }
        }

        Button("Import selected") {
            Task { await importSelected() }
        }
        .buttonStyle(.plain)
        .font(.neurolineRounded(13, weight: .semibold))
        .foregroundStyle(selectedCount > 0 ? NeurolineMemoryOS.Colors.neuralViolet : NeurolineMemoryOS.Colors.textTertiary)
        .disabled(selectedCount == 0 || isLoading)
    }

    @ViewBuilder
    private func importResultSection(_ importResult: ImportCommitResult) -> some View {
        SoftCard(tone: .white) {
            VStack(alignment: .leading, spacing: 6) {
                Text(
                    importResult.skippedCount > 0
                        ? "Imported \(importResult.importedCount) thoughts. \(importResult.skippedCount) were skipped."
                        : "Imported \(importResult.importedCount) thoughts."
                )
                .font(.neurolineRounded(13, weight: .semibold))
                Text("Imported notes are being prepared for memory recall.")
                    .font(.neurolineRounded(12, weight: .regular))
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                Button("Close") { dismiss() }
                    .buttonStyle(.plain)
                    .font(.neurolineRounded(12, weight: .semibold))
                    .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
            }
        }
    }

    private func quickActionRow(
        icon: String,
        title: String,
        subtitle: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: NeurolineMemoryOS.Spacing.md) {
                ZStack {
                    RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous)
                        .fill(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.12))
                        .frame(width: 44, height: 44)
                    Image(systemName: icon)
                        .font(.neurolineRounded(18, weight: .medium))
                        .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(NeurolineMemoryOS.Typography.bodyMedium())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                    Text(subtitle)
                        .font(NeurolineMemoryOS.Typography.caption())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.neurolineRounded(12, weight: .semibold))
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
            }
            .padding(NeurolineMemoryOS.Spacing.md)
            .background(NeurolineMemoryOS.Colors.surfaceElevated)
            .overlay(
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                    .strokeBorder(NeurolineMemoryOS.Colors.border, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous))
        }
        .buttonStyle(MemoryButtonStyle())
        .disabled(isLoading)
    }

    private var selectedCount: Int {
        drafts.filter(\.selected).count
    }

    private var allowedTypes: [UTType] {
        var types: [UTType] = [.plainText, .text]
        if let markdown = UTType(filenameExtension: "md") {
            types.append(markdown)
        }
        return types
    }

    private func openDestination(_ destination: ImportDestination) {
        if let url = destination.openURL {
            openURL(url)
        }
        instructionDestination = destination
    }

    private func importFromClipboard() async {
        let text = UIPasteboard.general.string?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !text.isEmpty else {
            MemoryToastCenter.shared.showError("Clipboard is empty. Copy text in another app first.")
            return
        }
        await previewImportedText(text, source: .pastedText)
    }

    private func previewImportedText(_ text: String, source: ImportSource) async {
        isLoading = true
        defer { isLoading = false }
        do {
            let result = try await importService.previewImport(text: text, source: source)
            preview = result
            drafts = result.drafts
            errorMessage = nil
        } catch let err as ImportAccessError {
            errorMessage = err.errorDescription
            if err == .freeTierThoughtCap { showProUpgrade = true }
        } catch {
            errorMessage = "I couldn’t parse this text."
        }
    }

    private func handleFileImport(_ result: Result<[URL], Error>) async {
        isLoading = true
        defer { isLoading = false }
        switch result {
        case let .success(urls):
            guard let url = urls.first else { return }
            do {
                let started = url.startAccessingSecurityScopedResource()
                defer { if started { url.stopAccessingSecurityScopedResource() } }
                let data = try Data(contentsOf: url)
                guard let text = String(data: data, encoding: .utf8) else {
                    errorMessage = "I couldn’t read this file. Please try another .txt or .md file."
                    return
                }
                let source: ImportSource = url.pathExtension.lowercased() == "md" ? .markdownFile : .textFile
                await previewImportedText(text, source: source)
                drafts = drafts.map {
                    ImportedThoughtDraft(
                        id: $0.id,
                        content: $0.content,
                        sourceLabel: url.lastPathComponent,
                        detectedDate: $0.detectedDate,
                        selected: $0.selected,
                        suggestedType: $0.suggestedType,
                        suggestedTags: $0.suggestedTags
                    )
                }
            } catch let err as ImportAccessError {
                errorMessage = err.errorDescription
                if err == .freeTierThoughtCap { showProUpgrade = true }
            } catch {
                errorMessage = "I couldn’t read this file. Please try another .txt or .md file."
            }
        case .failure:
            errorMessage = "I couldn’t read this file. Please try another .txt or .md file."
        }
    }

    private func setAllSelected(_ selected: Bool) {
        drafts = drafts.map {
            ImportedThoughtDraft(
                id: $0.id,
                content: $0.content,
                sourceLabel: $0.sourceLabel,
                detectedDate: $0.detectedDate,
                selected: selected,
                suggestedType: $0.suggestedType,
                suggestedTags: $0.suggestedTags
            )
        }
    }

    private func importSelected() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let result = try await importService.importSelectedDrafts(drafts)
            if result.importedCount == 0 {
                importResult = nil
                if result.skippedCount > 0 {
                    errorMessage = "These notes are already in your timeline or couldn’t be imported."
                } else {
                    errorMessage = "Nothing was imported. Select at least one note and try again."
                }
            } else {
                importResult = nil
                errorMessage = nil
                let toastMessage = result.importedCount == 1
                    ? "Saved to memory."
                    : "Saved \(result.importedCount) memories."
                MemoryToastCenter.shared.showSuccess(toastMessage)
                dismiss()
            }
        } catch let err as ImportAccessError {
            errorMessage = err.errorDescription
            if err == .freeTierThoughtCap { showProUpgrade = true }
            CrashReportingService.shared.log("import_commit_blocked_client")
        } catch {
            errorMessage = "I couldn’t import some notes. Please try again."
            CrashReportingService.shared.recordNonFatal(error, context: ["feature": "import", "stage": "commit"])
        }
    }
}

// MARK: - Import destinations (open app → Share → Neuroline)

private struct ImportDestination: Identifiable {
    let id: String
    let title: String
    let systemImage: String
    let shareSteps: [String]
    let openURL: URL?

    static let builtIn: [ImportDestination] = [
        ImportDestination(
            id: "notes",
            title: "Apple Notes",
            systemImage: "note.text",
            shareSteps: [
                "Open the note you want to bring in.",
                "Tap Share (square with arrow).",
                "Choose Neuroline from the share sheet."
            ],
            openURL: URL(string: "mobilenotes://")
        ),
        ImportDestination(
            id: "safari",
            title: "Safari & links",
            systemImage: "safari",
            shareSteps: [
                "Open a page or highlight text.",
                "Tap Share, then Neuroline."
            ],
            openURL: nil
        ),
        ImportDestination(
            id: "messages",
            title: "Messages & chats",
            systemImage: "message",
            shareSteps: [
                "Long-press a message or select text.",
                "Tap Share, then Neuroline."
            ],
            openURL: nil
        )
    ]
}

private struct ImportDestinationRow: View {
    let destination: ImportDestination
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: NeurolineMemoryOS.Spacing.md) {
                ZStack {
                    RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous)
                        .fill(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.12))
                        .frame(width: 44, height: 44)
                    Image(systemName: destination.systemImage)
                        .font(.neurolineRounded(18, weight: .medium))
                        .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(destination.title)
                        .font(NeurolineMemoryOS.Typography.bodyMedium())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                    Text("Share → Neuroline")
                        .font(NeurolineMemoryOS.Typography.caption())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.forward.app")
                    .font(.neurolineRounded(13, weight: .semibold))
                    .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
            }
            .padding(NeurolineMemoryOS.Spacing.md)
            .background(NeurolineMemoryOS.Colors.surfaceElevated)
            .overlay(
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                    .strokeBorder(NeurolineMemoryOS.Colors.border, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous))
        }
        .buttonStyle(MemoryButtonStyle())
    }
}

private struct ImportDestinationInstructionsSheet: View {
    @Environment(\.dismiss) private var dismiss
    let destination: ImportDestination

    var body: some View {
        NavigationStack {
            ZStack {
                FluidicMemoryBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.lg) {
                        HStack(spacing: NeurolineMemoryOS.Spacing.md) {
                            Image(systemName: destination.systemImage)
                                .font(.neurolineRounded(28, weight: .medium))
                                .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Import from \(destination.title)")
                                    .font(NeurolineMemoryOS.Typography.sectionTitle())
                                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                                Text("Use the iOS Share menu — your content stays private on this device.")
                                    .font(NeurolineMemoryOS.Typography.caption())
                                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                            }
                        }

                        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.md) {
                            ForEach(Array(destination.shareSteps.enumerated()), id: \.offset) { index, step in
                                HStack(alignment: .top, spacing: NeurolineMemoryOS.Spacing.sm) {
                                    Text("\(index + 1)")
                                        .font(.neurolineRounded(12, weight: .bold))
                                        .foregroundStyle(.white)
                                        .frame(width: 24, height: 24)
                                        .background(Circle().fill(NeurolineMemoryOS.Colors.neuralViolet))
                                    Text(step)
                                        .font(NeurolineMemoryOS.Typography.body())
                                        .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                        .padding(NeurolineMemoryOS.Spacing.lg)
                        .background(NeurolineMemoryOS.Colors.surfaceElevated)
                        .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                                .strokeBorder(NeurolineMemoryOS.Colors.border, lineWidth: 1)
                        )

                        Text("After you share, Neuroline opens a review screen so you can save to your timeline.")
                            .font(NeurolineMemoryOS.Typography.caption())
                            .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                    }
                    .padding(NeurolineMemoryOS.Spacing.xl)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done", role: .cancel) {
                        dismiss()
                    }
                    .buttonStyle(.borderless)
                }
            }
            .toolbarBackground(.automatic, for: .navigationBar)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
