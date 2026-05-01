import SwiftUI

// MARK: - Memory Stream View

struct MemoryStreamView: View {
    @StateObject private var viewModel = MemoryTimelineViewModel()
    @StateObject private var appearanceManager = AppearanceManager.shared
    @State private var selectedThought: Thought?
    @State private var showImportSheet = false
    @State private var headerAppeared = false
    @State private var contentVisible = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            FluidicMemoryBackground()

            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 0) {
                    streamHeader
                        .padding(.horizontal, NeurolineMemoryOS.Spacing.lg)
                        .padding(.top, NeurolineMemoryOS.Spacing.md)
                        .opacity(headerAppeared ? 1 : 0)
                        .offset(y: headerAppeared ? 0 : -14)
                        .animation(
                            reduceMotion ? .none : .spring(response: 0.6, dampingFraction: 0.85),
                            value: headerAppeared
                        )

                    TimelineSearchBar(
                        text: $viewModel.searchQuery,
                        onClear: { Task { await viewModel.clearSearch() } }
                    )
                    .padding(.horizontal, NeurolineMemoryOS.Spacing.lg)
                    .padding(.top, NeurolineMemoryOS.Spacing.md)
                    .padding(.bottom, NeurolineMemoryOS.Spacing.lg)
                    .opacity(headerAppeared ? 1 : 0)
                    .offset(y: headerAppeared ? 0 : -8)
                    .animation(
                        reduceMotion ? .none : .spring(response: 0.6, dampingFraction: 0.85).delay(0.05),
                        value: headerAppeared
                    )
                    .onChange(of: viewModel.searchQuery) { _, _ in
                        Task { await viewModel.searchThoughts() }
                    }

                    streamContent
                        .padding(.horizontal, NeurolineMemoryOS.Spacing.lg)
                        .padding(.bottom, 100)
                }
            }
        }
        .preferredColorScheme(appearanceManager.currentMode.colorScheme)
        .onAppear {
            headerAppeared = true
        }
        .task {
            contentVisible = false
            await viewModel.loadRecentThoughts()
            withAnimation(reduceMotion ? .none : .spring(response: 0.55, dampingFraction: 0.82)) {
                contentVisible = true
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .thoughtsDidChange)) { note in
            let lightweight = (note.userInfo?[ThoughtListReloadNotificationKey.lightweight] as? Bool) ?? false
            Task {
                await viewModel.loadRecentThoughts(showFullScreenLoader: !lightweight)
                if !viewModel.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    await viewModel.searchThoughts()
                }
            }
        }
        .sheet(item: $selectedThought) { thought in
            ThoughtDetailSheet(
                thought: thought,
                onThoughtChanged: { Task { await viewModel.loadRecentThoughts() } }
            )
        }
        .sheet(isPresented: $showImportSheet) {
            ImportNotesView()
        }
    }

    // MARK: - Header

    private var streamHeader: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Memory")
                    .font(NeurolineMemoryOS.Typography.screenTitle())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                Text("Your thoughts, living in time")
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
            }
            Spacer()
        }
    }

    // MARK: - Content Router

    @ViewBuilder
    private var streamContent: some View {
        if viewModel.isLoading && viewModel.visibleThoughts.isEmpty {
            StreamLoadingView()
                .transition(.opacity)
        } else if let error = viewModel.errorMessage {
            StreamErrorView(message: error) {
                Task { await viewModel.loadRecentThoughts() }
            }
            .transition(.opacity)
        } else if viewModel.visibleThoughts.isEmpty {
            if viewModel.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                StreamEmptyView(onImport: { showImportSheet = true })
                    .transition(.opacity)
            } else {
                StreamNoResultsView()
                    .transition(.opacity)
            }
        } else {
            streamList
        }
    }

    // MARK: - Stream List

    @ViewBuilder
    private var streamList: some View {
        let groups = timeGroups(from: viewModel.visibleThoughts)
        let flatThoughts = groups.flatMap { $0.thoughts }
        let indexLookup = Dictionary(uniqueKeysWithValues: flatThoughts.enumerated().map { ($1.id, $0) })

        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(groups) { group in
                StreamSectionHeader(label: group.label)
                    .padding(.top, NeurolineMemoryOS.Spacing.lg)
                    .padding(.bottom, NeurolineMemoryOS.Spacing.sm)

                ForEach(Array(group.thoughts.enumerated()), id: \.element.id) { localIdx, thought in
                    let gi = min(indexLookup[thought.id] ?? 0, 8)
                    Button { selectedThought = thought } label: {
                        StreamMemoryCard(
                            thought: thought,
                            linkedCount: viewModel.linkedCount(for: thought.id),
                            showMemoryConnectingFootnote: thought.showsMemoryConnectionPendingInTimeline && viewModel.linkedCount(for: thought.id) == 0,
                            isFirst: localIdx == 0,
                            isLast: localIdx == group.thoughts.count - 1,
                            reduceMotion: reduceMotion
                        )
                    }
                    .buttonStyle(MemoryButtonStyle())
                    .opacity(contentVisible ? 1 : 0)
                    .offset(y: contentVisible ? 0 : 12)
                    .animation(
                        reduceMotion ? .none : .spring(response: 0.55, dampingFraction: 0.82)
                            .delay(Double(gi) * 0.045),
                        value: contentVisible
                    )
                }
            }
        }
    }

    // MARK: - Time Grouping

    private struct TimeGroup: Identifiable {
        let id: String
        let label: String
        let thoughts: [Thought]
    }

    private func timeGroups(from thoughts: [Thought]) -> [TimeGroup] {
        let cal = Calendar.current
        let now = Date()
        var today: [Thought] = []
        var yesterday: [Thought] = []
        var thisWeek: [Thought] = []
        var earlier: [Thought] = []

        for t in thoughts {
            if cal.isDateInToday(t.createdAt) {
                today.append(t)
            } else if cal.isDateInYesterday(t.createdAt) {
                yesterday.append(t)
            } else if let sevenAgo = cal.date(byAdding: .day, value: -7, to: now),
                      t.createdAt > sevenAgo {
                thisWeek.append(t)
            } else {
                earlier.append(t)
            }
        }

        var groups: [TimeGroup] = []
        if !today.isEmpty     { groups.append(TimeGroup(id: "today",     label: "TODAY",     thoughts: today)) }
        if !yesterday.isEmpty { groups.append(TimeGroup(id: "yesterday", label: "YESTERDAY", thoughts: yesterday)) }
        if !thisWeek.isEmpty  { groups.append(TimeGroup(id: "thisweek",  label: "THIS WEEK", thoughts: thisWeek)) }
        if !earlier.isEmpty   { groups.append(TimeGroup(id: "earlier",   label: "EARLIER",   thoughts: earlier)) }
        return groups
    }
}

// MARK: - Timeline Search Bar

private struct TimelineSearchBar: View {
    @Binding var text: String
    let onClear: () -> Void
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
            Image(systemName: "magnifyingglass")
                .font(.neurolineRounded(14, weight: .medium))
                .foregroundStyle(
                    focused
                        ? NeurolineMemoryOS.Colors.neuralViolet
                        : NeurolineMemoryOS.Colors.textTertiary
                )
                .animation(NeurolineMemoryOS.Motion.spring, value: focused)

            TextField("Search your memories", text: $text)
                .font(NeurolineMemoryOS.Typography.body())
                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($focused)

            if !text.isEmpty {
                Button(action: onClear) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.neurolineRounded(15, weight: .medium))
                        .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary.opacity(0.7))
                }
                .buttonStyle(.plain)
                .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                    .fill(NeurolineMemoryOS.Gradients.glassShimmer)
                RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.lg, style: .continuous)
                    .strokeBorder(
                        focused
                            ? NeurolineMemoryOS.Colors.neuralViolet.opacity(0.40)
                            : NeurolineMemoryOS.Colors.borderSubtle,
                        lineWidth: focused ? 1.5 : 1
                    )
                    .animation(NeurolineMemoryOS.Motion.spring, value: focused)
            }
        )
        .shadow(
            color: focused
                ? NeurolineMemoryOS.Colors.neuralViolet.opacity(0.10)
                : NeurolineMemoryOS.Elevation.card().0,
            radius: focused ? 12 : NeurolineMemoryOS.Elevation.card().1,
            x: 0,
            y: NeurolineMemoryOS.Elevation.card().3
        )
        .animation(NeurolineMemoryOS.Motion.spring, value: focused)
    }
}

// MARK: - Stream Section Header

private struct StreamSectionHeader: View {
    let label: String

    var body: some View {
        HStack(spacing: 8) {
            Text(label)
                .font(NeurolineMemoryOS.Typography.micro())
                .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                .kerning(1.2)

            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [NeurolineMemoryOS.Colors.border.opacity(0.5), .clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(height: 1)
        }
    }
}

// MARK: - Stream Memory Card

private struct StreamMemoryCard: View {
    let thought: Thought
    let linkedCount: Int
    let showMemoryConnectingFootnote: Bool
    let isFirst: Bool
    let isLast: Bool
    let reduceMotion: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            StreamThreadRail(
                isPulsing: isRecent,
                isFirst: isFirst,
                isLast: isLast,
                reduceMotion: reduceMotion
            )

            VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
                HStack(alignment: .center, spacing: NeurolineMemoryOS.Spacing.sm) {
                    StreamTypeChip(type: thought.type)
                    Spacer()
                    Text(relativeTime(thought.createdAt))
                        .font(NeurolineMemoryOS.Typography.micro())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                        .kerning(0.6)
                }

                Text(thought.content)
                    .font(NeurolineMemoryOS.Typography.cardTitle())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                    .lineSpacing(3)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                if !thought.tags.isEmpty || linkedCount > 0 || showMemoryConnectingFootnote {
                    HStack(alignment: .center, spacing: NeurolineMemoryOS.Spacing.sm) {
                        if !thought.tags.isEmpty {
                            StreamTagRow(tags: thought.tags)
                        }
                        Spacer(minLength: 0)
                        if linkedCount > 0 {
                            StreamLinkedPill(count: linkedCount)
                        } else if showMemoryConnectingFootnote {
                            Text("Connecting related memories…")
                                .font(NeurolineMemoryOS.Typography.micro())
                                .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                        }
                    }
                    .padding(.top, 2)
                }
            }
            .padding(NeurolineMemoryOS.Spacing.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(cardBackground)
            .shadow(
                color: NeurolineMemoryOS.Elevation.card().0,
                radius: NeurolineMemoryOS.Elevation.card().1,
                x: NeurolineMemoryOS.Elevation.card().2,
                y: NeurolineMemoryOS.Elevation.card().3
            )
        }
        .padding(.bottom, 10)
    }

    @ViewBuilder
    private var cardBackground: some View {
        ZStack {
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                .fill(NeurolineMemoryOS.Gradients.glassShimmer)
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                .fill(typeTint)
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                .strokeBorder(typeBorderColor, lineWidth: 1)
        }
    }

    private var typeTint: Color {
        switch thought.type {
        case .thought:    return .clear
        case .reflection: return NeurolineMemoryOS.Colors.neuralViolet.opacity(0.04)
        case .reminder:   return NeurolineMemoryOS.Colors.memoryBlue.opacity(0.04)
        case .idea:       return NeurolineMemoryOS.Colors.cognitiveGlow.opacity(0.04)
        case .decision:   return NeurolineMemoryOS.Colors.neuralViolet.opacity(0.06)
        case .intention:  return NeurolineMemoryOS.Colors.memoryBlue.opacity(0.03)
        }
    }

    private var typeBorderColor: Color {
        switch thought.type {
        case .thought:    return NeurolineMemoryOS.Colors.border
        case .reflection: return NeurolineMemoryOS.Colors.neuralViolet.opacity(0.22)
        case .reminder:   return NeurolineMemoryOS.Colors.memoryBlue.opacity(0.22)
        case .idea:       return NeurolineMemoryOS.Colors.cognitiveGlow.opacity(0.22)
        case .decision:   return NeurolineMemoryOS.Colors.neuralViolet.opacity(0.28)
        case .intention:  return NeurolineMemoryOS.Colors.memoryBlue.opacity(0.18)
        }
    }

    private var isRecent: Bool {
        Date().timeIntervalSince(thought.createdAt) < 3600
    }

    private func relativeTime(_ date: Date) -> String {
        let interval = Date().timeIntervalSince(date)
        if interval < 60    { return "Just now" }
        if interval < 3600  { return "\(Int(interval / 60))m ago" }
        if interval < 86400 { return "\(Int(interval / 3600))h ago" }
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .abbreviated
        return f.localizedString(for: date, relativeTo: Date())
    }
}

// MARK: - Stream Thread Rail

private struct StreamThreadRail: View {
    let isPulsing: Bool
    let isFirst: Bool
    let isLast: Bool
    let reduceMotion: Bool
    @State private var pulse: CGFloat = 1.0

    var body: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: isFirst
                            ? [.clear, NeurolineMemoryOS.Colors.memoryThread]
                            : [NeurolineMemoryOS.Colors.memoryThread, NeurolineMemoryOS.Colors.memoryThread],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 2, height: 14)

            ZStack {
                if isPulsing && !reduceMotion {
                    Circle()
                        .stroke(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.30), lineWidth: 1.5)
                        .frame(width: 18, height: 18)
                        .scaleEffect(pulse)
                        .opacity(max(0, 2.0 - pulse))
                }
                Circle()
                    .fill(NeurolineMemoryOS.Gradients.memoryOrb)
                    .frame(width: 10, height: 10)
                    .shadow(color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.40), radius: 4)
            }
            .frame(width: 20, height: 20)
            .onAppear {
                if isPulsing && !reduceMotion {
                    withAnimation(.easeOut(duration: 1.8).repeatForever(autoreverses: false)) {
                        pulse = 1.8
                    }
                }
            }

            if !isLast {
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [
                                NeurolineMemoryOS.Colors.memoryThread,
                                NeurolineMemoryOS.Colors.memoryThread.opacity(0.20)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 2)
            }
        }
        .frame(width: 20)
    }
}

// MARK: - Stream Type Chip

private struct StreamTypeChip: View {
    let type: ThoughtType

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: typeIcon)
                .font(.neurolineRounded(9, weight: .semibold))
            Text(typeLabel)
                .font(NeurolineMemoryOS.Typography.micro())
                .kerning(0.3)
        }
        .foregroundStyle(chipColor)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(chipColor.opacity(0.10))
        .clipShape(Capsule())
    }

    private var typeIcon: String {
        switch type {
        case .thought:    return "bubble.left"
        case .reflection: return "moon.stars"
        case .reminder:   return "bell"
        case .idea:       return "lightbulb"
        case .decision:   return "arrow.triangle.branch"
        case .intention:  return "scope"
        }
    }

    private var typeLabel: String {
        switch type {
        case .thought:    return "thought"
        case .reflection: return "reflection"
        case .reminder:   return "reminder"
        case .idea:       return "idea"
        case .decision:   return "decision"
        case .intention:  return "intention"
        }
    }

    private var chipColor: Color {
        switch type {
        case .thought:    return NeurolineMemoryOS.Colors.textSecondary
        case .reflection: return NeurolineMemoryOS.Colors.neuralViolet
        case .reminder:   return NeurolineMemoryOS.Colors.memoryBlue
        case .idea:       return NeurolineMemoryOS.Colors.cognitiveGlow
        case .decision:   return NeurolineMemoryOS.Colors.neuralViolet
        case .intention:  return NeurolineMemoryOS.Colors.memoryBlue
        }
    }
}

// MARK: - Stream Tag Row

private struct StreamTagRow: View {
    let tags: [String]
    private let maxVisible = 2

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Array(tags.prefix(maxVisible)), id: \.self) { tag in
                Text("#\(tag)")
                    .font(NeurolineMemoryOS.Typography.micro())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
            }
            if tags.count > maxVisible {
                Text("+\(tags.count - maxVisible)")
                    .font(NeurolineMemoryOS.Typography.micro())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
            }
        }
    }
}

// MARK: - Stream Linked Pill

private struct StreamLinkedPill: View {
    let count: Int

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "link")
                .font(.neurolineRounded(9, weight: .semibold))
            Text(count == 1 ? "1 linked" : "\(count) linked")
                .font(NeurolineMemoryOS.Typography.micro())
        }
        .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(NeurolineMemoryOS.Colors.surfaceTinted)
        .clipShape(Capsule())
    }
}

// MARK: - Stream Loading View

private struct StreamLoadingView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.lg) {
            Text("Preparing your timeline…")
                .font(NeurolineMemoryOS.Typography.caption())
                .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                .padding(.leading, 32)
                .padding(.top, NeurolineMemoryOS.Spacing.md)

            ForEach(0..<3, id: \.self) { _ in
                LoadingMemorySkeleton()
            }
        }
    }
}

// MARK: - Stream Empty View

private struct StreamEmptyView: View {
    let onImport: () -> Void
    @State private var breathe = false
    @State private var nodeOpacities: [Double] = [0.20, 0.40, 0.30, 0.50, 0.20]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: NeurolineMemoryOS.Spacing.xl) {
            ZStack {
                if !reduceMotion {
                    ForEach(0..<2, id: \.self) { i in
                        Circle()
                            .stroke(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.12), lineWidth: 1.5)
                            .frame(width: 88 + CGFloat(i * 24), height: 88 + CGFloat(i * 24))
                            .scaleEffect(breathe ? 1.06 : 0.96)
                            .opacity(breathe ? 0.25 : 0.55)
                            .animation(
                                .easeInOut(duration: 2.8).repeatForever(autoreverses: true).delay(Double(i) * 0.4),
                                value: breathe
                            )
                    }
                }

                ForEach(0..<5, id: \.self) { i in
                    let angle = Double(i) * 72.0 * .pi / 180.0
                    let r: CGFloat = 62
                    Circle()
                        .fill(NeurolineMemoryOS.Colors.neuralViolet)
                        .frame(width: 5, height: 5)
                        .offset(x: r * CGFloat(cos(angle)), y: r * CGFloat(sin(angle)))
                        .opacity(nodeOpacities[i])
                }

                Circle()
                    .fill(NeurolineMemoryOS.Gradients.memoryOrb)
                    .frame(width: 68, height: 68)
                    .shadow(color: NeurolineMemoryOS.Colors.neuralViolet.opacity(0.35), radius: 18)
                    .scaleEffect(breathe ? 1.04 : 1.0)
                    .animation(
                        reduceMotion ? .none : .easeInOut(duration: 2.8).repeatForever(autoreverses: true),
                        value: breathe
                    )
                    .overlay {
                        Image(systemName: "sparkles")
                            .font(.neurolineRounded(26, weight: .medium))
                            .foregroundStyle(.white.opacity(0.9))
                    }
            }
            .frame(width: 160, height: 160)
            .onAppear {
                guard !reduceMotion else { return }
                breathe = true
                let targets: [Double] = [0.55, 0.20, 0.60, 0.25, 0.45]
                for i in 0..<5 {
                    withAnimation(
                        .easeInOut(duration: 1.8 + Double(i) * 0.22)
                            .repeatForever(autoreverses: true)
                            .delay(Double(i) * 0.28)
                    ) {
                        nodeOpacities[i] = targets[i]
                    }
                }
            }

            VStack(spacing: NeurolineMemoryOS.Spacing.md) {
                Text("Your memory starts here")
                    .font(NeurolineMemoryOS.Typography.sectionTitle())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                    .multilineTextAlignment(.center)

                Text("Capture a thought, speak what's on your mind,\nor import your existing notes.")
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(2)

                Button(action: onImport) {
                    HStack(spacing: 6) {
                        Image(systemName: "square.and.arrow.down")
                            .font(.neurolineRounded(12, weight: .semibold))
                        Text("Import notes")
                            .font(NeurolineMemoryOS.Typography.caption())
                    }
                    .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 11)
                    .background(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.10))
                    .clipShape(Capsule())
                    .overlay(Capsule().strokeBorder(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.20), lineWidth: 1))
                }
                .buttonStyle(MemoryButtonStyle())
                .padding(.top, NeurolineMemoryOS.Spacing.xs)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(NeurolineMemoryOS.Spacing.xl)
        .padding(.top, NeurolineMemoryOS.Spacing.xxl)
    }
}

// MARK: - Stream No Results View

private struct StreamNoResultsView: View {
    var body: some View {
        VStack(spacing: NeurolineMemoryOS.Spacing.lg) {
            ZStack {
                Circle()
                    .fill(NeurolineMemoryOS.Colors.textTertiary.opacity(0.08))
                    .frame(width: 72, height: 72)
                Image(systemName: "magnifyingglass")
                    .font(.neurolineRounded(28, weight: .regular))
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
            }

            VStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                Text("No memories found")
                    .font(NeurolineMemoryOS.Typography.sectionTitle())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)

                Text("Try different words or browse your full timeline.")
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(2)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(NeurolineMemoryOS.Spacing.xl)
        .padding(.top, NeurolineMemoryOS.Spacing.xxl)
    }
}

// MARK: - Stream Error View

private struct StreamErrorView: View {
    let message: String
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: NeurolineMemoryOS.Spacing.xl) {
            ZStack {
                Circle()
                    .fill(Color.red.opacity(0.08))
                    .frame(width: 72, height: 72)
                Image(systemName: "exclamationmark.triangle")
                    .font(.neurolineRounded(28, weight: .regular))
                    .foregroundStyle(Color.red.opacity(0.55))
            }

            VStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                Text("Couldn't load your timeline")
                    .font(NeurolineMemoryOS.Typography.sectionTitle())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                    .multilineTextAlignment(.center)

                Text(message)
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(2)
            }

            Button(action: onRetry) {
                Text("Try again")
                    .font(NeurolineMemoryOS.Typography.bodyMedium())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 28)
                    .padding(.vertical, 13)
                    .background(NeurolineMemoryOS.Colors.neuralViolet)
                    .clipShape(Capsule())
            }
            .buttonStyle(MemoryButtonStyle())
        }
        .frame(maxWidth: .infinity)
        .padding(NeurolineMemoryOS.Spacing.xl)
        .padding(.top, NeurolineMemoryOS.Spacing.xxl)
    }
}
