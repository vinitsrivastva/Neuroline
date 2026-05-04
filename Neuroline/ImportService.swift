import Foundation

enum ImportAccessError: LocalizedError {
    case temporarilyUnavailable
    case freeTierThoughtCap

    var errorDescription: String? {
        switch self {
        case .temporarilyUnavailable:
            return "This feature is temporarily unavailable. Please update Neuroline or try again later."
        case .freeTierThoughtCap:
            return "You’ve reached the Free Starter memory space. Upgrade to import more thoughts."
        }
    }
}

protocol ImportService {
    func previewImport(text: String, source: ImportSource) async throws -> ImportPreviewResult
    func importSelectedDrafts(_ drafts: [ImportedThoughtDraft]) async throws -> ImportCommitResult
}

struct ImportCommitResult {
    let importedCount: Int
    let skippedCount: Int
    let importedThoughtIds: [String]
}

final class LocalImportService: ImportService {
    private let parser: NoteImportParser
    private let thoughtRepository: ThoughtRepository
    private let thoughtClassificationService: ThoughtClassificationService
    private let thoughtTaggingService: ThoughtTaggingService
    private let thoughtEnrichmentEngine: ThoughtEnrichmentEngine

    init(
        parser: NoteImportParser,
        thoughtRepository: ThoughtRepository,
        thoughtClassificationService: ThoughtClassificationService,
        thoughtTaggingService: ThoughtTaggingService,
        thoughtEnrichmentEngine: ThoughtEnrichmentEngine
    ) {
        self.parser = parser
        self.thoughtRepository = thoughtRepository
        self.thoughtClassificationService = thoughtClassificationService
        self.thoughtTaggingService = thoughtTaggingService
        self.thoughtEnrichmentEngine = thoughtEnrichmentEngine
    }

    func previewImport(text: String, source: ImportSource) async throws -> ImportPreviewResult {
        try await gateImport()

        var result = try await parser.parse(text: text, source: source)
        var drafts: [ImportedThoughtDraft] = []
        for draft in result.drafts {
            let classification = try? await thoughtClassificationService.classify(content: draft.content)
            let type = classification?.type
            let tags = (try? await thoughtTaggingService.generateTags(content: draft.content, type: type ?? .thought).tags) ?? []
            drafts.append(
                ImportedThoughtDraft(
                    id: draft.id,
                    content: draft.content,
                    sourceLabel: draft.sourceLabel,
                    detectedDate: draft.detectedDate,
                    selected: draft.selected,
                    suggestedType: type,
                    suggestedTags: tags
                )
            )
        }
        result = ImportPreviewResult(drafts: drafts, originalSource: result.originalSource, createdAt: result.createdAt)
        return result
    }

    func importSelectedDrafts(_ drafts: [ImportedThoughtDraft]) async throws -> ImportCommitResult {
        try await gateImport()

        let selected = drafts.filter(\.selected)

        let isPro = await MainActor.run { UserDefaults.standard.bool(forKey: "neuroline.isPro") }
        let cfg = await MainActor.run { RemoteConfigService.shared.config }
        let existingCount = try await thoughtRepository.countThoughts()
        if !PlanLimitsProvider.canCommitImport(
            existingThoughtCount: existingCount,
            importCount: selected.count,
            isPro: isPro,
            config: cfg
        ) {
            CrashReportingService.shared.log("import_blocked_thought_quota")
            throw ImportAccessError.freeTierThoughtCap
        }

        let recent = try await thoughtRepository.fetchRecentThoughts(limit: 1000)
        let existingNormalized = Set(recent.map { normalizeContent($0.content) })

        var importedIds: [String] = []
        var skipped = 0
        var seenNew = Set<String>()

        for draft in selected {
            let normalized = normalizeContent(draft.content)
            if existingNormalized.contains(normalized) || seenNew.contains(normalized) {
                skipped += 1
                continue
            }

            do {
                let saved = try await thoughtRepository.createThought(
                    content: draft.content,
                    source: .importSource,
                    type: draft.suggestedType ?? .thought,
                    tags: draft.suggestedTags,
                    summary: nil,
                    voiceNote: nil,
                    attachment: nil
                )
                importedIds.append(saved.id)
                seenNew.insert(normalized)
                thoughtEnrichmentEngine.scheduleBackgroundMemoryProcessing(thoughtId: saved.id)
            } catch {
                skipped += 1
            }
        }

        #if DEBUG
        print("📥 Import selected=\(selected.count) imported=\(importedIds.count) skipped=\(skipped)")
        #endif
        NotificationCenter.default.post(name: .thoughtsDidChange, object: nil)
        return ImportCommitResult(importedCount: importedIds.count, skippedCount: skipped, importedThoughtIds: importedIds)
    }

    private func gateImport() async throws {
        let cfg = await MainActor.run { RemoteConfigService.shared.config }
        guard cfg.featureImportEnabled else {
            CrashReportingService.shared.log("import_gated_remote_feature_off")
            throw ImportAccessError.temporarilyUnavailable
        }
        guard !cfg.killImportProcessing else {
            CrashReportingService.shared.log("import_gated_kill_switch")
            throw ImportAccessError.temporarilyUnavailable
        }
    }

    private func normalizeContent(_ value: String) -> String {
        value
            .lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
    }
}
