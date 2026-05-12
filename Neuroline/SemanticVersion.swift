import Foundation

struct SemanticVersion: Comparable {
    let components: [Int]

    init?(raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "vV"))
        guard !trimmed.isEmpty else { return nil }
        let split = trimmed.split(separator: ".")
        guard !split.isEmpty else { return nil }
        let parsed = split.compactMap { Int($0) }
        guard parsed.count == split.count else { return nil }
        self.components = parsed
    }

    static func < (lhs: SemanticVersion, rhs: SemanticVersion) -> Bool {
        let maxCount = max(lhs.components.count, rhs.components.count)
        for index in 0..<maxCount {
            let left = index < lhs.components.count ? lhs.components[index] : 0
            let right = index < rhs.components.count ? rhs.components[index] : 0
            if left != right {
                return left < right
            }
        }
        return false
    }
}
