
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

struct LiquidCardModifier: ViewModifier {
    let accent: Color
    let cornerRadius: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(.ultraThinMaterial)

                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(colorScheme == .dark ? Color.white.opacity(0.03) : Color.white.opacity(0.48))

                    Circle()
                        .fill(accent.opacity(colorScheme == .dark ? 0.23 : 0.17))
                        .frame(width: 180, height: 180)
                        .offset(x: -52, y: -86)
                        .blur(radius: 36)

                    Circle()
                        .fill(Color.white.opacity(colorScheme == .dark ? 0.08 : 0.24))
                        .frame(width: 120, height: 120)
                        .offset(x: 72, y: 64)
                        .blur(radius: 24)

                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .stroke(
                            colorScheme == .dark ? Color.white.opacity(0.14) : Color.white.opacity(0.68),
                            lineWidth: 1
                        )
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

extension View {
    func liquidCardStyle(accent: Color = .accentColor, cornerRadius: CGFloat = 18) -> some View {
        modifier(LiquidCardModifier(accent: accent, cornerRadius: cornerRadius))
    }
}
