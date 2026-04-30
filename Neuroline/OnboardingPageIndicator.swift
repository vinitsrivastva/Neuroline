import SwiftUI

// MARK: - Premium Onboarding Page Indicator
// Five tappable steps that mirror the Neuroline screen switcher aesthetic.

struct OnboardingPageIndicator: View {
    let currentPage: Int
    let totalPages: Int
    let onSelect: (Int) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let steps: [(icon: String, label: String)] = [
        ("sparkles",              "Memory"),
        ("mic.fill",              "Capture"),
        ("magnifyingglass",       "Recall"),
        ("chart.line.uptrend.xyaxis", "Patterns"),
        ("lock.shield.fill",      "Private")
    ]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<totalPages, id: \.self) { index in
                stepButton(index: index)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            Capsule()
                .fill(NeurolineMemoryOS.Colors.surfaceElevated.opacity(0.92))
                .background(.ultraThinMaterial, in: Capsule())
        )
        .overlay(
            Capsule()
                .strokeBorder(NeurolineMemoryOS.Colors.border.opacity(0.55), lineWidth: 1)
        )
        .shadow(
            color: NeurolineMemoryOS.Colors.shadowColor,
            radius: 12, x: 0, y: 4
        )
        .accessibilityElement(children: .contain)
    }

    private func stepButton(index: Int) -> some View {
        let isActive = index == currentPage
        let step = steps[index]

        return Button {
            onSelect(index)
        } label: {
            VStack(spacing: 3) {
                ZStack {
                    // Active background pill
                    if isActive {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        NeurolineMemoryOS.Colors.neuralViolet.opacity(0.18),
                                        NeurolineMemoryOS.Colors.memoryBlue.opacity(0.10)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 30, height: 26)
                    }

                    Image(systemName: step.icon)
                        .font(.neurolineRounded(isActive ? 12 : 10, weight: isActive ? .semibold : .medium))
                        .foregroundStyle(
                            isActive
                                ? NeurolineMemoryOS.Colors.neuralViolet
                                : NeurolineMemoryOS.Colors.textTertiary
                        )
                }
                .frame(width: 30, height: 26)

                Text(step.label)
                    .font(.neurolineRounded(isActive ? 8.5 : 7.5, weight: isActive ? .semibold : .medium))
                    .foregroundStyle(
                        isActive
                            ? NeurolineMemoryOS.Colors.textPrimary
                            : NeurolineMemoryOS.Colors.textTertiary
                    )
            }
            .frame(width: 46)
            .contentShape(Rectangle())
        }
        .buttonStyle(OnboardingPageButtonStyle())
        .animation(
            reduceMotion ? .none : NeurolineMemoryOS.Motion.spring,
            value: currentPage
        )
        .accessibilityLabel("\(step.label), step \(index + 1) of \(totalPages)")
        .accessibilityAddTraits(isActive ? [.isSelected] : [])
    }
}

// MARK: - Page Button Style

struct OnboardingPageButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.88 : 1.0)
            .animation(.easeInOut(duration: 0.14), value: configuration.isPressed)
    }
}
