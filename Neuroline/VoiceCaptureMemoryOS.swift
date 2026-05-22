import SwiftUI

// MARK: - Capture Screen — Neuroline Memory OS
// The orb is the primary capture trigger. No separate "Start Speaking" button.
// Secondary input tray surfaces Write / Paste / Import as supporting paths.

struct VoiceCaptureMemoryOS: View {
    @StateObject private var viewModel: VoiceCaptureViewModel
    @StateObject private var appearanceManager = AppearanceManager.shared
    @ObservedObject private var rc = RemoteConfigService.shared
    @ObservedObject private var captureNavigation = CaptureNavigationStore.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var showImportSheet = false
    @State private var showProUpgrade = false

    init(thoughtRepository: ThoughtRepository = AppServices.shared.thoughtRepository) {
        _viewModel = StateObject(wrappedValue: VoiceCaptureViewModel(thoughtRepository: thoughtRepository))
    }

    var body: some View {
        ZStack {
            FluidicMemoryBackground()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    headerSection
                        .padding(.top, NeurolineMemoryOS.Spacing.xl)
                        .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)

                    Spacer(minLength: NeurolineMemoryOS.Spacing.xxl)

                    if rc.config.featureVoiceCaptureEnabled {
                        // Central orb — the only capture trigger
                        captureOrbButton

                        orbHintLabel
                            .padding(.top, NeurolineMemoryOS.Spacing.md)

                        Spacer(minLength: NeurolineMemoryOS.Spacing.xl)

                        stateCard
                            .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)

                        if viewModel.state == .transcribed {
                            postCaptureActions
                                .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                                .padding(.top, NeurolineMemoryOS.Spacing.md)
                                .transition(.move(edge: .bottom).combined(with: .opacity))
                        }

                        Spacer(minLength: NeurolineMemoryOS.Spacing.lg)
                    } else {
                        FeatureTemporarilyUnavailableView()
                            .padding(.top, NeurolineMemoryOS.Spacing.lg)

                        Text("You can still add thoughts privately with Write or Paste below.")
                            .font(NeurolineMemoryOS.Typography.caption())
                            .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                            .padding(.top, NeurolineMemoryOS.Spacing.sm)

                        Spacer(minLength: NeurolineMemoryOS.Spacing.lg)
                    }

                    if showSecondaryTray {
                        secondaryInputTray
                            .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }

                    Spacer(minLength: 100)
                }
                .frame(minHeight: UIScreen.main.bounds.height - 90)
                .animation(NeurolineMemoryOS.Motion.springGentle, value: viewModel.state)
                .animation(NeurolineMemoryOS.Motion.springGentle, value: viewModel.isSavingThought)
            }
        }
        .preferredColorScheme(appearanceManager.currentMode.colorScheme)
        .task {
            guard rc.config.featureVoiceCaptureEnabled else { return }
            viewModel.onAppear()
        }
        .sheet(isPresented: $viewModel.isTypedCapturePresented, onDismiss: {
            viewModel.clearTypedCaptureSeed()
        }) {
            TypedThoughtCaptureView(initialText: viewModel.typedCaptureSeedText ?? "")
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showImportSheet) {
            ImportNotesView()
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .onChange(of: viewModel.showUpgradePaywall) { _, show in
            if show { showProUpgrade = true }
        }
        .onAppear { handleCaptureNavigationIntent() }
        .onChange(of: captureNavigation.pendingIntent) { _, _ in
            handleCaptureNavigationIntent()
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

    private func handleCaptureNavigationIntent() {
        guard let intent = captureNavigation.pendingIntent else { return }
        switch intent {
        case .voice:
            if case .recording = viewModel.state { break }
            else if case .transcribing = viewModel.state { break }
            else { viewModel.recordAgain() }
        case .write:
            viewModel.typeInstead()
        }
        captureNavigation.clear()
    }

    // MARK: - Header

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
            Text("Capture")
                .font(NeurolineMemoryOS.Typography.screenTitle())
                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)

            HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                Text(headerStatus)
                    .font(NeurolineMemoryOS.Typography.micro())
                    .foregroundStyle(headerStatusColor)
                    .textCase(.uppercase)
                    .kerning(0.8)
                    .contentTransition(.opacity)
                    .animation(.easeInOut(duration: 0.22), value: headerStatus)

                OnDeviceMemoryBadge()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var headerStatus: String {
        switch viewModel.state {
        case .idle:                 return "Ready"
        case .requestingPermission: return "Checking"
        case .preparingModel:       return "Preparing"
        case .recording:            return "Listening"
        case .transcribing:         return viewModel.isSavingThought ? "Saving" : "Processing"
        case .transcribed:          return "Captured"
        case .failed:               return "Error"
        }
    }

    private var headerStatusColor: Color {
        switch viewModel.state {
        case .recording:   return Color(red: 0.95, green: 0.26, blue: 0.26)
        case .transcribed: return NeurolineMemoryOS.Colors.neuralViolet
        case .failed:      return Color.orange
        default:           return NeurolineMemoryOS.Colors.textTertiary
        }
    }

    // MARK: - Orb Button

    private var captureOrbButton: some View {
        Button {
            guard viewModel.canTapMic else { return }
            if !reduceMotion {
                let style: UIImpactFeedbackGenerator.FeedbackStyle =
                    viewModel.state == .recording ? .heavy : .medium
                UIImpactFeedbackGenerator(style: style).impactOccurred()
            }
            withAnimation(NeurolineMemoryOS.Motion.spring) {
                viewModel.handleMicTap()
            }
        } label: {
            CaptureOrbView(state: captureOrbState, reduceMotion: reduceMotion)
        }
        .buttonStyle(CaptureOrbPressStyle())
        .disabled(!viewModel.canTapMic)
        .accessibilityLabel(orbA11yLabel)
    }

    private var captureOrbState: CaptureOrbState {
        switch viewModel.state {
        case .idle:                              return .idle
        case .requestingPermission, .preparingModel: return .preparing
        case .recording:                         return .listening
        case .transcribing:                      return .processing
        case .transcribed:                       return .success
        case .failed:                            return .error
        }
    }

    private var orbA11yLabel: String {
        switch viewModel.state {
        case .idle:        return "Tap to start voice capture"
        case .recording:   return "Tap to stop recording"
        case .transcribed: return "Tap to record again"
        default:           return "Voice capture"
        }
    }

    private var orbHintLabel: some View {
        Group {
            switch viewModel.state {
            case .idle:
                Text("Tap the orb to begin")
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
            case .recording:
                Text("Tap again to stop")
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(Color(red: 0.95, green: 0.26, blue: 0.26).opacity(0.80))
            default:
                Color.clear.frame(height: 16)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: headerStatus)
    }

    // MARK: - State Card

    private var stateCard: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                .fill(NeurolineMemoryOS.Gradients.glassShimmer)
                .overlay(
                    RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                        .strokeBorder(stateCardBorder, lineWidth: stateCardBorderWidth)
                )
                .shadow(
                    color: NeurolineMemoryOS.Elevation.card().0,
                    radius: NeurolineMemoryOS.Elevation.card().1,
                    x: 0, y: NeurolineMemoryOS.Elevation.card().3
                )

            stateCardContent
                .padding(NeurolineMemoryOS.Spacing.xl)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .animation(NeurolineMemoryOS.Motion.springGentle, value: headerStatus)
    }

    private var stateCardBorder: Color {
        switch viewModel.state {
        case .recording:   return Color.red.opacity(0.22)
        case .transcribed: return NeurolineMemoryOS.Colors.neuralViolet.opacity(0.28)
        default:           return NeurolineMemoryOS.Colors.border
        }
    }

    private var stateCardBorderWidth: CGFloat {
        switch viewModel.state {
        case .recording, .transcribed: return 1.5
        default:                       return 1.0
        }
    }

    @ViewBuilder
    private var stateCardContent: some View {
        switch viewModel.state {
        case .idle:
            VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
                Text("Your private thinking space.")
                    .font(NeurolineMemoryOS.Typography.sectionTitle())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                Text("A thought can enter in any form.")
                    .font(.custom("Manrope-MediumItalic", size: 14))
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                Text("Voice, text, or import — everything stays private.")
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                    .padding(.top, NeurolineMemoryOS.Spacing.xs)
            }

        case .requestingPermission:
            statusRow(icon: "lock.shield", text: "Checking microphone access…", spinner: false)

        case .preparingModel:
            statusRow(icon: "cpu", text: "Preparing private transcription…", spinner: true)

        case .recording:
            VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
                HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                    Circle()
                        .fill(Color(red: 0.95, green: 0.26, blue: 0.26))
                        .frame(width: 8, height: 8)
                    Text("Listening")
                        .font(NeurolineMemoryOS.Typography.bodyMedium())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                }
                Text(viewModel.formatDuration(viewModel.recordingDuration))
                    .font(.neurolineRounded(32, weight: .medium))
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                    .monospacedDigit()
                Text("Private transcription when you stop")
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
            }

        case .transcribing:
            if viewModel.isSavingThought {
                statusRow(icon: "checkmark.circle", text: "Saving to your memory…", spinner: true)
            } else {
                statusRow(icon: "waveform", text: "Turning voice into a memory…", spinner: true)
            }

        case .transcribed:
            VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.md) {
                Text(viewModel.transcriptText)
                    .font(NeurolineMemoryOS.Typography.cardTitle())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)

                if viewModel.isSavingThought {
                    HStack(spacing: 6) {
                        ProgressView()
                            .tint(NeurolineMemoryOS.Colors.neuralViolet)
                            .scaleEffect(0.8)
                        Text("Saving thought…")
                            .font(NeurolineMemoryOS.Typography.caption())
                            .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                    }
                } else if let secondary = viewModel.memoryConnectionStatusMessage {
                    Text(secondary)
                        .font(NeurolineMemoryOS.Typography.caption())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                }
            }

        case let .failed(message):
            HStack(alignment: .top, spacing: NeurolineMemoryOS.Spacing.md) {
                Image(systemName: "exclamationmark.triangle")
                    .font(.neurolineRounded(18, weight: .medium))
                    .foregroundStyle(Color.orange)

                VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
                    Text(message)
                        .font(NeurolineMemoryOS.Typography.body())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                        .lineSpacing(3)

                    if message.contains("Microphone access") {
                        Button { viewModel.openSystemSettings() } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "gear")
                                    .font(.neurolineRounded(11, weight: .semibold))
                                Text("Open Settings")
                                    .font(NeurolineMemoryOS.Typography.caption())
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(NeurolineMemoryOS.Colors.neuralViolet)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(MemoryButtonStyle())
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func statusRow(icon: String, text: String, spinner: Bool) -> some View {
        HStack(spacing: NeurolineMemoryOS.Spacing.md) {
            Image(systemName: icon)
                .font(.neurolineRounded(18, weight: .medium))
                .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
            VStack(alignment: .leading, spacing: 5) {
                Text(text)
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                if spinner {
                    ProgressView()
                        .tint(NeurolineMemoryOS.Colors.neuralViolet)
                        .scaleEffect(0.8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    // MARK: - Post-capture Actions

    private var postCaptureActions: some View {
        HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
            Button {
                withAnimation(NeurolineMemoryOS.Motion.spring) { viewModel.saveThought() }
            } label: {
                HStack(spacing: 7) {
                    if viewModel.isSavingThought {
                        ProgressView()
                            .tint(.white.opacity(0.92))
                            .scaleEffect(0.85)
                    } else {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.neurolineRounded(14, weight: .semibold))
                    }
                    Text(viewModel.isSavingThought ? "Saving thought…" : "Save Thought")
                        .font(NeurolineMemoryOS.Typography.bodyMedium())
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .background(
                    LinearGradient(
                        colors: [
                            NeurolineMemoryOS.Colors.neuralViolet,
                            NeurolineMemoryOS.Colors.memoryBlue.opacity(0.75)
                        ],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous)
                        .strokeBorder(.white.opacity(0.22), lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous))
                .shadow(color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.38), radius: 14, x: 0, y: 6)
            }
            .buttonStyle(MemoryButtonStyle())
            .disabled(!viewModel.canSaveTranscribedThought)

            Button {
                withAnimation(NeurolineMemoryOS.Motion.spring) { viewModel.recordAgain() }
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "arrow.clockwise")
                        .font(.neurolineRounded(13, weight: .semibold))
                    Text("Again")
                        .font(NeurolineMemoryOS.Typography.bodyMedium())
                }
                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .background(NeurolineMemoryOS.Colors.surfaceElevated)
                .overlay(
                    RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous)
                        .strokeBorder(NeurolineMemoryOS.Colors.border, lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous))
            }
            .buttonStyle(MemoryButtonStyle())
        }
    }

    // MARK: - Secondary Input Tray

    private var showSecondaryTray: Bool {
        switch viewModel.state {
        case .idle, .transcribed, .failed: return true
        default: return false
        }
    }

    private var importTrayAllowed: Bool {
        rc.config.featureImportEnabled && !rc.config.killImportProcessing
    }

    private var secondaryInputTray: some View {
        VStack(spacing: NeurolineMemoryOS.Spacing.md) {
            HStack {
                Text("OTHER WAYS TO ADD A THOUGHT")
                    .font(NeurolineMemoryOS.Typography.micro())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                    .kerning(0.8)
                Spacer()
            }

            HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                inputPill(icon: "pencil", label: "Write") {
                    viewModel.typeInstead()
                }
                inputPill(icon: "doc.on.clipboard", label: "Paste") {
                    viewModel.pasteInstead()
                }
                if importTrayAllowed {
                    inputPill(icon: "tray.and.arrow.down", label: "Import") {
                        showImportSheet = true
                    }
                }
            }
        }
    }

    private func inputPill(icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack {
                    Circle()
                        .fill(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.11))
                        .frame(width: 40, height: 40)
                    Image(systemName: icon)
                        .font(.neurolineRounded(15, weight: .medium))
                        .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                }
                Text(label)
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, NeurolineMemoryOS.Spacing.md)
            .background(
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous)
                    .fill(NeurolineMemoryOS.Gradients.glassShimmer)
            )
            .overlay(
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous)
                    .strokeBorder(NeurolineMemoryOS.Colors.border, lineWidth: 1)
            )
        }
        .buttonStyle(MemoryButtonStyle())
    }
}

// MARK: - Capture Orb State

enum CaptureOrbState: Equatable {
    case idle
    case preparing
    case listening
    case processing
    case success
    case error
}

// MARK: - Capture Orb View
// The memory node at the heart of capture. Tap to speak — no button below needed.

struct CaptureOrbView: View {
    let state: CaptureOrbState
    let reduceMotion: Bool

    @State private var breatheScale: CGFloat = 1.0
    @State private var glowOpacity:  Double  = 0.45
    @State private var haloAngle:    Double  = 0
    @State private var ring1Scale:   CGFloat = 1.0
    @State private var ring1Opacity: Double  = 0.50
    @State private var ring2Scale:   CGFloat = 1.0
    @State private var ring2Opacity: Double  = 0.32

    private let orbD: CGFloat    = 158
    private let canvasD: CGFloat = 310

    var body: some View {
        ZStack {
            // Ambient background glow
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            ambientColor.opacity(glowOpacity * 0.20),
                            ambientColor.opacity(glowOpacity * 0.07),
                            .clear
                        ],
                        center: .center,
                        startRadius: 48, endRadius: 148
                    )
                )
                .frame(width: canvasD, height: canvasD)
                .blur(radius: 26)

            // Expanding pulse rings — listening only
            if state == .listening {
                Circle()
                    .stroke(Color.red.opacity(ring1Opacity * 0.50), lineWidth: 1.5)
                    .frame(width: orbD + 44, height: orbD + 44)
                    .scaleEffect(ring1Scale)

                Circle()
                    .stroke(Color.red.opacity(ring2Opacity * 0.28), lineWidth: 1)
                    .frame(width: orbD + 82, height: orbD + 82)
                    .scaleEffect(ring2Scale)
            }

            // Processing halo ring — angular gradient, rotating
            if state == .processing {
                Circle()
                    .stroke(
                        AngularGradient(
                            colors: [
                                NeurolineMemoryOS.Colors.neuralViolet.opacity(0.65),
                                NeurolineMemoryOS.Colors.cognitiveGlow.opacity(0.30),
                                .clear,
                                NeurolineMemoryOS.Colors.neuralViolet.opacity(0.65)
                            ],
                            center: .center
                        ),
                        lineWidth: 2.5
                    )
                    .frame(width: orbD + 18, height: orbD + 18)
                    .rotationEffect(.degrees(haloAngle))
            }

            // Core orb body
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: orbGradient,
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: orbD, height: orbD)

                // Pearl specular highlight
                if state != .error {
                    Ellipse()
                        .fill(
                            LinearGradient(
                                colors: [.white.opacity(0.36), .white.opacity(0.04), .clear],
                                startPoint: .topLeading, endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 62, height: 38)
                        .offset(x: -16, y: -20)
                        .blendMode(.plusLighter)
                }

                // Rim shimmer stroke
                Circle()
                    .stroke(
                        LinearGradient(
                            colors: [.white.opacity(0.40), .clear],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.5
                    )
                    .frame(width: orbD, height: orbD)

                orbContent
            }
            .frame(width: orbD, height: orbD)
            .scaleEffect(breatheScale)
            .shadow(color: shadowColor, radius: 34, x: 0, y: 10)
        }
        .frame(width: canvasD, height: 220)
        .onAppear { startAnimations() }
        .onChange(of: state) { _, _ in resetAndRestart() }
    }

    @ViewBuilder
    private var orbContent: some View {
        switch state {
        case .idle, .preparing:
            Image(systemName: "waveform")
                .font(.neurolineRounded(44, weight: .medium))
                .foregroundStyle(.white.opacity(0.92))

        case .listening:
            if reduceMotion {
                Image(systemName: "waveform")
                    .font(.neurolineRounded(44, weight: .semibold))
                    .foregroundStyle(.white)
                    .symbolEffect(.variableColor.iterative.reversing, isActive: true)
            } else {
                OrbListeningWaveform()
            }

        case .processing:
            Image(systemName: "sparkles")
                .font(.neurolineRounded(40, weight: .medium))
                .foregroundStyle(.white.opacity(0.95))

        case .success:
            Image(systemName: "checkmark")
                .font(.neurolineRounded(48, weight: .bold))
                .foregroundStyle(.white)

        case .error:
            Image(systemName: "exclamationmark")
                .font(.neurolineRounded(46, weight: .bold))
                .foregroundStyle(.white.opacity(0.90))
        }
    }

    private var orbGradient: [Color] {
        switch state {
        case .idle, .preparing:
            return [
                NeurolineMemoryOS.Colors.neuralViolet,
                NeurolineMemoryOS.Colors.cognitiveGlow.opacity(0.85),
                NeurolineMemoryOS.Colors.memoryBlue.opacity(0.72)
            ]
        case .listening:
            return [Color(red: 0.84, green: 0.20, blue: 0.28), Color(red: 0.68, green: 0.14, blue: 0.40)]
        case .processing:
            return [NeurolineMemoryOS.Colors.cognitiveGlow, NeurolineMemoryOS.Colors.neuralViolet]
        case .success:
            return [Color(red: 0.20, green: 0.80, blue: 0.36), Color(red: 0.14, green: 0.68, blue: 0.76)]
        case .error:
            return [Color(red: 0.90, green: 0.44, blue: 0.18), Color(red: 0.80, green: 0.24, blue: 0.24)]
        }
    }

    private var ambientColor: Color {
        switch state {
        case .idle, .preparing: return NeurolineMemoryOS.Colors.cognitiveGlow
        case .listening:        return Color.red
        case .processing:       return NeurolineMemoryOS.Colors.cognitiveGlow
        case .success:          return Color(red: 0.20, green: 0.80, blue: 0.36)
        case .error:            return Color.orange
        }
    }

    private var shadowColor: Color {
        switch state {
        case .idle, .preparing: return NeurolineMemoryOS.Colors.neuralViolet.opacity(0.45)
        case .listening:        return Color.red.opacity(0.42)
        case .processing:       return NeurolineMemoryOS.Colors.cognitiveGlow.opacity(0.42)
        case .success:          return Color.green.opacity(0.35)
        case .error:            return Color.orange.opacity(0.32)
        }
    }

    private func startAnimations() {
        guard !reduceMotion else { return }
        switch state {
        case .idle:
            withAnimation(.easeInOut(duration: 2.8).repeatForever(autoreverses: true)) { breatheScale = 1.065 }
            withAnimation(.easeInOut(duration: 3.4).repeatForever(autoreverses: true)) { glowOpacity = 1.0 }
        case .preparing:
            withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) { breatheScale = 1.05 }
            withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) { glowOpacity = 0.9 }
        case .listening:
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { breatheScale = 1.04 }
            glowOpacity = 1.0
            withAnimation(.easeOut(duration: 1.4).repeatForever(autoreverses: false)) {
                ring1Scale = 1.45; ring1Opacity = 0
            }
            withAnimation(.easeOut(duration: 1.8).repeatForever(autoreverses: false).delay(0.55)) {
                ring2Scale = 1.62; ring2Opacity = 0
            }
        case .processing:
            withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) { breatheScale = 1.05 }
            withAnimation(.linear(duration: 3.0).repeatForever(autoreverses: false)) { haloAngle = 360 }
            withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) { glowOpacity = 1.0 }
        case .success:
            withAnimation(.spring(response: 0.50, dampingFraction: 0.58)) { breatheScale = 1.10 }
            glowOpacity = 1.0
        case .error:
            withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) { breatheScale = 1.04 }
            glowOpacity = 0.70
        }
    }

    private func resetAndRestart() {
        breatheScale  = 1.0
        glowOpacity   = 0.45
        haloAngle     = 0
        ring1Scale    = 1.0
        ring1Opacity  = 0.50
        ring2Scale    = 1.0
        ring2Opacity  = 0.32
        startAnimations()
    }
}

// MARK: - Orb Listening Waveform
// Frame-driven waveform bars using TimelineView — renders inside the orb during recording.

private struct OrbListeningWaveform: View {
    private let bars    = 9
    private let barW: CGFloat = 4
    private let maxH: CGFloat = 50

    var body: some View {
        TimelineView(.animation) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            HStack(spacing: 5) {
                ForEach(0..<bars, id: \.self) { i in
                    let phase = Double(i) * 0.44
                    let amp   = sin(t * 4.4 + phase) * 0.38 + sin(t * 2.9 + phase * 1.2) * 0.22 + 0.40
                    let h     = max(5, min(maxH, CGFloat(amp) * maxH))
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(.white.opacity(0.92))
                        .frame(width: barW, height: h)
                }
            }
        }
    }
}

// MARK: - Orb Press Button Style

private struct CaptureOrbPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.93 : 1.0)
            .animation(.spring(response: 0.26, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

// MARK: - Legacy components (kept for build compatibility)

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
                        colors: isDisabled
                            ? [NeurolineMemoryOS.Colors.textSecondary.opacity(0.5)]
                            : (style == .primary
                                ? [NeurolineMemoryOS.Colors.neuralViolet, NeurolineMemoryOS.Colors.memoryBlue]
                                : [Color(red: 0.9, green: 0.2, blue: 0.2), Color(red: 0.95, green: 0.4, blue: 0.2)]),
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(0.30), .white.opacity(0.10)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .opacity(isDisabled ? 0.5 : 1.0)
    }
}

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
        }
        .buttonStyle(MemoryButtonStyle())
    }
}
