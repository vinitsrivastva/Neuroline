import SwiftUI

// MARK: - Memory Stream View

struct MemoryStreamView: View {
    @StateObject private var viewModel = MemoryTimelineViewModel()
    @StateObject private var appearanceManager = AppearanceManager.shared
    @ObservedObject private var rc = RemoteConfigService.shared
    @State private var selectedThought: Thought?
    @State private var openRemindMeOnPresent = false
    @State private var showImportSheet = false
    @State private var headerAppeared = false
    @State private var contentVisible = false
    @State private var activeFilter: StreamFilter = .all
    @State private var expandedSections: Set<String> = []
    @State private var showIntentionsSheet = false
    @State private var intentionsSheetDetent: PresentationDetent = .medium
    @StateObject private var intentionsViewModel = IntentionsViewModel()
    @ObservedObject private var notificationRouting = NotificationRoutingStore.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: - Filter

    fileprivate enum StreamFilter: String, CaseIterable, Identifiable {
        case all         = "All"
        case thoughts    = "Thoughts"
        case reflections = "Reflections"
        case ideas       = "Ideas"
        case intentions  = "Intentions"
        case linked      = "Linked"
        var id: String { rawValue }
    }

    private var filteredThoughts: [Thought] {
        let base = viewModel.visibleThoughts
        switch activeFilter {
        case .all:         return base
        case .thoughts:    return base.filter { $0.type == .thought }
        case .reflections: return base.filter { $0.type == .reflection }
        case .ideas:       return base.filter { $0.type == .idea }
        case .intentions:  return base.filter { $0.type == .intention }
        case .linked:      return base.filter { viewModel.linkedCount(for: $0.id) > 0 }
        }
    }

    // MARK: - Body

    var body: some View {
        ZStack {
            FluidicMemoryBackground()

            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 0) {
                    streamHeader
                        .padding(.horizontal, NeurolineMemoryOS.Spacing.lg)
                        .padding(.top, NeurolineMemoryOS.Spacing.xl)
                        .opacity(headerAppeared ? 1 : 0)
                        .offset(y: headerAppeared ? 0 : -14)
                        .animation(
                            reduceMotion ? .none : .spring(response: 0.6, dampingFraction: 0.85),
                            value: headerAppeared
                        )

                    if rc.config.featureTimelineSearchEnabled {
                        TimelineSearchBar(
                            text: $viewModel.searchQuery,
                            onClear: { Task { await viewModel.clearSearch() } }
                        )
                        .padding(.horizontal, NeurolineMemoryOS.Spacing.lg)
                        .padding(.top, NeurolineMemoryOS.Spacing.md)
                        .padding(.bottom, NeurolineMemoryOS.Spacing.sm)
                        .opacity(headerAppeared ? 1 : 0)
                        .offset(y: headerAppeared ? 0 : -8)
                        .animation(
                            reduceMotion ? .none : .spring(response: 0.6, dampingFraction: 0.85).delay(0.05),
                            value: headerAppeared
                        )
                        .onChange(of: viewModel.searchQuery) { _, _ in
                            Task { await viewModel.searchThoughts() }
                        }
                    }

                    // Filter chips — hidden during active search
                    if viewModel.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        StreamFilterBar(activeFilter: $activeFilter) {
                            expandedSections.removeAll()
                        }
                        .padding(.bottom, NeurolineMemoryOS.Spacing.sm)
                        .opacity(headerAppeared ? 1 : 0)
                        .animation(
                            reduceMotion ? .none : .spring(response: 0.6, dampingFraction: 0.85).delay(0.08),
                            value: headerAppeared
                        )
                        .transition(.opacity)

                        if viewModel.totalThoughtCount < 10 {
                            StreamThoughtProgressBar(
                                currentCount: viewModel.totalThoughtCount,
                                goalCount: 10
                            )
                            .padding(.horizontal, NeurolineMemoryOS.Spacing.lg)
                            .padding(.bottom, NeurolineMemoryOS.Spacing.md)
                            .opacity(headerAppeared ? 1 : 0)
                            .animation(
                                reduceMotion ? .none : .spring(response: 0.6, dampingFraction: 0.85).delay(0.10),
                                value: headerAppeared
                            )
                        }
                    }

                    streamContent
                        .padding(.horizontal, NeurolineMemoryOS.Spacing.lg)
                        .padding(.bottom, 100)
                }
            }
        }
        .preferredColorScheme(appearanceManager.currentMode.colorScheme)
        .onAppear { headerAppeared = true }
        .task {
            contentVisible = false
            async let thoughts: Void = viewModel.loadRecentThoughts(limit: 100)
            async let intentions: Void = intentionsViewModel.loadOpenIntentions()
            _ = await (thoughts, intentions)
            withAnimation(reduceMotion ? .none : .spring(response: 0.55, dampingFraction: 0.82)) {
                contentVisible = true
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .thoughtsDidChange)) { note in
            let lightweight = (note.userInfo?[ThoughtListReloadNotificationKey.lightweight] as? Bool) ?? false
            Task {
                await viewModel.loadRecentThoughts(limit: 100, showFullScreenLoader: !lightweight)
                await intentionsViewModel.loadOpenIntentions()
                if rc.config.featureTimelineSearchEnabled,
                   !viewModel.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    await viewModel.searchThoughts()
                }
            }
        }
        .sheet(item: $selectedThought, onDismiss: {
            openRemindMeOnPresent = false
        }) { thought in
            ThoughtDetailSheet(
                thought: thought,
                onThoughtChanged: { Task { await viewModel.loadRecentThoughts(limit: 100) } },
                initiallyOpenRemindMe: openRemindMeOnPresent
            )
        }
        .sheet(isPresented: $showImportSheet) {
            ImportNotesView()
        }
        .sheet(isPresented: $showIntentionsSheet) {
            IntentionsMemoryOS(viewModel: intentionsViewModel)
                .presentationDetents([.medium, .large], selection: $intentionsSheetDetent)
                .presentationDragIndicator(.visible)
        }
        .onChange(of: showIntentionsSheet) { _, isPresented in
            if isPresented {
                intentionsSheetDetent = .medium
            }
        }
        .onChange(of: notificationRouting.pendingThoughtId) { _, thoughtId in
            guard thoughtId != nil else { return }
            Task { await openPendingThoughtIfNeeded() }
        }
        .task {
            await openPendingThoughtIfNeeded()
        }
    }

    // MARK: - Header

    private func openPendingThoughtIfNeeded() async {
        guard let pending = notificationRouting.consumePendingThoughtNavigation() else { return }
        var thought = viewModel.visibleThoughts.first(where: { $0.id == pending.id })
        if thought == nil {
            thought = try? await AppServices.shared.thoughtRepository.fetchThought(id: pending.id)
        }
        guard let thought else { return }

        if selectedThought?.id == thought.id, pending.openRemindMe {
            selectedThought = nil
            openRemindMeOnPresent = true
            await Task.yield()
            selectedThought = thought
            return
        }

        openRemindMeOnPresent = pending.openRemindMe
        selectedThought = thought
    }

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

            intentionsToolbarButton
        }
    }

    private var intentionsToolbarButton: some View {
        Button {
            showIntentionsSheet = true
        } label: {
            ZStack(alignment: .topTrailing) {
                Image(systemName: "flag.fill")
                    .font(.neurolineRounded(14, weight: .semibold))
                    .foregroundStyle(NeurolineMemoryOS.Colors.memoryBlue)
                    .frame(width: 34, height: 34)
                    .background(NeurolineMemoryOS.Colors.surfaceElevated)
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .strokeBorder(NeurolineMemoryOS.Colors.borderSubtle, lineWidth: 1)
                    )

                if !intentionsViewModel.openIntentions.isEmpty {
                    Circle()
                        .fill(NeurolineMemoryOS.Colors.neuralViolet)
                        .frame(width: 8, height: 8)
                        .offset(x: 2, y: -2)
                }
            }
        }
        .buttonStyle(MemoryButtonStyle())
        .accessibilityLabel("Intentions")
        .accessibilityHint("Opens your open intentions")
    }

    // MARK: - Content Router

    @ViewBuilder
    private var streamContent: some View {
        if viewModel.isLoading && viewModel.visibleThoughts.isEmpty {
            StreamLoadingView()
                .transition(.opacity)
        } else if let error = viewModel.errorMessage {
            StreamErrorView(message: error) {
                Task { await viewModel.loadRecentThoughts(limit: 100) }
            }
            .transition(.opacity)
        } else if filteredThoughts.isEmpty {
            if viewModel.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                if activeFilter != .all {
                    StreamNoResultsView(
                        message: "No \(activeFilter.rawValue.lowercased()) in your timeline yet."
                    )
                    .transition(.opacity)
                } else {
                    StreamEmptyView(
                        canImport: rc.config.featureImportEnabled && !rc.config.killImportProcessing,
                        onImport: { showImportSheet = true }
                    )
                        .transition(.opacity)
                }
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
        let groups = timeGroups(from: filteredThoughts)

        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(groups) { group in
                sectionView(for: group)
            }

            if viewModel.totalThoughtCount < 10 {
                StreamCaptureNudgeCard(
                    onVoice: { CaptureNavigationStore.shared.open(.voice) },
                    onWrite: { CaptureNavigationStore.shared.open(.write) }
                )
                .padding(.top, NeurolineMemoryOS.Spacing.lg)
                .opacity(contentVisible ? 1 : 0)
                .offset(y: contentVisible ? 0 : 10)
                .animation(
                    reduceMotion ? .none : .spring(response: 0.55, dampingFraction: 0.82).delay(0.12),
                    value: contentVisible
                )
            }
        }
    }

    // MARK: - Section View

    @ViewBuilder
    private func sectionView(for group: TimeGroup) -> some View {
        let isExpanded = expandedSections.contains(group.id)
        let collapsedLimit = 5
        let displayedCount = isExpanded ? group.thoughts.count : min(collapsedLimit, group.thoughts.count)
        let hasMore = !isExpanded && group.thoughts.count > collapsedLimit
        let displayed = Array(group.thoughts.prefix(displayedCount))

        // Section header
        StreamSectionHeader(label: group.label, count: group.thoughts.count)
            .padding(.top, NeurolineMemoryOS.Spacing.lg)
            .padding(.bottom, NeurolineMemoryOS.Spacing.sm)

        ForEach(Array(displayed.enumerated()), id: \.element.id) { idx, thought in
            Button {
                openRemindMeOnPresent = false
                selectedThought = thought
            } label: {
                MemoryCapsule(
                    thought: thought,
                    linkedCount: viewModel.linkedCount(for: thought.id)
                )
            }
            .buttonStyle(MemoryButtonStyle())
            .opacity(contentVisible ? 1 : 0)
            .offset(y: contentVisible ? 0 : 10)
            .animation(
                reduceMotion ? .none : .spring(response: 0.55, dampingFraction: 0.82)
                    .delay(Double(idx) * 0.045),
                value: contentVisible
            )
        }

        // Expand / collapse control
        if hasMore || (isExpanded && group.thoughts.count > collapsedLimit) {
            Button {
                withAnimation(reduceMotion ? .none : .spring(response: 0.4, dampingFraction: 0.82)) {
                    if isExpanded {
                        expandedSections.remove(group.id)
                    } else {
                        expandedSections.insert(group.id)
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Text(isExpanded
                         ? "Show less"
                         : "\(group.thoughts.count - collapsedLimit) more memories")
                        .font(NeurolineMemoryOS.Typography.caption())
                        .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.neurolineRounded(9, weight: .semibold))
                        .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.07))
                .clipShape(Capsule())
                .overlay(
                    Capsule().strokeBorder(
                        NeurolineMemoryOS.Colors.neuralViolet.opacity(0.18),
                        lineWidth: 1
                    )
                )
            }
            .buttonStyle(MemoryButtonStyle())
            .padding(.top, NeurolineMemoryOS.Spacing.sm)
            .frame(maxWidth: .infinity, alignment: .leading)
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
        guard
            let thisWeekInterval = cal.dateInterval(of: .weekOfYear, for: now),
            let lastWeekAnchor = cal.date(byAdding: .weekOfYear, value: -1, to: thisWeekInterval.start),
            let lastWeekInterval = cal.dateInterval(of: .weekOfYear, for: lastWeekAnchor)
        else {
            return []
        }

        var thisWeek: [Thought] = []
        var lastWeek: [Thought] = []
        var monthBuckets: [String: [Thought]] = [:]

        for thought in thoughts {
            let created = thought.createdAt
            if created >= thisWeekInterval.start && created < thisWeekInterval.end {
                thisWeek.append(thought)
            } else if created >= lastWeekInterval.start && created < lastWeekInterval.end {
                lastWeek.append(thought)
            } else {
                let key = monthSortKey(created)
                monthBuckets[key, default: []].append(thought)
            }
        }

        var groups: [TimeGroup] = []
        if !thisWeek.isEmpty {
            groups.append(TimeGroup(id: "this-week", label: "This Week", thoughts: thisWeek))
        }
        if !lastWeek.isEmpty {
            groups.append(TimeGroup(id: "last-week", label: "Last Week", thoughts: lastWeek))
        }
        for key in monthBuckets.keys.sorted(by: >) {
            if let rep = monthBuckets[key]?.first, let bucket = monthBuckets[key] {
                groups.append(TimeGroup(
                    id: key,
                    label: earlierInMonthLabel(for: rep.createdAt),
                    thoughts: bucket
                ))
            }
        }
        return groups
    }

    private func monthSortKey(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM"
        return formatter.string(from: date)
    }

    private func earlierInMonthLabel(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale.current
        formatter.dateFormat = "MMMM"
        return "Earlier in \(formatter.string(from: date))"
    }
}

// MARK: - Thought progress (patterns unlock at 10)

private struct StreamThoughtProgressBar: View {
    let currentCount: Int
    let goalCount: Int

    @State private var fillProgress: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var clampedCount: Int {
        min(max(currentCount, 0), goalCount)
    }

    private var targetFill: CGFloat {
        guard goalCount > 0 else { return 0 }
        return CGFloat(clampedCount) / CGFloat(goalCount)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(clampedCount) of \(goalCount) thoughts · patterns unlock at \(goalCount)")
                .font(NeurolineMemoryOS.Typography.micro())
                .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(NeurolineMemoryOS.Colors.borderSubtle.opacity(0.55))
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [
                                    NeurolineMemoryOS.Colors.neuralViolet.opacity(0.85),
                                    NeurolineMemoryOS.Colors.memoryBlue.opacity(0.65)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(0, proxy.size.width * fillProgress))
                }
            }
            .frame(height: 5)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(clampedCount) of \(goalCount) thoughts. Patterns unlock at \(goalCount).")
        .onAppear {
            guard !reduceMotion else {
                fillProgress = targetFill
                return
            }
            fillProgress = 0
            withAnimation(.easeOut(duration: 0.65)) {
                fillProgress = targetFill
            }
        }
        .onChange(of: currentCount) { _, _ in
            withAnimation(reduceMotion ? .none : .easeOut(duration: 0.35)) {
                fillProgress = targetFill
            }
        }
    }
}

// MARK: - Inline capture nudge

private struct StreamCaptureNudgeCard: View {
    let onVoice: () -> Void
    let onWrite: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: NeurolineMemoryOS.Spacing.md) {
            Text("What else is on your mind?")
                .font(NeurolineMemoryOS.Typography.bodyMedium())
                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)

            Spacer(minLength: 0)

            HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                nudgeActionButton(systemName: "mic.fill", label: "Voice capture", action: onVoice)
                nudgeActionButton(systemName: "pencil", label: "Write thought", action: onWrite)
            }
        }
        .padding(NeurolineMemoryOS.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                .fill(NeurolineMemoryOS.Colors.surfaceElevated.opacity(0.55))
        )
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineMemoryOS.Radius.xl, style: .continuous)
                .strokeBorder(
                    NeurolineMemoryOS.Colors.neuralViolet.opacity(0.28),
                    style: StrokeStyle(lineWidth: 1.5, dash: [6, 5])
                )
        )
    }

    private func nudgeActionButton(systemName: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.neurolineRounded(14, weight: .semibold))
                .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                .frame(width: 36, height: 36)
                .background(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.10))
                .clipShape(Circle())
        }
        .buttonStyle(MemoryButtonStyle())
        .accessibilityLabel(label)
    }
}

// MARK: - Stream Filter Bar

private struct StreamFilterBar: View {
    @Binding var activeFilter: MemoryStreamView.StreamFilter
    let onFilterChange: () -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: NeurolineMemoryOS.Spacing.sm) {
                ForEach(MemoryStreamView.StreamFilter.allCases) { filter in
                    filterChip(filter)
                }
            }
            .padding(.horizontal, NeurolineMemoryOS.Spacing.lg)
        }
    }

    private func filterChip(_ filter: MemoryStreamView.StreamFilter) -> some View {
        let isActive = activeFilter == filter
        return Button {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) {
                activeFilter = filter
            }
            onFilterChange()
        } label: {
            Text(filter.rawValue)
                .font(NeurolineMemoryOS.Typography.caption())
                .foregroundStyle(isActive ? .white : NeurolineMemoryOS.Colors.textSecondary)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    Group {
                        if isActive {
                            Capsule().fill(
                                LinearGradient(
                                    colors: [
                                        NeurolineMemoryOS.Colors.neuralViolet,
                                        NeurolineMemoryOS.Colors.memoryBlue.opacity(0.85)
                                    ],
                                    startPoint: .leading, endPoint: .trailing
                                )
                            )
                        } else {
                            Capsule().fill(NeurolineMemoryOS.Colors.surfaceElevated)
                        }
                    }
                )
                .overlay(
                    Capsule().strokeBorder(
                        isActive ? .clear : NeurolineMemoryOS.Colors.border,
                        lineWidth: 1
                    )
                )
                .shadow(
                    color: isActive ? NeurolineMemoryOS.Colors.neuralViolet.opacity(0.18) : .clear,
                    radius: 6, x: 0, y: 2
                )
        }
        .buttonStyle(MemoryButtonStyle())
        .accessibilityLabel("\(filter.rawValue) filter")
        .accessibilityAddTraits(isActive ? [.isSelected] : [])
    }
}

// MARK: - Timeline Search Bar (unchanged)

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
    var count: Int = 0

    var body: some View {
        HStack(spacing: 8) {
            Text(label)
                .font(NeurolineMemoryOS.Typography.bodyMedium())
                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)

            if count > 0 {
                Text("·")
                    .font(NeurolineMemoryOS.Typography.micro())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary.opacity(0.4))
                Text("\(count)")
                    .font(NeurolineMemoryOS.Typography.micro())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary.opacity(0.55))
            }

            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [NeurolineMemoryOS.Colors.border.opacity(0.5), .clear],
                        startPoint: .leading, endPoint: .trailing
                    )
                )
                .frame(height: 1)
        }
    }
}

// MARK: - Stream Loading View (unchanged)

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

// MARK: - Stream Empty View (unchanged)

private struct StreamEmptyView: View {
    var canImport: Bool = true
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

                Text(canImport
                     ? "Capture a thought, speak what's on your mind,\nor import your existing notes."
                     : "Capture a thought or speak what's on your mind.")
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(2)

                if canImport {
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
        }
        .frame(maxWidth: .infinity)
        .padding(NeurolineMemoryOS.Spacing.xl)
        .padding(.top, NeurolineMemoryOS.Spacing.xxl)
    }
}

// MARK: - Stream No Results View

private struct StreamNoResultsView: View {
    var message: String = "Try different words or browse your full timeline."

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

                Text(message)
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

// MARK: - Stream Error View (unchanged)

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
