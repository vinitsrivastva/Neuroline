import SwiftUI

// MARK: - Appearance Settings View
// System | Light | Dark appearance control

struct AppearanceSettingsView: View {
    @StateObject private var appearanceManager = AppearanceManager.shared
    
    var body: some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.lg) {
            // Header
            VStack(alignment: .leading, spacing: 6) {
                Text("Appearance")
                    .font(NeurolineMemoryOS.Typography.sectionTitle())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                
                Text("Choose how Neuroline looks")
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
            }
            
            // Appearance mode picker
            VStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                ForEach(AppearanceMode.allCases) { mode in
                    AppearanceModeButton(
                        mode: mode,
                        isSelected: appearanceManager.currentMode == mode,
                        onSelect: {
                            withAnimation(NeurolineMemoryOS.Motion.spring) {
                                appearanceManager.setMode(mode)
                            }
                        }
                    )
                }
            }
        }
        .padding(NeurolineMemoryOS.Spacing.lg)
    }
}

// MARK: - Appearance Mode Button

private struct AppearanceModeButton: View {
    let mode: AppearanceMode
    let isSelected: Bool
    let onSelect: () -> Void
    
    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: NeurolineMemoryOS.Spacing.md) {
                // Icon
                Image(systemName: mode.icon)
                    .font(.neurolineRounded(18, weight: .semibold))
                    .foregroundStyle(isSelected ? NeurolineMemoryOS.Colors.neuralViolet : NeurolineMemoryOS.Colors.textSecondary)
                    .frame(width: 28)
                
                // Label
                Text(mode.rawValue)
                    .font(NeurolineMemoryOS.Typography.bodyMedium())
                    .foregroundStyle(isSelected ? NeurolineMemoryOS.Colors.textPrimary : NeurolineMemoryOS.Colors.textSecondary)
                
                Spacer()
                
                // Selection indicator
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.neurolineRounded(20, weight: .semibold))
                        .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .padding(NeurolineMemoryOS.Spacing.lg)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous)
                        .fill(isSelected ? NeurolineMemoryOS.Colors.surfaceElevated : NeurolineMemoryOS.Colors.surface)
                    
                    if isSelected {
                        RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous)
                            .strokeBorder(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.3), lineWidth: 2)
                    } else {
                        RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.md, style: .continuous)
                            .strokeBorder(NeurolineMemoryOS.Colors.borderSubtle, lineWidth: 1)
                    }
                }
            )
            .shadow(
                color: isSelected ? NeurolineMemoryOS.Colors.neuralViolet.opacity(0.1) : .clear,
                radius: 8,
                x: 0,
                y: 2
            )
        }
        .buttonStyle(.plain)
    }
}
