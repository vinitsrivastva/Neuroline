import SwiftUI

struct OnDeviceBadge: View {
    var label: String = "On-device"

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "lock.shield.fill")
                .font(.neurolineRounded(10, weight: .semibold))
            Text(label)
                .font(.neurolineRounded(10, weight: .medium))
        }
        .foregroundStyle(NeurolineTheme.Colors.textMuted)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(NeurolineTheme.Colors.surfaceInset)
        .overlay(
            Capsule()
                .stroke(NeurolineTheme.Colors.borderSubtle, lineWidth: 1)
        )
        .clipShape(Capsule())
    }
}
