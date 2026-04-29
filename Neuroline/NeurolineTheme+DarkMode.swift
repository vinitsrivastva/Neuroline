import SwiftUI

// MARK: - Adaptive Colors Extension

extension NeurolineTheme.Colors {
    // Adaptive colors that work in both light and dark mode
    
    static var adaptiveBackground: Color {
        Color(light: appBackground, dark: Color(red: 18/255, green: 16/255, blue: 28/255))
    }
    
    static var adaptiveSurface: Color {
        Color(light: screenSurface, dark: Color(red: 28/255, green: 25/255, blue: 42/255))
    }
    
    static var adaptiveSurfaceInset: Color {
        Color(light: surfaceInset, dark: Color(red: 35/255, green: 32/255, blue: 52/255))
    }
    
    static var adaptiveSurfacePanel: Color {
        Color(light: surfacePanel, dark: Color(red: 25/255, green: 22/255, blue: 38/255))
    }
    
    static var adaptiveBorderSubtle: Color {
        Color(light: borderSubtle, dark: Color(red: 52/255, green: 48/255, blue: 72/255))
    }
    
    static var adaptiveBorderStrong: Color {
        Color(light: borderStrong, dark: Color(red: 72/255, green: 68/255, blue: 92/255))
    }
    
    static var adaptiveTextPrimary: Color {
        Color(light: textPrimary, dark: Color(red: 242/255, green: 240/255, blue: 248/255))
    }
    
    static var adaptiveTextSecondary: Color {
        Color(light: textSecondary, dark: Color(red: 188/255, green: 185/255, blue: 208/255))
    }
    
    static var adaptiveTextMuted: Color {
        Color(light: textMuted, dark: Color(red: 148/255, green: 145/255, blue: 168/255))
    }
    
    static var adaptiveTextFaint: Color {
        Color(light: textFaint, dark: Color(red: 108/255, green: 105/255, blue: 128/255))
    }
}

// MARK: - Color Helper

extension Color {
    init(light: Color, dark: Color) {
        #if canImport(UIKit)
        self.init(uiColor: UIColor(light: UIColor(light), dark: UIColor(dark)))
        #else
        self = light
        #endif
    }
}

#if canImport(UIKit)
extension UIColor {
    convenience init(light: UIColor, dark: UIColor) {
        self.init { traitCollection in
            switch traitCollection.userInterfaceStyle {
            case .dark:
                return dark
            default:
                return light
            }
        }
    }
}
#endif
