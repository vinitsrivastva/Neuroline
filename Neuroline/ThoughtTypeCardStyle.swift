import SwiftUI

/// Timeline card accents — mirrors ReflectionInsightCard tint + gradient border pattern.
enum ThoughtTypeCardStyle {
    static let ideaAmber = Color(red: 232/255, green: 168/255, blue: 56/255)

    static func accentColor(for type: ThoughtType) -> Color {
        switch type {
        case .thought, .decision:
            return NeurolineMemoryOS.Colors.neuralViolet
        case .reflection:
            return NeurolineMemoryOS.Colors.memoryBlue
        case .idea, .intention:
            return ideaAmber
        case .reminder:
            return NeurolineMemoryOS.Colors.textTertiary.opacity(0.72)
        }
    }

    static func typeTint(for type: ThoughtType) -> Color {
        switch type {
        case .thought, .decision:
            return NeurolineMemoryOS.Colors.neuralViolet.opacity(0.04)
        case .reflection:
            return NeurolineMemoryOS.Colors.memoryBlue.opacity(0.04)
        case .idea, .intention:
            return ideaAmber.opacity(0.05)
        case .reminder:
            return NeurolineMemoryOS.Colors.textTertiary.opacity(0.06)
        }
    }

    static func borderGradient(for type: ThoughtType) -> LinearGradient {
        let accent = accentColor(for: type)
        return LinearGradient(
            colors: [
                accent.opacity(type == .reminder ? 0.22 : 0.30),
                secondaryBorderTone(for: type)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static func shadowColor(for type: ThoughtType) -> Color {
        accentColor(for: type).opacity(type == .reminder ? 0.06 : 0.12)
    }

    private static func secondaryBorderTone(for type: ThoughtType) -> Color {
        switch type {
        case .thought, .decision:
            return NeurolineMemoryOS.Colors.memoryBlue.opacity(0.14)
        case .reflection:
            return NeurolineMemoryOS.Colors.neuralViolet.opacity(0.12)
        case .idea, .intention:
            return NeurolineMemoryOS.Colors.border
        case .reminder:
            return NeurolineMemoryOS.Colors.borderSubtle
        }
    }
}
