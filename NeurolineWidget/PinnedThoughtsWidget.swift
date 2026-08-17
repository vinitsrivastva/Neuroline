import WidgetKit
import SwiftUI

struct PinnedThoughtsEntry: TimelineEntry {
    let date: Date
    let thoughts: [WidgetThought]
}

struct PinnedThoughtsProvider: TimelineProvider {
    func placeholder(in context: Context) -> PinnedThoughtsEntry {
        PinnedThoughtsEntry(date: Date(), thoughts: [])
    }

    func getSnapshot(in context: Context, completion: @escaping (PinnedThoughtsEntry) -> Void) {
        completion(PinnedThoughtsEntry(date: Date(), thoughts: WidgetThoughtStore.loadPinnedThoughts()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PinnedThoughtsEntry>) -> Void) {
        let thoughts = WidgetThoughtStore.loadPinnedThoughts()
        let entry = PinnedThoughtsEntry(date: Date(), thoughts: thoughts)
        completion(Timeline(entries: [entry], policy: .never))
    }
}

struct PinnedThoughtsWidgetEntryView: View {
    var entry: PinnedThoughtsProvider.Entry
    @Environment(\.widgetFamily) private var family

    private let graphite = Color(red: 28 / 255, green: 24 / 255, blue: 42 / 255)
    private let mist = Color(red: 118 / 255, green: 110 / 255, blue: 145 / 255)
    private let violet = Color(red: 122 / 255, green: 91 / 255, blue: 235 / 255)

    var body: some View {
        switch family {
        case .systemSmall:
            smallLayout
        default:
            mediumLayout
        }
    }

    private var smallLayout: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            if let thought = entry.thoughts.first {
                Text("“\(WidgetThoughtStore.displayText(for: thought, limit: 72))”")
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(graphite)
                    .lineLimit(5)
                    .minimumScaleFactor(0.85)
                Spacer(minLength: 0)
                Text("Open thought →")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(violet)
            } else {
                emptyState
            }
        }
        .widgetURL(entry.thoughts.first.flatMap { WidgetThoughtStore.thoughtURL($0.id) })
    }

    private var mediumLayout: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            if entry.thoughts.isEmpty {
                emptyState
            } else {
                ForEach(Array(entry.thoughts.prefix(3))) { thought in
                    if let url = WidgetThoughtStore.thoughtURL(thought.id) {
                        Link(destination: url) {
                            thoughtRow(thought)
                        }
                    } else {
                        thoughtRow(thought)
                    }
                }
            }
            Spacer(minLength: 0)
        }
    }

    private var header: some View {
        Text("NEUROLINE")
            .font(.system(size: 10, weight: .semibold, design: .rounded))
            .kerning(1.1)
            .foregroundStyle(mist)
    }

    private func thoughtRow(_ thought: WidgetThought) -> some View {
        Text("“\(WidgetThoughtStore.displayText(for: thought, limit: 88))”")
            .font(.system(size: 13, weight: .medium, design: .rounded))
            .foregroundStyle(graphite)
            .lineLimit(2)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var emptyState: some View {
        Text("Show a thought on your Home Screen from Neuroline.")
            .font(.system(size: 13, weight: .regular, design: .rounded))
            .foregroundStyle(mist)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct PinnedThoughtsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetSharedStorage.widgetKind, provider: PinnedThoughtsProvider()) { entry in
            PinnedThoughtsWidgetEntryView(entry: entry)
                .containerBackground(for: .widget) {
                    Color(red: 250 / 255, green: 248 / 255, blue: 253 / 255)
                }
        }
        .configurationDisplayName("Neuroline")
        .description("Keep selected thoughts visible on your Home Screen.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
