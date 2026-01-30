
import SwiftUI

struct OnboardingColors {
    static let background = Color.black
    static let card = Color(hex: "1c1c1e")
    static let cardFocus = Color(hex: "2c2c2e")
    static let textPrimary = Color.white
    static let textSecondary = Color.white.opacity(0.4)
    static let textTertiary = Color.white.opacity(0.3)
    static let error = Color.red
}

struct AppColors {
    // Use system colors for automatic dark/light mode support
    static let background = Color(UIColor.systemBackground)
    static let secondaryBackground = Color(UIColor.secondarySystemBackground)
    static let tertiaryBackground = Color(UIColor.tertiarySystemBackground)
    
    // Text
    static let textPrimary = Color.primary
    static let textSecondary = Color.secondary
    
    // Tint/Accent - Use system tint
    static let accent = Color.accentColor
    static let primary = Color.accentColor
    
    // Semantic colors
    // Semantic colors
    static let error = Color.red
    static let success = Color.green
    static let warning = Color.orange
    
    // New Dark Theme Colors
    static let surface = Color(hex: "1A1A1A")
    static let surfaceHighlight = Color(hex: "2c2c2c")
    static let muted = Color(hex: "666666")
    static let cardDark = Color(hex: "1C1C1E")
    static let mutedDark = Color(hex: "8E8E93")
    static let backgroundDark = Color(hex: "000000")
    
    // Zinc Grays
    static let zinc500 = Color(hex: "71717a")
    static let zinc400 = Color(hex: "a1a1aa")
}

extension Color {
    static let zinc500 = AppColors.zinc500
    static let zinc400 = AppColors.zinc400
}
