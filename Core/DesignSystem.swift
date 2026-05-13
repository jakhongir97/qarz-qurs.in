
import SwiftUI
import UIKit

enum AppTheme: String, CaseIterable, Identifiable {
    case classic
    case colorful
    case pulse

    var id: String { rawValue }

    var title: String {
        switch self {
        case .classic: return "theme_classic".localized
        case .colorful: return "theme_colorful".localized
        case .pulse: return "theme_pulse".localized
        }
    }

    var subtitle: String {
        switch self {
        case .classic: return "theme_classic_subtitle".localized
        case .colorful: return "theme_colorful_subtitle".localized
        case .pulse: return "theme_pulse_subtitle".localized
        }
    }

    var iconName: String {
        switch self {
        case .classic: return "circle.lefthalf.filled"
        case .colorful: return "paintpalette.fill"
        case .pulse: return "diamond.fill"
        }
    }

    var previewSwatches: [Color] {
        switch self {
        case .classic:
            return [.black, .white, Color(hex: "737373")]
        case .colorful:
            return [Color(hex: "0F766E"), Color(hex: "16A34A"), Color(hex: "E11D48")]
        case .pulse:
            return [Color(hex: "3157D6"), Color(hex: "0F8B73"), Color(hex: "C7542F")]
        }
    }
}

enum AppAppearance: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "appearance_system".localized
        case .light: return "appearance_light".localized
        case .dark: return "appearance_dark".localized
        }
    }

    var subtitle: String {
        switch self {
        case .system: return "appearance_system_subtitle".localized
        case .light: return "appearance_light_subtitle".localized
        case .dark: return "appearance_dark_subtitle".localized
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
    // Theme-aware design tokens shared by every feature.
    private static func uiColor(_ hex: Int, alpha: CGFloat = 1) -> UIColor {
        UIColor(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }

    private static func themedColor(
        classicLight: UIColor,
        classicDark: UIColor,
        colorfulLight: UIColor,
        colorfulDark: UIColor,
        pulseLight: UIColor,
        pulseDark: UIColor
    ) -> Color {
        Color(
            UIColor { traitCollection in
                let isDark = traitCollection.userInterfaceStyle == .dark
                switch currentTheme {
                case .classic:
                    return isDark ? classicDark : classicLight
                case .colorful:
                    return isDark ? colorfulDark : colorfulLight
                case .pulse:
                    return isDark ? pulseDark : pulseLight
                }
            }
        )
    }

    private static var currentTheme: AppTheme {
        let rawValue = UserDefaults.standard.string(forKey: AppPreferenceKey.appTheme)
        return AppTheme(rawValue: rawValue ?? AppPreferenceDefaults.appTheme) ?? .classic
    }

    private static var isClassic: Bool {
        currentTheme == .classic
    }

    static var usesFlatSurfaces: Bool {
        currentTheme == .pulse
    }

    // Global foundations
    static var background: Color {
        themedColor(
            classicLight: .white,
            classicDark: .black,
            colorfulLight: uiColor(0xF7FAF8),
            colorfulDark: uiColor(0x050807),
            pulseLight: uiColor(0xF6F7F1),
            pulseDark: uiColor(0x0E1110)
        )
    }

    static var secondaryBackground: Color {
        themedColor(
            classicLight: UIColor(white: 0.97, alpha: 1.0),
            classicDark: UIColor(white: 0.04, alpha: 1.0),
            colorfulLight: uiColor(0xEEF4F1),
            colorfulDark: uiColor(0x0B100F),
            pulseLight: uiColor(0xEEF1EA),
            pulseDark: uiColor(0x151917)
        )
    }

    static var tertiaryBackground: Color {
        themedColor(
            classicLight: UIColor(white: 0.94, alpha: 1.0),
            classicDark: UIColor(white: 0.07, alpha: 1.0),
            colorfulLight: uiColor(0xE5ECE9),
            colorfulDark: uiColor(0x151B19),
            pulseLight: uiColor(0xE3E9DE),
            pulseDark: uiColor(0x1D2420)
        )
    }
    
    // Text
    static var textPrimary: Color {
        themedColor(
            classicLight: .black,
            classicDark: .white,
            colorfulLight: uiColor(0x111827),
            colorfulDark: uiColor(0xF8FAFC),
            pulseLight: uiColor(0x151915),
            pulseDark: uiColor(0xF6F8F2)
        )
    }

    static var textSecondary: Color {
        themedColor(
            classicLight: UIColor.black.withAlphaComponent(0.62),
            classicDark: UIColor.white.withAlphaComponent(0.72),
            colorfulLight: uiColor(0x52635D),
            colorfulDark: uiColor(0xB7C4BF),
            pulseLight: uiColor(0x596157),
            pulseDark: uiColor(0xBBC5B8)
        )
    }
    
    // Product tint
    static var primary: Color {
        themedColor(
            classicLight: .black,
            classicDark: .white,
            colorfulLight: uiColor(0x0F766E),
            colorfulDark: uiColor(0x5EEAD4),
            pulseLight: uiColor(0x3157D6),
            pulseDark: uiColor(0x9BAEFF)
        )
    }

    static var accent: Color { primary }

    static var onPrimary: Color {
        themedColor(
            classicLight: .white,
            classicDark: .black,
            colorfulLight: .white,
            colorfulDark: .black,
            pulseLight: .white,
            pulseDark: .black
        )
    }

    static var primarySoft: Color {
        themedColor(
            classicLight: UIColor.black.withAlphaComponent(0.055),
            classicDark: UIColor.white.withAlphaComponent(0.095),
            colorfulLight: uiColor(0xDDF5EE),
            colorfulDark: uiColor(0x123D38),
            pulseLight: uiColor(0xE4E9FF),
            pulseDark: uiColor(0x1E2948)
        )
    }
    
    // Semantic colors
    static var error: Color {
        themedColor(
            classicLight: uiColor(0xDC2626),
            classicDark: uiColor(0xF87171),
            colorfulLight: uiColor(0xE11D48),
            colorfulDark: uiColor(0xFB7185),
            pulseLight: uiColor(0xC7542F),
            pulseDark: uiColor(0xFF9A7F)
        )
    }

    static var success: Color {
        themedColor(
            classicLight: uiColor(0x22C55E),
            classicDark: uiColor(0x4ADE80),
            colorfulLight: uiColor(0x16A34A),
            colorfulDark: uiColor(0x86EFAC),
            pulseLight: uiColor(0x0F8B73),
            pulseDark: uiColor(0x75D8C0)
        )
    }

    static var warning: Color {
        themedColor(
            classicLight: uiColor(0xF59E0B),
            classicDark: uiColor(0xFBBF24),
            colorfulLight: uiColor(0xD97706),
            colorfulDark: uiColor(0xFCD34D),
            pulseLight: uiColor(0xBE7A17),
            pulseDark: uiColor(0xF0B869)
        )
    }

    static var info: Color {
        themedColor(
            classicLight: .black,
            classicDark: .white,
            colorfulLight: uiColor(0x2563EB),
            colorfulDark: uiColor(0x93C5FD),
            pulseLight: uiColor(0x3B6ACD),
            pulseDark: uiColor(0xA8B8FF)
        )
    }

    static var successSoft: Color {
        themedColor(
            classicLight: UIColor.black.withAlphaComponent(0.055),
            classicDark: UIColor.white.withAlphaComponent(0.095),
            colorfulLight: uiColor(0xDCFCE7),
            colorfulDark: uiColor(0x102A1A),
            pulseLight: uiColor(0xDFF2EC),
            pulseDark: uiColor(0x102A25)
        )
    }

    static var warningSoft: Color {
        themedColor(
            classicLight: UIColor.black.withAlphaComponent(0.055),
            classicDark: UIColor.white.withAlphaComponent(0.095),
            colorfulLight: uiColor(0xFEF3C7),
            colorfulDark: uiColor(0x33240A),
            pulseLight: uiColor(0xF4E7D2),
            pulseDark: uiColor(0x332414)
        )
    }

    static var errorSoft: Color {
        themedColor(
            classicLight: UIColor.black.withAlphaComponent(0.055),
            classicDark: UIColor.white.withAlphaComponent(0.095),
            colorfulLight: uiColor(0xFFE4E6),
            colorfulDark: uiColor(0x3B111B),
            pulseLight: uiColor(0xF1DED8),
            pulseDark: uiColor(0x351B15)
        )
    }

    // Money and content accents keep Classic monochrome while colorful themes feel alive.
    static var moneyPositive: Color { isClassic ? primary : success }
    static var moneyNegative: Color { isClassic ? primary : error }
    static var pairAccent: Color { isClassic ? primary : primary }
    static var groupAccent: Color { isClassic ? primary : info }
    static var expenseAccent: Color { isClassic ? primary : warning }
    static var debtAccent: Color { primary }
    static var bundleAccent: Color { isClassic ? primary : success }
    static var consolidationAccent: Color { isClassic ? primary : info }
    static var positiveStateAccent: Color { isClassic ? primary : success }
    static var attentionAccent: Color { isClassic ? primary : warning }
    static var privacyAccent: Color { isClassic ? primary : warning }
    static var securityAccent: Color { isClassic ? primary : success }
    
    // Theme-adaptive surfaces
    static var surface: Color {
        themedColor(
            classicLight: UIColor.black.withAlphaComponent(0.035),
            classicDark: UIColor.white.withAlphaComponent(0.055),
            colorfulLight: .white,
            colorfulDark: uiColor(0x111816),
            pulseLight: .white,
            pulseDark: uiColor(0x171C19)
        )
    }

    static var surfaceHighlight: Color {
        themedColor(
            classicLight: UIColor.black.withAlphaComponent(0.055),
            classicDark: UIColor.white.withAlphaComponent(0.095),
            colorfulLight: uiColor(0xE8F0ED),
            colorfulDark: uiColor(0x1A2421),
            pulseLight: uiColor(0xEEF1EA),
            pulseDark: uiColor(0x222A25)
        )
    }

    static var border: Color {
        themedColor(
            classicLight: UIColor.black.withAlphaComponent(0.10),
            classicDark: UIColor.white.withAlphaComponent(0.16),
            colorfulLight: uiColor(0xC8D4CF),
            colorfulDark: uiColor(0x2A3834),
            pulseLight: uiColor(0xD2DACF),
            pulseDark: uiColor(0x34423A)
        )
    }

    static var backgroundTint: Color {
        themedColor(
            classicLight: .clear,
            classicDark: .clear,
            colorfulLight: uiColor(0x0F766E, alpha: 0.035),
            colorfulDark: uiColor(0x5EEAD4, alpha: 0.05),
            pulseLight: uiColor(0x3157D6, alpha: 0.02),
            pulseDark: uiColor(0x9BAEFF, alpha: 0.025)
        )
    }

    static var muted: Color { textSecondary }
    static var cardDark: Color { Color.white.opacity(0.06) }
    static var mutedDark: Color { Color.white.opacity(0.78) }
    static var backgroundDark: Color {
        themedColor(
            classicLight: .black,
            classicDark: .black,
            colorfulLight: uiColor(0x050807),
            colorfulDark: uiColor(0x050807),
            pulseLight: uiColor(0x0E1110),
            pulseDark: uiColor(0x0E1110)
        )
    }
    
    // Neutrals
    static var zinc500: Color { Color(hex: "737373") }
    static var zinc400: Color { Color(hex: "A3A3A3") }

    static func contactAccent(for index: Int) -> Color {
        let normalizedIndex = abs(index) % 4
        switch currentTheme {
        case .classic:
            return [primary, zinc500, zinc400, primary][normalizedIndex]
        case .colorful:
            return [primary, success, warning, info][normalizedIndex]
        case .pulse:
            return [primary, success, warning, error][normalizedIndex]
        }
    }
}

extension Color {
    static var zinc500: Color { AppColors.zinc500 }
    static var zinc400: Color { AppColors.zinc400 }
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
        AppColors.border
    }

    var chipFill: Color {
        AppColors.primarySoft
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
        AppColors.backgroundTint
    }
}

struct ChatBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        ZStack {
            if AppColors.usesFlatSurfaces {
                palette.background
            } else {
                LinearGradient(
                    colors: [palette.background, palette.backgroundAlt],
                    startPoint: .top,
                    endPoint: .bottom
                )

                LinearGradient(
                    colors: [palette.backgroundTint, Color.clear],
                    startPoint: .topLeading,
                    endPoint: .center
                )
            }
        }
        .ignoresSafeArea()
    }
}

struct AuthFlowBackground: View {
    var body: some View {
        ZStack {
            if AppColors.usesFlatSurfaces {
                AuthFlowPalette.background
            } else {
                LinearGradient(
                    colors: [
                        AuthFlowPalette.background,
                        AuthFlowPalette.backgroundAlt,
                        AuthFlowPalette.background
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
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
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(palette.surface)
            )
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
                    .overlay {
                        if !AppColors.usesFlatSurfaces {
                            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [
                                            Color.clear,
                                            accent.opacity(colorScheme == .dark ? 0.16 : 0.09)
                                        ],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                        }
                    }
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

    func appToolbarGlassIconStyle(size: CGFloat = 44) -> some View {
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
    @Environment(\.colorScheme) private var colorScheme

    @ViewBuilder
    func body(content: Content) -> some View {
        let base = content
            .frame(width: size, height: size)
            .contentShape(Circle())

        if #available(iOS 26.0, *) {
            base
                .glassEffect(
                    .regular
                        .tint(AppColors.surface.opacity(colorScheme == .dark ? 0.18 : 0.30))
                        .interactive(),
                    in: .circle
                )
                .overlay(
                    Circle()
                        .stroke(AppColors.border.opacity(colorScheme == .dark ? 0.70 : 0.55), lineWidth: 0.8)
                )
                .shadow(
                    color: Color.black.opacity(colorScheme == .dark ? 0.18 : 0.05),
                    radius: 8,
                    x: 0,
                    y: 4
                )
        } else {
            base
                .background(.ultraThinMaterial, in: Circle())
                .overlay(
                    Circle()
                        .stroke(AppColors.border.opacity(colorScheme == .dark ? 0.70 : 0.55), lineWidth: 0.8)
                )
                .shadow(
                    color: Color.black.opacity(colorScheme == .dark ? 0.18 : 0.05),
                    radius: 8,
                    x: 0,
                    y: 4
                )
        }
    }
}
