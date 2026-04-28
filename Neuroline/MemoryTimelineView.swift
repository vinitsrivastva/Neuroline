import SwiftUI

struct MemoryTimelineView: View {
    @StateObject private var viewModel: MemoryTimelineViewModel

    init(thoughtRepository: ThoughtRepository = AppServices.shared.thoughtRepository) {
        _viewModel = StateObject(wrappedValue: MemoryTimelineViewModel(thoughtRepository: thoughtRepository))
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                ScreenLabel(text: "THIS WEEK")
                    .padding(.top, NeurolineTheme.Spacing.screenTop - 8)
                    .padding(.bottom, 16)

                if !viewModel.recentThoughts.isEmpty {
                    ForEach(Array(viewModel.recentThoughts.enumerated()), id: \.element.id) { idx, item in
                        TimelineEntryView(
                            time: relativeTime(for: item.createdAt),
                            text: item.content,
                            tag: item.tags.first.map { "#\($0)" } ?? "#thought",
                            isLast: idx == viewModel.recentThoughts.count - 1
                        )
                    }
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Your private timeline will grow here.")
                            .font(.neurolineRounded(13, weight: .semibold))
                            .foregroundStyle(NeurolineTheme.Colors.textPrimary)
                        Text("Start by saying what’s on your mind.")
                            .font(.neurolineRounded(12, weight: .regular))
                            .foregroundStyle(NeurolineTheme.Colors.textMuted)
                    }
                    .padding(NeurolineTheme.Spacing.cardPadding)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(NeurolineTheme.Colors.surfaceInset)
                    .overlay(
                        RoundedRectangle(cornerRadius: NeurolineTheme.Radius.xxLarge, style: .continuous)
                            .stroke(NeurolineTheme.Colors.borderSubtle, lineWidth: 1)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: NeurolineTheme.Radius.xxLarge, style: .continuous))
                }

                Spacer(minLength: 84)
            }
            .padding(.horizontal, NeurolineTheme.Spacing.horizontal)
        }
        .task {
            viewModel.loadRecentThoughts()
        }
        .onReceive(NotificationCenter.default.publisher(for: .thoughtsDidChange)) { _ in
            viewModel.loadRecentThoughts()
        }
    }

    private func relativeTime(for date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}
