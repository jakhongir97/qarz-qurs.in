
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
    static let background = AppColors.background
    static let card = AppColors.surface
    static let cardFocus = AppColors.surfaceHighlight
    static let textPrimary = Color.primary
    static let textSecondary = Color(
        UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.62)
                : UIColor.black.withAlphaComponent(0.5)
        }
    )
    static let textTertiary = Color(
        UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.44)
                : UIColor.black.withAlphaComponent(0.34)
        }
    )
    static let error = AppColors.error
}

struct AuthFlowPalette {
    static let background = OnboardingColors.background
    static let backgroundAlt = AppColors.secondaryBackground
    static let card = OnboardingColors.card
    static let cardFocus = OnboardingColors.cardFocus
    static let textPrimary = OnboardingColors.textPrimary
    static let textSecondary = OnboardingColors.textSecondary
    static let textTertiary = OnboardingColors.textTertiary
}

struct AppColors {
    // Keep the shared palette compact (max 7 explicit colors).
    private static let brandBlue = Color(hex: "2C6BFF")
    private static let brandBlueSoft = Color(hex: "5A8CFF")
    private static let statusBlue = Color(hex: "1D7BFF")
    private static let statusRed = Color(hex: "DC2626")
    private static let neutral500Base = Color(hex: "71717A")
    private static let neutral400Base = Color(hex: "A1A1AA")

    // Global dark foundation: black background across the app.
    static let background = Color.black
    static let secondaryBackground = Color.black
    static let tertiaryBackground = Color.black
    
    // Text
    static let textPrimary = Color.white
    static let textSecondary = Color.white.opacity(0.78)
    
    // Blue-tinted brand accent used across tab and controls.
    static let accent = brandBlue
    static let primary = brandBlue
    
    // Semantic colors
    static let error = statusRed
    static let success = statusBlue
    static let warning = brandBlueSoft
    static let info = brandBlueSoft
    
    // Theme-adaptive surfaces
    static let surface = Color.black
    static let surfaceHighlight = Color.black
    static let muted = textSecondary
    static let cardDark = Color.black
    static let mutedDark = textSecondary
    static let backgroundDark = Color.black
    
    // Neutrals
    static let zinc500 = neutral500Base
    static let zinc400 = neutral400Base
}

extension Color {
    static let zinc500 = AppColors.zinc500
    static let zinc400 = AppColors.zinc400
}

struct ChatPalette {
    let colorScheme: ColorScheme

    var background: Color {
        colorScheme == .dark ? AppColors.backgroundDark : AppColors.background
    }

    var backgroundAlt: Color {
        colorScheme == .dark ? AppColors.backgroundDark : AppColors.secondaryBackground
    }

    var surface: Color {
        AppColors.surface
    }

    var surfaceAlt: Color {
        AppColors.surfaceHighlight
    }

    var border: Color {
        Color.white.opacity(colorScheme == .dark ? 0.16 : 0.10)
    }

    var chipFill: Color {
        surfaceAlt
    }

    var chipStroke: Color {
        border
    }

    var composerFill: Color {
        surface
    }

    var composerStroke: Color {
        Color.white.opacity(colorScheme == .dark ? 0.22 : 0.14)
    }

    var textSecondary: Color {
        AppColors.textSecondary
    }

    var backgroundTint: Color {
        Color.clear
    }
}

struct ChatBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        ZStack {
            palette.background
            palette.backgroundTint
        }
        .ignoresSafeArea()
    }
}

struct AuthFlowBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [AuthFlowPalette.background, AuthFlowPalette.backgroundAlt],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            Circle()
                .fill(Color.white.opacity(0.07))
                .frame(width: 280, height: 280)
                .blur(radius: 90)
                .offset(x: 120, y: -220)

            Circle()
                .fill(Color.white.opacity(0.04))
                .frame(width: 240, height: 240)
                .blur(radius: 86)
                .offset(x: -120, y: 300)
        }
        .ignoresSafeArea()
    }
}

struct ChatCardModifier: ViewModifier {
    let cornerRadius: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        return content
            .background(palette.surface)
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(palette.border, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .shadow(
                color: Color.black.opacity(colorScheme == .dark ? 0.35 : 0.08),
                radius: colorScheme == .dark ? 12 : 8,
                x: 0,
                y: 6
            )
    }
}

struct ChatChipModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        return content
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .background(palette.chipFill)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(palette.chipStroke, lineWidth: 1)
            )
    }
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

struct AuthFlowCardModifier: ViewModifier {
    let cornerRadius: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .background(AuthFlowPalette.card)
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(AuthFlowPalette.cardFocus, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .shadow(
                color: Color.black.opacity(colorScheme == .dark ? 0.35 : 0.08),
                radius: colorScheme == .dark ? 12 : 8,
                x: 0,
                y: colorScheme == .dark ? 7 : 4
            )
    }
}

extension View {
    func authFlowCardStyle(cornerRadius: CGFloat = 18) -> some View {
        modifier(AuthFlowCardModifier(cornerRadius: cornerRadius))
    }

    func authFlowBackground() -> some View {
        background(AuthFlowBackground())
    }

    func liquidCardStyle(accent: Color = .accentColor, cornerRadius: CGFloat = 18) -> some View {
        modifier(LiquidCardModifier(accent: accent, cornerRadius: cornerRadius))
    }

    func chatCardStyle(cornerRadius: CGFloat = 18) -> some View {
        modifier(ChatCardModifier(cornerRadius: cornerRadius))
    }

    func chatChipStyle() -> some View {
        modifier(ChatChipModifier())
    }

    func chatBackground() -> some View {
        background(ChatBackground())
    }
}
