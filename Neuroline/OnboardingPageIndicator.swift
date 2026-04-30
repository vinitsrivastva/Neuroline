import SwiftUI

// MARK: - Premium Onboarding Page Indicator
// Tappable, expressive page indicator for onboarding flow

struct OnboardingPageIndicator: View {
    let currentPage: Int
    let totalPages: Int
    let onSelect: (Int) -> Void
    
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    private let pageLabels = [
        (icon: "sparkles", label: "Memory"),
        (icon: "mic.fill", label: "Capture"),
        (icon: "magnifyingglass", label: "Recall"),
        (icon: "chart.line.uptrend.xyaxis", label: "Patterns"),
        (icon: "lock.shield.fill", label: "Private")
    ]
    
    var body: some View {
        HStack(spacing: 12) {
            ForEach(0..<totalPages, id: \.self) { index in
                pageButton(index: index)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            Capsule()
                .fill(NeurolineMemoryOS.Colors.surfaceElevated.opacity(0.9))
                .background(.ultraThinMaterial)
        )
        .overlay(
            Capsule()
                .strokeBorder(NeurolineMemoryOS.Colors.border.opacity(0.6), lineWidth: 1)
        )
        .shadow(
            color: NeurolineMemoryOS.Elevation.card().0,
            radius: 12,
            x: 0,
            y: 4
        )
    }
    
    private func pageButton(index: Int) -> some View {
        let isActive = index == currentPage
        let page = pageLabels[index]
        
        return Button {
            onSelect(index)
        } label: {
            VStack(spacing: 3) {
                // Icon
                ZStack {
                    if isActive {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [
                                        NeurolineMemoryOS.Colors.neuralViolet.opacity(0.15),
                                        NeurolineMemoryOS.Colors.memoryBlue.opacity(0.1)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 28, height: 28)
                    }
                    
                    Image(systemName: page.icon)
                        .font(.neurolineRounded(isActive ? 13 : 11, weight: isActive ? .semibold : .medium))
                        .foregroundStyle(
                            isActive
                                ? NeurolineMemoryOS.Colors.neuralViolet
                                : NeurolineMemoryOS.Colors.textTertiary
                        )
                }
                .frame(height: 28)
                
                // Label
                Text(page.label)
                    .font(.neurolineRounded(isActive ? 9 : 8, weight: isActive ? .semibold : .medium))
                    .foregroundStyle(
                        isActive
                            ? NeurolineMemoryOS.Colors.textPrimary
                            : NeurolineMemoryOS.Colors.textTertiary
                    )
            }
            .frame(width: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(OnboardingPageButtonStyle())
        .animation(
            reduceMotion ? .none : NeurolineMemoryOS.Motion.spring,
            value: currentPage
        )
    }
}

// MARK: - Page Button Style

struct OnboardingPageButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.9 : 1.0)
            .animation(.easeInOut(duration: 0.15), value: configuration.isPressed)
    }
}
