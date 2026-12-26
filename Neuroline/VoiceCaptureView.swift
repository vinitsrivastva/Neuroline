import SwiftUI

struct VoiceCaptureView: View {
    var headerTopPadding: CGFloat = 0
    @StateObject private var viewModel: VoiceCaptureViewModel

    init(
        headerTopPadding: CGFloat = 0,
        thoughtRepository: ThoughtRepository = AppServices.shared.thoughtRepository
    ) {
        self.headerTopPadding = headerTopPadding
        _viewModel = StateObject(wrappedValue: VoiceCaptureViewModel(thoughtRepository: thoughtRepository))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScreenLabel(text: labelText)
                .padding(.top, NeurolineTheme.Spacing.screenTop - 8 + headerTopPadding)
            OnDeviceBadge()
                .padding(.top, 10)

            mainTextView
                .padding(.top, 28)

            WaveformView(isAnimating: viewModel.isRecording || viewModel.isTranscribing || viewModel.isPreparingModel)
                .padding(.top, 36)

            if viewModel.state == .recording {
                Text(viewModel.formatDuration(viewModel.recordingDuration))
                    .font(.neurolineRounded(12, weight: .semibold))
                    .foregroundStyle(NeurolineTheme.Colors.textMuted)
                    .padding(.top, 20)
            }

            if viewModel.state == .transcribed {
                HStack(spacing: 10) {
                    TagChip(text: "#reflection")
                    TagChip(text: "#thought")
                }
                .padding(.top, 28)
            } else if viewModel.state == .idle {
                Text("Private transcription. Audio never leaves your phone.")
                    .font(.neurolineRounded(12, weight: .medium))
                    .foregroundStyle(NeurolineTheme.Colors.textMuted)
                    .padding(.top, 24)
            } else if case let .failed(message) = viewModel.state {
                InlineErrorView(
                    message: message,
                    actionTitle: message.contains("Microphone access") ? "Open Settings" : "Type instead",
                    action: {
                        if message.contains("Microphone access") {
                            viewModel.openSystemSettings()
                        } else {
                            viewModel.typeInstead()
                        }
                    }
                )
                    .padding(.top, 24)
            }

            Spacer(minLength: 20)

            HStack {
                Spacer()
                Button {
                    viewModel.handleMicTap()
                } label: {
                    MicrophoneButton(
                        isActive: viewModel.isRecording,
                        isDisabled: !viewModel.canTapMic
                    )
                }
                .buttonStyle(.plain)
                .disabled(!viewModel.canTapMic)
                Spacer()
            }
            .padding(.bottom, 10)

            if viewModel.state == .transcribed {
                HStack(spacing: 12) {
                    actionButton("Save Thought") {
                        viewModel.saveThought()
                    }
                    actionButton("Record Again") {
                        viewModel.recordAgain()
                    }
                }
                .padding(.bottom, 10)

                Group {
                    if viewModel.saveStatusMessage != nil || viewModel.memoryConnectionStatusMessage != nil {
                        VStack(alignment: .leading, spacing: 4) {
                            if let saveStatusMessage = viewModel.saveStatusMessage {
                                Text(saveStatusMessage)
                                    .font(.neurolineRounded(12, weight: .medium))
                                    .foregroundStyle(NeurolineTheme.Colors.textMuted)
                            }
                            if let secondary = viewModel.memoryConnectionStatusMessage {
                                Text(secondary)
                                    .font(.neurolineRounded(11, weight: .medium))
                                    .foregroundStyle(NeurolineTheme.Colors.textMuted.opacity(0.85))
                            }
                        }
                    }
                }
                .padding(.bottom, 8)
            }

            if case .failed = viewModel.state {
                HStack(spacing: 12) {
                    actionButton("Retry") {
                        viewModel.recordAgain()
                        Task { await viewModel.startRecording() }
                    }
                }
                .padding(.bottom, 10)
            }

            HStack {
                Spacer()
                Button {
                    viewModel.typeInstead()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "text.cursor")
                            .font(.neurolineRounded(12, weight: .semibold))
                        Text("Type instead")
                            .font(.neurolineRounded(12, weight: .medium))
                    }
                    .foregroundStyle(NeurolineTheme.Colors.textMuted)
                }
                .buttonStyle(.plain)
                Spacer()
            }
            .padding(.bottom, 6)
        }
        .padding(.horizontal, NeurolineTheme.Spacing.horizontal)
        .task {
            viewModel.onAppear()
        }
        .sheet(isPresented: $viewModel.isTypedCapturePresented) {
            TypedThoughtCaptureView()
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    private var labelText: String {
        switch viewModel.state {
        case .idle:
            return "VOICE CAPTURE"
        case .requestingPermission:
            return "PERMISSIONS"
        case .preparingModel:
            return "PREPARING"
        case .recording:
            return "RECORDING"
        case .transcribing:
            return viewModel.isSavingThought ? "SAVING" : "PROCESSING"
        case .transcribed:
            return "CAPTURED"
        case .failed:
            return "TRY AGAIN"
        }
    }

    private var mainText: String {
        switch viewModel.state {
        case .idle:
            return "Your private space\nto think out loud."
        case .requestingPermission:
            return "Checking microphone access..."
        case .preparingModel:
            return "Preparing private transcription..."
        case .recording:
            return "Recording…"
        case .transcribing:
            return viewModel.isSavingThought ? "Saving thought…" : "Processing…"
        case .transcribed:
            return viewModel.transcriptText
        case let .failed(message):
            return message
        }
    }

    @ViewBuilder
    private var mainTextView: some View {
        if viewModel.state == .idle {
            VStack(alignment: .leading, spacing: 2) {
                Text("Your private space")
                    .font(.neurolineRounded(24, weight: .heavy))
                    .foregroundStyle(NeurolineTheme.Colors.textPrimary.opacity(0.94))
                    .tracking(-0.2)
                Text("to think out loud.")
                    .font(.neurolineAccentItalic(28))
                    .foregroundStyle(NeurolineTheme.Colors.textPrimary.opacity(0.88))
                    .lineSpacing(5)
            }
        } else {
            Text(mainText)
                .font(.neurolineRounded(17, weight: .medium))
                .foregroundStyle(NeurolineTheme.Colors.textPrimary.opacity(0.9))
                .lineSpacing(4)
        }
    }

    private func actionButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.neurolineRounded(12, weight: .semibold))
                .foregroundStyle(NeurolineTheme.Colors.textPrimary)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(NeurolineTheme.Colors.surfaceInset)
                .overlay(
                    Capsule()
                        .stroke(NeurolineTheme.Colors.borderSubtle, lineWidth: 1)
                )
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
