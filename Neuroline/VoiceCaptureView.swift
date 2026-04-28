import SwiftUI

struct VoiceCaptureView: View {
    var headerTopPadding: CGFloat = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScreenLabel(text: "LISTENING")
                .padding(.top, NeurolineTheme.Spacing.screenTop - 8 + headerTopPadding)

            Text("\"I don't know why, but I keep thinking about taking a break.\nMaybe I'm more tired than I admit...\"")
                .font(.neurolineRounded(17, weight: .medium))
                .foregroundStyle(NeurolineTheme.Colors.textPrimary.opacity(0.9))
                .lineSpacing(4)
                .padding(.top, 28)

            WaveformView()
                .padding(.top, 36)

            HStack(spacing: 10) {
                TagChip(text: "#reflection")
                TagChip(text: "#energy")
                TagChip(text: "#rest")
            }
            .padding(.top, 28)

            Spacer(minLength: 20)

            HStack {
                Spacer()
                MicrophoneButton()
                Spacer()
            }
            .padding(.bottom, 10)

            HStack {
                Spacer()
                Button {
                    // Placeholder for text capture entry point.
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "text.cursor")
                            .font(.system(size: 12, weight: .semibold))
                        Text("Type instead")
                            .font(.neurolineRounded(12, weight: .medium))
                    }
                    .foregroundStyle(NeurolineTheme.Colors.textMuted)
                }
                .buttonStyle(.plain)
                Spacer()
            }
            .padding(.bottom, 6)
        }
        .padding(.horizontal, NeurolineTheme.Spacing.horizontal)
    }
}
