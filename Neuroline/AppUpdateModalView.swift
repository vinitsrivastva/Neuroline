import SwiftUI

struct AppUpdateModalView: View {
    let state: AppUpdateState
    let onUpdate: () -> Void
    let onLater: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var animateIn = false

    private var isForceUpdate: Bool {
        if case .force = state { return true }
        return false
    }

    private var config: AppUpdateConfig? {
        switch state {
        case .soft(let config), .force(let config):
            return config
        case .none:
            return nil
        }
    }

    private var shouldShowWhatsNew: Bool {
        guard !isForceUpdate, let config else { return false }
        return !config.whatsNewItems.isEmpty
    }

    var body: some View {
        if let config {
            ZStack {
                Rectangle()
                    .fill(Color.black.opacity(colorScheme == .dark ? 0.68 : 0.42))
                    .ignoresSafeArea()
                    .overlay(
                        LinearGradient(
                            colors: [
                                Color.black.opacity(colorScheme == .dark ? 0.55 : 0.30),
                                Color(red: 0.29, green: 0.19, blue: 0.53).opacity(colorScheme == .dark ? 0.38 : 0.20),
                                Color.black.opacity(colorScheme == .dark ? 0.60 : 0.34)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        .ignoresSafeArea()
                    )
                    .allowsHitTesting(true)

                VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.lg) {
                    Text(config.title)
                        .font(NeurolineMemoryOS.Typography.screenTitle())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)

                    Text(config.message)
                        .font(NeurolineMemoryOS.Typography.body())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)

                    if shouldShowWhatsNew {
                        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
                            Text("What's new")
                                .font(NeurolineMemoryOS.Typography.bodyMedium())
                                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                            ForEach(config.whatsNewItems, id: \.self) { item in
                                HStack(alignment: .top, spacing: 8) {
                                    Circle()
                                        .fill(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.85))
                                        .frame(width: 6, height: 6)
                                        .padding(.top, 6)
                                    Text(item)
                                        .font(NeurolineMemoryOS.Typography.body())
                                        .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                                }
                            }
                        }
                        .padding(.top, 4)
                    }

                    VStack(spacing: NeurolineMemoryOS.Spacing.md) {
                        Button(action: onUpdate) {
                            Text("Update Neuroline")
                                .font(NeurolineMemoryOS.Typography.sectionTitle())
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(NeurolineMemoryOS.Gradients.memoryOrb)
                                .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous))
                        }
                        .buttonStyle(MemoryButtonStyle())

                        if !isForceUpdate {
                            Button(action: onLater) {
                                Text("Later")
                                    .font(NeurolineMemoryOS.Typography.bodyMedium())
                                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                            }
                            .buttonStyle(MemoryButtonStyle())
                        }
                    }
                    .padding(.top, 8)
                }
                .padding(NeurolineMemoryOS.Spacing.xl)
                .background(
                    RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                        .fill(.ultraThinMaterial)
                        .background(
                            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                                .fill(Color.black.opacity(colorScheme == .dark ? 0.24 : 0.12))
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                        .strokeBorder(NeurolineMemoryOS.Colors.border, lineWidth: 1)
                )
                .shadow(color: .black.opacity(colorScheme == .dark ? 0.5 : 0.24), radius: 26, x: 0, y: 10)
                .padding(.horizontal, NeurolineMemoryOS.Spacing.xl)
                .frame(maxWidth: 520)
                .scaleEffect(animateIn ? 1.0 : 0.93)
                .opacity(animateIn ? 1.0 : 0.0)
                .onAppear {
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) {
                        animateIn = true
                    }
                }
            }
        }
    }
}
