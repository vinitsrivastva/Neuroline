import SwiftUI

struct InlineErrorView: View {
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        SoftCard(tone: .inset) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.neurolineRounded(12, weight: .semibold))
                    .foregroundStyle(Color.orange.opacity(0.9))
                    .padding(.top, 1)
                VStack(alignment: .leading, spacing: 6) {
                    Text(message)
                        .font(.neurolineRounded(12, weight: .medium))
                        .foregroundStyle(NeurolineTheme.Colors.textPrimary)
                    if let actionTitle, let action {
                        Button(actionTitle, action: action)
                            .buttonStyle(.plain)
                            .font(.neurolineRounded(12, weight: .semibold))
                            .foregroundStyle(NeurolineTheme.Colors.primary)
                    }
                }
            }
        }
    }
}
