import Foundation

actor MemoryLinkBackfillService {
    private let thoughtRepository: ThoughtRepository
    private let memoryLinkRepository: MemoryLinkRepository
    private let memoryLinkingEngine: MemoryLinkingEngine

    init(
        thoughtRepository: ThoughtRepository,
        memoryLinkRepository: MemoryLinkRepository,
        memoryLinkingEngine: MemoryLinkingEngine
    ) {
        self.thoughtRepository = thoughtRepository
        self.memoryLinkRepository = memoryLinkRepository
        self.memoryLinkingEngine = memoryLinkingEngine
    }

    func backfillLinks(limit: Int) async {
        guard limit > 0 else { return }
        do {
            let thoughts = try await thoughtRepository.fetchRecentThoughts(limit: max(limit * 3, limit))
            var processed = 0

            for thought in thoughts {
                if processed >= limit { break }
                let existing = try await memoryLinkRepository.fetchLinks(for: thought.id)
                if !existing.isEmpty { continue }
                await memoryLinkingEngine.linkSimilarMemories(for: thought)
                processed += 1
            }

            #if DEBUG
            print("🔗 Memory link backfill count: \(processed)")
            #endif
        } catch {
            #if DEBUG
            print("🔗 Memory link backfill failed: \(error.localizedDescription)")
            #endif
        }
    }

    #if DEBUG
    @discardableResult
    func debugRebuildAllLinks(limit: Int = 300) async -> Int {
        do {
            let thoughts = try await thoughtRepository.fetchRecentThoughts(limit: max(limit, 1))
            let totalThoughts = thoughts.count
            let deletedLinks = try await memoryLinkRepository.countAllLinks()
            try await memoryLinkRepository.deleteAllLinks()

            var linksCreated = 0
            for thought in thoughts {
                await memoryLinkingEngine.linkSimilarMemories(for: thought)
                linksCreated += (try await memoryLinkRepository.countLinks(for: thought.id))
            }

            let average = totalThoughts > 0 ? Double(linksCreated) / Double(totalThoughts) : 0
            print("🔗 DEBUG rebuild links total thoughts: \(totalThoughts)")
            print("🔗 DEBUG rebuild links deleted: \(deletedLinks)")
            print("🔗 DEBUG rebuild links created: \(linksCreated)")
            print("🔗 DEBUG rebuild links average per thought: \(String(format: "%.2f", average))")
            return linksCreated
        } catch {
            print("🔗 DEBUG rebuild links failed: \(error.localizedDescription)")
            return 0
        }
    }
    #endif
}
