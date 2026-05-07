import SwiftUI

struct TypedThoughtCaptureView: View {
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isEditorFocused: Bool
    @StateObject private var viewModel: TypedThoughtCaptureViewModel
    @State private var showProUpgrade = false

    init(thoughtRepository: ThoughtRepository = AppServices.shared.thoughtRepository) {
        _viewModel = StateObject(wrappedValue: TypedThoughtCaptureViewModel(thoughtRepository: thoughtRepository))
    }

    var body: some View {
        ZStack {
            NeurolineTheme.Colors.appBackground
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 14) {
                Text("New Thought")
                    .font(.neurolineRounded(20, weight: .bold))
                    .foregroundStyle(NeurolineTheme.Colors.textPrimary)

                Text("Write what’s on your mind.")
                    .font(.neurolineRounded(13, weight: .medium))
                    .foregroundStyle(NeurolineTheme.Colors.textSecondary)

                editorCard

                Text("Saved privately on this device.")
                    .font(.neurolineRounded(11, weight: .medium))
                    .foregroundStyle(NeurolineTheme.Colors.textMuted)

                if let errorMessage = viewModel.errorMessage {
                    Text(errorMessage)
                        .font(.neurolineRounded(12, weight: .medium))
                        .foregroundStyle(NeurolineTheme.Colors.textMuted)
                }

                Spacer(minLength: 8)
            }
            .padding(.horizontal, NeurolineTheme.Spacing.horizontal)
            .padding(.top, 20)
        }
        .safeAreaInset(edge: .bottom) {
            actionBar
                .padding(.horizontal, NeurolineTheme.Spacing.horizontal)
                .padding(.top, 10)
                .padding(.bottom, 10)
                .background(.ultraThinMaterial)
        }
        .task {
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
            RoundedRectangle(cornerRadius: NeurolineTheme.Radius.xxLarge, style: .continuous)
                .fill(NeurolineTheme.Colors.screenSurface)
                .overlay(
                    RoundedRectangle(cornerRadius: NeurolineTheme.Radius.xxLarge, style: .continuous)
                        .stroke(NeurolineTheme.Colors.borderSubtle, lineWidth: 1)
                )
                .shadow(
                    color: NeurolineTheme.Shadow.xs.color,
                    radius: NeurolineTheme.Shadow.xs.radius,
                    x: NeurolineTheme.Shadow.xs.x,
                    y: NeurolineTheme.Shadow.xs.y
                )

            TextEditor(text: $viewModel.text)
                .focused($isEditorFocused)
                .font(.neurolineRounded(16, weight: .regular))
                .foregroundStyle(NeurolineTheme.Colors.textPrimary)
                .scrollContentBackground(.hidden)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .frame(minHeight: 220, maxHeight: 320)

            if viewModel.text.isEmpty {
                Text("Write a thought, reflection, reminder, or idea...")
                    .font(.neurolineRounded(15, weight: .regular))
                    .foregroundStyle(NeurolineTheme.Colors.textMuted)
                    .padding(.top, 18)
                    .padding(.leading, 16)
                    .allowsHitTesting(false)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var actionBar: some View {
        HStack(spacing: 10) {
            Button {
                dismiss()
            } label: {
                Text("Cancel")
                    .font(.neurolineRounded(14, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(NeurolineTheme.Colors.surfaceInset)
                    .foregroundStyle(NeurolineTheme.Colors.textPrimary)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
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
                        .font(.neurolineRounded(14, weight: .semibold))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(viewModel.canSave ? NeurolineTheme.Gradients.hero : LinearGradient(colors: [NeurolineTheme.Colors.borderStrong], startPoint: .leading, endPoint: .trailing))
                .foregroundStyle(.white)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(!viewModel.canSave)
        }
    }
}
