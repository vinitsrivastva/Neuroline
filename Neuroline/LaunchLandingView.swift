import SwiftUI

// MARK: - App Launch Root View
// Coordinates: Splash → Onboarding → Plan Selection (first launch only) → Main App

struct AppLaunchRootView: View {
    @State private var splashDone = false
    @State private var onboardingDone = false
    @State private var planSelectionDone = false
    @ObservedObject private var shareImports = ShareImportCoordinator.shared
    @ObservedObject private var remoteConfig = RemoteConfigService.shared
    @StateObject private var appUpdateViewModel = AppUpdateViewModel()
    @Environment(\.scenePhase) private var scenePhase

    // Persisted: first-launch gates — returning users skip splash and onboarding.
    @AppStorage(OnboardingStateStore.key) private var hasCompletedOnboarding = false
    @AppStorage("neuroline.hasCompletedPlanChoice") private var hasCompletedPlanChoice = false

    private var hasActiveUpdateModal: Bool {
        appUpdateViewModel.state != .none
    }

    var body: some View {
        ZStack {
            Group {
                if hasCompletedOnboarding {
                    // Returning user — splash and onboarding already finished on a prior launch.
                    if planSelectionDone || hasCompletedPlanChoice {
                        NeurolineMobileAppView()
                            .transition(.opacity)
                            .zIndex(0)
                    } else {
                        NeurolineProView(
                            onContinueFree: { completePlanSelection() },
                            onDismiss: { completePlanSelection() },
                            mode: .onboardingChoice
                        )
                        .transition(.opacity)
                        .zIndex(0)
                    }
                } else if splashDone && onboardingDone && (planSelectionDone || hasCompletedPlanChoice) {
                    NeurolineMobileAppView()
                        .transition(.opacity)
                        .zIndex(0)
                } else if splashDone && onboardingDone {
                    NeurolineProView(
                        onContinueFree: { completePlanSelection() },
                        onDismiss: { completePlanSelection() },
                        mode: .onboardingChoice
                    )
                    .transition(.opacity)
                    .zIndex(1)
                } else if splashDone {
                    OnboardingView {
                        withAnimation(.easeInOut(duration: 0.3)) {
                            onboardingDone = true
                        }
                    }
                    .transition(.opacity)
                    .zIndex(2)
                } else {
                    LaunchLandingView {
                        withAnimation(.easeInOut(duration: 0.35)) {
                            splashDone = true
                        }
                    }
                    .transition(.opacity)
                    .zIndex(3)
                }
            }
            .blur(radius: hasActiveUpdateModal ? 3.5 : 0)
            .allowsHitTesting(!hasActiveUpdateModal)

            if appUpdateViewModel.state != .none {
                AppUpdateModalView(
                    state: appUpdateViewModel.state,
                    onUpdate: { appUpdateViewModel.updateNow() },
                    onLater: { appUpdateViewModel.dismissSoftIfAllowed() }
                )
                .transition(.opacity)
                .zIndex(5000)
            }

            MemoryToastOverlay()
                .zIndex(4500)
        }
        .animation(.easeInOut(duration: 0.3), value: splashDone)
        .animation(.easeInOut(duration: 0.3), value: onboardingDone)
        .animation(.easeInOut(duration: 0.3), value: planSelectionDone)
        .onAppear {
            CrashReportingService.shared.setOnboardingCompleted(hasCompletedOnboarding)
            if hasCompletedOnboarding {
                splashDone = true
                onboardingDone = true
                if hasCompletedPlanChoice {
                    planSelectionDone = true
                }
            }
            Task { await appUpdateViewModel.loadOnLaunchIfNeeded() }
        }
        .onChange(of: hasCompletedOnboarding) { _, completed in
            CrashReportingService.shared.setOnboardingCompleted(completed)
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task { await appUpdateViewModel.refresh() }
        }
        .onChange(of: remoteConfig.config) { _, _ in
            Task { await appUpdateViewModel.refresh() }
        }
        .sheet(item: $shareImports.presentedPayload) { token in
            ImportedShareReviewView(payloadId: token.id)
                .onDisappear { shareImports.dismissPresentation() }
        }
    }

    private func completePlanSelection() {
        hasCompletedPlanChoice = true
        withAnimation(.easeInOut(duration: 0.35)) {
            planSelectionDone = true
        }
        if UserDefaults.standard.bool(forKey: OnboardingStateStore.openCaptureOnLaunchKey) {
            UserDefaults.standard.set(false, forKey: OnboardingStateStore.openCaptureOnLaunchKey)
            CaptureNavigationStore.shared.open(.voice)
        }
    }

}

// MARK: - Launch Landing (Splash) View

private struct LaunchLandingView: View {
    let onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    // Staggered appearance state
    @State private var showOrb        = false
    @State private var showWordmark   = false
    @State private var showPillars    = false
    @State private var showCTA        = false

    var body: some View {
        ZStack {
            FluidicMemoryBackground()

            VStack(spacing: 0) {
                Spacer(minLength: 44)

                // ── Central Orb ──────────────────────────────────────
                SplashOrbVisual()
                    .opacity(showOrb ? 1 : 0)
                    .scaleEffect(showOrb ? 1 : 0.82)
                    .animation(
                        reduceMotion ? .none : .spring(response: 0.72, dampingFraction: 0.76).delay(0.12),
                        value: showOrb
                    )

                Spacer().frame(minHeight: 20, maxHeight: 36)

                // ── Wordmark ─────────────────────────────────────────
                VStack(spacing: 8) {
                    Text("Neuroline")
                        .font(.neurolineRounded(52, weight: .medium))
                        .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)

                    Text("YOUR PRIVATE MEMORY LAYER")
                        .font(.neurolineRounded(11, weight: .semibold))
                        .kerning(2.4)
                        .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                }
                .opacity(showWordmark ? 1 : 0)
                .offset(y: showWordmark ? 0 : 14)
                .animation(
                    reduceMotion ? .none : .spring(response: 0.65, dampingFraction: 0.82).delay(0.30),
                    value: showWordmark
                )

                // ── Divider ───────────────────────────────────────────
                splashDivider
                    .opacity(showWordmark ? 1 : 0)
                    .animation(
                        reduceMotion ? .none : .easeInOut(duration: 0.5).delay(0.46),
                        value: showWordmark
                    )

                Spacer().frame(minHeight: 28, maxHeight: 48)

                // ── Value Pillars ─────────────────────────────────────
                VStack(spacing: 12) {
                    pillar(icon: "lock.fill",        title: "Private by design",    detail: "Everything stays on your iPhone")
                    pillar(icon: "link",              title: "Connected memory",     detail: "Thoughts that reconnect naturally")
                    pillar(icon: "sparkles",         title: "Your memory, evolved",  detail: "Capture, recall, and reflect")
                }
                .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                .opacity(showPillars ? 1 : 0)
                .offset(y: showPillars ? 0 : 20)
                .animation(
                    reduceMotion ? .none : .spring(response: 0.68, dampingFraction: 0.82).delay(0.52),
                    value: showPillars
                )

                Spacer()

                // ── Continue CTA ─────────────────────────────────────
                VStack(spacing: 16) {
                    OnboardingButton(title: "Continue", style: .primary) {
                        if !reduceMotion {
                            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        }
                        onContinue()
                    }
                    .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)

#if DEBUG
                    Button {
                        UserDefaults.standard.set(false, forKey: OnboardingStateStore.key)
                    } label: {
                        Text("Reset onboarding")
                            .font(NeurolineMemoryOS.Typography.caption())
                            .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                    }
                    .buttonStyle(MemoryButtonStyle())
#endif
                }
                .opacity(showCTA ? 1 : 0)
                .offset(y: showCTA ? 0 : 12)
                .animation(
                    reduceMotion ? .none : .spring(response: 0.65, dampingFraction: 0.82).delay(0.72),
                    value: showCTA
                )
                .padding(.bottom, NeurolineMemoryOS.Spacing.xxl)
            }
        }
        .onAppear {
            showOrb      = true
            showWordmark = true
            showPillars  = true
            showCTA      = true
        }
    }

    // MARK: - Subviews

    private var splashDivider: some View {
        ZStack(alignment: .center) {
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [
                            .clear,
                            NeurolineMemoryOS.Colors.border,
                            .clear
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(height: 1)

            Circle()
                .fill(NeurolineMemoryOS.Colors.neuralViolet)
                .frame(width: 6, height: 6)
                .shadow(color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.75), radius: 7)
        }
        .padding(.horizontal, 56)
        .padding(.top, 20)
        .padding(.bottom, 0)
    }

    private func pillar(icon: String, title: String, detail: String) -> some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.12))
                    .frame(width: 40, height: 40)

                Image(systemName: icon)
                    .font(.neurolineRounded(16, weight: .semibold))
                    .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(NeurolineMemoryOS.Typography.bodyMedium())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                Text(detail)
                    .font(NeurolineMemoryOS.Typography.caption())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
            }

            Spacer()
        }
        .padding(.horizontal, NeurolineMemoryOS.Spacing.lg)
        .padding(.vertical, NeurolineMemoryOS.Spacing.md)
        .background(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                .fill(NeurolineMemoryOS.Gradients.glassShimmer)
        )
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                .strokeBorder(NeurolineMemoryOS.Colors.border, lineWidth: 1)
        )
    }
}

// MARK: - Splash Orb Visual
// A compact memory orb tailored for the splash screen — same design language as
// MemoryOrbVisual but smaller and with a branded inner mark.

private struct SplashOrbVisual: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var orbScale:    CGFloat = 1.0
    @State private var glowOpacity: Double  = 0.55
    @State private var nodeAngle:   Double  = 0
    @State private var innerPulse:  CGFloat = 1.0

    private let nodeCount    = 6
    private let orbRadius:   CGFloat = 72
    private let orbitRadius: CGFloat = 108

    var body: some View {
        ZStack {
            // Outer ambient glow
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            NeurolineMemoryOS.Colors.cognitiveGlow.opacity(glowOpacity * 0.20),
                            NeurolineMemoryOS.Colors.neuralViolet.opacity(glowOpacity * 0.09),
                            .clear
                        ],
                        center: .center,
                        startRadius: 0,
                        endRadius: 145
                    )
                )
                .frame(width: 290, height: 290)
                .blur(radius: 26)
                .scaleEffect(orbScale)

            // Connection lines
            Canvas { context, size in
                let cx = size.width / 2
                let cy = size.height / 2
                for i in 0..<nodeCount {
                    let angle = Double(i) * (360.0 / Double(nodeCount)) + nodeAngle
                    let rad = angle * .pi / 180
                    let nx = cx + cos(rad) * orbitRadius
                    let ny = cy + sin(rad) * orbitRadius
                    var path = Path()
                    path.move(to: CGPoint(x: cx, y: cy))
                    path.addLine(to: CGPoint(x: nx, y: ny))
                    context.stroke(
                        path,
                        with: .color(Color(red: 0.48, green: 0.36, blue: 0.92, opacity: 0.14)),
                        lineWidth: 1
                    )
                }
            }
            .frame(width: 270, height: 270)

            // Central orb
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [
                                NeurolineMemoryOS.Colors.neuralViolet,
                                NeurolineMemoryOS.Colors.cognitiveGlow.opacity(0.85),
                                NeurolineMemoryOS.Colors.memoryBlue.opacity(0.72)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: orbRadius * 2, height: orbRadius * 2)

                // Pearl specular highlight
                Ellipse()
                    .fill(
                        LinearGradient(
                            colors: [.white.opacity(0.40), .white.opacity(0.05), .clear],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 74, height: 46)
                    .offset(x: -18, y: -20)
                    .blendMode(.plusLighter)

                // Inner radial glow
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [.white.opacity(0.18), .clear],
                            center: .center,
                            startRadius: 0,
                            endRadius: 40
                        )
                    )
                    .frame(width: orbRadius * 2, height: orbRadius * 2)

                // Pulsing inner ring — "memory heartbeat"
                Circle()
                    .stroke(.white.opacity(0.22), lineWidth: 1)
                    .frame(width: 54, height: 54)
                    .scaleEffect(innerPulse)
                    .opacity(2 - innerPulse)

                // Rim shimmer
                Circle()
                    .stroke(
                        LinearGradient(
                            colors: [
                                .white.opacity(0.48),
                                NeurolineMemoryOS.Colors.cognitiveGlow.opacity(0.30),
                                .clear
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.5
                    )
                    .frame(width: orbRadius * 2, height: orbRadius * 2)
            }
            .scaleEffect(orbScale)
            .shadow(
                color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.52),
                radius: 30, x: 0, y: 8
            )

            // Orbiting memory nodes
            ForEach(0..<nodeCount, id: \.self) { i in
                let angle  = Double(i) * (360.0 / Double(nodeCount)) + nodeAngle
                let rad    = angle * .pi / 180
                let isLarge = i % 3 == 0
                let color: Color = i % 2 == 0
                    ? NeurolineMemoryOS.Colors.memoryBlue
                    : NeurolineMemoryOS.Colors.cognitiveGlow
                let size: CGFloat = isLarge ? 10 : 7

                Circle()
                    .fill(color.opacity(0.88))
                    .frame(width: size, height: size)
                    .overlay(Circle().stroke(.white.opacity(0.28), lineWidth: 1))
                    .shadow(color: color.opacity(0.70), radius: 6)
                    .offset(
                        x: cos(rad) * orbitRadius,
                        y: sin(rad) * orbitRadius
                    )
            }
        }
        .frame(width: 270, height: 270)
        .onAppear { startAnimations() }
        .onDisappear { resetAnimations() }
    }

    private func startAnimations() {
        guard !reduceMotion else { return }
        withAnimation(.easeInOut(duration: 2.8).repeatForever(autoreverses: true)) {
            orbScale = 1.062
        }
        withAnimation(.easeInOut(duration: 3.4).repeatForever(autoreverses: true)) {
            glowOpacity = 1.0
        }
        withAnimation(.linear(duration: 26).repeatForever(autoreverses: false)) {
            nodeAngle = 360
        }
        withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: false)) {
            innerPulse = 1.7
        }
    }

    private func resetAnimations() {
        orbScale    = 1.0
        glowOpacity = 0.55
        nodeAngle   = 0
        innerPulse  = 1.0
    }
}
