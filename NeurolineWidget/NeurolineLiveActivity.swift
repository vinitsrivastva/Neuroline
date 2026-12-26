import ActivityKit
import WidgetKit
import SwiftUI

struct NeurolineLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: NeurolineReminderAttributes.self) { context in
            lockScreenView(context)
                .widgetURL(thoughtURL(context.attributes.thoughtId))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.center) {
                    Text(context.state.title)
                        .font(.system(size: 15, weight: .medium, design: .rounded))
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } compactLeading: {
                Text("N")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
            } compactTrailing: {
                Text(LiveReminderCopy.compactTitle(from: context.state.title))
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .lineLimit(1)
            } minimal: {
                Text("N")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
            }
            .widgetURL(thoughtURL(context.attributes.thoughtId))
        }
    }

    private func lockScreenView(_ context: ActivityViewContext<NeurolineReminderAttributes>) -> some View {
        Text(context.state.noteText)
            .font(.system(size: 17, weight: .medium, design: .rounded))
            .foregroundStyle(.primary)
            .multilineTextAlignment(.leading)
            .lineLimit(8)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .layoutPriority(1)
            .padding(.horizontal, 18)
            .padding(.vertical, 13)
            .activityBackgroundTint(Color.black.opacity(0.08))
            .activitySystemActionForegroundColor(.primary)
    }

    private func thoughtURL(_ thoughtId: String) -> URL? {
        URL(string: "neuroline://thought/\(thoughtId)")
    }
}
