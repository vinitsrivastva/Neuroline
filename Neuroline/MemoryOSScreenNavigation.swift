import SwiftUI

// MARK: - Memory OS Screen Navigation
// A premium, tappable bottom navigation for switching between core screens

struct MemoryOSScreenNavigation: View {
    let currentScreen: Int
    let onSelect: (Int) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    private let screens: [(icon: String, label: String)] = [
        ("mic.fill", "Capture"),
        ("timeline.selection", "Timeline"),
        ("magnifyingglass", "Recall"),
        ("sparkles", "Reflection")
    ]
    
    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<screens.count, id: \.self) { index in
                screenButton(index: index)
            }
        }
        .padding(.horizontal, NeurolineMemoryOS.Spacing.sm)
        .padding(.vertical, NeurolineMemoryOS.Spacing.sm)
        .background(
            ZStack {
                // Glass background
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                NeurolineMemoryOS.Colors.surfaceElevated.opacity(0.95),
                                NeurolineMemoryOS.Colors.surfaceElevated.opacity(0.90)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .background(.ultraThinMaterial)
                
                // Border
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                NeurolineMemoryOS.Colors.border.opacity(0.6),
                                NeurolineMemoryOS.Colors.borderSubtle.opacity(0.4)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 1
                    )
            }
        )
        .shadow(
            color: NeurolineMemoryOS.Elevation.elevated().0,
            radius: NeurolineMemoryOS.Elevation.elevated().1,
            x: 0,
            y: NeurolineMemoryOS.Elevation.elevated().3
        )
    }
    
    private func screenButton(index: Int) -> some View {
        let isActive = index == currentScreen
        let screen = screens[index]
        
        return Button {
            onSelect(index)
        } label: {
            VStack(spacing: 4) {
                // Icon
                ZStack {
                    // Active indicator background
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
                            .frame(width: 36, height: 36)
                    }
                    
                    Image(systemName: screen.icon)
                        .font(.neurolineRounded(isActive ? 18 : 16, weight: isActive ? .semibold : .medium))
                        .foregroundStyle(
                            isActive
                                ? NeurolineMemoryOS.Colors.neuralViolet
                                : NeurolineMemoryOS.Colors.textTertiary
                        )
                }
                .frame(height: 36)
                
                // Label
                Text(screen.label)
                    .font(
                        isActive
                            ? NeurolineMemoryOS.Typography.micro()
                            : .neurolineRounded(9, weight: .medium)
                    )
                    .foregroundStyle(
                        isActive
                            ? NeurolineMemoryOS.Colors.textPrimary
                            : NeurolineMemoryOS.Colors.textTertiary
                    )
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(ScreenNavButtonStyle())
        .animation(
            reduceMotion ? .none : NeurolineMemoryOS.Motion.spring,
            value: currentScreen
        )
    }
}

// MARK: - Screen Nav Button Style

struct ScreenNavButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1.0)
            .animation(.easeInOut(duration: 0.15), value: configuration.isPressed)
    }
}

// MARK: - Preview

struct MemoryOSScreenNavigation_Previews: PreviewProvider {
    static var previews: some View {
        VStack {
            Spacer()
            
            MemoryOSScreenNavigation(currentScreen: 2) { index in
                print("Selected screen: \(index)")
            }
            .padding()
        }
        .background(Color.gray.opacity(0.2))
    }
}
