import SwiftUI

// MARK: - On Device Memory Badge
// Subtle badge showing this is a private, on-device memory app

struct OnDeviceMemoryBadge: View {
    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "lock.shield.fill")
                .font(.neurolineRounded(9, weight: .semibold))
            
            Text("On-device")
                .font(NeurolineMemoryOS.Typography.micro())
                .textCase(.uppercase)
                .kerning(0.5)
        }
        .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(NeurolineMemoryOS.Colors.surfaceTinted.opacity(0.6))
        .clipShape(Capsule())
    }
}
