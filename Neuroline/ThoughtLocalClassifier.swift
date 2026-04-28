import Foundation

enum ThoughtLocalClassifier {
    static func classify(content: String) -> (type: ThoughtType, tags: [String]) {
        let normalized = content.lowercased()
        var tags = Set<String>()

        if normalized.contains("call") || normalized.contains("remember") || normalized.contains("remind") {
            tags.insert("reminder")
            return (.reminder, Array(tags))
        }

        if normalized.contains("decide") || normalized.contains("decision") || normalized.contains("choose") {
            tags.insert("decision")
            return (.decision, Array(tags))
        }

        if normalized.contains("tired") || normalized.contains("rest") || normalized.contains("break") || normalized.contains("energy") {
            tags.insert("reflection")
            if normalized.contains("energy") {
                tags.insert("energy")
            }
            if normalized.contains("rest") || normalized.contains("break") {
                tags.insert("rest")
            }
            return (.reflection, Array(tags))
        }

        tags.insert("thought")
        return (.thought, Array(tags))
    }
}
