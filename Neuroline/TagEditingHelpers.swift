import Foundation

enum TagEditingHelpers {
    static func normalizeTag(_ tag: String) -> String {
        let normalized = tag
            .lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "^#+", with: "", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: "-", options: .regularExpression)
            .replacingOccurrences(of: "[^a-z0-9-]", with: "", options: .regularExpression)
            .replacingOccurrences(of: "-{2,}", with: "-", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        return normalized
    }

    static func parseTags(_ input: String) -> [String] {
        let splitByComma = input
            .components(separatedBy: ",")
            .flatMap { part in part.split(whereSeparator: { $0.isWhitespace }).map(String.init) }
        var seen = Set<String>()
        var output: [String] = []
        for raw in splitByComma {
            let normalized = normalizeTag(raw)
            guard !normalized.isEmpty, !seen.contains(normalized) else { continue }
            seen.insert(normalized)
            output.append(normalized)
            if output.count >= 5 { break }
        }
        return output
    }

    static func formatTags(_ tags: [String]) -> String {
        tags.map(normalizeTag).filter { !$0.isEmpty }.joined(separator: ", ")
    }
}
