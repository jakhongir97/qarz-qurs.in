
import SwiftUI
import UIKit

enum AppTheme: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "theme_system".localized
        case .light: return "theme_light".localized
        case .dark: return "theme_dark".localized
        }
    }

    var subtitle: String {
        switch self {
        case .system: return "theme_system_subtitle".localized
        case .light: return "theme_light_subtitle".localized
        case .dark: return "theme_dark_subtitle".localized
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
    private static let statusGreen = Color(hex: "22C55E")
    private static let statusAmber = Color(hex: "F59E0B")
    private static let statusRed = Color(hex: "DC2626")
    private static let neutral500Base = Color(hex: "737373")
    private static let neutral400Base = Color(hex: "A3A3A3")

    private static func dynamicColor(light: UIColor, dark: UIColor) -> Color {
        Color(
            UIColor { traitCollection in
                traitCollection.userInterfaceStyle == .dark ? dark : light
            }
        )
    }

    // Global foundations
    static let background = dynamicColor(light: .white, dark: .black)
    static let secondaryBackground = dynamicColor(
        light: UIColor(white: 0.97, alpha: 1.0),
        dark: UIColor(white: 0.04, alpha: 1.0)
    )
    static let tertiaryBackground = dynamicColor(
        light: UIColor(white: 0.94, alpha: 1.0),
        dark: UIColor(white: 0.07, alpha: 1.0)
    )
    
    // Text
    static let textPrimary = dynamicColor(light: .black, dark: .white)
    static let textSecondary = dynamicColor(
        light: UIColor.black.withAlphaComponent(0.62),
        dark: UIColor.white.withAlphaComponent(0.72)
    )
    
    // Monochrome primary tint (clean/minimal style)
    static let primary = dynamicColor(light: .black, dark: .white)
    static let accent = primary
    
    // Semantic colors
    static let error = statusRed
    static let success = statusGreen
    static let warning = statusAmber
    static let info = primary
    
    // Theme-adaptive surfaces
    static let surface = dynamicColor(
        light: UIColor.black.withAlphaComponent(0.035),
        dark: UIColor.white.withAlphaComponent(0.055)
    )
    static let surfaceHighlight = dynamicColor(
        light: UIColor.black.withAlphaComponent(0.055),
        dark: UIColor.white.withAlphaComponent(0.095)
    )
    static let muted = textSecondary
    static let cardDark = Color.white.opacity(0.06)
    static let mutedDark = Color.white.opacity(0.78)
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
        colorScheme == .dark ? Color.white.opacity(0.16) : Color.black.opacity(0.10)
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
        colorScheme == .dark ? Color.white.opacity(0.22) : Color.black.opacity(0.14)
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
        let palette = ChatPalette(colorScheme: colorScheme)
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(palette.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(palette.surfaceAlt.opacity(colorScheme == .dark ? 0.44 : 0.58))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .stroke(palette.border, lineWidth: 1)
                    )
            )
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .shadow(
                color: Color.black.opacity(colorScheme == .dark ? 0.28 : 0.06),
                radius: colorScheme == .dark ? 12 : 8,
                x: 0,
                y: 4
            )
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
    func appMinimumHitTarget(_ size: CGFloat = 44) -> some View {
        frame(minWidth: size, minHeight: size)
            .contentShape(Rectangle())
    }

    func appToolbarIconStyle(size: CGFloat = 44, fill: Color? = nil) -> some View {
        modifier(AppToolbarIconModifier(size: size, fill: fill))
    }

    func appToolbarGlassIconStyle(size: CGFloat = 28) -> some View {
        modifier(AppToolbarGlassIconModifier(size: size))
    }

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

private struct AppToolbarIconModifier: ViewModifier {
    let size: CGFloat
    let fill: Color?
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        let icon = content
            .frame(width: size, height: size)
            .contentShape(Circle())

        guard let fill else {
            return AnyView(icon)
        }

        return AnyView(
            icon
                .background(
                    Circle()
                        .fill(fill)
                )
                .clipShape(Circle())
                .overlay(
                    Circle()
                        .stroke(palette.border, lineWidth: 1)
                )
        )
    }
}

private struct AppToolbarGlassIconModifier: ViewModifier {
    let size: CGFloat

    func body(content: Content) -> some View {
        content
            .frame(width: size, height: size)
            .contentShape(Circle())
    }
}
