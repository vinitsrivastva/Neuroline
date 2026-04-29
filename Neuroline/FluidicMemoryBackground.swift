import SwiftUI

// MARK: - Fluidic Memory Background
// Subtle, premium background with memory glows

struct FluidicMemoryBackground: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var animate = false
    
    var body: some View {
        ZStack {
            // Base gradient canvas
            NeurolineMemoryOS.Gradients.fluidicCanvas
                .ignoresSafeArea()
            
            // Memory glows (only if motion allowed)
            if !reduceMotion {
                GeometryReader { geometry in
                    ZStack {
                        // Top memory glow
                        memoryGlow(
                            size: 320,
                            colors: [
                                NeurolineMemoryOS.Colors.cognitiveGlow.opacity(0.08),
                                NeurolineMemoryOS.Colors.neuralViolet.opacity(0.04),
                                .clear
                            ]
                        )
                        .blur(radius: 40)
                        .offset(
                            x: animate ? -30 : 20,
                            y: animate ? -60 : -90
                        )
                        .position(
                            x: geometry.size.width * 0.3,
                            y: geometry.size.height * 0.2
                        )
                        
                        // Bottom memory glow
                        memoryGlow(
                            size: 280,
                            colors: [
                                NeurolineMemoryOS.Colors.memoryBlue.opacity(0.06),
                                NeurolineMemoryOS.Colors.neuralViolet.opacity(0.03),
                                .clear
                            ]
                        )
                        .blur(radius: 35)
                        .offset(
                            x: animate ? 30 : -30,
                            y: animate ? 50 : 80
                        )
                        .position(
                            x: geometry.size.width * 0.7,
                            y: geometry.size.height * 0.8
                        )
                    }
                }
                .ignoresSafeArea()
                .onAppear {
                    withAnimation(
                        .easeInOut(duration: 10)
                        .repeatForever(autoreverses: true)
                    ) {
                        animate = true
                    }
                }
            }
        }
    }
    
    private func memoryGlow(size: CGFloat, colors: [Color]) -> some View {
        Circle()
            .fill(
                RadialGradient(
                    colors: colors,
                    center: .center,
                    startRadius: 0,
                    endRadius: size / 2
                )
            )
            .frame(width: size, height: size)
    }
}
