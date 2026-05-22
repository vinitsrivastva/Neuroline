import SwiftUI

struct MemorySeedOption: Identifiable, Equatable {
    let id: String
    let iconSystemName: String
    let iconTint: Color
    let text: String
    let categoryLabel: String
}

struct MemorySeedQuestion: Identifiable, Equatable {
    let id: String
    let title: String
    let subtitle: String
    let options: [MemorySeedOption]
}

enum MemorySeedQuestionnaireDefinition {
    static let questions: [MemorySeedQuestion] = [
        MemorySeedQuestion(
            id: "help_first",
            title: "What do you want Neuroline to help with first?",
            subtitle: "Pick what feels true. This shapes your first memory threads.",
            options: [
                MemorySeedOption(
                    id: "capture_habit",
                    iconSystemName: "tray.full.fill",
                    iconTint: Color(red: 0.45, green: 0.72, blue: 0.98),
                    text: "Catch ideas before they slip away",
                    categoryLabel: "CAPTURE HABIT"
                ),
                MemorySeedOption(
                    id: "pattern_awareness",
                    iconSystemName: "chart.line.uptrend.xyaxis",
                    iconTint: Color(red: 0.62, green: 0.50, blue: 0.96),
                    text: "Notice patterns in what keeps coming back",
                    categoryLabel: "PATTERN AWARENESS"
                ),
                MemorySeedOption(
                    id: "reminders",
                    iconSystemName: "bell.badge.fill",
                    iconTint: Color(red: 0.98, green: 0.72, blue: 0.38),
                    text: "Remember commitments and follow-ups",
                    categoryLabel: "REMINDERS"
                ),
                MemorySeedOption(
                    id: "clarity",
                    iconSystemName: "sparkles",
                    iconTint: Color(red: 0.55, green: 0.88, blue: 0.82),
                    text: "Make sense of a busy mental load",
                    categoryLabel: "CLARITY"
                )
            ]
        ),
        MemorySeedQuestion(
            id: "weighing",
            title: "What's been weighing on you lately?",
            subtitle: "Pick what feels true. Your first reflection uses these.",
            options: [
                MemorySeedOption(
                    id: "recurring_thought",
                    iconSystemName: "arrow.triangle.2.circlepath",
                    iconTint: Color(red: 0.45, green: 0.72, blue: 0.98),
                    text: "A decision I keep going back and forth on",
                    categoryLabel: "RECURRING THOUGHT"
                ),
                MemorySeedOption(
                    id: "blocked_intention",
                    iconSystemName: "bolt.fill",
                    iconTint: Color(red: 0.98, green: 0.78, blue: 0.32),
                    text: "Something I want to start but haven't yet",
                    categoryLabel: "BLOCKED INTENTION"
                ),
                MemorySeedOption(
                    id: "emotional_thread",
                    iconSystemName: "wind",
                    iconTint: Color(red: 0.42, green: 0.58, blue: 0.98),
                    text: "A relationship dynamic I'm still processing",
                    categoryLabel: "EMOTIONAL THREAD"
                ),
                MemorySeedOption(
                    id: "future_anchor",
                    iconSystemName: "mappin.circle.fill",
                    iconTint: Color(red: 0.96, green: 0.42, blue: 0.48),
                    text: "Where I want to be in 6 months",
                    categoryLabel: "FUTURE ANCHOR"
                )
            ]
        ),
        MemorySeedQuestion(
            id: "clearest_time",
            title: "When does your mind feel clearest?",
            subtitle: "We'll time gentle nudges around your rhythm.",
            options: [
                MemorySeedOption(
                    id: "morning",
                    iconSystemName: "sunrise.fill",
                    iconTint: Color(red: 0.98, green: 0.72, blue: 0.38),
                    text: "Early morning, before the day fills up",
                    categoryLabel: "MORNING RHYTHM"
                ),
                MemorySeedOption(
                    id: "midday",
                    iconSystemName: "sun.max.fill",
                    iconTint: Color(red: 0.55, green: 0.88, blue: 0.82),
                    text: "Midday, between tasks and meetings",
                    categoryLabel: "MIDDAY RESET"
                ),
                MemorySeedOption(
                    id: "evening",
                    iconSystemName: "moon.stars.fill",
                    iconTint: Color(red: 0.62, green: 0.50, blue: 0.96),
                    text: "Evening, when things finally slow down",
                    categoryLabel: "EVENING REFLECTION"
                ),
                MemorySeedOption(
                    id: "variable",
                    iconSystemName: "clock.arrow.2.circlepath",
                    iconTint: Color(red: 0.45, green: 0.72, blue: 0.98),
                    text: "It shifts — depends on the week",
                    categoryLabel: "VARIABLE"
                )
            ]
        ),
        MemorySeedQuestion(
            id: "capture_style",
            title: "How do you usually capture thoughts today?",
            subtitle: "No wrong answer — we'll meet you where you are.",
            options: [
                MemorySeedOption(
                    id: "voice",
                    iconSystemName: "mic.fill",
                    iconTint: Color(red: 0.62, green: 0.50, blue: 0.96),
                    text: "Voice notes on my phone",
                    categoryLabel: "VOICE"
                ),
                MemorySeedOption(
                    id: "text",
                    iconSystemName: "note.text",
                    iconTint: Color(red: 0.45, green: 0.72, blue: 0.98),
                    text: "Notes app or quick typed lists",
                    categoryLabel: "TEXT"
                ),
                MemorySeedOption(
                    id: "analog",
                    iconSystemName: "book.closed.fill",
                    iconTint: Color(red: 0.98, green: 0.72, blue: 0.38),
                    text: "Paper, journal, or sticky notes",
                    categoryLabel: "ANALOG"
                ),
                MemorySeedOption(
                    id: "mental",
                    iconSystemName: "brain.head.profile",
                    iconTint: Color(red: 0.55, green: 0.88, blue: 0.82),
                    text: "Mostly in my head — hard to hold onto",
                    categoryLabel: "MENTAL LOAD"
                )
            ]
        ),
        MemorySeedQuestion(
            id: "first_reflection",
            title: "What would make your first reflection feel useful?",
            subtitle: "This guides how Neuroline summarizes your early memories.",
            options: [
                MemorySeedOption(
                    id: "pattern",
                    iconSystemName: "point.3.connected.trianglepath.dotted",
                    iconTint: Color(red: 0.62, green: 0.50, blue: 0.96),
                    text: "Naming a pattern I've been circling",
                    categoryLabel: "PATTERN"
                ),
                MemorySeedOption(
                    id: "question",
                    iconSystemName: "questionmark.circle.fill",
                    iconTint: Color(red: 0.45, green: 0.72, blue: 0.98),
                    text: "A gentle question to sit with",
                    categoryLabel: "QUESTION"
                ),
                MemorySeedOption(
                    id: "connection",
                    iconSystemName: "link",
                    iconTint: Color(red: 0.55, green: 0.88, blue: 0.82),
                    text: "Connecting a few recent thoughts",
                    categoryLabel: "CONNECTION"
                ),
                MemorySeedOption(
                    id: "direction",
                    iconSystemName: "location.north.fill",
                    iconTint: Color(red: 0.98, green: 0.78, blue: 0.32),
                    text: "Clarity on what matters next",
                    categoryLabel: "DIRECTION"
                )
            ]
        )
    ]
}
