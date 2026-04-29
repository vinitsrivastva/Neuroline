import Foundation

enum LLMJSONExtractor {
    static func extractJSONObject(from text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let withoutFences = removeCodeFences(from: trimmed)
        let normalizedQuotes = normalizeQuotes(in: withoutFences)

        guard let start = normalizedQuotes.firstIndex(of: "{"),
              let end = normalizedQuotes.lastIndex(of: "}"),
              start <= end else {
            return nil
        }

        let candidate = String(normalizedQuotes[start...end])
        let withoutTrailingCommas = removeTrailingCommas(in: candidate)
        let cleaned = withoutTrailingCommas.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? nil : cleaned
    }

    private static func removeCodeFences(from text: String) -> String {
        text
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```swift", with: "")
            .replacingOccurrences(of: "```text", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func normalizeQuotes(in text: String) -> String {
        text
            .replacingOccurrences(of: "“", with: "\"")
            .replacingOccurrences(of: "”", with: "\"")
            .replacingOccurrences(of: "‘", with: "'")
            .replacingOccurrences(of: "’", with: "'")
    }

    private static func removeTrailingCommas(in text: String) -> String {
        text.replacingOccurrences(
            of: ",\\s*([}\\]])",
            with: "$1",
            options: .regularExpression
        )
    }
}
