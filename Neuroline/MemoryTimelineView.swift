import SwiftUI

struct MemoryTimelineView: View {
    @StateObject private var viewModel: MemoryTimelineViewModel
    @State private var selectedThought: Thought?
    @State private var isImportPresented = false

    init(thoughtRepository: ThoughtRepository = AppServices.shared.thoughtRepository) {
        _viewModel = StateObject(wrappedValue: MemoryTimelineViewModel(thoughtRepository: thoughtRepository))
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    ScreenLabel(text: "THIS WEEK")
                    Spacer()
                    Button("Import") {
                        isImportPresented = true
                    }
                    .buttonStyle(.plain)
                    .font(.neurolineRounded(11, weight: .semibold))
                    .foregroundStyle(NeurolineTheme.Colors.primary)
                }
                .padding(.top, NeurolineTheme.Spacing.screenTop - 8)
                .padding(.bottom, 12)

                searchBar
                    .padding(.bottom, 10)

                if !viewModel.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text("Local results")
                        .font(.neurolineRounded(11, weight: .semibold))
                        .kerning(1.2)
                        .textCase(.uppercase)
                        .foregroundStyle(NeurolineTheme.Colors.textMuted)
                        .padding(.bottom, 12)
                }

                filterChips
                    .padding(.bottom, 14)

                if viewModel.isLoading {
                    ProgressView()
                        .tint(NeurolineTheme.Colors.primary)
                        .padding(.vertical, 18)
                        .frame(maxWidth: .infinity, alignment: .center)
                } else if !viewModel.visibleThoughts.isEmpty {
                    ForEach(Array(viewModel.visibleThoughts.enumerated()), id: \.element.id) { idx, item in
                        Button {
                            #if DEBUG
                            print("🧠 Opening detail for thought id=\(item.id)")
                            #endif
                            selectedThought = item
                        } label: {
                            TimelineEntryView(
                                time: relativeTime(for: item.createdAt),
                                text: item.content,
                                tag: item.tags.first.map { "#\($0)" } ?? "#thought",
                                footerText: linkedFooterText(for: item),
                                isLast: idx == viewModel.visibleThoughts.count - 1
                            )
                        }
                        .buttonStyle(.plain)
                    }
                } else if !viewModel.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("No matching thoughts found.")
                            .font(.neurolineRounded(13, weight: .semibold))
                            .foregroundStyle(NeurolineTheme.Colors.textPrimary)
                        Text("Try a word like walk, energy, family, or rest.")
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
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Your private timeline will grow here.")
                            .font(.neurolineRounded(13, weight: .semibold))
                            .foregroundStyle(NeurolineTheme.Colors.textPrimary)
                        Text("Start by saying what’s on your mind.")
                            .font(.neurolineRounded(12, weight: .regular))
                            .foregroundStyle(NeurolineTheme.Colors.textMuted)
                        Button("Import old notes") {
                            isImportPresented = true
                        }
                        .buttonStyle(.plain)
                        .font(.neurolineRounded(12, weight: .semibold))
                        .foregroundStyle(NeurolineTheme.Colors.primary)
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

                if let errorMessage = viewModel.errorMessage {
                    Text(errorMessage)
                        .font(.neurolineRounded(12, weight: .medium))
                        .foregroundStyle(NeurolineTheme.Colors.textMuted)
                        .padding(.top, 12)
                }

                Spacer(minLength: 84)
            }
            .padding(.horizontal, NeurolineTheme.Spacing.horizontal)
        }
        .task {
            await viewModel.loadRecentThoughts()
        }
        .onChange(of: viewModel.searchQuery) { _, _ in
            Task {
                await viewModel.searchThoughts()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .thoughtsDidChange)) { _ in
            Task {
                await viewModel.loadRecentThoughts()
            }
            if !viewModel.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Task {
                    await viewModel.searchThoughts()
                }
            }
        }
        .sheet(item: $selectedThought) { thought in
            ThoughtDetailSheet(
                thought: thought,
                onThoughtChanged: {
                    Task { await viewModel.loadRecentThoughts() }
                    if !viewModel.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Task { await viewModel.searchThoughts() }
                    }
                },
                onDismiss: {
                    Task { await viewModel.loadRecentThoughts() }
                }
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
            .presentationBackground(NeurolineTheme.Colors.appBackground)
        }
        .sheet(isPresented: $isImportPresented) {
            ImportNotesView()
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.neurolineRounded(14, weight: .semibold))
                .foregroundStyle(NeurolineTheme.Colors.textMuted)

            TextField("Search your thoughts…", text: $viewModel.searchQuery)
                .font(.neurolineRounded(14, weight: .medium))
                .foregroundStyle(NeurolineTheme.Colors.textPrimary)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()

            if !viewModel.searchQuery.isEmpty {
                Button {
                    Task {
                        await viewModel.clearSearch()
                    }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.neurolineRounded(15, weight: .semibold))
                        .foregroundStyle(NeurolineTheme.Colors.textMuted.opacity(0.8))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(NeurolineTheme.Colors.surfaceInset)
        .overlay(
            RoundedRectangle(cornerRadius: NeurolineTheme.Radius.xLarge, style: .continuous)
                .stroke(NeurolineTheme.Colors.borderSubtle, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: NeurolineTheme.Radius.xLarge, style: .continuous))
    }

    private var filterChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip("#reflection") {
                    Task { await viewModel.applyTagFilter("reflection") }
                }
                chip("#reminder") {
                    Task { await viewModel.applyTagFilter("reminder") }
                }
                chip("#thought") {
                    Task { await viewModel.applyTagFilter("thought") }
                }
                chip("#energy") {
                    Task { await viewModel.applyTagFilter("energy") }
                }
            }
        }
    }

    private func chip(_ text: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text)
                .font(.neurolineRounded(11, weight: .medium))
                .foregroundStyle(NeurolineTheme.Colors.primary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(NeurolineTheme.Colors.primary.opacity(0.12))
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func relativeTime(for date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter.localizedString(for: date, relativeTo: Date())
    }

    private func linkedFooterText(for thought: Thought) -> String? {
        let count = viewModel.linkedCount(for: thought.id)
        guard count > 0 else { return nil }
        return count == 1 ? "1 linked memory" : "\(count) linked memories"
    }
}
