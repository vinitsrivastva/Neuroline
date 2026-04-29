import SwiftUI

struct GlassStatusCard<Content: View>: View {
    @ViewBuilder var content: Content
    var isHighlighted: Bool = false
    
    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.vertical, 18)
            .background(
                ZStack {
                    // Glass morphism background
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(.white.opacity(0.85))
                        .background(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: isHighlighted ? [
                                            NeurolineTheme.Colors.primary.opacity(0.08),
                                            NeurolineTheme.Colors.accent.opacity(0.05)
                                        ] : [
                                            .white.opacity(0.6),
                                            .white.opacity(0.3)
                                        ],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                        )
                        .shadow(color: .black.opacity(0.04), radius: 16, x: 0, y: 8)
                    
                    // Border
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: isHighlighted ? [
                                    NeurolineTheme.Colors.primary.opacity(0.2),
                                    NeurolineTheme.Colors.accent.opacity(0.1)
                                ] : [
                                    .white.opacity(0.6),
                                    .white.opacity(0.2)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.5
                        )
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
