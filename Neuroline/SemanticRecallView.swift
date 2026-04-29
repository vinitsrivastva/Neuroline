import SwiftUI

struct SemanticRecallView: View {
    @StateObject private var viewModel = SemanticRecallViewModel()

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                ScreenLabel(text: "ASK NEUROLINE")
                    .padding(.top, NeurolineTheme.Spacing.screenTop - 8)
                    .padding(.bottom, 8)

                SoftCard(tone: .white) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(NeurolineTheme.Colors.textMuted)
                        TextField("Ask your memory anything…", text: $viewModel.query)
                            .font(.neurolineRounded(12, weight: .medium))
                            .foregroundStyle(NeurolineTheme.Colors.textPrimary)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        Spacer()
                        Button {
                            Task { await viewModel.ask() }
                        } label: {
                            Image(systemName: "arrow.right.circle.fill")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(viewModel.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? NeurolineTheme.Colors.textMuted : NeurolineTheme.Colors.primary.opacity(0.85))
                        }
                        .buttonStyle(.plain)
                        .disabled(viewModel.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || viewModel.isSearching)
                    }
                }

                if viewModel.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, viewModel.answer == nil {
                    SoftCard(tone: .white) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Ask your memory anything.")
                                .font(.neurolineRounded(13, weight: .semibold))
                                .foregroundStyle(NeurolineTheme.Colors.textPrimary)
                            Text("Recall runs locally on this device.")
                                .font(.neurolineRounded(12, weight: .regular))
                                .foregroundStyle(NeurolineTheme.Colors.textMuted)
                            Text("Suggestions are generated from your local memories.")
                                .font(.neurolineRounded(11, weight: .regular))
                                .foregroundStyle(NeurolineTheme.Colors.textFaint)
                            if !viewModel.suggestions.isEmpty {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 8) {
                                        ForEach(viewModel.suggestions.prefix(4)) { suggestion in
                                            Button {
                                                Task { await viewModel.selectSuggestion(suggestion) }
                                            } label: {
                                                Text(suggestion.title)
                                                    .font(.neurolineRounded(11, weight: .medium))
                                                    .foregroundStyle(NeurolineTheme.Colors.primary)
                                                    .padding(.horizontal, 10)
                                                    .padding(.vertical, 6)
                                                    .background(NeurolineTheme.Colors.primary.opacity(0.12))
                                                    .clipShape(Capsule())
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                if viewModel.isSearching {
                    SoftCard(tone: .white) {
                        HStack(spacing: 8) {
                            ProgressView()
                                .controlSize(.small)
                                .tint(NeurolineTheme.Colors.primary)
                            Text(viewModel.statusMessage ?? "Searching your local memories…")
                                .font(.neurolineRounded(12, weight: .medium))
                                .foregroundStyle(NeurolineTheme.Colors.textMuted)
                        }
                    }
                }

                if let answer = viewModel.answer {
                    SoftCard(tone: .tint) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(answer)
                                .font(.neurolineRounded(12, weight: .regular))
                                .foregroundStyle(NeurolineTheme.Colors.textPrimary.opacity(0.9))
                                .lineSpacing(3)
                            Text("Answered on device")
                                .font(.neurolineRounded(11, weight: .medium))
                                .foregroundStyle(NeurolineTheme.Colors.textMuted)
                        }
                    }
                }

                if let errorMessage = viewModel.errorMessage {
                    SoftCard(tone: .white) {
                        Text(errorMessage)
                            .font(.neurolineRounded(12, weight: .medium))
                            .foregroundStyle(NeurolineTheme.Colors.textMuted)
                    }
                }

                if !viewModel.results.isEmpty {
                    Text("Linked memories")
                        .font(.neurolineRounded(11, weight: .medium))
                        .foregroundStyle(NeurolineTheme.Colors.textMuted)
                        .padding(.top, 4)

                    VStack(spacing: 8) {
                        ForEach(viewModel.results) { result in
                            VStack(alignment: .leading, spacing: 6) {
                                MemoryRowView(title: excerpt(result.thought.content))
                                HStack {
                                    Text(relativeTime(result.thought.createdAt))
                                        .font(.neurolineRounded(11, weight: .medium))
                                        .foregroundStyle(NeurolineTheme.Colors.textMuted)
                                    if let firstTag = result.thought.tags.first {
                                        Text("#\(firstTag)")
                                            .font(.neurolineRounded(11, weight: .medium))
                                            .foregroundStyle(NeurolineTheme.Colors.primary.opacity(0.75))
                                    }
                                    #if DEBUG
                                    Spacer()
                                    Text(result.formattedScore)
                                        .font(.neurolineRounded(11, weight: .semibold))
                                        .foregroundStyle(NeurolineTheme.Colors.textMuted)
                                    #endif
                                }
                                .padding(.horizontal, 4)
                            }
                        }
                    }
                }

                if !viewModel.possibleResults.isEmpty {
                    Text("Possible matches")
                        .font(.neurolineRounded(11, weight: .medium))
                        .foregroundStyle(NeurolineTheme.Colors.textMuted)
                        .padding(.top, 4)

                    VStack(spacing: 8) {
                        ForEach(viewModel.possibleResults) { result in
                            VStack(alignment: .leading, spacing: 6) {
                                MemoryRowView(title: excerpt(result.thought.content))
                                HStack {
                                    Text(relativeTime(result.thought.createdAt))
                                        .font(.neurolineRounded(11, weight: .medium))
                                        .foregroundStyle(NeurolineTheme.Colors.textMuted)
                                    if let firstTag = result.thought.tags.first {
                                        Text("#\(firstTag)")
                                            .font(.neurolineRounded(11, weight: .medium))
                                            .foregroundStyle(NeurolineTheme.Colors.primary.opacity(0.75))
                                    }
                                    #if DEBUG
                                    Spacer()
                                    Text(result.formattedScore)
                                        .font(.neurolineRounded(11, weight: .semibold))
                                        .foregroundStyle(NeurolineTheme.Colors.textMuted)
                                    #endif
                                }
                                .padding(.horizontal, 4)
                            }
                        }
                    }
                } else if viewModel.matchQuality == .none && viewModel.answer != nil {
                    SoftCard(tone: .white) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Not enough related memories yet.")
                                .font(.neurolineRounded(13, weight: .semibold))
                                .foregroundStyle(NeurolineTheme.Colors.textPrimary)
                            Text("Try a simpler phrase, or capture more thoughts over time.")
                                .font(.neurolineRounded(12, weight: .regular))
                                .foregroundStyle(NeurolineTheme.Colors.textMuted)
                        }
                    }
                } else if !viewModel.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                          !viewModel.isSearching,
                          viewModel.answer == nil,
                          viewModel.errorMessage == nil {
                    SoftCard(tone: .white) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Tap ask to search your memories.")
                                .font(.neurolineRounded(13, weight: .semibold))
                                .foregroundStyle(NeurolineTheme.Colors.textPrimary)
                            Text("Recall runs locally on this device.")
                                .font(.neurolineRounded(12, weight: .regular))
                                .foregroundStyle(NeurolineTheme.Colors.textMuted)
                        }
                    }
                }

                if viewModel.answer != nil || !viewModel.query.isEmpty {
                    Button {
                        viewModel.clear()
                    } label: {
                        HStack {
                            Spacer()
                            Text("Clear")
                                .font(.neurolineRounded(12, weight: .semibold))
                                .foregroundStyle(NeurolineTheme.Colors.textMuted)
                            Spacer()
                        }
                    }
                    .buttonStyle(.plain)
                }

                Spacer(minLength: 84)
            }
            .padding(.horizontal, NeurolineTheme.Spacing.horizontal)
        }
        .task {
            await viewModel.loadSuggestions()
        }
        .onReceive(NotificationCenter.default.publisher(for: .thoughtsDidChange)) { _ in
            Task {
                await viewModel.loadSuggestions()
            }
        }
    }

    private func excerpt(_ text: String, limit: Int = 80) -> String {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleaned.count > limit else { return cleaned }
        let end = cleaned.index(cleaned.startIndex, offsetBy: limit)
        return String(cleaned[..<end]) + "..."
    }

    private func relativeTime(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}
