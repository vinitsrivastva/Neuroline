import SwiftUI

// MARK: - Onboarding Animated Visuals
// One premium visual component per onboarding screen.
// All visuals respect accessibilityReduceMotion and clean up in onDisappear.

// ─────────────────────────────────────────────────────────────────
// MARK: Screen 1 — Memory Orb Visual
// ─────────────────────────────────────────────────────────────────

struct MemoryOrbVisual: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var orbScale: CGFloat = 1.0
    @State private var glowOpacity: Double = 0.6
    @State private var nodeAngle: Double = 0

    private let nodeCount = 6
    private let orbRadius: CGFloat = 80
    private let orbitRadius: CGFloat = 118

    var body: some View {
        ZStack {
            // Ambient outer glow
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            NeurolineMemoryOS.Colors.cognitiveGlow.opacity(glowOpacity * 0.18),
                            NeurolineMemoryOS.Colors.neuralViolet.opacity(glowOpacity * 0.08),
                            .clear
                        ],
                        center: .center,
                        startRadius: 0,
                        endRadius: 160
                    )
                )
                .frame(width: 320, height: 320)
                .blur(radius: 28)
                .scaleEffect(orbScale)

            // Connection lines from orb centre to each node (drawn behind the orb)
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
                        with: .color(Color(red: 0.48, green: 0.36, blue: 0.92, opacity: 0.16)),
                        lineWidth: 1
                    )
                }
            }
            .frame(width: 300, height: 300)

            // Central memory orb (in front of lines, behind nodes)
            ZStack {
                // Base gradient sphere
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [
                                NeurolineMemoryOS.Colors.neuralViolet,
                                NeurolineMemoryOS.Colors.cognitiveGlow.opacity(0.85),
                                NeurolineMemoryOS.Colors.memoryBlue.opacity(0.75)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: orbRadius * 2, height: orbRadius * 2)

                // Pearl highlight — top-left specular
                Ellipse()
                    .fill(
                        LinearGradient(
                            colors: [.white.opacity(0.38), .white.opacity(0.06), .clear],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 82, height: 52)
                    .offset(x: -20, y: -22)
                    .blendMode(.plusLighter)

                // Inner radial glow
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [.white.opacity(0.18), .clear],
                            center: .center,
                            startRadius: 0,
                            endRadius: 44
                        )
                    )
                    .frame(width: orbRadius * 2, height: orbRadius * 2)

                // Rim shimmer stroke
                Circle()
                    .stroke(
                        LinearGradient(
                            colors: [
                                .white.opacity(0.45),
                                NeurolineMemoryOS.Colors.cognitiveGlow.opacity(0.35),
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
            .shadow(color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.55), radius: 32, x: 0, y: 8)

            // Orbiting memory nodes (in front of the orb)
            ForEach(0..<nodeCount, id: \.self) { i in
                let angle = Double(i) * (360.0 / Double(nodeCount)) + nodeAngle
                let rad = angle * .pi / 180
                let isLarge = i % 3 == 0
                let color: Color = i % 2 == 0
                    ? NeurolineMemoryOS.Colors.memoryBlue
                    : NeurolineMemoryOS.Colors.cognitiveGlow
                let size: CGFloat = isLarge ? 11 : 8

                Circle()
                    .fill(color.opacity(0.85))
                    .frame(width: size, height: size)
                    .overlay(
                        Circle()
                            .stroke(.white.opacity(0.3), lineWidth: 1)
                    )
                    .shadow(color: color.opacity(0.7), radius: 7, x: 0, y: 0)
                    .offset(
                        x: cos(rad) * orbitRadius,
                        y: sin(rad) * orbitRadius
                    )
            }
        }
        .frame(width: 300, height: 300)
        .onAppear { startAnimations() }
        .onDisappear { resetAnimations() }
    }

    private func startAnimations() {
        guard !reduceMotion else { return }
        withAnimation(.easeInOut(duration: 2.8).repeatForever(autoreverses: true)) {
            orbScale = 1.065
        }
        withAnimation(.easeInOut(duration: 3.4).repeatForever(autoreverses: true)) {
            glowOpacity = 1.0
        }
        withAnimation(.linear(duration: 28).repeatForever(autoreverses: false)) {
            nodeAngle = 360
        }
    }

    private func resetAnimations() {
        orbScale = 1.0
        glowOpacity = 0.6
        nodeAngle = 0
    }
}

// ─────────────────────────────────────────────────────────────────
// MARK: Screen 2 — Voice Capture Visual
// ─────────────────────────────────────────────────────────────────

struct VoiceCaptureVisual: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var ring1Scale: CGFloat = 1.0
    @State private var ring2Scale: CGFloat = 1.0
    @State private var ring3Scale: CGFloat = 1.0
    @State private var ring1Opacity: Double = 0.5
    @State private var ring2Opacity: Double = 0.35
    @State private var ring3Opacity: Double = 0.22
    @State private var showTranscript = false

    var body: some View {
        VStack(spacing: 20) {
            ZStack {
                // Pulsing listening rings
                listeningRing(scale: ring1Scale, opacity: ring1Opacity, baseSize: 152)
                listeningRing(scale: ring2Scale, opacity: ring2Opacity, baseSize: 192)
                listeningRing(scale: ring3Scale, opacity: ring3Opacity, baseSize: 232)

                // Microphone orb
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    NeurolineMemoryOS.Colors.neuralViolet,
                                    NeurolineMemoryOS.Colors.memoryBlue.opacity(0.75)
                                ],
                                center: .init(x: 0.35, y: 0.3),
                                startRadius: 0,
                                endRadius: 62
                            )
                        )
                        .frame(width: 120, height: 120)
                        .shadow(
                            color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.5),
                            radius: 20, x: 0, y: 6
                        )

                    // Pearl highlight on mic orb
                    Ellipse()
                        .fill(
                            LinearGradient(
                                colors: [.white.opacity(0.32), .clear],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 52, height: 34)
                        .offset(x: -14, y: -16)
                        .blendMode(.plusLighter)

                    Image(systemName: "mic.fill")
                        .font(.neurolineRounded(40, weight: .medium))
                        .foregroundStyle(.white)
                }

                // Animated waveform bars (centred below the orb)
                if reduceMotion {
                    staticWaveform
                        .offset(y: 88)
                } else {
                    TimelineView(.animation) { timeline in
                        let t = timeline.date.timeIntervalSinceReferenceDate
                        HStack(spacing: 5) {
                            ForEach(0..<7, id: \.self) { i in
                                let phase = Double(i) * 0.72
                                let h = max(6, 14 + sin(t * 4.2 + phase) * 11)
                                RoundedRectangle(cornerRadius: 2, style: .continuous)
                                    .fill(
                                        LinearGradient(
                                            colors: [
                                                NeurolineMemoryOS.Colors.memoryBlue,
                                                NeurolineMemoryOS.Colors.cognitiveGlow.opacity(0.8)
                                            ],
                                            startPoint: .bottom,
                                            endPoint: .top
                                        )
                                    )
                                    .frame(width: 4, height: h)
                            }
                        }
                    }
                    .offset(y: 88)
                }
            }
            .frame(width: 280, height: 250)

            // Transcript card
            if showTranscript {
                transcriptCard
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
        .onAppear { startAnimations() }
        .onDisappear {
            ring1Scale = 1; ring2Scale = 1; ring3Scale = 1
            ring1Opacity = 0.5; ring2Opacity = 0.35; ring3Opacity = 0.22
            showTranscript = false
        }
    }

    private var staticWaveform: some View {
        HStack(spacing: 5) {
            ForEach([14, 22, 18, 28, 16, 24, 12] as [CGFloat], id: \.self) { h in
                RoundedRectangle(cornerRadius: 2)
                    .fill(NeurolineMemoryOS.Colors.memoryBlue)
                    .frame(width: 4, height: h)
            }
        }
    }

    private var transcriptCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("\"I felt clearer after my morning walk.\"")
                .font(NeurolineMemoryOS.Typography.bodyMedium())
                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                .italic()

            HStack(spacing: 5) {
                Image(systemName: "lock.shield.fill")
                    .font(.neurolineRounded(10, weight: .semibold))
                Text("Processed privately on this device")
                    .font(NeurolineMemoryOS.Typography.caption())
            }
            .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
        }
        .padding(NeurolineMemoryOS.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(NeurolineMemoryOS.Colors.surfaceElevated)
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                .strokeBorder(NeurolineMemoryOS.Colors.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous))
        .shadow(
            color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.08),
            radius: 12, x: 0, y: 4
        )
    }

    private func listeningRing(scale: CGFloat, opacity: Double, baseSize: CGFloat) -> some View {
        Circle()
            .stroke(
                NeurolineMemoryOS.Colors.neuralViolet.opacity(opacity),
                lineWidth: 1.5
            )
            .frame(width: baseSize, height: baseSize)
            .scaleEffect(scale)
    }

    private func startAnimations() {
        guard !reduceMotion else { showTranscript = true; return }

        withAnimation(.easeOut(duration: 2.2).repeatForever(autoreverses: true)) {
            ring1Scale = 1.06; ring1Opacity = 0.22
        }
        withAnimation(.easeOut(duration: 2.2).delay(0.35).repeatForever(autoreverses: true)) {
            ring2Scale = 1.05; ring2Opacity = 0.16
        }
        withAnimation(.easeOut(duration: 2.2).delay(0.7).repeatForever(autoreverses: true)) {
            ring3Scale = 1.04; ring3Opacity = 0.10
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                showTranscript = true
            }
        }
    }
}

// ─────────────────────────────────────────────────────────────────
// MARK: Screen 3 — Recall Preview Visual
// ─────────────────────────────────────────────────────────────────

struct RecallPreviewVisual: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var showQuery = false
    @State private var showChips = false
    @State private var showAnswer = false

    private let chips = ["morning walk", "quiet morning", "clarity"]

    var body: some View {
        VStack(spacing: 12) {
            // Query card
            queryCard
                .opacity(showQuery ? 1 : 0)
                .offset(y: showQuery ? 0 : -10)
                .animation(
                    reduceMotion ? .none : .spring(response: 0.55, dampingFraction: 0.82),
                    value: showQuery
                )

            // Memory chips
            if showChips {
                HStack(spacing: 8) {
                    ForEach(Array(chips.enumerated()), id: \.offset) { i, chip in
                        memoryChip(text: chip)
                            .transition(.opacity.combined(with: .scale(scale: 0.85)))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            // Answer card
            answerCard
                .opacity(showAnswer ? 1 : 0)
                .offset(y: showAnswer ? 0 : 10)
                .animation(
                    reduceMotion ? .none : .spring(response: 0.6, dampingFraction: 0.82),
                    value: showAnswer
                )
        }
        .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
        .onAppear { startSequence() }
        .onDisappear {
            showQuery = false
            showChips = false
            showAnswer = false
        }
    }

    private var queryCard: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.12))
                    .frame(width: 32, height: 32)
                Image(systemName: "magnifyingglass")
                    .font(.neurolineRounded(14, weight: .semibold))
                    .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
            }

            Text("When did I feel clear?")
                .font(NeurolineMemoryOS.Typography.bodyMedium())
                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)

            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(NeurolineMemoryOS.Colors.surfaceElevated)
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            NeurolineMemoryOS.Colors.neuralViolet.opacity(0.4),
                            NeurolineMemoryOS.Colors.memoryBlue.opacity(0.2)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.5
                )
        )
        .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous))
        .shadow(
            color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.12),
            radius: 10, x: 0, y: 3
        )
    }

    private var answerCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 5) {
                Image(systemName: "sparkles")
                    .font(.neurolineRounded(10, weight: .semibold))
                Text("FROM YOUR MEMORY")
                    .font(NeurolineMemoryOS.Typography.micro())
                    .kerning(0.5)
            }
            .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)

            Text("A quiet morning and your walk both connected with feeling lighter.")
                .font(NeurolineMemoryOS.Typography.body())
                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                .lineSpacing(3)
        }
        .padding(NeurolineMemoryOS.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [
                    NeurolineMemoryOS.Colors.surfaceElevated,
                    NeurolineMemoryOS.Colors.surfaceTinted.opacity(0.4)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            NeurolineMemoryOS.Colors.neuralViolet.opacity(0.28),
                            NeurolineMemoryOS.Colors.memoryBlue.opacity(0.18)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.5
                )
        )
        .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous))
        .shadow(
            color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.14),
            radius: 14, x: 0, y: 5
        )
    }

    private func memoryChip(text: String) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(NeurolineMemoryOS.Colors.neuralViolet)
                .frame(width: 5, height: 5)
            Text(text)
                .font(NeurolineMemoryOS.Typography.caption())
                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(NeurolineMemoryOS.Colors.surfaceElevated)
        .overlay(
            Capsule().strokeBorder(NeurolineMemoryOS.Colors.border, lineWidth: 1)
        )
        .clipShape(Capsule())
    }

    private func startSequence() {
        guard !reduceMotion else {
            showQuery = true; showChips = true; showAnswer = true
            return
        }
        withAnimation { showQuery = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { showChips = true }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) {
            withAnimation { showAnswer = true }
        }
    }
}

// ─────────────────────────────────────────────────────────────────
// MARK: Screen 4 — Reflection Preview Visual
// ─────────────────────────────────────────────────────────────────

struct ReflectionPreviewVisual: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var threadProgress: CGFloat = 0
    @State private var visibleCards: Set<Int> = []
    @State private var nodePulse: CGFloat = 1.0

    private let insightCards: [(icon: String, label: String, title: String, body: String)] = [
        (
            "arrow.triangle.2.circlepath.circle.fill",
            "RECURRING PATTERN",
            "Rest keeps returning",
            "Several related thoughts point toward slowing down and needing more space."
        ),
        (
            "arrow.triangle.2.circlepath.circle.fill",
            "RECURRING PATTERN",
            "Quiet moments bring clarity",
            "A few memories connect walking or calm mornings with feeling clearer."
        ),
        (
            "link.circle.fill",
            "CONNECTED THREAD",
            "Energy, rest, and clarity",
            "Recent thoughts around these themes are starting to link across your timeline."
        )
    ]

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Animated thread line — draws from 0→1 progressively
            GeometryReader { geo in
                Path { p in
                    p.move(to: CGPoint(x: 28, y: 12))
                    p.addCurve(
                        to: CGPoint(x: 28, y: geo.size.height - 12),
                        control1: CGPoint(x: 90, y: geo.size.height * 0.3),
                        control2: CGPoint(x: -34, y: geo.size.height * 0.7)
                    )
                }
                .trim(from: 0, to: threadProgress)
                .stroke(
                    LinearGradient(
                        colors: [
                            NeurolineMemoryOS.Colors.neuralViolet.opacity(0.35),
                            NeurolineMemoryOS.Colors.memoryBlue.opacity(0.22),
                            NeurolineMemoryOS.Colors.neuralViolet.opacity(0.10)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [6, 4])
                )
                .animation(
                    reduceMotion ? .none : .easeOut(duration: 1.6),
                    value: threadProgress
                )

                // Memory node — pulses at the thread origin
                Circle()
                    .fill(NeurolineMemoryOS.Colors.neuralViolet)
                    .frame(width: 10, height: 10)
                    .scaleEffect(nodePulse)
                    .shadow(
                        color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.5),
                        radius: 6
                    )
                    .position(x: 28, y: 12)
                    .animation(
                        reduceMotion ? .none : .easeInOut(duration: 1.5).repeatForever(autoreverses: true),
                        value: nodePulse
                    )
            }
            .frame(height: 220)

            // Staggered insight cards — each triggered independently for true stagger
            VStack(spacing: 10) {
                ForEach(Array(insightCards.enumerated()), id: \.offset) { i, card in
                    if visibleCards.contains(i) {
                        insightCard(card)
                            .transition(.opacity.combined(with: .move(edge: .trailing)))
                    }
                }
            }
            .padding(.leading, 52)
            .padding(.trailing, NeurolineMemoryOS.Spacing.xl)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
        .onAppear { startSequence() }
        .onDisappear {
            threadProgress = 0
            visibleCards = []
            nodePulse = 1.0
        }
    }

    private func insightCard(_ card: (icon: String, label: String, title: String, body: String)) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                Image(systemName: card.icon)
                    .font(.neurolineRounded(10, weight: .semibold))
                Text(card.label)
                    .font(NeurolineMemoryOS.Typography.micro())
                    .kerning(0.4)
            }
            .foregroundStyle(NeurolineMemoryOS.Colors.memoryBlue)

            Text(card.title)
                .font(NeurolineMemoryOS.Typography.cardTitle())
                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)

            Text(card.body)
                .font(.neurolineRounded(11.5, weight: .regular))
                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                .lineSpacing(2)
                .lineLimit(3)
        }
        .padding(NeurolineMemoryOS.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(NeurolineMemoryOS.Colors.surfaceElevated)
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous)
                .strokeBorder(NeurolineMemoryOS.Colors.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous))
        .shadow(
            color: NeurolineMemoryOS.Colors.shadowColor.opacity(0.5),
            radius: 8, x: 0, y: 3
        )
    }

    private func startSequence() {
        guard !reduceMotion else {
            threadProgress = 1
            visibleCards = [0, 1, 2]
            nodePulse = 1.15
            return
        }
        withAnimation(.easeOut(duration: 1.6)) { threadProgress = 1 }
        nodePulse = 1.18

        // True staggered reveal — each card triggered separately
        for i in 0..<insightCards.count {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25 + Double(i) * 0.22) {
                withAnimation(.spring(response: 0.62, dampingFraction: 0.82)) {
                    _ = visibleCards.insert(i)
                }
            }
        }
    }
}

// ─────────────────────────────────────────────────────────────────
// MARK: Screen 5 — Privacy Vault Visual
// ─────────────────────────────────────────────────────────────────

struct PrivacyVisual: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var showNodes = false
    @State private var showLock = false
    @State private var showChips = false
    @State private var lockScale: CGFloat = 0.6

    private let trustChips: [(icon: String, label: String)] = [
        ("person.crop.circle.badge.xmark", "No account required"),
        ("cpu", "Private memory system"),
        ("square.and.arrow.up", "Export or delete anytime")
    ]

    var body: some View {
        VStack(spacing: 20) {
            // Phone vault + lock assembly
            ZStack(alignment: .top) {
                // Lock badge — positioned above the phone
                if showLock {
                    ZStack {
                        Circle()
                            .fill(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.14))
                            .frame(width: 72, height: 72)
                        Circle()
                            .fill(NeurolineMemoryOS.Colors.neuralViolet)
                            .frame(width: 56, height: 56)
                        Image(systemName: "lock.shield.fill")
                            .font(.neurolineRounded(24, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                    .shadow(
                        color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.45),
                        radius: 18, x: 0, y: 4
                    )
                    .scaleEffect(lockScale)
                    .offset(y: -28) // sits just above the phone top edge
                    .transition(.opacity.combined(with: .scale(scale: 0.7)))
                }

                // Phone capsule (the vault)
                ZStack {
                    // Phone body
                    RoundedRectangle(cornerRadius: 34, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    NeurolineMemoryOS.Colors.surfaceElevated,
                                    NeurolineMemoryOS.Colors.surfaceTinted.opacity(0.5)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 170, height: 230)
                        .overlay(
                            RoundedRectangle(cornerRadius: 34, style: .continuous)
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [
                                            NeurolineMemoryOS.Colors.border,
                                            NeurolineMemoryOS.Colors.borderSubtle
                                        ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    ),
                                    lineWidth: 1.5
                                )
                        )
                        .shadow(
                            color: NeurolineMemoryOS.Colors.shadowColor,
                            radius: 20, x: 0, y: 8
                        )

                    // Memory nodes inside the phone
                    if showNodes {
                        memoryNodeGrid
                            .transition(.opacity.combined(with: .scale(scale: 0.85)))
                    }

                    // Subtle inner glow — shows data is "contained"
                    RoundedRectangle(cornerRadius: 34, style: .continuous)
                        .fill(
                            RadialGradient(
                                colors: [
                                    NeurolineMemoryOS.Colors.neuralViolet.opacity(0.06),
                                    .clear
                                ],
                                center: .center,
                                startRadius: 0,
                                endRadius: 80
                            )
                        )
                        .frame(width: 170, height: 230)
                }
                .padding(.top, 36) // push phone down so lock sits above it
            }
            .frame(height: 300)

            // Trust chips
            if showChips {
                VStack(spacing: 8) {
                    ForEach(trustChips, id: \.label) { chip in
                        trustChipRow(icon: chip.icon, label: chip.label)
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }
                }
            }
        }
        .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
        .onAppear { startSequence() }
        .onDisappear {
            showNodes = false
            showLock = false
            showChips = false
            lockScale = 0.6
        }
    }

    private var memoryNodeGrid: some View {
        VStack(spacing: 14) {
            HStack(spacing: 14) { memoryDot(); memoryDot() }
            HStack(spacing: 14) { memoryDot(); memoryDot(); memoryDot() }
            HStack(spacing: 14) { memoryDot(); memoryDot() }
        }
    }

    private func memoryDot() -> some View {
        Circle()
            .fill(NeurolineMemoryOS.Colors.memoryBlue.opacity(0.65))
            .frame(width: 9, height: 9)
            .overlay(
                Circle()
                    .stroke(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.3), lineWidth: 1)
            )
            .shadow(
                color: NeurolineMemoryOS.Colors.memoryBlue.opacity(0.4),
                radius: 5
            )
    }

    private func trustChipRow(icon: String, label: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.neurolineRounded(15, weight: .medium))
                .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                .frame(width: 22)
            Text(label)
                .font(NeurolineMemoryOS.Typography.bodyMedium())
                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
            Spacer()
            Image(systemName: "checkmark")
                .font(.neurolineRounded(11, weight: .semibold))
                .foregroundStyle(NeurolineMemoryOS.Colors.memoryBlue)
        }
        .padding(.horizontal, NeurolineMemoryOS.Spacing.md)
        .padding(.vertical, 13)
        .background(NeurolineMemoryOS.Colors.surfaceElevated)
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous)
                .strokeBorder(NeurolineMemoryOS.Colors.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous))
    }

    private func startSequence() {
        guard !reduceMotion else {
            showNodes = true; showLock = true; showChips = true; lockScale = 1.0
            return
        }
        withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
            showNodes = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.65)) {
                showLock = true
                lockScale = 1.0
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.85) {
            withAnimation(.spring(response: 0.65, dampingFraction: 0.8)) {
                showChips = true
            }
        }
    }
}

// ─────────────────────────────────────────────────────────────────
// MARK: Notification Reminder Visual (onboarding finale)
// ─────────────────────────────────────────────────────────────────

struct NotificationReminderVisual: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var bellScale: CGFloat = 1.0
    @State private var glowOpacity: Double = 0.55
    @State private var ringRotation: Double = 0

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            NeurolineMemoryOS.Colors.neuralViolet.opacity(glowOpacity * 0.2),
                            NeurolineMemoryOS.Colors.memoryBlue.opacity(glowOpacity * 0.1),
                            .clear
                        ],
                        center: .center,
                        startRadius: 0,
                        endRadius: 140
                    )
                )
                .frame(width: 280, height: 280)
                .blur(radius: 24)
                .scaleEffect(bellScale)

            Circle()
                .strokeBorder(
                    AngularGradient(
                        colors: [
                            NeurolineMemoryOS.Colors.neuralViolet.opacity(0.35),
                            NeurolineMemoryOS.Colors.memoryBlue.opacity(0.2),
                            NeurolineMemoryOS.Colors.neuralViolet.opacity(0.1),
                            NeurolineMemoryOS.Colors.neuralViolet.opacity(0.35)
                        ],
                        center: .center
                    ),
                    lineWidth: 1.5
                )
                .frame(width: 200, height: 200)
                .rotationEffect(.degrees(ringRotation))

            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [
                                NeurolineMemoryOS.Colors.neuralViolet,
                                NeurolineMemoryOS.Colors.memoryBlue.opacity(0.85)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 120, height: 120)
                    .shadow(color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.4), radius: 20, x: 0, y: 8)

                Image(systemName: "bell.badge.fill")
                    .font(.system(size: 44, weight: .medium))
                    .foregroundStyle(.white.opacity(0.95))
                    .symbolRenderingMode(.hierarchical)
            }
            .scaleEffect(bellScale)
        }
        .frame(height: 260)
        .onAppear { startAnimations() }
        .onDisappear { stopAnimations() }
    }

    private func startAnimations() {
        guard !reduceMotion else { return }
        withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) {
            bellScale = 1.05
            glowOpacity = 0.85
        }
        withAnimation(.linear(duration: 18).repeatForever(autoreverses: false)) {
            ringRotation = 360
        }
    }

    private func stopAnimations() {
        bellScale = 1.0
        glowOpacity = 0.55
        ringRotation = 0
    }
}

// ─────────────────────────────────────────────────────────────────
// MARK: Welcome Setup Visual (post-notification, pre-paywall)
// ─────────────────────────────────────────────────────────────────

struct WelcomeSetupOrbVisual: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var orbScale: CGFloat = 1.0
    @State private var glowOpacity: Double = 0.55
    @State private var ring1Scale: CGFloat = 1.0
    @State private var ring2Scale: CGFloat = 1.0
    @State private var ring1Opacity: Double = 0.45
    @State private var ring2Opacity: Double = 0.28

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            NeurolineMemoryOS.Colors.cognitiveGlow.opacity(glowOpacity * 0.22),
                            NeurolineMemoryOS.Colors.neuralViolet.opacity(glowOpacity * 0.10),
                            .clear
                        ],
                        center: .center,
                        startRadius: 0,
                        endRadius: 150
                    )
                )
                .frame(width: 300, height: 300)
                .blur(radius: 26)
                .scaleEffect(orbScale)

            welcomeRing(scale: ring2Scale, opacity: ring2Opacity, diameter: 220)
            welcomeRing(scale: ring1Scale, opacity: ring1Opacity, diameter: 176)

            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [
                                NeurolineMemoryOS.Colors.neuralViolet,
                                NeurolineMemoryOS.Colors.cognitiveGlow.opacity(0.9),
                                NeurolineMemoryOS.Colors.memoryBlue.opacity(0.78)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 132, height: 132)
                    .shadow(
                        color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.48),
                        radius: 24,
                        x: 0,
                        y: 8
                    )

                Ellipse()
                    .fill(
                        LinearGradient(
                            colors: [.white.opacity(0.42), .white.opacity(0.05), .clear],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 72, height: 44)
                    .offset(x: -18, y: -20)
                    .blendMode(.plusLighter)

                Image(systemName: "sparkles")
                    .font(.system(size: 40, weight: .medium))
                    .foregroundStyle(.white.opacity(0.95))
                    .symbolRenderingMode(.hierarchical)
            }
            .scaleEffect(orbScale)
        }
        .frame(height: 250)
        .onAppear { startAnimations() }
        .onDisappear { stopAnimations() }
    }

    private func welcomeRing(scale: CGFloat, opacity: Double, diameter: CGFloat) -> some View {
        Circle()
            .strokeBorder(
                NeurolineMemoryOS.Colors.neuralViolet.opacity(opacity),
                lineWidth: 1.5
            )
            .frame(width: diameter, height: diameter)
            .scaleEffect(scale)
    }

    private func startAnimations() {
        guard !reduceMotion else { return }
        withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) {
            orbScale = 1.05
            glowOpacity = 0.9
        }
        withAnimation(.easeOut(duration: 2.4).repeatForever(autoreverses: false)) {
            ring1Scale = 1.14
            ring1Opacity = 0.08
        }
        withAnimation(.easeOut(duration: 2.4).repeatForever(autoreverses: false).delay(0.55)) {
            ring2Scale = 1.2
            ring2Opacity = 0.05
        }
    }

    private func stopAnimations() {
        orbScale = 1.0
        glowOpacity = 0.55
        ring1Scale = 1.0
        ring2Scale = 1.0
        ring1Opacity = 0.45
        ring2Opacity = 0.28
    }
}
