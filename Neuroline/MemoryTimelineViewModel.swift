import Combine
import Foundation

@MainActor
final class MemoryTimelineViewModel: ObservableObject {
    @Published var searchQuery: String = ""
    @Published var recentThoughts: [Thought] = []
    @Published var searchResults: [Thought] = []
    @Published var isSearching: Bool = false
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    @Published var linkedCounts: [String: Int] = [:]
    @Published var totalThoughtCount: Int = 0

    private let thoughtRepository: ThoughtRepository
    private let memoryLinkRepository: MemoryLinkRepository
    private var searchNonce: Int = 0

    init(
        thoughtRepository: ThoughtRepository = AppServices.shared.thoughtRepository,
        memoryLinkRepository: MemoryLinkRepository = AppServices.shared.memoryLinkRepository
    ) {
        self.thoughtRepository = thoughtRepository
        self.memoryLinkRepository = memoryLinkRepository
    }

    var visibleThoughts: [Thought] {
        searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? recentThoughts : searchResults
    }

    func loadRecentThoughts(limit: Int = 20, showFullScreenLoader: Bool = true) async {
        if showFullScreenLoader {
            isLoading = true
            defer { isLoading = false }
        }

        do {
            recentThoughts = try await thoughtRepository.fetchRecentThoughts(limit: limit)
            totalThoughtCount = try await thoughtRepository.countThoughts()
            await refreshLinkedCounts(for: recentThoughts)
            errorMessage = nil
        } catch {
            recentThoughts = []
            totalThoughtCount = 0
            errorMessage = "I couldn't search your local thoughts. Please try again."
        }
    }

    func searchThoughts(limit: Int = 30) async {
        searchNonce += 1
        let currentNonce = searchNonce
        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmed.isEmpty else {
            isSearching = false
            searchResults = []
            errorMessage = nil
            #if DEBUG
            print("Local search query is empty; showing recent timeline.")
            #endif
            return
        }

        isSearching = true
        isLoading = true
        defer {
            isLoading = false
            isSearching = false
        }

        do {
            try await Task.sleep(nanoseconds: 300_000_000)
            guard currentNonce == searchNonce else { return }

            let results = try await thoughtRepository.searchThoughts(query: trimmed, limit: limit)
            guard currentNonce == searchNonce else { return }
            searchResults = results
            await refreshLinkedCounts(for: results)
            errorMessage = nil
            #if DEBUG
            let firstId = results.first?.id ?? "none"
            print("Local search query='\(trimmed)' results=\(results.count) firstId=\(firstId)")
            #endif
        } catch {
            searchResults = []
            errorMessage = "I couldn't search your local thoughts. Please try again."
        }
    }

    func clearSearch() async {
        searchNonce += 1
        searchQuery = ""
        searchResults = []
        isSearching = false
        errorMessage = nil
        await loadRecentThoughts()
    }

    func applyTagFilter(_ tag: String, limit: Int = 30) async {
        searchNonce += 1
        searchQuery = tag
        isLoading = true
        defer { isLoading = false }
        do {
            searchResults = try await thoughtRepository.fetchThoughtsByTag(tag, limit: limit)
            await refreshLinkedCounts(for: searchResults)
            errorMessage = nil
        } catch {
            searchResults = []
            errorMessage = "I couldn't search your local thoughts. Please try again."
        }
    }

    func applyTypeFilter(_ type: ThoughtType, limit: Int = 30) async {
        searchNonce += 1
        searchQuery = type.rawValue
        isLoading = true
        defer { isLoading = false }
        do {
            searchResults = try await thoughtRepository.fetchThoughtsByType(type, limit: limit)
            await refreshLinkedCounts(for: searchResults)
            errorMessage = nil
        } catch {
            searchResults = []
            errorMessage = "I couldn't search your local thoughts. Please try again."
        }
    }

    func linkedCount(for thoughtId: String) -> Int {
        linkedCounts[thoughtId, default: 0]
    }

    private func refreshLinkedCounts(for thoughts: [Thought]) async {
        let ids = thoughts.map(\.id)
        let counts = await withTaskGroup(of: (String, Int).self, returning: [String: Int].self) { group in
            for id in ids {
                group.addTask {
                    let count = (try? await self.memoryLinkRepository.countLinks(for: id)) ?? 0
                    return (id, count)
                }
            }
            var accumulated: [String: Int] = [:]
            for await pair in group {
                accumulated[pair.0] = pair.1
            }
            return accumulated
        }
        linkedCounts = counts
    }
}
