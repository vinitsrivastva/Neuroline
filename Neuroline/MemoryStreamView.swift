import SwiftUI

// MARK: - Memory Stream View
// A fluidic memory timeline that feels like thoughts becoming connected over time

struct MemoryStreamView: View {
    @StateObject private var viewModel = MemoryTimelineViewModel()
    @StateObject private var appearanceManager = AppearanceManager.shared
    @State private var selectedThought: Thought?
    @State private var showImportSheet = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    var body: some View {
        ZStack {
            // Fluidic background
            FluidicMemoryBackground()
            
            // Memory stream content
            ScrollView {
                LazyVStack(spacing: NeurolineMemoryOS.Spacing.lg) {
                    // Header section
                    headerSection
                        .padding(.horizontal, NeurolineMemoryOS.Spacing.lg)
                        .padding(.top, NeurolineMemoryOS.Spacing.sm)
                    
                    // Search field
                    MemorySearchField(
                        searchText: $viewModel.searchQuery,
                        onClear: {
                            Task {
                                await viewModel.clearSearch()
                            }
                        }
                    )
                    .padding(.horizontal, NeurolineMemoryOS.Spacing.lg)
                    .onChange(of: viewModel.searchQuery) { _, _ in
                        Task {
                            await viewModel.searchThoughts()
                        }
                    }
                    
                    // Content
                    contentSection
                        .padding(.horizontal, NeurolineMemoryOS.Spacing.lg)
                        .padding(.bottom, NeurolineMemoryOS.Spacing.xl)
                }
            }
        }
        .preferredColorScheme(appearanceManager.currentMode.colorScheme)
        .task {
            await viewModel.loadRecentThoughts()
        }
        .sheet(item: $selectedThought) { thought in
            ThoughtDetailSheet(
                thought: thought,
                onThoughtChanged: {
                    Task {
                        await viewModel.loadRecentThoughts()
                    }
                }
            )
        }
        .sheet(isPresented: $showImportSheet) {
            ImportNotesView()
        }
    }
    
    // MARK: - Header Section
    
    private var headerSection: some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.sm) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Memory Timeline")
                        .font(NeurolineMemoryOS.Typography.screenTitle())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                    
                    Text("Your thoughts, organized by time and meaning")
                        .font(NeurolineMemoryOS.Typography.body())
                        .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                }
                
                Spacer()
                
                // Import button
                Button(action: { showImportSheet = true }) {
                    Image(systemName: "square.and.arrow.down")
                        .font(.neurolineRounded(15, weight: .semibold))
                        .foregroundStyle(NeurolineMemoryOS.Colors.neuralViolet)
                        .frame(width: 40, height: 40)
                        .background(NeurolineMemoryOS.Colors.neuralViolet.opacity(0.1))
                        .clipShape(Circle())
                }
                .buttonStyle(MemoryButtonStyle())
            }
        }
    }
    
    // MARK: - Content Section
    
    @ViewBuilder
    private var contentSection: some View {
        if viewModel.isLoading && viewModel.visibleThoughts.isEmpty {
            loadingView
        } else if let error = viewModel.errorMessage {
            errorView(error)
        } else if viewModel.visibleThoughts.isEmpty {
            if viewModel.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                MemoryStreamEmptyState(onImport: { showImportSheet = true })
            } else {
                noResultsView
            }
        } else {
            memoryStreamList
        }
    }
    
    // MARK: - Loading View
    
    private var loadingView: some View {
        VStack(alignment: .leading, spacing: NeurolineMemoryOS.Spacing.lg) {
            Text("Preparing your timeline…")
                .font(NeurolineMemoryOS.Typography.caption())
                .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
                .padding(.leading, 28)
            
            ForEach(0..<3, id: \.self) { _ in
                LoadingMemorySkeleton()
            }
        }
    }
    
    // MARK: - Memory Stream List
    
    private var memoryStreamList: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(Array(viewModel.visibleThoughts.enumerated()), id: \.element.id) { index, thought in
                Button {
                    selectedThought = thought
                } label: {
                    MemoryCapsule(
                        thought: thought,
                        linkedCount: viewModel.linkedCount(for: thought.id)
                    )
                }
                .buttonStyle(.plain)
                .transition(.opacity.combined(with: .move(edge: .top)))
                .animation(
                    reduceMotion ? .none : NeurolineMemoryOS.Motion.springGentle.delay(Double(index) * 0.03),
                    value: viewModel.visibleThoughts.count
                )
            }
        }
    }
    
    // MARK: - No Results View
    
    private var noResultsView: some View {
        VStack(spacing: NeurolineMemoryOS.Spacing.md) {
            Image(systemName: "magnifyingglass")
                .font(.neurolineRounded(36, weight: .regular))
                .foregroundStyle(NeurolineMemoryOS.Colors.textTertiary)
            
            Text("No memories found")
                .font(NeurolineMemoryOS.Typography.sectionTitle())
                .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
            
            Text("Try searching with different words")
                .font(NeurolineMemoryOS.Typography.body())
                .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, NeurolineMemoryOS.Spacing.xxxl)
    }
    
    // MARK: - Error View
    
    private func errorView(_ message: String) -> some View {
        VStack(spacing: NeurolineMemoryOS.Spacing.lg) {
            VStack(spacing: NeurolineMemoryOS.Spacing.md) {
                Image(systemName: "exclamationmark.triangle")
                    .font(.neurolineRounded(32, weight: .regular))
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                
                Text("I couldn't load your timeline right now")
                    .font(NeurolineMemoryOS.Typography.sectionTitle())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textPrimary)
                    .multilineTextAlignment(.center)
                
                Text(message)
                    .font(NeurolineMemoryOS.Typography.body())
                    .foregroundStyle(NeurolineMemoryOS.Colors.textSecondary)
                    .multilineTextAlignment(.center)
            }
            
            Button {
                Task {
                    await viewModel.loadRecentThoughts()
                }
            } label: {
                Text("Try again")
                    .font(NeurolineMemoryOS.Typography.bodyMedium())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(NeurolineMemoryOS.Colors.neuralViolet)
                    .clipShape(Capsule())
            }
            .buttonStyle(MemoryButtonStyle())
        }
        .frame(maxWidth: .infinity)
        .padding(NeurolineMemoryOS.Spacing.xl)
    }
}
