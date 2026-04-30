import Foundation

protocol NoteImportParser {
    func parse(text: String, source: ImportSource) async throws -> ImportPreviewResult
}

final class LocalNoteImportParser: NoteImportParser {
    private let pipeline = LocalAIPipeline.shared

    func parse(text: String, source: ImportSource) async throws -> ImportPreviewResult {
        try await pipeline.runImportParse {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else {
                return ImportPreviewResult(drafts: [], originalSource: source, createdAt: Date())
            }

            let lines = trimmed.components(separatedBy: .newlines)
            var entries: [String] = []
            var buffer: [String] = []

            func flushBuffer() {
                let paragraph = buffer.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
                if !paragraph.isEmpty {
                    entries.append(paragraph)
                }
                buffer.removeAll()
            }

            for rawLine in lines {
                let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
                if line.isEmpty {
                    flushBuffer()
                    continue
                }

                let isHeader = line.hasPrefix("#")
                let isBullet = line.hasPrefix("- ") || line.hasPrefix("* ") || line.hasPrefix("• ")
                let isNumbered = line.range(of: #"^\d+\."#, options: .regularExpression) != nil

                if isHeader || isBullet || isNumbered {
                    flushBuffer()
                    let cleaned = line
                        .replacingOccurrences(of: #"^#+\s*"#, with: "", options: .regularExpression)
                        .replacingOccurrences(of: #"^[-*•]\s*"#, with: "", options: .regularExpression)
                        .replacingOccurrences(of: #"^\d+\.\s*"#, with: "", options: .regularExpression)
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    if !cleaned.isEmpty { entries.append(cleaned) }
                } else {
                    buffer.append(line)
                }
            }
            flushBuffer()

            if entries.isEmpty {
                entries = trimmed.components(separatedBy: "\n\n").map {
                    $0.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                }.filter { !$0.isEmpty }
            }

            var merged: [String] = []
            for entry in entries {
                if entry.count < 8 && !self.looksLikeReminder(entry), var last = merged.popLast() {
                    last += " " + entry
                    merged.append(last)
                } else {
                    merged.append(entry)
                }
            }

            let limited = Array(merged.prefix(200))
            let sourceLabel = source == .pastedText ? "Pasted text" : (source == .markdownFile ? "Markdown file" : "Text file")
            let drafts = limited.enumerated().compactMap { idx, content -> ImportedThoughtDraft? in
                let cleaned = content.trimmingCharacters(in: .whitespacesAndNewlines)
                guard cleaned.count >= 8 || self.looksLikeReminder(cleaned) else { return nil }
                return ImportedThoughtDraft(
                    id: "\(idx)-\(UUID().uuidString)",
                    content: cleaned,
                    sourceLabel: sourceLabel,
                    detectedDate: self.detectDate(in: cleaned),
                    selected: true,
                    suggestedType: nil,
                    suggestedTags: []
                )
            }

            #if DEBUG
            print("📥 Import parser source=\(source.rawValue) chars=\(trimmed.count) drafts=\(drafts.count)")
            #endif

            return ImportPreviewResult(drafts: drafts, originalSource: source, createdAt: Date())
        }
    }

    private func looksLikeReminder(_ value: String) -> Bool {
        let text = value.lowercased()
        return ["call", "buy", "remember", "tomorrow", "weekend", "appointment"].contains { text.contains($0) }
    }

    private func detectDate(in content: String) -> Date? {
        let lower = content.lowercased()
        let now = Date()
        if lower.contains("today") { return now }
        if lower.contains("yesterday") { return Calendar.current.date(byAdding: .day, value: -1, to: now) }
        if lower.contains("tomorrow") { return Calendar.current.date(byAdding: .day, value: 1, to: now) }
        return nil
    }
}
