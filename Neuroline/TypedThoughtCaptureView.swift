import SwiftUI

struct TypedThoughtCaptureView: View {
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isEditorFocused: Bool
    @StateObject private var viewModel: TypedThoughtCaptureViewModel
    @StateObject private var appearanceManager = AppearanceManager.shared
    @State private var showProUpgrade = false
    private let initialText: String

    init(
        initialText: String = "",
        thoughtRepository: ThoughtRepository = AppServices.shared.thoughtRepository
    ) {
        self.initialText = initialText
        _viewModel = StateObject(wrappedValue: TypedThoughtCaptureViewModel(thoughtRepository: thoughtRepository))
    }

    var body: some View {
        ZStack {
            FluidicMemoryBackground()

            VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.md) {
                Text("New Thought")
                    .font(NeurolineMemoryOS.Typography.screenTitle())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)

                Text("Write what’s on your mind.")
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)

                editorCard

                Text("Saved privately on this device.")
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)

                if let errorMessage = viewModel.errorMessage {
                    Text(errorMessage)
                        .font(NeurolineMemoryOS.Typography.caption())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                }

                Spacer(minLength: 8)
            }
            .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
            .padding(.top, NeurolineMemoryOS.Spacing.lg)
        }
        .safeAreaInset(edge: .bottom) { actionBar }
        .preferredColorScheme(appearanceManager.currentMode.colorScheme)
        .task {
            applyInitialTextIfNeeded()
            try? await Task.sleep(nanoseconds: 250_000_000)
            isEditorFocused = true
        }
        .onChange(of: viewModel.showUpgradePaywall) { _, show in
            if show { showProUpgrade = true }
        }
        .sheet(isPresented: $showProUpgrade) {
            NeurolineProView(
                onDismiss: {
                    showProUpgrade = false
                    viewModel.showUpgradePaywall = false
                },
                mode: .inAppUpgrade,
                upgradeSource: .thoughtLimit
            )
        }
    }

    private var editorCard: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                .fill(NeurolineMemoryOS.Colors.surfaceElevated)
                .overlay(
                    RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                        .strokeBorder(NeurolineMemoryOS.Colors.border, lineWidth: 1)
                )

            TextEditor(text: $viewModel.text)
                .focused($isEditorFocused)
                .font(NeurolineMemoryOS.Typography.body())
                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                .tint(NeurolineMemoryOS.Colors.neuralViolet)
                .scrollContentBackground(.hidden)
                .padding(.horizontal, NeurolineMemoryOS.Spacing.md)
                .padding(.vertical, NeurolineMemoryOS.Spacing.sm)
                .frame(minHeight: 220, maxHeight: 320)

            if viewModel.text.isEmpty {
                Text("Write a thought, reflection, reminder, or idea...")
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                    .padding(.top, 18)
                    .padding(.leading, NeurolineMemoryOS.Spacing.lg)
                    .allowsHitTesting(false)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var actionBar: some View {
        HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
            Button {
                dismiss()
            } label: {
                Text("Cancel")
                    .font(NeurolineMemoryOS.Typography.bodyMedium())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(NeurolineMemoryOS.Colors.surfaceElevated)
                    .overlay(
                        Capsule()
                            .strokeBorder(NeurolineMemoryOS.Colors.border, lineWidth: 1)
                    )
                    .clipShape(Capsule())
            }
            .buttonStyle(MemoryButtonStyle())
            .disabled(viewModel.isSaving)

            Button {
                Task {
                    if await viewModel.save() {
                        dismiss()
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    if viewModel.isSaving {
                        ProgressView()
                            .controlSize(.small)
                            .tint(.white)
                    }
                    Text("Save Thought")
                        .font(NeurolineMemoryOS.Typography.bodyMedium())
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(saveButtonBackground)
                .clipShape(Capsule())
            }
            .buttonStyle(MemoryButtonStyle())
            .disabled(!viewModel.canSave)
        }
        .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
        .padding(.top, NeurolineMemoryOS.Spacing.md)
        .padding(.bottom, NeurolineMemoryOS.Spacing.md)
        .background(
            NeurolineMemoryOS.Colors.canvas.opacity(0.96)
                .background(.ultraThinMaterial)
        )
    }

    @ViewBuilder
    private func applyInitialTextIfNeeded() {
        let seed = initialText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !seed.isEmpty, viewModel.text.isEmpty else { return }
        viewModel.text = seed
    }

    @ViewBuilder
    private var saveButtonBackground: some View {
        if viewModel.canSave {
            NeurolineMemoryOS.Gradients.memoryOrb
        } else {
            NeurolineMemoryOS.Colors.border
        }
    }
}
