import SwiftUI

// MARK: - Neuroline Memory OS Design System
// A calm, fluidic design language for a private memory companion

enum NeurolineMemoryOS {
    
    // MARK: - Color Tokens
    
    enum Colors {
        // MARK: Light Mode Base
        private static let lightPearl = Color(red: 250/255, green: 248/255, blue: 253/255)
        private static let lightLavender = Color(red: 245/255, green: 242/255, blue: 252/255)
        private static let lightGlass = Color(red: 255/255, green: 254/255, blue: 255/255)
        private static let lightGraphite = Color(red: 28/255, green: 24/255, blue: 42/255)
        private static let lightMistGray = Color(red: 118/255, green: 110/255, blue: 145/255)
        
        // MARK: Dark Mode Base
        private static let darkGraphite = Color(red: 16/255, green: 14/255, blue: 24/255)
        private static let darkMidnight = Color(red: 24/255, green: 21/255, blue: 36/255)
        private static let darkGlass = Color(red: 32/255, green: 28/255, blue: 46/255)
        private static let darkWarmWhite = Color(red: 245/255, green: 243/255, blue: 250/255)
        private static let darkMist = Color(red: 158/255, green: 152/255, blue: 178/255)
        
        // MARK: Accent Colors (same in both modes)
        static let neuralViolet = Color(red: 122/255, green: 91/255, blue: 235/255)
        static let memoryBlue = Color(red: 89/255, green: 210/255, blue: 248/255)
        static let cognitiveGlow = Color(red: 159/255, green: 127/255, blue: 255/255)
        
        // MARK: Semantic Adaptive Colors
        
        static var canvas: Color {
            Color(light: lightPearl, dark: darkGraphite)
        }
        
        static var surface: Color {
            Color(light: lightGlass, dark: darkMidnight)
        }
        
        static var surfaceElevated: Color {
            Color(light: lightGlass.opacity(0.95), dark: darkGlass)
        }
        
        static var surfaceTinted: Color {
            Color(light: lightLavender, dark: darkMidnight.opacity(0.8))
        }
        
        static var textPrimary: Color {
            Color(light: lightGraphite, dark: darkWarmWhite)
        }
        
        static var textSecondary: Color {
            Color(light: lightMistGray, dark: darkMist)
        }
        
        static var textTertiary: Color {
            Color(light: lightMistGray.opacity(0.7), dark: darkMist.opacity(0.6))
        }
        
        static var border: Color {
            Color(light: Color(red: 228/255, green: 224/255, blue: 240/255),
                  dark: Color(red: 48/255, green: 44/255, blue: 68/255))
        }
        
        static var borderSubtle: Color {
            Color(light: Color(red: 238/255, green: 235/255, blue: 248/255),
                  dark: Color(red: 38/255, green: 35/255, blue: 55/255))
        }
        
        static var memoryNode: Color {
            neuralViolet
        }
        
        static var memoryThread: Color {
            Color(light: Color(red: 215/255, green: 208/255, blue: 235/255),
                  dark: Color(red: 58/255, green: 52/255, blue: 82/255))
        }
        
        static var shadowColor: Color {
            Color(light: Color.black.opacity(0.04),
                  dark: Color.black.opacity(0.2))
        }
    }
    
    // MARK: - Gradients
    
    enum Gradients {
        static var fluidicCanvas: LinearGradient {
            LinearGradient(
                colors: [
                    Colors.canvas,
                    Colors.surfaceTinted.opacity(0.3),
                    Colors.canvas
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        
        static var memoryOrb: LinearGradient {
            LinearGradient(
                colors: [
                    Colors.neuralViolet,
                    Colors.memoryBlue
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        
        static var glassShimmer: LinearGradient {
            LinearGradient(
                colors: [
                    Colors.surfaceElevated.opacity(0.9),
                    Colors.surfaceElevated.opacity(0.7)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }
    
    // MARK: - Typography
    
    enum Typography {
        static func screenTitle() -> Font {
            .custom("Manrope-Bold", size: 28)
        }
        
        static func sectionTitle() -> Font {
            .custom("Manrope-SemiBold", size: 18)
        }
        
        static func cardTitle() -> Font {
            .custom("Manrope-Medium", size: 15)
        }
        
        static func body() -> Font {
            .custom("Manrope-Regular", size: 14)
        }
        
        static func bodyMedium() -> Font {
            .custom("Manrope-Medium", size: 14)
        }
        
        static func caption() -> Font {
            .custom("Manrope-Medium", size: 12)
        }
        
        static func micro() -> Font {
            .custom("Manrope-SemiBold", size: 10)
        }
    }
    
    // MARK: - Spacing
    
    enum Spacing {
        static let xs: CGFloat = 4
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let lg: CGFloat = 16
        static let xl: CGFloat = 24
        static let xxl: CGFloat = 32
        static let xxxl: CGFloat = 48
    }
    
    // MARK: - Radius
    
    enum Radius {
        static let sm: CGFloat = 12
        static let md: CGFloat = 16
        static let lg: CGFloat = 20
        static let xl: CGFloat = 24
        static let pill: CGFloat = 999
    }
    
    // MARK: - Motion
    
    enum Motion {
        static let instant: TimeInterval = 0.0
        static let quick: TimeInterval = 0.2
        static let smooth: TimeInterval = 0.3
        static let fluidic: TimeInterval = 0.45
        
        static var spring: Animation {
            .spring(response: 0.4, dampingFraction: 0.75)
        }
        
        static var springGentle: Animation {
            .spring(response: 0.6, dampingFraction: 0.8)
        }
    }
    
    // MARK: - Elevation
    
    enum Elevation {
        static func card() -> (Color, CGFloat, CGFloat, CGFloat) {
            (Colors.shadowColor, 10, 0, 3)
        }
        
        static func elevated() -> (Color, CGFloat, CGFloat, CGFloat) {
            (Colors.shadowColor, 16, 0, 6)
        }
        
        static func memoryGlow() -> (Color, CGFloat, CGFloat, CGFloat) {
            (Colors.cognitiveGlow.opacity(0.25), 20, 0, 0)
        }
    }
}
