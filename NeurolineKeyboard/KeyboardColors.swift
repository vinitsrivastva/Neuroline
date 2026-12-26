import UIKit

enum KeyboardColors {
    static let background = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.11, green: 0.11, blue: 0.12, alpha: 1)
            : UIColor(red: 0.82, green: 0.83, blue: 0.85, alpha: 1)
    }

    static let keyBackground = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.26, green: 0.26, blue: 0.28, alpha: 1)
            : UIColor.white
    }

    static let specialKeyBackground = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.18, green: 0.18, blue: 0.20, alpha: 1)
            : UIColor(red: 0.68, green: 0.70, blue: 0.73, alpha: 1)
    }

    static let keyPressedBackground = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.45, green: 0.45, blue: 0.48, alpha: 1)
            : UIColor(red: 0.68, green: 0.70, blue: 0.73, alpha: 1)
    }

    static let specialKeyPressedBackground = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.26, green: 0.26, blue: 0.28, alpha: 1)
            : UIColor.white
    }

    static let keyText = UIColor { traits in
        traits.userInterfaceStyle == .dark ? .white : .black
    }

    static let primary = UIColor(red: 122/255, green: 91/255, blue: 235/255, alpha: 1)

    static let surfacePanel = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.15, green: 0.14, blue: 0.18, alpha: 1)
            : UIColor(red: 247/255, green: 245/255, blue: 252/255, alpha: 1)
    }

    static let textPrimary = UIColor { traits in
        traits.userInterfaceStyle == .dark ? .white : UIColor(red: 33/255, green: 27/255, blue: 49/255, alpha: 1)
    }

    static let textSecondary = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.7, green: 0.7, blue: 0.75, alpha: 1)
            : UIColor(red: 91/255, green: 81/255, blue: 121/255, alpha: 1)
    }

    static let textMuted = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.5, green: 0.5, blue: 0.55, alpha: 1)
            : UIColor(red: 129/255, green: 119/255, blue: 158/255, alpha: 1)
    }

    static let border = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.25, green: 0.24, blue: 0.28, alpha: 1)
            : UIColor(red: 232/255, green: 228/255, blue: 244/255, alpha: 1)
    }
}
