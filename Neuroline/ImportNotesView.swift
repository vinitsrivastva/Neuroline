import SwiftUI
import UniformTypeIdentifiers

struct ImportNotesView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var rc = RemoteConfigService.shared
    @State private var pastedText: String = ""
    @State private var preview: ImportPreviewResult?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showFileImporter = false
    @State private var importResult: ImportCommitResult?
    @State private var selectedSource: ImportSource = .pastedText
    @State private var drafts: [ImportedThoughtDraft] = []
    @State private var showProUpgrade = false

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
                        ToolbarItem(placement: .topBarLeading) {
                            Button("Close") { dismiss() }
                        }
                    }
                }
            } else {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Import old notes")
                        .font(.neurolineRounded(20, weight: .semibold))
                        .foregroundStyle(NeurolineTheme.Colors.textPrimary)

                    Text("Everything is processed locally. Imported notes never leave your device.")
                        .font(.neurolineRounded(12, weight: .regular))
                        .foregroundStyle(NeurolineTheme.Colors.textMuted)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Import from anywhere")
                            .font(.neurolineRounded(15, weight: .semibold))
                            .foregroundStyle(NeurolineTheme.Colors.textPrimary)

                        Text("Use the iOS Share button from Notes, Safari, Photos, Files, or other apps and choose Neuroline.")
                            .font(.neurolineRounded(12, weight: .regular))
                            .foregroundStyle(NeurolineTheme.Colors.textMuted)
                            .fixedSize(horizontal: false, vertical: true)

                        FlowImportChipsLayout(chips: [
                            "Apple Notes",
                            "Safari",
                            "Screenshots",
                            "Files",
                            "PDFs",
                            "Links",
                            "Voice notes",
                            "Chats"
                        ])
                    }
                    .padding(.vertical, 4)

                    HStack(spacing: 8) {
                        methodChip("Paste text", source: .pastedText)
                        methodChip("Import file", source: .textFile)
                    }

                    if selectedSource == .pastedText {
                        SoftCard(tone: .white) {
                            VStack(alignment: .leading, spacing: 8) {
                                TextEditor(text: $pastedText)
                                    .font(.neurolineRounded(13, weight: .regular))
                                    .frame(minHeight: 160)
                                Text("Paste old notes, journal entries, or thoughts…")
                                    .font(.neurolineRounded(11, weight: .regular))
                                    .foregroundStyle(NeurolineTheme.Colors.textFaint)
                                if pastedText.count > 12_000 {
                                    Text("Large imports may take a moment.")
                                        .font(.neurolineRounded(11, weight: .medium))
                                        .foregroundStyle(NeurolineTheme.Colors.textMuted)
                                }
                                Button("Preview Import") {
                                    Task { await previewTextImport() }
                                }
                                .buttonStyle(.plain)
                                .font(.neurolineRounded(12, weight: .semibold))
                                .foregroundStyle(canPreview ? NeurolineTheme.Colors.primary : NeurolineTheme.Colors.textMuted)
                                .disabled(!canPreview || isLoading)
                            }
                        }
                    } else {
                        SoftCard(tone: .white) {
                            Button("Import .txt / .md file") {
                                showFileImporter = true
                            }
                            .buttonStyle(.plain)
                            .font(.neurolineRounded(13, weight: .semibold))
                            .foregroundStyle(NeurolineTheme.Colors.primary)
                        }
                    }

                    if let errorMessage {
                        InlineErrorView(message: errorMessage)
                    }

                    if let preview {
                        SoftCard(tone: .inset) {
                            Text("We found \(preview.drafts.count) possible thoughts.")
                                .font(.neurolineRounded(12, weight: .medium))
                                .foregroundStyle(NeurolineTheme.Colors.textSecondary)
                        }

                        HStack {
                            Button("Select all") { setAllSelected(true) }
                                .buttonStyle(.plain)
                            Spacer()
                            Button("Deselect all") { setAllSelected(false) }
                                .buttonStyle(.plain)
                        }
                        .font(.neurolineRounded(12, weight: .medium))
                        .foregroundStyle(NeurolineTheme.Colors.primary)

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
                                                .foregroundStyle(NeurolineTheme.Colors.textPrimary)
                                                .lineLimit(3)
                                        }

                                        HStack {
                                            if let type = draft.suggestedType {
                                                Text(type.rawValue.capitalized)
                                                    .font(.neurolineRounded(11, weight: .semibold))
                                                    .foregroundStyle(NeurolineTheme.Colors.textMuted)
                                            }
                                            if !draft.suggestedTags.isEmpty {
                                                Text(draft.suggestedTags.prefix(3).map { "#\($0)" }.joined(separator: " "))
                                                    .font(.neurolineRounded(11, weight: .medium))
                                                    .foregroundStyle(NeurolineTheme.Colors.primary.opacity(0.8))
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
                        .foregroundStyle(selectedCount > 0 ? NeurolineTheme.Colors.primary : NeurolineTheme.Colors.textMuted)
                        .disabled(selectedCount == 0 || isLoading)
                    }

                    if let importResult {
                        SoftCard(tone: .white) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Imported \(importResult.importedCount) thoughts.")
                                    .font(.neurolineRounded(13, weight: .semibold))
                                if importResult.skippedCount > 0 {
                                    Text("Imported \(importResult.importedCount) thoughts. \(importResult.skippedCount) were skipped.")
                                        .font(.neurolineRounded(12, weight: .regular))
                                        .foregroundStyle(NeurolineTheme.Colors.textMuted)
                                }
                                Text("Imported notes are being prepared for memory recall.")
                                    .font(.neurolineRounded(12, weight: .regular))
                                    .foregroundStyle(NeurolineTheme.Colors.textMuted)
                                Button("Close") { dismiss() }
                                    .buttonStyle(.plain)
                                    .font(.neurolineRounded(12, weight: .semibold))
                                    .foregroundStyle(NeurolineTheme.Colors.primary)
                            }
                        }
                    }
                }
                .padding(.horizontal, NeurolineTheme.Spacing.horizontal)
                .padding(.top, 16)
                .padding(.bottom, 24)
            }
            .background(NeurolineTheme.Colors.appBackground.ignoresSafeArea())
            .navigationTitle("Import")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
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
            }
        }
    }

    private var canPreview: Bool {
        !pastedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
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

    private func methodChip(_ title: String, source: ImportSource) -> some View {
        Button {
            selectedSource = source
        } label: {
            Text(title)
                .font(.neurolineRounded(12, weight: .medium))
                .foregroundStyle(selectedSource == source ? NeurolineTheme.Colors.primary : NeurolineTheme.Colors.textMuted)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(NeurolineTheme.Colors.surfaceInset)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func previewTextImport() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let result = try await importService.previewImport(text: pastedText, source: .pastedText)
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
                let parsed = try await importService.previewImport(text: text, source: source)
                preview = parsed
                drafts = parsed.drafts.map {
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
                errorMessage = nil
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
            importResult = result
            errorMessage = nil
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

// MARK: - Share source chips (compact flow)

private struct FlowImportChipsLayout: View {
    let chips: [String]
    private let hSpacing: CGFloat = 8
    private let vSpacing: CGFloat = 8

    var body: some View {
        VStack(alignment: .leading, spacing: vSpacing) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: hSpacing) {
                    ForEach(row, id: \.self) { title in
                        Text(title)
                            .font(.neurolineRounded(11, weight: .medium))
                            .foregroundStyle(NeurolineTheme.Colors.primary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(NeurolineTheme.Colors.surfaceInset)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(NeurolineTheme.Colors.borderSubtle, lineWidth: 1))
                    }
                    Spacer(minLength: 0)
                }
            }
        }
    }

    /// Simple wrap: pack chips into rows capped by character budget (mobile friendly).
    private var rows: [[String]] {
        var result: [[String]] = []
        var row: [String] = []
        var rowLen = 0
        for chip in chips {
            let add = chip.count + (row.isEmpty ? 0 : 2)
            if rowLen + add > 40, !row.isEmpty {
                result.append(row)
                row = []
                rowLen = 0
            }
            row.append(chip)
            rowLen += add
        }
        if !row.isEmpty {
            result.append(row)
        }
        return result
    }
}
