import SwiftUI

// MARK: - Onboarding Animated Visuals
// Premium, fluidic visual components for each onboarding screen

// MARK: - Screen 1: Memory Orb Visual

struct MemoryOrbVisual: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isAnimating = false
    @State private var nodeRotation: Double = 0
    
    var body: some View {
        ZStack {
            // Background glow
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            NeurolineMemoryOS.Colors.neuralViolet.opacity(0.3),
                            NeurolineMemoryOS.Colors.memoryBlue.opacity(0.2),
                            .clear
                        ],
                        center: .center,
                        startRadius: 0,
                        endRadius: 140
                    )
                )
                .frame(width: 280, height: 280)
                .blur(radius: 40)
                .scaleEffect(isAnimating ? 1.1 : 1.0)
            
            // Central orb
            Circle()
                .fill(
                    LinearGradient(
                        colors: [
                            NeurolineMemoryOS.Colors.neuralViolet.opacity(0.8),
                            NeurolineMemoryOS.Colors.memoryBlue.opacity(0.6)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 160, height: 160)
                .overlay(
                    Circle()
                        .stroke(
                            LinearGradient(
                                colors: [
                                    NeurolineMemoryOS.Colors.neuralViolet.opacity(0.5),
                                    NeurolineMemoryOS.Colors.memoryBlue.opacity(0.3)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 2
                        )
                )
                .shadow(
                    color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.4),
                    radius: 24,
                    x: 0,
                    y: 8
                )
                .scaleEffect(isAnimating ? 1.05 : 1.0)
            
            // Orbiting memory nodes
            ZStack {
                ForEach(0..<6, id: \.self) { index in
                    memoryNode(angle: Double(index) * 60 + nodeRotation)
                }
            }
        }
        .frame(height: 300)
        .onAppear {
            guard !reduceMotion else { return }
            
            withAnimation(
                .easeInOut(duration: 3.0)
                .repeatForever(autoreverses: true)
            ) {
                isAnimating = true
            }
            
            withAnimation(
                .linear(duration: 40.0)
                .repeatForever(autoreverses: false)
            ) {
                nodeRotation = 360
            }
        }
    }
    
    private func memoryNode(angle: Double) -> some View {
        let radius: CGFloat = 110
        let x = cos(angle * .pi / 180) * radius
        let y = sin(angle * .pi / 180) * radius
        
        return Circle()
            .fill(NeurolineMemoryOS.Colors.memoryBlue.opacity(0.6))
            .frame(width: 12, height: 12)
            .overlay(
                Circle()
                    .stroke(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.4), lineWidth: 1.5)
            )
            .shadow(
                color: NeurolineMemoryOS.Colors.memoryBlue.opacity(0.5),
                radius: 8,
                x: 0,
                y: 2
            )
            .offset(x: x, y: y)
    }
}

// MARK: - Screen 2: Voice Capture Visual

struct VoiceCaptureVisual: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isAnimating = false
    @State private var wavePhase: CGFloat = 0
    @State private var showTranscript = false
    
    var body: some View {
        VStack(spacing: 24) {
            ZStack {
                // Listening rings
                ForEach(0..<3, id: \.self) { index in
                    Circle()
                        .stroke(
                            NeurolineMemoryOS.Colors.neuralViolet.opacity(0.3 - Double(index) * 0.1),
                            lineWidth: 2
                        )
                        .frame(
                            width: 140 + CGFloat(index) * 40,
                            height: 140 + CGFloat(index) * 40
                        )
                        .scaleEffect(isAnimating ? 1.0 + CGFloat(index) * 0.1 : 1.0)
                        .opacity(isAnimating ? 0.2 : 0.5)
                }
                
                // Central microphone orb
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    NeurolineMemoryOS.Colors.neuralViolet.opacity(0.8),
                                    NeurolineMemoryOS.Colors.memoryBlue.opacity(0.6)
                                ],
                                center: .center,
                                startRadius: 0,
                                endRadius: 60
                            )
                        )
                        .frame(width: 120, height: 120)
                    
                    Image(systemName: "mic.fill")
                        .font(.neurolineRounded(42, weight: .medium))
                        .foregroundStyle(.white)
                }
                .shadow(
                    color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.4),
                    radius: 16,
                    x: 0,
                    y: 6
                )
                
                // Waveform bars
                HStack(spacing: 4) {
                    ForEach(0..<5, id: \.self) { index in
                        waveBar(index: index)
                    }
                }
                .offset(y: 80)
            }
            .frame(height: 240)
            
            // Transcript card
            if showTranscript {
                VStack(alignment: .leading, spacing: 8) {
                    Text("\"I felt clearer after my morning walk.\"")
                        .font(NeurolineMemoryOS.Typography.body())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                        .italic()
                    
                    HStack(spacing: 6) {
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
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
        .onAppear {
            guard !reduceMotion else {
                showTranscript = true
                return
            }
            
            withAnimation(
                .easeInOut(duration: 2.0)
                .repeatForever(autoreverses: true)
            ) {
                isAnimating = true
            }
            
            withAnimation(
                .linear(duration: 1.5)
                .repeatForever(autoreverses: false)
            ) {
                wavePhase = 2 * .pi
            }
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                    showTranscript = true
                }
            }
        }
    }
    
    private func waveBar(index: Int) -> some View {
        let height: CGFloat = reduceMotion ? 20 : 12 + sin(wavePhase + Double(index) * 0.6) * 8
        
        return RoundedRectangle(cornerRadius: 2, style: .continuous)
            .fill(NeurolineMemoryOS.Colors.memoryBlue)
            .frame(width: 4, height: max(8, height))
    }
}

// MARK: - Screen 3: Recall Preview Visual

struct RecallPreviewVisual: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showQuery = false
    @State private var showAnswer = false
    @State private var showChips = false
    
    var body: some View {
        VStack(spacing: 16) {
            // Query card
            if showQuery {
                HStack(spacing: 12) {
                    Image(systemName: "magnifyingglass")
                        .font(.neurolineRounded(16, weight: .medium))
                        .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                    
                    Text("When did I feel clear?")
                        .font(NeurolineMemoryOS.Typography.body())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                    
                    Spacer()
                }
                .padding(NeurolineMemoryOS.Spacing.md)
                .background(NeurolineMemoryOS.Colors.surfaceElevated)
                .overlay(
                    RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous)
                        .strokeBorder(
                            NeurolineMemoryOS.Colors.neuralViolet.opacity(0.3),
                            lineWidth: 1.5
                        )
                )
                .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous))
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
            
            // Answer card
            if showAnswer {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 6) {
                        Image(systemName: "sparkles")
                            .font(.neurolineRounded(12, weight: .semibold))
                        Text("ANSWER")
                            .font(NeurolineMemoryOS.Typography.micro())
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
                            NeurolineMemoryOS.Colors.surfaceTinted.opacity(0.3)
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
                                    NeurolineMemoryOS.Colors.neuralViolet.opacity(0.3),
                                    NeurolineMemoryOS.Colors.memoryBlue.opacity(0.2)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.5
                        )
                )
                .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous))
                .shadow(
                    color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.15),
                    radius: 12,
                    x: 0,
                    y: 4
                )
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
            
            // Memory chips
            if showChips {
                HStack(spacing: 8) {
                    memoryChip(text: "morning walk", isConnected: true)
                    memoryChip(text: "quiet morning", isConnected: true)
                    memoryChip(text: "clarity", isConnected: false)
                }
                .transition(.opacity.combined(with: .scale(scale: 0.8)))
            }
        }
        .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
        .onAppear {
            guard !reduceMotion else {
                showQuery = true
                showAnswer = true
                showChips = true
                return
            }
            
            withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
                showQuery = true
            }
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                    showAnswer = true
                }
            }
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
                    showChips = true
                }
            }
        }
    }
    
    private func memoryChip(text: String, isConnected: Bool) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(isConnected ? NeurolineMemoryOS.Colors.neuralViolet : NeurolineMemoryOS.Colors.memoryBlue)
                .frame(width: 6, height: 6)
            
            Text(text)
                .font(NeurolineMemoryOS.Typography.caption())
                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(NeurolineMemoryOS.Colors.surfaceElevated)
        .overlay(
            Capsule()
                .strokeBorder(NeurolineMemoryOS.Colors.border, lineWidth: 1)
        )
        .clipShape(Capsule())
    }
}

// MARK: - Screen 4: Reflection Preview Visual

struct ReflectionPreviewVisual: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showCards = false
    @State private var drawThread = false
    
    var body: some View {
        ZStack {
            // Background connected thread
            if drawThread {
                connectedThreadPath()
                    .trim(from: 0, to: drawThread ? 1 : 0)
                    .stroke(
                        LinearGradient(
                            colors: [
                                NeurolineMemoryOS.Colors.neuralViolet.opacity(0.3),
                                NeurolineMemoryOS.Colors.memoryBlue.opacity(0.2),
                                NeurolineMemoryOS.Colors.neuralViolet.opacity(0.1)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [5, 3])
                    )
                    .frame(height: 200)
            }
            
            // Insight cards
            VStack(spacing: 12) {
                if showCards {
                    insightCard(
                        title: "Rest keeps returning",
                        subtitle: "Several related thoughts point toward slowing down and needing more space.",
                        delay: 0
                    )
                    
                    insightCard(
                        title: "Quiet moments bring clarity",
                        subtitle: "A few memories connect walking or calm mornings with feeling clearer.",
                        delay: 0.1
                    )
                }
            }
            .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
        }
        .onAppear {
            guard !reduceMotion else {
                showCards = true
                drawThread = true
                return
            }
            
            withAnimation(.easeOut(duration: 1.5)) {
                drawThread = true
            }
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                    showCards = true
                }
            }
        }
    }
    
    private func connectedThreadPath() -> Path {
        Path { path in
            path.move(to: CGPoint(x: 40, y: 0))
            path.addCurve(
                to: CGPoint(x: 40, y: 200),
                control1: CGPoint(x: 100, y: 70),
                control2: CGPoint(x: -20, y: 130)
            )
        }
    }
    
    private func insightCard(title: String, subtitle: String, delay: Double) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "arrow.triangle.2.circlepath.circle.fill")
                    .font(.neurolineRounded(11, weight: .semibold))
                Text("RECURRING PATTERN")
                    .font(NeurolineMemoryOS.Typography.micro())
            }
            .foregroundStyle(NeurolineMemoryOS.Colors.memoryBlue)
            
            Text(title)
                .font(NeurolineMemoryOS.Typography.cardTitle())
                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
            
            Text(subtitle)
                .font(.neurolineRounded(12, weight: .regular))
                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                .lineSpacing(2)
        }
        .padding(NeurolineMemoryOS.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(NeurolineMemoryOS.Colors.surfaceElevated)
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous)
                .strokeBorder(NeurolineMemoryOS.Colors.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous))
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }
}

// MARK: - Screen 5: Privacy Visual

struct PrivacyVisual: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showLock = false
    @State private var showNodes = false
    @State private var showChips = false
    
    var body: some View {
        VStack(spacing: 24) {
            // Phone with lock
            ZStack {
                // Phone frame
                RoundedRectangle(cornerRadius: 32, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                NeurolineMemoryOS.Colors.surfaceElevated.opacity(0.8),
                                NeurolineMemoryOS.Colors.surfaceTinted.opacity(0.3)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 180, height: 240)
                    .overlay(
                        RoundedRectangle(cornerRadius: 32, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        NeurolineMemoryOS.Colors.border,
                                        NeurolineMemoryOS.Colors.borderSubtle
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 2
                            )
                    )
                    .shadow(
                        color: NeurolineMemoryOS.Elevation.elevated().0,
                        radius: 16,
                        x: 0,
                        y: 8
                    )
                
                // Memory nodes inside phone
                if showNodes {
                    VStack(spacing: 12) {
                        HStack(spacing: 12) {
                            memoryDot()
                            memoryDot()
                        }
                        HStack(spacing: 12) {
                            memoryDot()
                            memoryDot()
                            memoryDot()
                        }
                        HStack(spacing: 12) {
                            memoryDot()
                            memoryDot()
                        }
                    }
                    .transition(.scale.combined(with: .opacity))
                }
                
                // Lock icon
                if showLock {
                    ZStack {
                        Circle()
                            .fill(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.15))
                            .frame(width: 70, height: 70)
                        
                        Circle()
                            .fill(NeurolineMemoryOS.Colors.neuralViolet)
                            .frame(width: 56, height: 56)
                        
                        Image(systemName: "lock.shield.fill")
                            .font(.neurolineRounded(24, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                    .shadow(
                        color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.4),
                        radius: 16,
                        x: 0,
                        y: 4
                    )
                    .offset(y: -140)
                    .transition(.scale.combined(with: .opacity))
                }
            }
            
            // Trust chips
            if showChips {
                VStack(spacing: 10) {
                    trustChip(icon: "person.crop.circle.badge.xmark", text: "No account required")
                    trustChip(icon: "cpu", text: "On-device AI")
                    trustChip(icon: "square.and.arrow.up", text: "Export or delete anytime")
                }
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
        .onAppear {
            guard !reduceMotion else {
                showLock = true
                showNodes = true
                showChips = true
                return
            }
            
            withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                showNodes = true
            }
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.7).delay(0.1)) {
                    showLock = true
                }
            }
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                    showChips = true
                }
            }
        }
    }
    
    private func memoryDot() -> some View {
        Circle()
            .fill(NeurolineMemoryOS.Colors.memoryBlue.opacity(0.6))
            .frame(width: 8, height: 8)
            .overlay(
                Circle()
                    .stroke(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.3), lineWidth: 1)
            )
    }
    
    private func trustChip(icon: String, text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.neurolineRounded(14, weight: .medium))
                .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
            
            Text(text)
                .font(NeurolineMemoryOS.Typography.body())
                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
            
            Spacer()
        }
        .padding(.horizontal, NeurolineMemoryOS.Spacing.md)
        .padding(.vertical, 12)
        .background(NeurolineMemoryOS.Colors.surfaceElevated)
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous)
                .strokeBorder(NeurolineMemoryOS.Colors.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous))
    }
}
