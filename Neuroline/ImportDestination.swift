import Foundation

/// Share-sheet import targets (open app → Share → Neuroline).
struct ImportDestination: Identifiable, Equatable {
    let id: String
    let title: String
    let systemImage: String
    let shareSteps: [String]
    let openURL: URL?

    static let builtIn: [ImportDestination] = [
        ImportDestination(
            id: "notes",
            title: "Apple Notes",
            systemImage: "note.text",
            shareSteps: [
                "Open the note you want to bring in.",
                "Tap Share (square with arrow).",
                "Choose Neuroline from the share sheet."
            ],
            openURL: URL(string: "mobilenotes://")
        ),
        ImportDestination(
            id: "safari",
            title: "Safari & links",
            systemImage: "safari",
            shareSteps: [
                "Open a page or highlight text.",
                "Tap Share, then Neuroline."
            ],
            openURL: nil
        ),
        ImportDestination(
            id: "messages",
            title: "Messages & chats",
            systemImage: "message",
            shareSteps: [
                "Long-press a message or select text.",
                "Tap Share, then Neuroline."
            ],
            openURL: nil
        )
    ]

    /// Sources shown on the optional post-questionnaire import step.
    static let onboardingPicker: [ImportDestination] = [
        ImportDestination(
            id: "notes",
            title: "Apple Notes",
            systemImage: "note.text",
            shareSteps: [
                "Open the note you want to bring in.",
                "Tap Share, then choose Neuroline."
            ],
            openURL: URL(string: "mobilenotes://")
        ),
        ImportDestination(
            id: "whatsapp",
            title: "WhatsApp",
            systemImage: "message.fill",
            shareSteps: [
                "Open the chat or message.",
                "Tap Share, then choose Neuroline."
            ],
            openURL: URL(string: "whatsapp://")
        ),
        ImportDestination(
            id: "notion",
            title: "Notion",
            systemImage: "square.grid.2x2",
            shareSteps: [
                "Open the page you want to import.",
                "Tap ••• or Share, then Neuroline."
            ],
            openURL: URL(string: "notion://")
        ),
        ImportDestination(
            id: "dayone",
            title: "Day One",
            systemImage: "book.closed.fill",
            shareSteps: [
                "Open an entry in Day One.",
                "Tap Share, then choose Neuroline."
            ],
            openURL: URL(string: "dayone://")
        ),
        ImportDestination(
            id: "obsidian",
            title: "Obsidian",
            systemImage: "link",
            shareSteps: [
                "Open a note in Obsidian.",
                "Use Share or export, then choose Neuroline."
            ],
            openURL: URL(string: "obsidian://")
        ),
        ImportDestination(
            id: "textfile",
            title: "Text file",
            systemImage: "doc.text",
            shareSteps: [
                "Choose a .txt or .md file from Files.",
                "Neuroline will preview thoughts before saving."
            ],
            openURL: nil
        )
    ]
}
