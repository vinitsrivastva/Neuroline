import SwiftUI

enum NeurolineTheme {
    enum Colors {
        static let appBackground = Color(red: 248 / 255, green: 245 / 255, blue: 252 / 255)
        static let screenSurface = Color.white
        static let surfaceInset = Color(red: 242 / 255, green: 240 / 255, blue: 250 / 255)
        static let surfacePanel = Color(red: 247 / 255, green: 245 / 255, blue: 252 / 255)
        static let borderSubtle = Color(red: 232 / 255, green: 228 / 255, blue: 244 / 255)
        static let borderStrong = Color(red: 206 / 255, green: 200 / 255, blue: 226 / 255)
        static let primary = Color(red: 122 / 255, green: 91 / 255, blue: 235 / 255)
        static let accent = Color(red: 154 / 255, green: 92 / 255, blue: 236 / 255)
        static let accentCyan = Color(red: 89 / 255, green: 210 / 255, blue: 248 / 255)
        static let accentGlow = Color(red: 159 / 255, green: 127 / 255, blue: 255 / 255)
        static let textPrimary = Color(red: 33 / 255, green: 27 / 255, blue: 49 / 255)
        static let textSecondary = Color(red: 91 / 255, green: 81 / 255, blue: 121 / 255)
        static let textMuted = Color(red: 129 / 255, green: 119 / 255, blue: 158 / 255)
        static let textFaint = Color(red: 155 / 255, green: 146 / 255, blue: 182 / 255)
    }

    enum Gradients {
        static let hero = LinearGradient(
            colors: [Colors.primary, Colors.accent, Colors.accentCyan],
            startPoint: .bottomLeading,
            endPoint: .topTrailing
        )

        static let ambient = LinearGradient(
            colors: [Colors.accentGlow.opacity(0.28), Colors.primary.opacity(0.1), .clear],
            startPoint: .top,
            endPoint: .bottom
        )

        static let tintCard = LinearGradient(
            colors: [Colors.primary.opacity(0.08), Colors.accent.opacity(0.08)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    enum Spacing {
        static let horizontal: CGFloat = 24
        static let screenTop: CGFloat = 48
        static let cardPadding: CGFloat = 16
        static let sectionGap: CGFloat = 20
    }

    enum Radius {
        static let xLarge: CGFloat = 20
        static let xxLarge: CGFloat = 24
        static let pill: CGFloat = 999
    }

    enum Shadow {
        static let xs = (color: Colors.primary.opacity(0.08), radius: CGFloat(10), x: CGFloat(0), y: CGFloat(4))
        static let soft = (color: Color.black.opacity(0.06), radius: CGFloat(18), x: CGFloat(0), y: CGFloat(8))
        static let glow = (color: Colors.accentGlow.opacity(0.45), radius: CGFloat(24), x: CGFloat(0), y: CGFloat(0))
    }

    enum Motion {
        static let fast = 0.15
        static let normal = 0.25
        static let slow = 0.4
        static let pager = 0.5
    }
}

extension Font {
    static func neurolineRounded(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        let fontName: String
        switch weight {
        case .bold:
            fontName = "Manrope-Bold"
        case .semibold:
            fontName = "Manrope-SemiBold"
        case .medium:
            fontName = "Manrope-Medium"
        case .heavy, .black:
            fontName = "Manrope-ExtraBold"
        default:
            fontName = "Manrope-Regular"
        }
        return .custom(fontName, size: size)
    }

    static func neurolineAccentItalic(_ size: CGFloat) -> Font {
        .custom("InstrumentSerif-Italic", size: size)
    }
}
