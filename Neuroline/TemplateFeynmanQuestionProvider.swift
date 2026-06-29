import Foundation

final class TemplateFeynmanQuestionProvider: FeynmanQuestionProvider {
    let providerName = "template-fallback"

    private let pools: [GuidedReflectionCategory: [String]] = [
        .clarify: [
            "What exactly happened?",
            "What part of this stands out most clearly?",
            "What would you tell someone else happened here?"
        ],
        .emotion: [
            "How did that make you feel?",
            "What feeling was strongest for you?",
            "What emotion is sitting underneath this?"
        ],
        .assumption: [
            "What belief is behind this?",
            "What are you assuming must be true here?",
            "What story are you telling yourself about this?"
        ],
        .reframe: [
            "Is there another way to view this?",
            "What might a kind friend notice that you're missing?",
            "If this were less personal, what else could it mean?"
        ],
        .action: [
            "What's the smallest next step?",
            "What could you do in the next 24 hours?",
            "What would make this feel even slightly more manageable?"
        ]
    ]

    func generateQuestions(from input: FeynmanReflectionInput) async throws -> [FeynmanQuestion] {
        let questions = GuidedReflectionCategory.allCases.map { category in
            FeynmanQuestion(
                text: personalize(category: category, input: input),
                category: category
            )
        }
        return FeynmanQuestionValidation.sanitize(questions)
    }

    private func personalize(category: GuidedReflectionCategory, input: FeynmanReflectionInput) -> String {
        let combined = (input.reflectionText + " " + input.memoryText).lowercased()
        var options = pools[category] ?? [category.defaultQuestion]

        switch category {
        case .clarify:
            if combined.contains("argument") || combined.contains("fight") || combined.contains("conflict") {
                options[0] = "What was said, and what was left unsaid?"
            }
        case .emotion:
            if combined.contains("tired") || combined.contains("rest") || combined.contains("energy") {
                options[0] = "What would feeling rested actually change for you?"
            } else if combined.contains("anxious") || combined.contains("worried") || combined.contains("stress") {
                options[0] = "Where do you feel this worry in your body?"
            }
        case .assumption:
            if combined.contains("decision") || combined.contains("choose") || combined.contains("should") {
                options[0] = "What are you afraid might happen if you choose differently?"
            }
        case .reframe:
            if combined.contains("failure") || combined.contains("failed") || combined.contains("mistake") {
                options[0] = "What might this look like as learning instead of failure?"
            }
        case .action:
            if combined.contains("family") || combined.contains("friend") || combined.contains("partner") {
                options[0] = "What's one small way you could reach out this week?"
            } else if combined.contains("start") || combined.contains("begin") {
                options[0] = "What's the tiniest version of starting you could try?"
            }
        }

        return options.first ?? category.defaultQuestion
    }
}
