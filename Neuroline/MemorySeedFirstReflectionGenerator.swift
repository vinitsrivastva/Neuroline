import Foundation

struct MemorySeedFirstReflectionContent: Equatable {
    let patternLabel: String
    let title: String
    let summary: String
    let reflectQuestion: String
    let seedCount: Int
}

enum MemorySeedFirstReflectionGenerator {
    static func generate(from answers: [MemorySeedAnswerRecord]) -> MemorySeedFirstReflectionContent {
        let byQuestion = Dictionary(uniqueKeysWithValues: answers.map { ($0.questionId, $0) })
        let weighing = byQuestion["weighing"]?.optionId ?? "recurring_thought"
        let help = byQuestion["help_first"]?.optionId
        let rhythm = byQuestion["clearest_time"]?.optionId

        var base = profile(for: weighing)
        if let help { base.summary += " " + helpClause(help) }
        if let rhythm { base.summary += " " + rhythmClause(rhythm) }
        return MemorySeedFirstReflectionContent(
            patternLabel: "CONNECTED PATTERN",
            title: base.title,
            summary: base.summary.trimmingCharacters(in: .whitespaces),
            reflectQuestion: base.reflectQuestion,
            seedCount: answers.count
        )
    }

    private struct Profile {
        let title: String
        var summary: String
        let reflectQuestion: String
    }

    private static func profile(for weighingOptionId: String) -> Profile {
        switch weighingOptionId {
        case "blocked_intention":
            return Profile(
                title: "The Starting Line",
                summary: "You want to begin something meaningful, but the first step keeps slipping. There's energy in the intention — and friction right before action.",
                reflectQuestion: "What's the smallest honest step you could take this week?"
            )
        case "emotional_thread":
            return Profile(
                title: "The Unfinished Conversation",
                summary: "A relationship thread is still moving through you — partly understood, partly open. You're carrying more feeling than you've fully named yet.",
                reflectQuestion: "What do you wish you could say, even if only to yourself?"
            )
        case "future_anchor":
            return Profile(
                title: "The Horizon Pull",
                summary: "You're orienting toward where you want to be in six months. The picture isn't fully sharp yet, but the direction is already pulling on your attention.",
                reflectQuestion: "What would six months from now look like if one thing went right?"
            )
        default:
            return Profile(
                title: "The Threshold Feeling",
                summary: "You're sitting at a decision point — something you want to move toward, but keep circling. There's a recurring gap between intention and action, and an awareness of time passing.",
                reflectQuestion: "What would need to be true for you to finally step through?"
            )
        }
    }

    private static func helpClause(_ helpId: String) -> String {
        switch helpId {
        case "capture_habit":
            return "You're looking for a place to catch ideas before they disappear."
        case "pattern_awareness":
            return "You're especially tuned to patterns that keep returning."
        case "reminders":
            return "Follow-through and gentle reminders matter to you right now."
        case "clarity":
            return "Clarity through the noise is what you're reaching for."
        default:
            return ""
        }
    }

    private static func rhythmClause(_ rhythmId: String) -> String {
        switch rhythmId {
        case "morning":
            return "Your clearest moments tend to arrive in the morning."
        case "midday":
            return "Midday pauses are when your mind steadies."
        case "evening":
            return "Evenings are when things finally become legible."
        case "variable":
            return "Your rhythm shifts — and that's part of the pattern too."
        default:
            return ""
        }
    }
}
