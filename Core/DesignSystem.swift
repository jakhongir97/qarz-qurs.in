
import SwiftUI
import UIKit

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

enum AppRadius {
    static let small: CGFloat = 16
    static let medium: CGFloat = 22
    static let large: CGFloat = 28
    static let xLarge: CGFloat = 34
}

enum AppSpacing {
    static let xSmall: CGFloat = 6
    static let small: CGFloat = 10
    static let medium: CGFloat = 14
    static let large: CGFloat = 18
    static let xLarge: CGFloat = 24
    static let xxLarge: CGFloat = 32
}

enum AppIconSize {
    static let small: CGFloat = 36
    static let medium: CGFloat = 44
    static let control: CGFloat = 48
    static let large: CGFloat = 64
}

struct AppShadowMetrics {
    let opacity: Double
    let radius: CGFloat
    let x: CGFloat
    let y: CGFloat
}

enum AppSurfaceShadow {
    case none
    case subtle
    case raised
    case modal

    func metrics(for colorScheme: ColorScheme) -> AppShadowMetrics {
        switch self {
        case .none:
            return AppShadowMetrics(opacity: 0, radius: 0, x: 0, y: 0)
        case .subtle:
            return AppShadowMetrics(
                opacity: colorScheme == .dark ? 0 : 0.035,
                radius: colorScheme == .dark ? 16 : 18,
                x: 0,
                y: 7
            )
        case .raised:
            return AppShadowMetrics(
                opacity: colorScheme == .dark ? 0 : 0.055,
                radius: colorScheme == .dark ? 22 : 26,
                x: 0,
                y: 10
            )
        case .modal:
            return AppShadowMetrics(
                opacity: colorScheme == .dark ? 0.22 : 0.11,
                radius: colorScheme == .dark ? 30 : 36,
                x: 0,
                y: 16
            )
        }
    }
}

struct AppStatusPill: View {
    let title: String
    let systemImage: String?
    let tint: Color

    init(_ title: String, systemImage: String? = nil, tint: Color = .secondary) {
        self.title = title
        self.systemImage = systemImage
        self.tint = tint
    }

    var body: some View {
        Label {
            // Localized strings arrive fully cased; re-casing breaks ru/uz grammar.
            Text(title)
        } icon: {
            if let systemImage {
                Image(systemName: systemImage)
            }
        }
        .font(.caption.bold())
        .labelStyle(.titleAndIcon)
        .foregroundStyle(tint)
        .padding(.horizontal, AppSpacing.small)
        .padding(.vertical, AppSpacing.xSmall)
        .background(tint.opacity(0.09))
        .clipShape(Capsule())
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
    // One restrained, system-adaptive palette shared by every feature.
    private static func uiColor(_ hex: Int, alpha: CGFloat = 1) -> UIColor {
        UIColor(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }

    private static func dynamicColor(
        light: UIColor,
        dark: UIColor
    ) -> Color {
        Color(
            UIColor { traitCollection in
                traitCollection.userInterfaceStyle == .dark ? dark : light
            }
        )
    }

    // Soft-tech monochrome foundations. Warm grays separate hierarchy without
    // turning a financial product into a rainbow of competing statuses.
    static var background: Color {
        dynamicColor(light: uiColor(0xF1F0ED), dark: uiColor(0x0D0D0E))
    }

    static var secondaryBackground: Color {
        dynamicColor(light: uiColor(0xEAE9E5), dark: uiColor(0x222224))
    }

    static var tertiaryBackground: Color {
        dynamicColor(light: uiColor(0xDFDED9), dark: uiColor(0x303033))
    }
    
    // Text
    static var textPrimary: Color { .primary }
    static var textSecondary: Color {
        dynamicColor(light: uiColor(0x5F5E5A), dark: uiColor(0xB3B2AE))
    }
    
    // Black and white are the product tint. Color is reserved for genuine
    // validation errors and destructive confirmation.
    static var primary: Color {
        dynamicColor(
            light: .black,
            dark: .white
        )
    }

    static var accent: Color { primary }

    static var switchTint: Color {
        // Dark ON-state must not read as the system OFF gray; use the inverse
        // primary so an enabled switch is unambiguous in both modes.
        dynamicColor(light: .black, dark: uiColor(0xD8D7D3))
    }

    static var onPrimary: Color {
        dynamicColor(
            light: .white,
            dark: .black
        )
    }

    static var primarySoft: Color {
        dynamicColor(
            light: uiColor(0xE5E6E9),
            dark: uiColor(0x252525)
        )
    }
    
    // Semantic colors
    static var error: Color { Color(UIColor.systemRed) }
    static var success: Color { primary }
    static var warning: Color { primary }
    static var info: Color { primary }

    static var successSoft: Color {
        dynamicColor(
            light: uiColor(0xE7E8EB),
            dark: uiColor(0x242424)
        )
    }

    static var warningSoft: Color {
        dynamicColor(
            light: uiColor(0xECEDEF),
            dark: uiColor(0x202020)
        )
    }

    static var errorSoft: Color {
        dynamicColor(
            light: uiColor(0xFCE8E8),
            dark: uiColor(0x351719)
        )
    }

    // Money and entity state colors remain semantic and deliberately limited.
    static var moneyPositive: Color { primary }
    static var moneyNegative: Color { primary }
    static var pairAccent: Color { primary }
    static var groupAccent: Color { info }
    static var expenseAccent: Color { warning }
    static var debtAccent: Color { primary }
    static var bundleAccent: Color { success }
    static var consolidationAccent: Color { info }
    static var positiveStateAccent: Color { success }
    static var attentionAccent: Color { warning }
    static var securityAccent: Color { success }
    
    // System surfaces provide native contrast in light, dark, and high-contrast modes.
    static var surface: Color {
        dynamicColor(light: .white, dark: uiColor(0x171719))
    }

    static var surfaceHighlight: Color {
        dynamicColor(light: uiColor(0xF7F6F3), dark: uiColor(0x222224))
    }

    static var border: Color {
        dynamicColor(light: uiColor(0xDFDED9), dark: uiColor(0x303033))
    }
    static var backgroundTint: Color { .clear }

    static var muted: Color { textSecondary }
    static var cardDark: Color { Color.white.opacity(0.06) }
    static var mutedDark: Color { Color.white.opacity(0.78) }
    static var backgroundDark: Color { .black }
    
    // Neutrals
    static var zinc500: Color { Color(hex: "737373") }
    static var zinc400: Color { Color(hex: "A3A3A3") }

    static func contactAccent(for index: Int) -> Color {
        primary
    }
}

/// The one avatar. Every person or group circle in the app renders through
/// this so initials, fill, and typography cannot drift between features.
struct AppAvatar: View {
    let name: String
    var size: CGFloat = AppIconSize.medium
    @Environment(\.colorScheme) private var colorScheme

    static func initials(from name: String) -> String {
        let parts = name
            .split(separator: " ")
            .prefix(2)
            .compactMap { $0.first.map(String.init) }
        let joined = parts.joined().uppercased()
        return joined.isEmpty ? "•" : joined
    }

    var body: some View {
        Circle()
            .fill(ChatPalette(colorScheme: colorScheme).surfaceAlt)
            .frame(width: size, height: size)
            .overlay(
                Text(Self.initials(from: name))
                    .font(size >= AppIconSize.large ? .title3.weight(.bold) : .subheadline.weight(.bold))
                    .foregroundStyle(.primary)
            )
            .accessibilityHidden(true)
    }
}

/// The one section header: bold title, optional muted subtitle, optional
/// tabular count on the trailing edge.
struct AppSectionHeader: View {
    let title: String
    var subtitle: String? = nil
    var count: Int? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.primary)
                Spacer()
                if let count {
                    Text("\(count)")
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(AppColors.textSecondary)
                }
            }
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(AppColors.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// The one error surface: message plus an in-place Retry. Color stays on the
/// icon only — the message reads in primary ink per the color-for-danger rule.
struct AppErrorBanner: View {
    let message: String
    var onRetry: (() -> Void)? = nil
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            Label {
                Text(message)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(AppColors.error)
            }

            if let onRetry {
                Button("retry".localized, action: onRetry)
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(AppColors.onPrimary)
                    .padding(.horizontal, AppSpacing.medium)
                    .frame(minHeight: 44)
                    .background(AppColors.primary, in: Capsule())
                    .contentShape(Capsule())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AppSpacing.medium)
        .appSurface(cornerRadius: AppRadius.small, shadow: .none,
                    fill: ChatPalette(colorScheme: colorScheme).surfaceAlt)
    }
}

/// Physical punctuation for financial moments. The keypad already clicks;
/// outcomes (money confirmed, action failed) deserve the same acknowledgment.
enum AppHaptics {
    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func error() {
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }

    static func warning() {
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }
}

struct AppSwitchToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Toggle(isOn: configuration.$isOn) {
            configuration.label
        }
        .toggleStyle(.switch)
        .tint(AppColors.switchTint)
    }
}

extension ToggleStyle where Self == AppSwitchToggleStyle {
    static var appSwitch: AppSwitchToggleStyle { .init() }
}

struct AppPrimaryButtonStyle: ButtonStyle {
    let isLoading: Bool
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let usesActiveAppearance = isEnabled || isLoading
        let foreground = usesActiveAppearance ? AppColors.onPrimary : AppColors.textSecondary
        let background = usesActiveAppearance ? AppColors.primary : AppColors.tertiaryBackground
        let shape = RoundedRectangle(cornerRadius: AppRadius.medium, style: .continuous)

        configuration.label
            .foregroundStyle(foreground)
            .tint(foreground)
            .padding(.horizontal, AppSpacing.medium)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 56)
            .background(background, in: shape)
            .contentShape(shape)
            .opacity(configuration.isPressed ? 0.82 : 1)
    }
}

extension ButtonStyle where Self == AppPrimaryButtonStyle {
    static func appPrimary(isLoading: Bool = false) -> Self {
        AppPrimaryButtonStyle(isLoading: isLoading)
    }
}

extension Color {
    static var zinc500: Color { AppColors.zinc500 }
    static var zinc400: Color { AppColors.zinc400 }
}

struct ChatPalette {
    let colorScheme: ColorScheme

    var background: Color {
        AppColors.background
    }

    var backgroundAlt: Color {
        AppColors.secondaryBackground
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
        ChatPalette(colorScheme: colorScheme).background
            .ignoresSafeArea()
    }
}

struct AuthFlowBackground: View {
    var body: some View {
        AuthFlowPalette.background
            .ignoresSafeArea()
    }
}

struct AppSurfaceModifier: ViewModifier {
    let cornerRadius: CGFloat
    let shadow: AppSurfaceShadow
    let fill: Color?
    let border: Color?
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let shadowMetrics = shadow.metrics(for: colorScheme)

        return content
            .background(shape.fill(fill ?? palette.surface))
            .overlay(shape.stroke(border ?? palette.border, lineWidth: 0.75))
            .clipShape(shape)
            .containerShape(shape)
            .shadow(
                color: Color.black.opacity(shadowMetrics.opacity),
                radius: shadowMetrics.radius,
                x: shadowMetrics.x,
                y: shadowMetrics.y
            )
    }
}

struct ChatCardModifier: ViewModifier {
    let cornerRadius: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        return content
            .appSurface(
                cornerRadius: cornerRadius,
                shadow: .raised,
                fill: palette.surface,
                border: palette.border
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
                    .stroke(palette.chipStroke, lineWidth: 0.75)
            )
    }
}

struct LiquidCardModifier: ViewModifier {
    let accent: Color
    let cornerRadius: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        let shadowMetrics = AppSurfaceShadow.raised.metrics(for: colorScheme)
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        content
            .background(shape.fill(palette.surface))
            .overlay(shape.stroke(palette.border, lineWidth: 0.75))
            .clipShape(shape)
            .shadow(
                color: Color.black.opacity(shadowMetrics.opacity),
                radius: shadowMetrics.radius,
                x: shadowMetrics.x,
                y: shadowMetrics.y
            )
    }
}

struct AuthFlowCardModifier: ViewModifier {
    let cornerRadius: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let shadowMetrics = AppSurfaceShadow.raised.metrics(for: colorScheme)

        return content
            .background(AuthFlowPalette.card)
            .overlay(
                shape.stroke(AuthFlowPalette.cardFocus, lineWidth: 0.75)
            )
            .clipShape(shape)
            .shadow(
                color: Color.black.opacity(shadowMetrics.opacity),
                radius: shadowMetrics.radius,
                x: shadowMetrics.x,
                y: shadowMetrics.y
            )
    }
}

extension View {
    func appSurface(
        cornerRadius: CGFloat = AppRadius.medium,
        shadow: AppSurfaceShadow = .subtle,
        fill: Color? = nil,
        border: Color? = nil
    ) -> some View {
        modifier(AppSurfaceModifier(
            cornerRadius: cornerRadius,
            shadow: shadow,
            fill: fill,
            border: border
        ))
    }

    func appMinimumHitTarget(_ size: CGFloat = AppIconSize.control) -> some View {
        frame(minWidth: size, minHeight: size)
            .contentShape(Rectangle())
    }

    func authFlowCardStyle(cornerRadius: CGFloat = AppRadius.medium) -> some View {
        modifier(AuthFlowCardModifier(cornerRadius: cornerRadius))
    }

    func authFlowBackground() -> some View {
        background(AuthFlowBackground())
    }

    func liquidCardStyle(accent: Color = .accentColor, cornerRadius: CGFloat = AppRadius.medium) -> some View {
        modifier(LiquidCardModifier(accent: accent, cornerRadius: cornerRadius))
    }

    func chatCardStyle(cornerRadius: CGFloat = AppRadius.medium) -> some View {
        modifier(ChatCardModifier(cornerRadius: cornerRadius))
    }

    func chatChipStyle() -> some View {
        modifier(ChatChipModifier())
    }

    func chatBackground() -> some View {
        background(ChatBackground())
    }
}
