import SwiftUI

struct VoiceCaptureView_Redesigned: View {
    var headerTopPadding: CGFloat = 0
    @StateObject private var viewModel: VoiceCaptureViewModel
    @State private var showTranscript = false
    
    init(
        headerTopPadding: CGFloat = 0,
        thoughtRepository: ThoughtRepository = AppServices.shared.thoughtRepository
    ) {
        self.headerTopPadding = headerTopPadding
        _viewModel = StateObject(wrappedValue: VoiceCaptureViewModel(thoughtRepository: thoughtRepository))
    }
    
    var body: some View {
        ZStack {
            // Gradient background overlay
            backgroundGradient
                .ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Header with screen label and badge
                headerSection
                    .padding(.top, NeurolineTheme.Spacing.screenTop - 8 + headerTopPadding)
                
                Spacer(minLength: 40)
                
                // Main voice orb
                VoiceOrbView(state: orbState)
                    .padding(.horizontal, 24)
                
                Spacer(minLength: 32)
                
                // Status card with transcript or messages
                statusCardSection
                    .padding(.horizontal, 24)
                
                Spacer(minLength: 24)
                
                // Action buttons
                actionButtonsSection
                    .padding(.horizontal, 24)
                    .padding(.bottom, 16)
                
                // Type instead button
                typeInsteadSection
                    .padding(.bottom, 12)
            }
        }
        .task {
            viewModel.onAppear()
        }
        .sheet(isPresented: $viewModel.isTypedCapturePresented) {
            TypedThoughtCaptureView()
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }
    
    // MARK: - Header Section
    
    @ViewBuilder
    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            ScreenLabel(text: labelText)
            OnDeviceBadge()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, NeurolineTheme.Spacing.horizontal)
    }
    
    // MARK: - Status Card Section
    
    @ViewBuilder
    private var statusCardSection: some View {
        GlassStatusCard(isHighlighted: viewModel.state == .transcribed) {
            VStack(alignment: .leading, spacing: statusCardSpacing) {
                statusCardContent
            }
        }
        .animation(.easeInOut(duration: 0.3), value: viewModel.state)
    }
    
    @ViewBuilder
    private var statusCardContent: some View {
        switch viewModel.state {
        case .idle:
            VStack(alignment: .leading, spacing: 8) {
                Text("Your private space")
                    .font(.neurolineRounded(20, weight: .bold))
                    .foregroundStyle(NeurolineTheme.Colors.textPrimary.opacity(0.9))
                Text("to think out loud.")
                    .font(.neurolineAccentItalic(22))
                    .foregroundStyle(NeurolineTheme.Colors.textPrimary.opacity(0.85))
                
                Text("Tap to speak what's on your mind.")
                    .font(.neurolineRounded(13, weight: .regular))
                    .foregroundStyle(NeurolineTheme.Colors.textMuted)
                    .padding(.top, 4)
            }
            .transition(.opacity.combined(with: .scale(scale: 0.95)))
            
        case .requestingPermission:
            statusText("Checking microphone access...")
            
        case .preparingModel:
            VStack(alignment: .leading, spacing: 6) {
                statusText("Preparing private transcription...")
                ProgressView()
                    .tint(NeurolineTheme.Colors.primary)
                    .scaleEffect(0.8)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            
        case .recording:
            VStack(alignment: .leading, spacing: 8) {
                statusText("Listening...")
                HStack(spacing: 6) {
                    Circle()
                        .fill(Color.red)
                        .frame(width: 8, height: 8)
                        .opacity(0.8)
                    Text(viewModel.formatDuration(viewModel.recordingDuration))
                        .font(.neurolineRounded(13, weight: .semibold))
                        .foregroundStyle(NeurolineTheme.Colors.textSecondary)
                        .monospacedDigit()
                }
            }
            .transition(.opacity.combined(with: .move(edge: .top)))
            
        case .transcribing:
            VStack(alignment: .leading, spacing: 6) {
                statusText("Turning voice into a memory...")
                ProgressView()
                    .tint(NeurolineTheme.Colors.primary)
                    .scaleEffect(0.8)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            
        case .transcribed:
            VStack(alignment: .leading, spacing: 12) {
                Text(viewModel.transcriptText)
                    .font(.neurolineRounded(15, weight: .medium))
                    .foregroundStyle(NeurolineTheme.Colors.textPrimary.opacity(0.95))
                    .lineSpacing(3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                
                if let saveStatus = viewModel.saveStatusMessage {
                    HStack(spacing: 6) {
                        if saveStatus.hasPrefix("Saving") {
                            ProgressView()
                                .tint(NeurolineTheme.Colors.primary)
                                .scaleEffect(0.8)
                        } else {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.neurolineRounded(12, weight: .semibold))
                                .foregroundStyle(Color.green)
                        }
                        Text(saveStatus)
                            .font(.neurolineRounded(12, weight: .medium))
                            .foregroundStyle(NeurolineTheme.Colors.textMuted)
                    }
                }
                if let secondary = viewModel.memoryConnectionStatusMessage {
                    Text(secondary)
                        .font(.neurolineRounded(11, weight: .medium))
                        .foregroundStyle(NeurolineTheme.Colors.textMuted.opacity(0.88))
                }
            }
            .transition(.opacity.combined(with: .move(edge: .bottom)))
            
        case let .failed(message):
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.neurolineRounded(14, weight: .medium))
                        .foregroundStyle(Color.orange)
                    Text(message)
                        .font(.neurolineRounded(14, weight: .medium))
                        .foregroundStyle(NeurolineTheme.Colors.textPrimary.opacity(0.85))
                        .lineSpacing(2)
                }
                
                if message.contains("Microphone access") {
                    Button {
                        viewModel.openSystemSettings()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "gear")
                                .font(.neurolineRounded(11, weight: .semibold))
                            Text("Open Settings")
                                .font(.neurolineRounded(12, weight: .semibold))
                        }
                        .foregroundStyle(NeurolineTheme.Colors.primary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(NeurolineTheme.Colors.primary.opacity(0.1))
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .transition(.opacity.combined(with: .scale(scale: 0.95)))
        }
    }
    
    @ViewBuilder
    private func statusText(_ text: String) -> some View {
        Text(text)
            .font(.neurolineRounded(14, weight: .medium))
            .foregroundStyle(NeurolineTheme.Colors.textSecondary)
            .lineSpacing(2)
    }
    
    private var statusCardSpacing: CGFloat {
        viewModel.state == .transcribed ? 12 : 8
    }
    
    // MARK: - Action Buttons Section
    
    @ViewBuilder
    private var actionButtonsSection: some View {
        VStack(spacing: 14) {
            // Main microphone action
            if shouldShowMicButton {
                Button {
                    handleMicButtonTap()
                } label: {
                    PremiumActionButton(
                        title: micButtonTitle,
                        icon: micButtonIcon,
                        style: micButtonStyle,
                        isDisabled: !viewModel.canTapMic
                    )
                }
                .buttonStyle(ScaleButtonStyle())
                .disabled(!viewModel.canTapMic)
                .transition(.scale.combined(with: .opacity))
            }
            
            // Secondary actions (Save/Record Again/Retry)
            if viewModel.state == .transcribed || viewModel.state == .failed("") {
                HStack(spacing: 10) {
                    secondaryActionButtons
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: viewModel.state)
    }
    
    @ViewBuilder
    private var secondaryActionButtons: some View {
        if viewModel.state == .transcribed {
            SecondaryActionButton(title: "Save Thought", icon: "square.and.arrow.down") {
                withAnimation {
                    viewModel.saveThought()
                }
            }
            
            SecondaryActionButton(title: "Record Again", icon: "arrow.clockwise") {
                viewModel.recordAgain()
            }
        } else if case .failed = viewModel.state {
            SecondaryActionButton(title: "Retry", icon: "arrow.clockwise") {
                viewModel.recordAgain()
                Task { await viewModel.startRecording() }
            }
        }
    }
    
    // MARK: - Type Instead Section
    
    @ViewBuilder
    private var typeInsteadSection: some View {
        Button {
            viewModel.typeInstead()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "text.cursor")
                    .font(.neurolineRounded(11, weight: .semibold))
                Text("Type instead")
                    .font(.neurolineRounded(12, weight: .medium))
            }
            .foregroundStyle(NeurolineTheme.Colors.textMuted)
        }
        .buttonStyle(.plain)
    }
    
    // MARK: - Background Gradient
    
    @ViewBuilder
    private var backgroundGradient: some View {
        LinearGradient(
            colors: [
                NeurolineTheme.Colors.appBackground,
                NeurolineTheme.Colors.appBackground.opacity(0.95),
                NeurolineTheme.Colors.surfacePanel.opacity(0.3)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .opacity(0.4)
    }
    
    // MARK: - Computed Properties
    
    private var labelText: String {
        switch viewModel.state {
        case .idle:
            return "VOICE CAPTURE"
        case .requestingPermission:
            return "PERMISSIONS"
        case .preparingModel:
            return "PREPARING"
        case .recording:
            return "LISTENING"
        case .transcribing:
            return "TRANSCRIBING"
        case .transcribed:
            return "CAPTURED"
        case .failed:
            return "TRY AGAIN"
        }
    }
    
    private var orbState: VoiceOrbState {
        switch viewModel.state {
        case .idle:
            return .idle
        case .requestingPermission, .preparingModel:
            return .preparing
        case .recording:
            return .listening
        case .transcribing:
            return .processing
        case .transcribed:
            return .success
        case .failed:
            return .error
        }
    }
    
    private var shouldShowMicButton: Bool {
        switch viewModel.state {
        case .idle, .recording, .failed:
            return true
        default:
            return false
        }
    }
    
    private var micButtonTitle: String {
        switch viewModel.state {
        case .idle:
            return "Start Speaking"
        case .recording:
            return "Stop Recording"
        case .failed:
            return "Try Again"
        default:
            return ""
        }
    }
    
    private var micButtonIcon: String {
        switch viewModel.state {
        case .idle, .failed:
            return "mic.fill"
        case .recording:
            return "stop.fill"
        default:
            return "mic.fill"
        }
    }
    
    private var micButtonStyle: PremiumActionButtonStyle {
        viewModel.state == .recording ? .recording : .primary
    }
    
    private func handleMicButtonTap() {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
            viewModel.handleMicTap()
        }
    }
}

// MARK: - Premium Action Button

enum PremiumActionButtonStyle {
    case primary
    case recording
}

struct PremiumActionButton: View {
    let title: String
    let icon: String
    let style: PremiumActionButtonStyle
    let isDisabled: Bool
    
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.neurolineRounded(16, weight: .semibold))
            Text(title)
                .font(.neurolineRounded(15, weight: .semibold))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 32)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: gradientColors,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .shadow(color: shadowColor, radius: 16, x: 0, y: 8)
        .opacity(isDisabled ? 0.5 : 1.0)
        .saturation(isDisabled ? 0.5 : 1.0)
    }
    
    private var gradientColors: [Color] {
        if isDisabled {
            return [
                NeurolineTheme.Colors.textMuted,
                NeurolineTheme.Colors.textFaint
            ]
        }
        
        switch style {
        case .primary:
            return [
                NeurolineTheme.Colors.primary,
                NeurolineTheme.Colors.accent
            ]
        case .recording:
            return [
                Color.red.opacity(0.8),
                Color.orange.opacity(0.7)
            ]
        }
    }
    
    private var shadowColor: Color {
        if isDisabled {
            return .clear
        }
        
        switch style {
        case .primary:
            return NeurolineTheme.Colors.primary.opacity(0.3)
        case .recording:
            return Color.red.opacity(0.25)
        }
    }
}

// MARK: - Secondary Action Button

struct SecondaryActionButton: View {
    let title: String
    let icon: String
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: icon)
                    .font(.neurolineRounded(12, weight: .semibold))
                Text(title)
                    .font(.neurolineRounded(13, weight: .semibold))
            }
            .foregroundStyle(NeurolineTheme.Colors.textPrimary)
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .frame(maxWidth: .infinity)
            .background(.white.opacity(0.8))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(NeurolineTheme.Colors.borderSubtle, lineWidth: 1.5)
            )
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .shadow(color: .black.opacity(0.03), radius: 8, x: 0, y: 4)
        }
        .buttonStyle(ScaleButtonStyle())
    }
}

// MARK: - Button Styles

struct ScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .animation(.easeInOut(duration: 0.15), value: configuration.isPressed)
    }
}
