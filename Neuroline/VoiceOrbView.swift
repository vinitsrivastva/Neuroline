import SwiftUI

enum VoiceOrbState {
    case idle
    case preparing
    case listening
    case processing
    case success
    case error
}

struct VoiceOrbView: View {
    let state: VoiceOrbState
    @State private var breathe = false
    @State private var pulse = false
    @State private var rotate = false
    
    var body: some View {
        ZStack {
            // Outer glow rings
            ForEach(0..<3) { index in
                Circle()
                    .stroke(
                        LinearGradient(
                            colors: gradientColors,
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: ringLineWidth(for: index)
                    )
                    .frame(width: ringSize(for: index), height: ringSize(for: index))
                    .opacity(ringOpacity(for: index))
                    .scaleEffect(ringScale(for: index))
                    .blur(radius: ringBlur(for: index))
            }
            
            // Core orb with gradient
            Circle()
                .fill(
                    RadialGradient(
                        colors: coreGradientColors,
                        center: .center,
                        startRadius: 0,
                        endRadius: 70
                    )
                )
                .frame(width: 140, height: 140)
                .scaleEffect(breathe ? 1.08 : 1.0)
                .shadow(color: shadowColor, radius: 32, x: 0, y: 8)
                .overlay {
                    // Shimmer effect for processing
                    if state == .processing {
                        Circle()
                            .stroke(
                                LinearGradient(
                                    colors: [.white.opacity(0.5), .clear],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 3
                            )
                            .frame(width: 145, height: 145)
                            .rotationEffect(.degrees(rotate ? 360 : 0))
                    }
                }
            
            // Icon overlay
            orbIcon
                .scaleEffect(breathe ? 1.05 : 1.0)
        }
        .frame(height: 220)
        .onAppear {
            startAnimation()
        }
        .onChange(of: state) { _, _ in
            startAnimation()
        }
    }
    
    @ViewBuilder
    private var orbIcon: some View {
        Group {
            switch state {
            case .idle, .preparing:
                Image(systemName: "waveform")
                    .font(.neurolineRounded(42, weight: .medium))
                    .foregroundStyle(.white.opacity(0.9))
            case .listening:
                Image(systemName: "waveform")
                    .font(.neurolineRounded(42, weight: .semibold))
                    .foregroundStyle(.white)
                    .symbolEffect(.variableColor.iterative.reversing, isActive: true)
            case .processing:
                Image(systemName: "sparkles")
                    .font(.neurolineRounded(40, weight: .medium))
                    .foregroundStyle(.white.opacity(0.95))
            case .success:
                Image(systemName: "checkmark")
                    .font(.neurolineRounded(44, weight: .bold))
                    .foregroundStyle(.white)
            case .error:
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.neurolineRounded(36, weight: .medium))
                    .foregroundStyle(.white.opacity(0.9))
            }
        }
    }
    
    private var gradientColors: [Color] {
        switch state {
        case .idle, .preparing:
            return [
                NeurolineTheme.Colors.primary.opacity(0.3),
                NeurolineTheme.Colors.accent.opacity(0.2)
            ]
        case .listening:
            return [
                NeurolineTheme.Colors.primary.opacity(0.5),
                NeurolineTheme.Colors.accentCyan.opacity(0.4)
            ]
        case .processing:
            return [
                NeurolineTheme.Colors.accentGlow.opacity(0.4),
                NeurolineTheme.Colors.primary.opacity(0.3)
            ]
        case .success:
            return [
                Color.green.opacity(0.4),
                NeurolineTheme.Colors.accentCyan.opacity(0.3)
            ]
        case .error:
            return [
                Color.red.opacity(0.3),
                Color.orange.opacity(0.2)
            ]
        }
    }
    
    private var coreGradientColors: [Color] {
        switch state {
        case .idle, .preparing:
            return [
                NeurolineTheme.Colors.primary.opacity(0.85),
                NeurolineTheme.Colors.accent
            ]
        case .listening:
            return [
                NeurolineTheme.Colors.primary,
                NeurolineTheme.Colors.accentCyan
            ]
        case .processing:
            return [
                NeurolineTheme.Colors.accentGlow.opacity(0.9),
                NeurolineTheme.Colors.primary
            ]
        case .success:
            return [
                Color(red: 52/255, green: 199/255, blue: 89/255),
                Color(red: 48/255, green: 176/255, blue: 199/255)
            ]
        case .error:
            return [
                Color(red: 255/255, green: 69/255, blue: 58/255).opacity(0.8),
                Color(red: 255/255, green: 149/255, blue: 0/255).opacity(0.7)
            ]
        }
    }
    
    private var shadowColor: Color {
        switch state {
        case .idle, .preparing:
            return NeurolineTheme.Colors.primary.opacity(0.3)
        case .listening:
            return NeurolineTheme.Colors.accentCyan.opacity(0.4)
        case .processing:
            return NeurolineTheme.Colors.accentGlow.opacity(0.35)
        case .success:
            return Color.green.opacity(0.3)
        case .error:
            return Color.red.opacity(0.25)
        }
    }
    
    private func ringSize(for index: Int) -> CGFloat {
        let base: CGFloat = 160
        return base + (CGFloat(index) * 40)
    }
    
    private func ringLineWidth(for index: Int) -> CGFloat {
        switch state {
        case .listening, .processing:
            return 2.0
        default:
            return 1.5
        }
    }
    
    private func ringOpacity(for index: Int) -> Double {
        let baseOpacity: Double
        switch state {
        case .idle, .preparing:
            baseOpacity = 0.25
        case .listening:
            baseOpacity = pulse ? 0.6 : 0.3
        case .processing:
            baseOpacity = 0.35
        case .success, .error:
            baseOpacity = 0.4
        }
        return baseOpacity / Double(index + 1)
    }
    
    private func ringScale(for index: Int) -> CGFloat {
        switch state {
        case .listening:
            return pulse ? 1.0 + (CGFloat(index) * 0.03) : 1.0
        default:
            return 1.0
        }
    }
    
    private func ringBlur(for index: Int) -> CGFloat {
        return CGFloat(index) * 4 + 2
    }
    
    private func startAnimation() {
        // Reset all animations
        breathe = false
        pulse = false
        rotate = false
        
        // Start state-specific animations
        switch state {
        case .idle:
            withAnimation(.easeInOut(duration: 2.5).repeatForever(autoreverses: true)) {
                breathe = true
            }
            
        case .preparing:
            withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) {
                breathe = true
            }
            
        case .listening:
            withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
                breathe = true
            }
            withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                pulse = true
            }
            
        case .processing:
            withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) {
                breathe = true
            }
            withAnimation(.linear(duration: 3.0).repeatForever(autoreverses: false)) {
                rotate = true
            }
            
        case .success:
            withAnimation(.spring(response: 0.6, dampingFraction: 0.7)) {
                breathe = true
            }
            
        case .error:
            withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) {
                breathe = true
            }
        }
    }
}
