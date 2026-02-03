
import SwiftUI
import UIKit

enum AppTheme: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    var subtitle: String {
        switch self {
        case .system: return "Match device"
        case .light: return "Always light"
        case .dark: return "Always dark"
        }
    }

    var iconName: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max.fill"
        case .dark: return "moon.fill"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

struct OnboardingColors {
    static let background = Color(UIColor.systemBackground)
    static let card = Color(UIColor.secondarySystemBackground)
    static let cardFocus = Color(UIColor.tertiarySystemBackground)
    static let textPrimary = Color.primary
    static let textSecondary = Color.secondary
    static let textTertiary = Color.secondary.opacity(0.6)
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
    
    // Theme-adaptive surfaces
    static let surface = Color(UIColor.secondarySystemBackground)
    static let surfaceHighlight = Color(UIColor.tertiarySystemBackground)
    static let muted = Color(UIColor.secondaryLabel)
    static let cardDark = Color(UIColor.secondarySystemBackground)
    static let mutedDark = Color(UIColor.secondaryLabel)
    static let backgroundDark = Color(UIColor.systemBackground)
    
    // Zinc Grays
    static let zinc500 = Color(hex: "71717a")
    static let zinc400 = Color(hex: "a1a1aa")
}

extension Color {
    static let zinc500 = AppColors.zinc500
    static let zinc400 = AppColors.zinc400
}
