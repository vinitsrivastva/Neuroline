import SwiftUI
import Combine

// MARK: - Appearance Mode

enum AppearanceMode: String, CaseIterable, Identifiable {
    case system = "System"
    case light = "Light"
    case dark = "Dark"
    
    var id: String { rawValue }
    
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
    
    var icon: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max.fill"
        case .dark: return "moon.fill"
        }
    }
}

// MARK: - Appearance Manager

@MainActor
final class AppearanceManager: ObservableObject {
    static let shared = AppearanceManager()
    
    @AppStorage("appearanceMode") private var storedMode: String = AppearanceMode.system.rawValue
    
    @Published var currentMode: AppearanceMode = .system
    
    private init() {
        if let mode = AppearanceMode(rawValue: storedMode) {
            currentMode = mode
        }
    }
    
    func setMode(_ mode: AppearanceMode) {
        currentMode = mode
        storedMode = mode.rawValue
    }
}
