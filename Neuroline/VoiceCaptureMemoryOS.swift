import SwiftUI

// MARK: - Voice Capture - Neuroline Memory OS Design
// An intimate, fluidic screen for capturing thoughts privately

struct VoiceCaptureMemoryOS: View {
    @StateObject private var viewModel: VoiceCaptureViewModel
    @StateObject private var appearanceManager = AppearanceManager.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    init(thoughtRepository: ThoughtRepository = AppServices.shared.thoughtRepository) {
        _viewModel = StateObject(wrappedValue: VoiceCaptureViewModel(thoughtRepository: thoughtRepository))
    }
    
    var body: some View {
        ZStack {
            // Fluidic background
            FluidicMemoryBackground()
            
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    // Integrated title area (no detached header)
                    titleSection
                        .padding(.top, NeurolineMemoryOS.Spacing.xxxl)
                        .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                    
                    Spacer(minLength: NeurolineMemoryOS.Spacing.xxxl)
                    
                    // Central focal orb
                    centralOrbSection
                        .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                    
                    Spacer(minLength: NeurolineMemoryOS.Spacing.xl)
                    
                    // Emotional content / status
                    emotionalContentSection
                        .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                    
                    Spacer(minLength: NeurolineMemoryOS.Spacing.xxl)
                    
                    // Primary action
                    primaryActionSection
                        .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                    
                    // Secondary actions
                    secondaryActionsSection
                        .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                        .padding(.top, NeurolineMemoryOS.Spacing.md)
                    
                    // Type instead
                    typeInsteadSection
                        .padding(.top, NeurolineMemoryOS.Spacing.xl)
                        .padding(.bottom, NeurolineMemoryOS.Spacing.xxl)
                }
                .frame(minHeight: UIScreen.main.bounds.height - 100)
            }
        }
        .preferredColorScheme(appearanceManager.currentMode.colorScheme)
        .task {
            viewModel.onAppear()
        }
        .sheet(isPresented: $viewModel.isTypedCapturePresented) {
            TypedThoughtCaptureView()
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }
    
    // MARK: - Title Section (Integrated, No Header Bar)
    
    private var titleSection: some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
            // Title
            Text("Voice Capture")
                .font(NeurolineMemoryOS.Typography.screenTitle())
                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
            
            HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                // Subtle state indicator
                Text(stateLabel)
                    .font(NeurolineMemoryOS.Typography.micro())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                    .textCase(.uppercase)
                    .kerning(0.8)
                
                // Privacy badge
                OnDeviceMemoryBadge()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    
    // MARK: - Central Orb Section
    
    private var centralOrbSection: some View {
        ZStack {
            // Ambient glow
            if !reduceMotion {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                glowColor.opacity(0.15),
                                glowColor.opacity(0.05),
                                .clear
                            ],
                            center: .center,
                            startRadius: 80,
                            endRadius: 180
                        )
                    )
                    .frame(width: 360, height: 360)
                    .blur(radius: 30)
                    .scaleEffect(orbPulseScale)
                    .animation(
                        .easeInOut(duration: 2.5)
                        .repeatForever(autoreverses: true),
                        value: orbPulseScale
                    )
            }
            
            // Main orb
            VoiceOrbView(state: orbState)
                .frame(width: 200, height: 200)
        }
        .frame(height: 280)
    }
    
    // MARK: - Emotional Content Section
    
    @ViewBuilder
    private var emotionalContentSection: some View {
        VStack(spacing: NeurolineMemoryOS.Spacing.lg) {
            emotionalContent
        }
        .padding(NeurolineMemoryOS.Spacing.xl)
        .frame(maxWidth: .infinity)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                    .fill(NeurolineMemoryOS.Gradients.glassShimmer)
                
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                    .strokeBorder(
                        contentBorderColor,
                        lineWidth: contentBorderWidth
                    )
            }
        )
        .shadow(
            color: NeurolineMemoryOS.Elevation.card().0,
            radius: NeurolineMemoryOS.Elevation.card().1,
            x: 0,
            y: NeurolineMemoryOS.Elevation.card().3
        )
        .animation(NeurolineMemoryOS.Motion.springGentle, value: viewModel.state)
    }
    
    @ViewBuilder
    private var emotionalContent: some View {
        switch viewModel.state {
        case .idle:
            VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.md) {
                Text("Your private space")
                    .font(NeurolineMemoryOS.Typography.sectionTitle())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                
                Text("to think out loud.")
                    .font(.custom("Manrope-MediumItalic", size: 18))
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                
                Text("Tap to speak what's on your mind.")
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                    .padding(.top, NeurolineMemoryOS.Spacing.xs)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .transition(.opacity.combined(with: .scale(scale: 0.96)))
            
        case .requestingPermission:
            statusRow(
                icon: "lock.shield",
                text: "Checking microphone access...",
                showProgress: false
            )
            
        case .preparingModel:
            statusRow(
                icon: "brain",
                text: "Preparing on-device transcription...",
                showProgress: true
            )
            
        case .recording:
            VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
                HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                    Circle()
                        .fill(Color.red)
                        .frame(width: 10, height: 10)
                        .opacity(0.9)
                    
                    Text("Listening")
                        .font(NeurolineMemoryOS.Typography.bodyMedium())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                }
                
                Text(viewModel.formatDuration(viewModel.recordingDuration))
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                    .monospacedDigit()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .transition(.opacity.combined(with: .move(edge: .top)))
            
        case .transcribing:
            statusRow(
                icon: "waveform",
                text: "Turning voice into a memory...",
                showProgress: true
            )
            
        case .transcribed:
            VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.md) {
                Text(viewModel.transcriptText)
                    .font(NeurolineMemoryOS.Typography.cardTitle())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                    .lineSpacing(4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                
                if let saveStatus = viewModel.saveStatusMessage {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.neurolineRounded(13, weight: .semibold))
                            .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                        
                        Text(saveStatus)
                            .font(NeurolineMemoryOS.Typography.caption())
                            .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                    }
                }
            }
            .transition(.opacity.combined(with: .move(edge: .bottom)))
            
        case let .failed(message):
            VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.md) {
                HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.neurolineRounded(16, weight: .medium))
                        .foregroundStyle(Color.orange)
                    
                    Text(message)
                        .font(NeurolineMemoryOS.Typography.body())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                        .lineSpacing(3)
                }
                
                if message.contains("Microphone access") {
                    Button {
                        viewModel.openSystemSettings()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "gear")
                                .font(.neurolineRounded(12, weight: .semibold))
                            Text("Open Settings")
                                .font(NeurolineMemoryOS.Typography.caption())
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(NeurolineMemoryOS.Colors.neuralViolet)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(MemoryButtonStyle())
                }
            }
            .transition(.opacity.combined(with: .scale(scale: 0.96)))
        }
    }
    
    @ViewBuilder
    private func statusRow(icon: String, text: String, showProgress: Bool) -> some View {
        HStack(spacing: NeurolineMemoryOS.Spacing.md) {
            Image(systemName: icon)
                .font(.neurolineRounded(18, weight: .medium))
                .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
            
            VStack(alignment: .leading, spacing: 6) {
                Text(text)
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                
                if showProgress {
                    ProgressView()
                        .tint(NeurolineMemoryOS.Colors.neuralViolet)
                        .scaleEffect(0.8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    
    // MARK: - Primary Action Section
    
    @ViewBuilder
    private var primaryActionSection: some View {
        if shouldShowPrimaryAction {
            Button {
                handlePrimaryAction()
            } label: {
                MemoryOSActionButton(
                    title: primaryActionTitle,
                    icon: primaryActionIcon,
                    style: primaryActionStyle,
                    isDisabled: !viewModel.canTapMic
                )
            }
            .buttonStyle(MemoryButtonStyle())
            .disabled(!viewModel.canTapMic)
            .transition(.scale.combined(with: .opacity))
        }
    }
    
    // MARK: - Secondary Actions Section
    
    @ViewBuilder
    private var secondaryActionsSection: some View {
        if showSecondaryActions {
            HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                if viewModel.state == .transcribed {
                    MemoryOSSecondaryButton(
                        title: "Save Thought",
                        icon: "square.and.arrow.down"
                    ) {
                        withAnimation(NeurolineMemoryOS.Motion.spring) {
                            viewModel.saveThought()
                        }
                    }
                    
                    MemoryOSSecondaryButton(
                        title: "Record Again",
                        icon: "arrow.clockwise"
                    ) {
                        viewModel.recordAgain()
                    }
                } else if case .failed = viewModel.state {
                    MemoryOSSecondaryButton(
                        title: "Retry",
                        icon: "arrow.clockwise"
                    ) {
                        viewModel.recordAgain()
                        Task { await viewModel.startRecording() }
                    }
                }
            }
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .animation(NeurolineMemoryOS.Motion.springGentle, value: viewModel.state)
        }
    }
    
    // MARK: - Type Instead Section
    
    private var typeInsteadSection: some View {
        Button {
            viewModel.typeInstead()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "text.cursor")
                    .font(.neurolineRounded(11, weight: .semibold))
                Text("Type instead")
                    .font(NeurolineMemoryOS.Typography.caption())
            }
            .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
        }
        .buttonStyle(.plain)
    }
    
    // MARK: - Computed Properties
    
    private var stateLabel: String {
        switch viewModel.state {
        case .idle: return "Ready"
        case .requestingPermission: return "Checking"
        case .preparingModel: return "Preparing"
        case .recording: return "Recording"
        case .transcribing: return "Processing"
        case .transcribed: return "Captured"
        case .failed: return "Error"
        }
    }
    
    private var orbState: VoiceOrbState {
        switch viewModel.state {
        case .idle: return .idle
        case .requestingPermission, .preparingModel: return .preparing
        case .recording: return .listening
        case .transcribing: return .processing
        case .transcribed: return .success
        case .failed: return .error
        }
    }
    
    private var glowColor: Color {
        switch viewModel.state {
        case .recording:
            return Color.red
        case .transcribed:
            return NeurolineMemoryOS.Colors.neuralViolet
        default:
            return NeurolineMemoryOS.Colors.cognitiveGlow
        }
    }
    
    private var orbPulseScale: CGFloat {
        viewModel.state == .recording ? 1.1 : 1.0
    }
    
    private var contentBorderColor: Color {
        viewModel.state == .transcribed
            ? NeurolineMemoryOS.Colors.neuralViolet.opacity(0.3)
            : NeurolineMemoryOS.Colors.border
    }
    
    private var contentBorderWidth: CGFloat {
        viewModel.state == .transcribed ? 1.5 : 1.0
    }
    
    private var shouldShowPrimaryAction: Bool {
        switch viewModel.state {
        case .idle, .recording, .failed:
            return true
        default:
            return false
        }
    }
    
    private var showSecondaryActions: Bool {
        switch viewModel.state {
        case .transcribed, .failed:
            return true
        default:
            return false
        }
    }
    
    private var primaryActionTitle: String {
        switch viewModel.state {
        case .idle: return "Start Speaking"
        case .recording: return "Stop Recording"
        case .failed: return "Try Again"
        default: return ""
        }
    }
    
    private var primaryActionIcon: String {
        switch viewModel.state {
        case .idle, .failed: return "mic.fill"
        case .recording: return "stop.fill"
        default: return "mic.fill"
        }
    }
    
    private var primaryActionStyle: MemoryOSActionButtonStyle {
        viewModel.state == .recording ? .recording : .primary
    }
    
    private func handlePrimaryAction() {
        withAnimation(NeurolineMemoryOS.Motion.spring) {
            viewModel.handleMicTap()
        }
    }
}

// MARK: - Memory OS Action Button

enum MemoryOSActionButtonStyle {
    case primary
    case recording
}

struct MemoryOSActionButton: View {
    let title: String
    let icon: String
    let style: MemoryOSActionButtonStyle
    let isDisabled: Bool
    
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.neurolineRounded(17, weight: .semibold))
            
            Text(title)
                .font(NeurolineMemoryOS.Typography.bodyMedium())
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 32)
        .padding(.vertical, 18)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: gradientColors,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            .white.opacity(0.3),
                            .white.opacity(0.1)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .shadow(
            color: shadowColor,
            radius: 20,
            x: 0,
            y: 10
        )
        .opacity(isDisabled ? 0.5 : 1.0)
        .saturation(isDisabled ? 0.6 : 1.0)
    }
    
    private var gradientColors: [Color] {
        if isDisabled {
            return [
                NeurolineMemoryOS.Colors.textSecondary.opacity(0.5),
                NeurolineMemoryOS.Colors.textTertiary.opacity(0.5)
            ]
        }
        
        switch style {
        case .primary:
            return [
                NeurolineMemoryOS.Colors.neuralViolet,
                NeurolineMemoryOS.Colors.memoryBlue
            ]
        case .recording:
            return [
                Color(red: 0.9, green: 0.2, blue: 0.2),
                Color(red: 0.95, green: 0.4, blue: 0.2)
            ]
        }
    }
    
    private var shadowColor: Color {
        if isDisabled {
            return .clear
        }
        
        switch style {
        case .primary:
            return NeurolineMemoryOS.Colors.neuralViolet.opacity(0.4)
        case .recording:
            return Color.red.opacity(0.3)
        }
    }
}

// MARK: - Memory OS Secondary Button

struct MemoryOSSecondaryButton: View {
    let title: String
    let icon: String
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: icon)
                    .font(.neurolineRounded(12, weight: .semibold))
                
                Text(title)
                    .font(NeurolineMemoryOS.Typography.caption())
            }
            .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .background(NeurolineMemoryOS.Colors.surfaceElevated)
            .overlay(
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous)
                    .strokeBorder(NeurolineMemoryOS.Colors.borderSubtle, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous))
            .shadow(
                color: NeurolineMemoryOS.Elevation.card().0,
                radius: 6,
                x: 0,
                y: 2
            )
        }
        .buttonStyle(MemoryButtonStyle())
    }
}
