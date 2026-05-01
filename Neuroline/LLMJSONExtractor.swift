import Foundation

enum LLMJSONExtractor {
    /// Returns the substring of the **first balanced** `{ … }` object, skipping strings/braces inside quotes.
    static func extractJSONObject(from text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let withoutFences = removeCodeFences(from: trimmed)
        let normalizedQuotes = normalizeQuotes(in: withoutFences)

        guard let startBrace = normalizedQuotes.firstIndex(of: "{") else { return nil }
        guard let balancedEnd = endIndexOfBalancedObject(in: normalizedQuotes, openingBraceAt: startBrace) else {
            return nil
        }

        let candidate = String(normalizedQuotes[startBrace...balancedEnd])
        let withoutTrailingCommas = removeTrailingCommas(in: candidate)
        let cleaned = withoutTrailingCommas.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? nil : cleaned
    }

    /// First brace position through matching closing brace; ignores `{}` nested inside quoted strings.
    private static func endIndexOfBalancedObject(in content: String, openingBraceAt start: String.Index) -> String.Index? {
        var idx = content.index(after: start)
        var depth = 1
        var inString = false
        var escaped = false

        while idx < content.endIndex {
            let c = content[idx]
            if inString {
                if escaped {
                    escaped = false
                } else if c == "\\" {
                    escaped = true
                } else if c == "\"" {
                    inString = false
                }
            } else if c == "\"" {
                inString = true
            } else if c == "{" {
                depth += 1
            } else if c == "}" {
                depth -= 1
                if depth == 0 {
                    return idx
                }
            }
            idx = content.index(after: idx)
        }
        return nil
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
