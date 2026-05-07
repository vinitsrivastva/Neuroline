import SwiftUI

struct NotificationPremiumPreviewView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var showPro = false

    var body: some View {
        ZStack {
            FluidicMemoryBackground()

            VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.lg) {
                Text("Daily Reflection")
                    .font(NeurolineMemoryOS.Typography.screenTitle())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)

                Text("A deeper reflection is waiting. Unlock this layer to revisit your patterns.")
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)

                lockedCard

                Button {
                    showPro = true
                } label: {
                    Text("Unlock Daily Reflection")
                        .font(NeurolineMemoryOS.Typography.bodyMedium())
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(NeurolineMemoryOS.Gradients.memoryOrb)
                        .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous))
                }
                .buttonStyle(MemoryButtonStyle())

                Button("Maybe later") {
                    dismiss()
                }
                .font(NeurolineMemoryOS.Typography.caption())
                .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                .frame(maxWidth: .infinity)
            }
            .padding(NeurolineMemoryOS.Spacing.xl)
        }
        .sheet(isPresented: $showPro) {
            NeurolineProView(
                onDismiss: { showPro = false },
                mode: .inAppUpgrade,
                upgradeSource: .reflectionLimit
            )
        }
    }

    private var lockedCard: some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
            HStack(spacing: 6) {
                Image(systemName: "lock.fill")
                    .font(.neurolineRounded(10, weight: .semibold))
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                Text("Locked reflection")
                    .font(NeurolineMemoryOS.Typography.micro())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
            }

            Text("A thread that keeps returning")
                .font(NeurolineMemoryOS.Typography.cardTitle())
                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary.opacity(0.75))

            Text("You have been circling back to the same emotional thread in recent days, especially around unfinished conversations.")
                .font(NeurolineMemoryOS.Typography.body())
                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary.opacity(0.75))
                .lineSpacing(3)
        }
        .padding(NeurolineMemoryOS.Spacing.lg)
        .background(NeurolineMemoryOS.Gradients.glassShimmer)
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                .strokeBorder(NeurolineMemoryOS.Colors.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous))
        .blur(radius: 3.5)
        .overlay {
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                .fill(Color.black.opacity(0.08))
        }
    }
}
