import SwiftUI

struct MemoryTimelineView: View {
    private let entries: [(String, String, String)] = [
        ("Today", "I felt calmer once I named what was bothering me.", "#today"),
        ("2h ago", "I felt lighter after saying this out loud.", "#reflection"),
        ("Yesterday", "I should call mom this weekend.", "#reminder"),
        ("3 days", "I felt more focused after my morning walk.", "#pattern"),
        ("Last week", "I want more time for things that give me energy.", "#thought")
    ]
    private let hasThoughts = true

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                ScreenLabel(text: "THIS WEEK")
                    .padding(.top, NeurolineTheme.Spacing.screenTop - 8)
                    .padding(.bottom, 16)

                if hasThoughts {
                    ForEach(Array(entries.enumerated()), id: \.offset) { idx, item in
                        TimelineEntryView(
                            time: item.0,
                            text: item.1,
                            tag: item.2,
                            isLast: idx == entries.count - 1
                        )
                    }
                } else {
                    NeurolineEmptyStateView(kind: .thoughts)
                }

                Spacer(minLength: 84)
            }
            .padding(.horizontal, NeurolineTheme.Spacing.horizontal)
        }
    }
}
