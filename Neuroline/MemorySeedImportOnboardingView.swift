import SwiftUI
import UniformTypeIdentifiers

/// Optional import step after memory seeding questions, before paywall.
struct MemorySeedImportOnboardingView: View {
    let onContinue: () -> Void
    let onSkip: () -> Void

    @StateObject private var appearanceManager = AppearanceManager.shared
    @ObservedObject private var rc = RemoteConfigService.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL

    @State private var selectedSourceId = ImportDestination.onboardingPicker.first?.id ?? "notes"
    @State private var showContent = false
    @State private var progressFill: CGFloat = 0
    @State private var showFileImporter = false
    @State private var instructionDestination: ImportDestination?
    @State private var isImportingFile = false

    private let importService: ImportService = AppServices.shared.importService
    private let sources = ImportDestination.onboardingPicker
    private let setupProgress: CGFloat = 7.0 / 10.0

    private var selectedSource: ImportDestination? {
        sources.first { $0.id == selectedSourceId }
    }

    private var primaryCTATitle: String {
        guard let selected = selectedSource else { return "Import →" }
        if selected.id == "textfile" {
            return "Choose text file →"
        }
        return "Import \(selected.title) →"
    }

    private var allowedTypes: [UTType] {
        var types: [UTType] = [.plainText, .text]
        if let markdown = UTType(filenameExtension: "md") {
            types.append(markdown)
        }
        return types
    }

    var body: some View {
        ZStack {
            FluidicMemoryBackground()

            NeurolineMemoryOS.Colors.memoryBlue.opacity(0.04)
                .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.lg) {
                    progressHeader
                        .padding(.top, NeurolineMemoryOS.Spacing.lg)

                    headerSection
                        .opacity(showContent ? 1 : 0)
                        .offset(y: showContent ? 0 : 14)
                        .animation(
                            reduceMotion
                                ? .none
                                : .spring(response: 0.6, dampingFraction: 0.82).delay(0.06),
                            value: showContent
                        )

                    importGrid
                        .opacity(showContent ? 1 : 0)
                        .offset(y: showContent ? 0 : 12)
                        .animation(
                            reduceMotion
                                ? .none
                                : .spring(response: 0.6, dampingFraction: 0.82).delay(0.14),
                            value: showContent
                        )

                    privacyCard
                        .opacity(showContent ? 1 : 0)
                        .offset(y: showContent ? 0 : 10)
                        .animation(
                            reduceMotion
                                ? .none
                                : .spring(response: 0.6, dampingFraction: 0.82).delay(0.22),
                            value: showContent
                        )

                    Spacer().frame(minHeight: 120)
                }
                .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
            }

            VStack(spacing: 0) {
                Spacer()

                VStack(spacing: NeurolineMemoryOS.Spacing.md) {
                    OnboardingButton(
                        title: isImportingFile ? "Importing…" : primaryCTATitle,
                        style: .primary
                    ) {
                        performImportAction()
                    }
                    .disabled(isImportingFile)

                    Button(action: onSkip) {
                        Text("Skip for now")
                            .font(NeurolineMemoryOS.Typography.caption())
                            .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Skip import for now")
                }
                .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                .padding(.bottom, NeurolineMemoryOS.Spacing.xxl)
                .opacity(showContent ? 1 : 0)
                .offset(y: showContent ? 0 : 12)
                .animation(
                    reduceMotion
                        ? .none
                        : .spring(response: 0.65, dampingFraction: 0.82).delay(0.30),
                    value: showContent
                )
            }
        }
        .preferredColorScheme(appearanceManager.currentMode.colorScheme)
        .onAppear { animateIn() }
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: allowedTypes,
            allowsMultipleSelection: false
        ) { result in
            Task { await handleFileImportResult(result) }
        }
        .sheet(item: $instructionDestination) { destination in
            ImportDestinationInstructionsSheet(destination: destination) {
                onContinue()
            }
        }
    }

    // MARK: - Sections

    private var progressHeader: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(NeurolineMemoryOS.Colors.borderSubtle.opacity(0.55))
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [
                                NeurolineMemoryOS.Colors.neuralViolet,
                                NeurolineMemoryOS.Colors.memoryBlue
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(0, proxy.size.width * progressFill))
            }
        }
        .frame(height: 4)
        .accessibilityLabel("Setup progress")
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
            Text("One last thing")
                .font(NeurolineMemoryOS.Typography.micro())
                .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.85))
                .textCase(.uppercase)
                .kerning(1.2)

            Text("Bring your existing thoughts in.")
                .font(NeurolineMemoryOS.Typography.screenTitle())
                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            Text("The more context Neuroline has, the richer your reflections. You can always do this later.")
                .font(NeurolineMemoryOS.Typography.body())
                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                .lineSpacing(3)

            Text("Import from")
                .font(NeurolineMemoryOS.Typography.micro())
                .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                .textCase(.uppercase)
                .kerning(1.0)
                .padding(.top, NeurolineMemoryOS.Spacing.sm)
        }
    }

    private var importGrid: some View {
        let columns = [
            GridItem(.flexible(), spacing: NeurolineMemoryOS.Spacing.sm),
            GridItem(.flexible(), spacing: NeurolineMemoryOS.Spacing.sm)
        ]

        return LazyVGrid(columns: columns, spacing: NeurolineMemoryOS.Spacing.sm) {
            ForEach(Array(sources.enumerated()), id: \.element.id) { index, source in
                ImportSourceChip(
                    source: source,
                    isSelected: selectedSourceId == source.id
                ) {
                    selectSource(source)
                }
                .opacity(showContent ? 1 : 0)
                .offset(y: showContent ? 0 : 8)
                .animation(
                    reduceMotion
                        ? .none
                        : .spring(response: 0.55, dampingFraction: 0.82)
                            .delay(0.16 + Double(index) * 0.04),
                    value: showContent
                )
            }
        }
    }

    private var privacyCard: some View {
        HStack(alignment: .top, spacing: NeurolineMemoryOS.Spacing.md) {
            Image(systemName: "lock.fill")
                .font(.neurolineRounded(14, weight: .semibold))
                .foregroundStyle(NeurolineMemoryOS.Colors.memoryBlue)

            Text(privacyAttributed)
                .font(NeurolineMemoryOS.Typography.caption())
                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(NeurolineMemoryOS.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                .fill(NeurolineMemoryOS.Colors.memoryBlue.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                .strokeBorder(NeurolineMemoryOS.Colors.memoryBlue.opacity(0.22), lineWidth: 1)
        )
    }

    private var privacyAttributed: AttributedString {
        var text = AttributedString("Stays private. Imports are processed on-device and never leave Neuroline's encrypted vault.")
        if let range = text.range(of: "Stays private.") {
            text[range].foregroundColor = NeurolineMemoryOS.Colors.memoryBlue
            text[range].font = .neurolineRounded(12, weight: .semibold)
        }
        return text
    }

    // MARK: - Actions

    private func selectSource(_ source: ImportDestination) {
        if !reduceMotion {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
        selectedSourceId = source.id
    }

    private func performImportAction() {
        guard let selected = selectedSource else { return }
        if !reduceMotion {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }

        if selected.id == "textfile" {
            showFileImporter = true
            return
        }

        if let url = selected.openURL {
            openURL(url)
        }
        instructionDestination = selected
    }

    @MainActor
    private func handleFileImportResult(_ result: Result<[URL], Error>) async {
        switch result {
        case let .success(urls):
            guard let url = urls.first else { return }
            guard url.startAccessingSecurityScopedResource() else {
                MemoryToastCenter.shared.showError("Couldn't open that file.")
                return
            }
            defer { url.stopAccessingSecurityScopedResource() }

            isImportingFile = true
            defer { isImportingFile = false }

            do {
                let data = try Data(contentsOf: url)
                guard let text = String(data: data, encoding: .utf8)?
                    .trimmingCharacters(in: .whitespacesAndNewlines),
                      !text.isEmpty else {
                    MemoryToastCenter.shared.showError("That file looks empty.")
                    return
                }
                let source: ImportSource = url.pathExtension.lowercased() == "md" ? .markdownFile : .textFile
                let preview = try await importService.previewImport(text: text, source: source)
                let selected = preview.drafts.map { draft in
                    var copy = draft
                    copy.selected = true
                    return copy
                }
                guard !selected.isEmpty else {
                    MemoryToastCenter.shared.showError("No thoughts found in that file.")
                    return
                }
                let commit = try await importService.importSelectedDrafts(selected)
                if commit.importedCount > 0 {
                    MemoryToastCenter.shared.showSuccess()
                }
                onContinue()
            } catch let err as ImportAccessError {
                MemoryToastCenter.shared.showError(err.errorDescription ?? "Import unavailable.")
            } catch {
                MemoryToastCenter.shared.showError("Couldn't import that file.")
            }
        case .failure:
            break
        }
    }

    private func animateIn() {
        showContent = false
        if reduceMotion {
            progressFill = setupProgress
            showContent = true
        } else {
            progressFill = 0
            withAnimation(.easeOut(duration: 0.65)) {
                progressFill = setupProgress
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                withAnimation(.spring(response: 0.6, dampingFraction: 0.82)) {
                    showContent = true
                }
            }
        }
    }
}

// MARK: - Source chip

private struct ImportSourceChip: View {
    let source: ImportDestination
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                Image(systemName: source.systemImage)
                    .font(.neurolineRounded(14, weight: .semibold))
                    .foregroundStyle(
                        isSelected
                            ? NeurolineMemoryOS.Colors.memoryBlue
                            : NeurolineMemoryOS.Colors.textSecondary
                    )
                Text(source.title)
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(
                        isSelected
                            ? NeurolineMemoryOS.Colors.memoryBlue
                            : NeurolineMemoryOS.Colors.textPrimary
                    )
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                Capsule()
                    .fill(
                        isSelected
                            ? NeurolineMemoryOS.Colors.memoryBlue.opacity(0.10)
                            : NeurolineMemoryOS.Colors.surfaceElevated.opacity(0.7)
                    )
            )
            .overlay(
                Capsule()
                    .strokeBorder(
                        isSelected
                            ? NeurolineMemoryOS.Colors.memoryBlue.opacity(0.55)
                            : NeurolineMemoryOS.Colors.border,
                        lineWidth: isSelected ? 1.5 : 1
                    )
            )
        }
        .buttonStyle(MemoryButtonStyle())
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

// MARK: - Instructions sheet (shared with in-app import)

struct ImportDestinationInstructionsSheet: View {
    @Environment(\.dismiss) private var dismiss
    let destination: ImportDestination
    var onDone: (() -> Void)?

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
                        onDone?()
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
