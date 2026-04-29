import Foundation

struct ExportPayload: Codable {
    struct ThoughtDTO: Codable {
        let id: String
        let content: String
        let type: String
        let tags: [String]
        let createdAt: Date
        let updatedAt: Date
    }

    struct InsightDTO: Codable {
        let id: String
        let type: String
        let title: String
        let summary: String
        let evidenceThoughtIds: [String]
        let createdAt: Date
    }

    let app: String
    let exportedAt: Date
    let thoughts: [ThoughtDTO]
    let insights: [InsightDTO]
}

final class DataExportService {
    private let thoughtRepository: ThoughtRepository
    private let memoryInsightRepository: MemoryInsightRepository

    init(
        thoughtRepository: ThoughtRepository = AppServices.shared.thoughtRepository,
        memoryInsightRepository: MemoryInsightRepository = AppServices.shared.memoryInsightRepository
    ) {
        self.thoughtRepository = thoughtRepository
        self.memoryInsightRepository = memoryInsightRepository
    }

    func exportAsJSON() async throws -> URL {
        let payload = try await makePayload()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(payload)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("neuroline-export.json")
        try data.write(to: url, options: .atomic)
        return url
    }

    func exportAsMarkdown() async throws -> URL {
        let payload = try await makePayload()
        var output = "# Neuroline Export\n"
        output += "Exported: \(ISO8601DateFormatter().string(from: payload.exportedAt))\n\n"
        output += "## Thoughts\n\n"
        for thought in payload.thoughts {
            output += "### \(ThoughtDateFormatter.detailString(for: thought.createdAt))\n"
            output += "Type: \(thought.type.capitalized)\n"
            output += "Tags: \(thought.tags.isEmpty ? "none" : thought.tags.joined(separator: ", "))\n\n"
            output += "\(thought.content)\n\n"
        }
        if !payload.insights.isEmpty {
            output += "## Insights\n\n"
            for insight in payload.insights {
                output += "### \(insight.title)\n"
                output += "\(insight.summary)\n\n"
            }
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("neuroline-export.md")
        try output.data(using: .utf8)?.write(to: url, options: .atomic)
        return url
    }

    private func makePayload() async throws -> ExportPayload {
        let thoughts = try await thoughtRepository.fetchRecentThoughts(limit: 5_000)
        let insights = try await memoryInsightRepository.fetchRecentInsights(limit: 300)
        return ExportPayload(
            app: "Neuroline",
            exportedAt: Date(),
            thoughts: thoughts.map {
                ExportPayload.ThoughtDTO(
                    id: $0.id,
                    content: $0.content,
                    type: $0.type.rawValue,
                    tags: $0.tags,
                    createdAt: $0.createdAt,
                    updatedAt: $0.updatedAt
                )
            },
            insights: insights.map {
                ExportPayload.InsightDTO(
                    id: $0.id,
                    type: $0.insightType.rawValue,
                    title: $0.title,
                    summary: $0.summary,
                    evidenceThoughtIds: $0.evidenceThoughtIds,
                    createdAt: $0.createdAt
                )
            }
        )
    }
}
