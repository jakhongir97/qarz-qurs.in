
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

    /// The one horizontal screen gutter. Every scrollable screen inherits it
    /// through `.appScreenGutter()` so the content column cannot jump width
    /// between Home, a list, a detail and a create sheet.
    static let screenGutter: CGFloat = 20

    /// The one top inset above a screen's first section.
    static let screenTop: CGFloat = 14

    /// The one inner inset of a grouped-rows card — the gap between the card
    /// edge and its row content. Screens used to pick 0/10/14/18 each, so the
    /// same component read at four densities as the user moved between them.
    static let cardInset: CGFloat = 14
}

/// The one motion vocabulary. Adjacent surfaces must move at the same speed,
/// so features pick a named animation instead of inventing a duration.
enum AppMotion {
    /// Presses, chips, and other sub-frame affordances.
    static let quick = Animation.easeOut(duration: 0.12)

    /// The default for state, filter, and stage changes.
    static let standard = Animation.easeInOut(duration: 0.22)

    /// Larger presentational moves (root cross-fade, hero swaps).
    static let emphasized = Animation.easeInOut(duration: 0.32)

    /// The one spring, for anything that should settle rather than stop.
    static let spring = Animation.spring(response: 0.42, dampingFraction: 0.82)
}

enum AppIconSize {
    static let small: CGFloat = 36
    static let medium: CGFloat = 44
    static let control: CGFloat = 48
    static let large: CGFloat = 64
}

/// The width of the window this UI is actually drawn in.
///
/// `UIScreen.main` is deprecated and names *a* screen rather than *this* one:
/// with a second scene attached — an external display, CarPlay, a Stage
/// Manager window — it answers for whichever screen the system calls main,
/// which need not be the one the caller is on. The key window's own width is
/// the number the layout has to fit inside either way. The fallback is the
/// design-reference iPhone width, so a call made before a window exists
/// cannot hand layout a zero.
enum AppLayoutMetrics {
    static var windowWidth: CGFloat {
        let scenes = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }

        let window = scenes
            .first { $0.activationState == .foregroundActive }?
            .windows.first(where: \.isKeyWindow)
            ?? scenes.flatMap(\.windows).first(where: \.isKeyWindow)

        return window?.bounds.width ?? 393
    }
}

/// Card edges. Light mode gets its edge from the shadow, so the stroke stays a
/// whisper; dark mode has no usable shadow, so the hairline carries the edge on
/// its own and needs the full point.
enum AppHairline {
    static func width(for colorScheme: ColorScheme) -> CGFloat {
        colorScheme == .dark ? 1 : 0.75
    }
}

struct AppShadowMetrics {
    let opacity: Double
    let radius: CGFloat
    let x: CGFloat
    let y: CGFloat
}

/// The elevation ramp the app actually uses. A fourth `.modal` step existed here
/// with no call site — sheets get their elevation from the system presentation,
/// not from a shadow we paint — and an unused token in a design system reads as a
/// sanctioned option, so the next author picks a fifth density from four.
enum AppSurfaceShadow {
    case none
    case subtle
    case raised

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
    // Increase Contrast is an explicit request from the user; the muted onboarding
    // inks answer it by tightening their alpha instead of staying fixed.
    static let textSecondary = Color(
        UIColor { traitCollection in
            let wantsHighContrast = traitCollection.accessibilityContrast == .high
            return traitCollection.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(wantsHighContrast ? 0.84 : 0.62)
                : UIColor.black.withAlphaComponent(wantsHighContrast ? 0.72 : 0.5)
        }
    )
    static let textTertiary = Color(
        UIColor { traitCollection in
            let wantsHighContrast = traitCollection.accessibilityContrast == .high
            return traitCollection.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(wantsHighContrast ? 0.68 : 0.44)
                : UIColor.black.withAlphaComponent(wantsHighContrast ? 0.58 : 0.34)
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

    // Increase Contrast is a direct request from the user, so every token that
    // carries hierarchy (ink, hairlines) can answer it with a stronger value.
    private static func dynamicColor(
        light: UIColor,
        dark: UIColor,
        lightHighContrast: UIColor? = nil,
        darkHighContrast: UIColor? = nil
    ) -> Color {
        Color(
            UIColor { traitCollection in
                let wantsHighContrast = traitCollection.accessibilityContrast == .high
                if traitCollection.userInterfaceStyle == .dark {
                    return wantsHighContrast ? (darkHighContrast ?? dark) : dark
                }
                return wantsHighContrast ? (lightHighContrast ?? light) : light
            }
        )
    }

    // Soft-tech monochrome foundations. Warm grays separate hierarchy without
    // turning a financial product into a rainbow of competing statuses. Dark is
    // the same warm paper dimmed — a warm near-black, never OLED neutral.
    static var background: Color {
        Color(backgroundUIColor)
    }

    /// The same value as `background`, kept as a `UIColor` for the one surface that
    /// SwiftUI cannot reach: the `UIWindow` behind the whole hierarchy.
    ///
    /// An interactive pop insets the outgoing screen and rounds its corners, which
    /// reveals the window at the edges for the length of the gesture. The default
    /// window colour is `systemBackground` — pure white — against this palette's
    /// warm #F1F0ED, so the reveal read as a mismatched frame around the screen.
    static let backgroundUIColor = UIColor { traitCollection in
        traitCollection.userInterfaceStyle == .dark
            ? UIColor(red: 0x15 / 255, green: 0x13 / 255, blue: 0x11 / 255, alpha: 1)
            : UIColor(red: 0xF1 / 255, green: 0xF0 / 255, blue: 0xED / 255, alpha: 1)
    }

    static var secondaryBackground: Color {
        dynamicColor(light: uiColor(0xEAE9E5), dark: uiColor(0x1E1B19))
    }

    static var tertiaryBackground: Color {
        dynamicColor(light: uiColor(0xDFDED9), dark: uiColor(0x35322E))
    }

    // Text
    static var textPrimary: Color { .primary }
    static var textSecondary: Color {
        dynamicColor(
            light: uiColor(0x5F5E5A),
            dark: uiColor(0xB3B2AE),
            lightHighContrast: uiColor(0x3A3935),
            darkHighContrast: uiColor(0xDCDBD6)
        )
    }

    // Warm near-black and warm off-white are the product tint. Absolute #000 on
    // the warm 0xF1F0ED page reads clinical beside it, and an absolute #FFF hero
    // glares on OLED at night, so the inverse pair stays inside the same warm
    // family as the surfaces. Color is reserved for genuine validation errors
    // and destructive confirmation.
    static var primary: Color {
        dynamicColor(
            light: uiColor(0x1A1714),
            dark: uiColor(0xF1F0ED)
        )
    }

    static var accent: Color { primary }

    static var switchTint: Color {
        // Dark ON-state must not read as the system OFF gray; use the inverse
        // primary so an enabled switch is unambiguous in both modes.
        dynamicColor(light: uiColor(0x1A1714), dark: uiColor(0xD8D7D3))
    }

    static var onPrimary: Color {
        dynamicColor(
            light: uiColor(0xF7F6F3),
            dark: uiColor(0x151311)
        )
    }

    static var primarySoft: Color {
        dynamicColor(
            light: uiColor(0xE5E6E9),
            dark: uiColor(0x2A2724)
        )
    }

    // Semantic colors. systemRed only clears ~3.1:1 as footnote text on the warm
    // off-white, so light mode uses Apple's deeper accessible red instead.
    static var error: Color {
        dynamicColor(
            light: uiColor(0xD70015),
            dark: uiColor(0xFF6961),
            lightHighContrast: uiColor(0xB3000E),
            darkHighContrast: uiColor(0xFF8A80)
        )
    }
    static var success: Color { primary }
    static var warning: Color { primary }
    static var info: Color { primary }

    static var successSoft: Color {
        dynamicColor(
            light: uiColor(0xE7E8EB),
            dark: uiColor(0x272421)
        )
    }

    static var warningSoft: Color {
        dynamicColor(
            light: uiColor(0xECEDEF),
            dark: uiColor(0x24211E)
        )
    }

    static var errorSoft: Color {
        dynamicColor(
            light: uiColor(0xFCE8E8),
            dark: uiColor(0x3A1A18)
        )
    }

    // Money direction is the one place color earns its keep, but it must never be
    // the SOLE cue — features keep the Incoming/Outgoing label + arrow, and layer
    // this hue plus an explicit +/- sign (AppMoney.signedText) on top. The pair is
    // deliberately teal-vs-amber, not green-vs-red, so it survives deuteranopia and
    // protanopia (they separate on the blue–yellow axis and in lightness, the two
    // channels red/green colorblindness leaves intact). Increase Contrast deepens
    // both, like every other hierarchy-bearing token.
    static var moneyPositive: Color {
        dynamicColor(
            light: uiColor(0x0B7A67),
            dark: uiColor(0x54C9B4),
            lightHighContrast: uiColor(0x055C4D),
            darkHighContrast: uiColor(0x7EDFCE)
        )
    }
    static var moneyNegative: Color {
        dynamicColor(
            light: uiColor(0xA85D00),
            dark: uiColor(0xF2A65A),
            lightHighContrast: uiColor(0x8A4C00),
            darkHighContrast: uiColor(0xF7BE80)
        )
    }
    static var pairAccent: Color { primary }
    static var groupAccent: Color { info }
    static var expenseAccent: Color { warning }
    static var debtAccent: Color { primary }
    static var bundleAccent: Color { success }
    static var consolidationAccent: Color { info }
    static var positiveStateAccent: Color { success }
    static var attentionAccent: Color { warning }
    static var securityAccent: Color { success }
    
    // Surfaces carry elevation in light through shadow; dark has no usable
    // shadow, so the ramp itself has to be readable:
    // background 0x151311 < surface 0x232120 < surfaceHighlight 0x2C2A27,
    // with a visible hairline standing in for the lost shadow cue.
    static var surface: Color {
        dynamicColor(light: .white, dark: uiColor(0x232120))
    }

    static var surfaceHighlight: Color {
        dynamicColor(light: uiColor(0xF7F6F3), dark: uiColor(0x2C2A27))
    }

    /// Inset wells (text fields, OTP capsules) that must read as recessed and
    /// tappable even where the card shadow is invisible.
    static var surfaceInset: Color {
        dynamicColor(light: uiColor(0xF1F0ED), dark: uiColor(0x1B1917))
    }

    /// Avatar wells. `surfaceHighlight` sits only ~ΔL*4 off the card it lands
    /// on, so in dark mode the circle vanished and the initials floated free.
    /// The avatar is the leftmost anchor of every contact row, so it gets a
    /// fill with a real step against both `surface` and `surfaceHighlight`.
    static var avatarFill: Color {
        dynamicColor(
            light: uiColor(0xE4E2DB),
            dark: uiColor(0x3E3A35),
            lightHighContrast: uiColor(0xD5D3CA),
            darkHighContrast: uiColor(0x4C4841)
        )
    }

    static var border: Color {
        dynamicColor(
            light: uiColor(0xDFDED9),
            dark: uiColor(0x3C3936),
            lightHighContrast: uiColor(0x99978F),
            darkHighContrast: uiColor(0x6E6A64)
        )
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
            .fill(AppColors.avatarFill)
            .frame(width: size, height: size)
            .overlay(
                Text(Self.initials(from: name))
                    .font(size >= AppIconSize.large ? .title3.weight(.bold) : .subheadline.weight(.bold))
                    .foregroundStyle(.primary)
                    // The initials are drawn with a Dynamic Type style on top of a
                    // well the caller sizes in raw points, and an `.overlay` is not
                    // clipped by the shape beneath it — so above the default text
                    // size two capitals grew wider than the disc and spilled over
                    // the name in the row beside them. Constrain them to the
                    // circle's inscribed width (≈0.71 × diameter, rounded up a
                    // touch so the default size is unaffected) and let them shrink
                    // into it rather than escape it.
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                    .frame(maxWidth: size * 0.72)
            )
            .accessibilityHidden(true)
    }
}

/// The one section header: bold title, optional muted subtitle, optional
/// tabular count on the trailing edge. `.screen` labels a section boundary in
/// the content column; `.eyebrow` is the same token shrunk for use *inside* a
/// card, so nested headers stop competing with the screen's own hierarchy.
struct AppSectionHeader: View {
    enum Style {
        case screen
        case eyebrow
    }

    let title: String
    var subtitle: String? = nil
    var count: Int? = nil
    var style: Style = .screen

    private var titleFont: Font {
        switch style {
        case .screen: return .title2.weight(.bold)
        case .eyebrow: return .subheadline.weight(.semibold)
        }
    }

    private var titleColor: Color {
        style == .eyebrow ? AppColors.textSecondary : .primary
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(titleFont)
                    .foregroundStyle(titleColor)
                Spacer()
                if let count {
                    Text("\(count)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppColors.textSecondary)
                        // One edit rolls every counted section header (participants,
                        // items, results) when its total changes.
                        .numericMoney(count)
                }
            }
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(style == .eyebrow ? .footnote : .subheadline)
                    .foregroundStyle(AppColors.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// The one list separator. The inset is derived from the row's own leading
/// padding plus its glyph, so the rule underlines the text column instead of
/// landing on a per-screen magic number (52/56/58/62/64/72/78 today).
struct AppRowSeparator: View {
    let leadingInset: CGFloat

    init(leadingInset: CGFloat = AppRowSeparator.textColumnInset()) {
        self.leadingInset = leadingInset
    }

    /// Inset for a row whose text column starts after a leading glyph.
    static func textColumnInset(
        rowPadding: CGFloat = AppSpacing.medium,
        glyphSize: CGFloat = AppIconSize.control,
        gap: CGFloat = AppSpacing.medium
    ) -> CGFloat {
        rowPadding + glyphSize + gap
    }

    var body: some View {
        Divider()
            .padding(.leading, leadingInset)
    }
}

/// The one grouped-rows card. Six screens hand-rolled this container with four
/// different inner insets (0 / 10 / 14 / 18), so the same semantic element read
/// at four densities and two corner sizes as the user moved between them. Rows
/// go in unpadded — the card owns the inset — and `AppRowSeparator` divides
/// them. Pass `inset: 0` only for rows that must bleed to the card edge (a
/// full-width swipe target), and pad those rows themselves.
struct AppListCard<Content: View>: View {
    private let inset: CGFloat
    private let cornerRadius: CGFloat
    private let content: Content

    init(
        inset: CGFloat = AppSpacing.cardInset,
        cornerRadius: CGFloat = AppRadius.medium,
        @ViewBuilder content: () -> Content
    ) {
        self.inset = inset
        self.cornerRadius = cornerRadius
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(inset)
        .chatCardStyle(cornerRadius: cornerRadius)
    }
}

/// The one layout for a row that carries text on its leading edge and money —
/// with or without an action on it — on its trailing edge. Side by side while
/// the type is at a normal size; stacked, money and action below the text at
/// full width and leading aligned, as soon as the reader is at an accessibility
/// size.
///
/// A fixed `HStack` cannot serve both. One money figure plus a 44pt capsule
/// needs very nearly the whole width at accessibility sizes, so the trailing
/// column wins the width fight and leaves the text column a few characters:
/// titles stop wrapping between words and start breaking inside them ("Activ" /
/// "e"), and subtitles truncate to "Qarz · To'l…". Shrinking the type back down
/// would undo the setting the reader just changed, so the text column is handed
/// real width instead — which is only possible if the money moves off its line.
///
/// `AnyLayout` rather than an `if`: the same subtree keeps its identity across
/// the switch, so changing text size while the row is on screen re-lays it out
/// instead of tearing it down and building a second one.
///
/// The row owns the width fight, so a caller must not re-fight it:
/// - `leading` is already given the remaining width. Do not append a `Spacer()`
///   and do not set `layoutPriority` on it.
/// - `trailing` is handed the `HorizontalAlignment` its own column has to use —
///   `.trailing` side by side, `.leading` once stacked. Pass it straight into
///   `VStack(alignment:)` rather than hard-coding an edge.
/// - `accessory` is for a fixed decorative glyph only, typically a disclosure
///   chevron; it rides the trailing edge in both arrangements. Anything tappable
///   belongs in `trailing`, which is what gets the full width when stacked.
struct AppAdaptiveMoneyRow<Leading: View, Trailing: View, Accessory: View>: View {
    private let verticalAlignment: VerticalAlignment
    private let spacing: CGFloat
    private let leading: Leading
    private let trailing: (HorizontalAlignment) -> Trailing
    private let accessory: Accessory

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// - Parameter verticalAlignment: How the two columns line up while they are
    ///   side by side. Ignored once stacked, where there is only one column.
    init(
        verticalAlignment: VerticalAlignment = .top,
        spacing: CGFloat = AppSpacing.medium,
        @ViewBuilder leading: () -> Leading,
        @ViewBuilder trailing: @escaping (HorizontalAlignment) -> Trailing,
        @ViewBuilder accessory: () -> Accessory
    ) {
        self.verticalAlignment = verticalAlignment
        self.spacing = spacing
        self.leading = leading()
        self.trailing = trailing
        self.accessory = accessory()
    }

    /// The one switch. Same threshold Home's balance row already turns on, so the
    /// two ledgers change shape at the same step rather than one screen ahead of
    /// the other.
    private var isStacked: Bool {
        dynamicTypeSize.isAccessibilitySize
    }

    var body: some View {
        let layout = isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: spacing))
            : AnyLayout(HStackLayout(alignment: verticalAlignment, spacing: spacing))

        layout {
            leading
                // Stands in for the `Spacer()` a hand-rolled row would put here:
                // it claims the remaining width side by side and the whole width
                // stacked, without pushing the two columns apart vertically the
                // way a real Spacer inside a VStack would.
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(alignment: verticalAlignment, spacing: spacing) {
                trailing(isStacked ? .leading : .trailing)
                    .frame(
                        maxWidth: isStacked ? .infinity : nil,
                        alignment: isStacked ? .leading : .trailing
                    )

                accessory
            }
            // Money is measured before the text beside it: a figure that loses
            // the width fight clips or scales past legibility, where a sentence
            // only wraps. Moot once stacked — both columns get the full width.
            .layoutPriority(isStacked ? 0 : 1)
        }
    }
}

extension AppAdaptiveMoneyRow where Accessory == EmptyView {
    /// The common case: a row that does not end in a disclosure chevron.
    init(
        verticalAlignment: VerticalAlignment = .top,
        spacing: CGFloat = AppSpacing.medium,
        @ViewBuilder leading: () -> Leading,
        @ViewBuilder trailing: @escaping (HorizontalAlignment) -> Trailing
    ) {
        self.init(
            verticalAlignment: verticalAlignment,
            spacing: spacing,
            leading: leading,
            trailing: trailing,
            accessory: { EmptyView() }
        )
    }
}

/// The one empty state: a tinted circle carrying the glyph, a title, an
/// optional explanation and an optional single call to action. Solid tiles are
/// reserved for actionable feature icons, never for "nothing here yet".
struct AppEmptyState: View {
    let systemImage: String
    let title: String
    var subtitle: String? = nil
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: AppSpacing.small) {
            ZStack {
                Circle()
                    .fill(ChatPalette(colorScheme: colorScheme).surfaceAlt)
                    .frame(width: AppIconSize.large, height: AppIconSize.large)
                Image(systemName: systemImage)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.primary)
            }
            .accessibilityHidden(true)

            Text(title)
                .font(.headline.weight(.bold))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(AppColors.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 320)
            }

            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppColors.primary)
                    .appMinimumHitTarget()
                    .padding(.top, AppSpacing.xSmall)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, AppSpacing.large)
        .padding(.vertical, AppSpacing.xxLarge)
    }
}

/// The read-tier banner (spec §2.2): one line above content wherever a
/// phone-only session browses surfaces it can read but not act on. This is what
/// replaced the three full-screen verify walls (Home contacts, the Chats tab,
/// the Pay sheet) — content renders underneath, and this single component owns
/// the "when does the verify nudge show" rule so 29 gate sites cannot drift.
///
/// Renders ONLY for `.required`. `.unknown` (cold launch, `/me` not landed)
/// deliberately shows nothing: flashing a verify nudge at every verified user
/// on every launch teaches them to ignore it. `.accountRestricted` never
/// reaches here — restricted surfaces keep their full wall, with no Verify
/// action, because completing MyID lifts nothing for a suspended account.
struct IdentityReadOnlyBanner: View {
    let state: IdentityAccessState
    let onVerify: () -> Void

    var body: some View {
        if state == .required {
            HStack(spacing: AppSpacing.small) {
                Image(systemName: "person.badge.shield.checkmark")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppColors.primary)
                    .accessibilityHidden(true)

                Text("identity_readonly_banner".localized)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Button("verify".localized, action: onVerify)
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(AppColors.primary)
                    .appMinimumHitTarget()
            }
            .padding(.horizontal, AppSpacing.medium)
            .padding(.vertical, AppSpacing.small)
            .appSurface(
                cornerRadius: AppRadius.medium,
                shadow: .none,
                fill: AppColors.primary.opacity(0.08)
            )
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("identity_readonly_banner")
        }
    }
}

/// "Offlayn — oxirgi holat": what is on screen was read from disk, not from the
/// server, and it says so with the moment it was captured (spec §7).
///
/// Deliberately NOT `AppErrorBanner`: being offline is a state, not a failure,
/// so it wears neutral chrome rather than error tinting, carries no Retry
/// (there is nothing to retry until the network returns) and does not inherit
/// the 403/429 recovery grammar. It also does not re-announce itself on every
/// scroll-in the way the error banner does.
struct OfflineSnapshotBanner: View {
    let capturedAt: Date

    private var timestampText: String {
        // The receipt format — date, time and zone — because "how old is this"
        // is the entire question this banner exists to answer.
        String(format: "offline_snapshot_banner".localized, AppDateFormat.receipt(capturedAt))
    }

    var body: some View {
        HStack(spacing: AppSpacing.small) {
            Image(systemName: "wifi.slash")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(AppColors.textSecondary)
                .accessibilityHidden(true)

            Text(timestampText)
                .font(.footnote.weight(.medium))
                .foregroundStyle(AppColors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, AppSpacing.medium)
        .padding(.vertical, AppSpacing.small)
        .appSurface(cornerRadius: AppRadius.medium, shadow: .none)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("offline_snapshot_banner")
    }
}

/// The one error surface: message plus an in-place Retry. The container itself
/// carries the error identity — a neutral card stacked under neutral rows scans
/// as one more row. The message still reads in primary ink per the
/// color-for-danger rule; the soft wash and tinted edge do the signalling.
/// The recovery affordance is not a free choice per screen: pass `serverError` and
/// the banner obeys the backend contract's status policy for it.
struct AppErrorBanner: View {
    let message: String
    var onRetry: (() -> Void)? = nil
    /// The typed failure behind the sentence, when the caller has it. Contract §1
    /// makes the recovery affordance a function of the HTTP status, not of the
    /// screen: a 403 must show NO Retry (the answer will not change however many
    /// times it is asked), a 404 sends the caller to a refresh instead, and a 429
    /// counts the server's own window down. Callers holding only a sentence leave
    /// this nil and keep the plain Retry they have always had.
    var serverError: APIErrorPayload? = nil
    @Environment(\.colorScheme) private var colorScheme

    private var recovery: APIErrorRecovery {
        serverError?.recovery ?? .retry
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            Label {
                // Red is the icon's job. A two-line red paragraph shouts and
                // reads worse than near-black body copy at the same size.
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.subheadline)
                    .foregroundStyle(AppColors.error)
            }

            if let onRetry {
                if let retryAvailableAt = serverError?.retryAvailableAt {
                    // The wait is the server's, not ours: it ticks down from
                    // `retry_after` and hands the button back at zero. Tapping
                    // through the window would only earn another 429.
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        let remaining = Self.secondsRemaining(until: retryAvailableAt, at: context.date)
                        if remaining > 0 {
                            Text(String(format: "error_retry_in_seconds".localized, remaining))
                                .font(.footnote.weight(.bold))
                                .foregroundStyle(AppColors.textSecondary)
                                .monospacedDigit()
                                // Matches the auth resend timer: seconds roll
                                // downward rather than snapping.
                                .contentTransition(.numericText(countsDown: true))
                                .animation(AppMotion.standard, value: remaining)
                                .frame(minHeight: 44)
                        } else {
                            retryButton(onRetry)
                        }
                    }
                } else if recovery.allowsRetry {
                    retryButton(onRetry)
                }
            }

            // The one string that lets support find this exact request in the
            // backend logs, which are keyed on it. Selectable because the point
            // is to be quoted, and small because it is for the rare conversation
            // rather than the common failure.
            if let correlationID = serverError?.correlationID {
                Text(correlationID)
                    .font(.caption2.monospaced())
                    .foregroundStyle(AppColors.textSecondary)
                    .textSelection(.enabled)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .accessibilityLabel("error_reference_label".localized)
                    .accessibilityValue(correlationID)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AppSpacing.medium)
        .appSurface(
            cornerRadius: AppRadius.small,
            shadow: .none,
            fill: AppColors.errorSoft,
            border: AppColors.error.opacity(colorScheme == .dark ? 0.42 : 0.26)
        )
        // A banner that appears mid-scroll changes no focus, so without this a
        // failed Save is completely silent: the button reads as dead and gets
        // tapped again. Announcing from the one error surface covers every screen
        // that uses it at once. `AppAccessibility.announce` no-ops when VoiceOver
        // is off, so this costs nothing for everyone else.
        //
        // The review-prompt note rides the same choke point for the same reason:
        // this is the one surface every failure crosses, so "an error banner is
        // on screen" is knowable app-wide from here alone.
        .onAppear {
            AppAccessibility.announce(message)
            ReviewPromptCoordinator.shared.noteErrorBanner()
        }
        .onChange(of: message) { newMessage in
            AppAccessibility.announce(newMessage)
            ReviewPromptCoordinator.shared.noteErrorBanner()
        }
    }

    private func retryButton(_ action: @escaping () -> Void) -> some View {
        Button("retry".localized, action: action)
            .font(.footnote.weight(.bold))
            .foregroundStyle(AppColors.onPrimary)
            .appControlLabelGeometry(minHeight: 44)
            .background(AppColors.primary, in: Capsule())
            .contentShape(Capsule())
    }

    private static func secondsRemaining(until deadline: Date, at date: Date) -> Int {
        max(0, Int(deadline.timeIntervalSince(date).rounded(.up)))
    }
}

extension AppErrorBanner {
    /// Convenience for the common call site: the screen has the caught `Error` and
    /// the sentence it already resolved from it, and wants the contract's recovery
    /// grammar without unwrapping `APIError` itself.
    init(message: String, error: Error?, onRetry: (() -> Void)? = nil) {
        self.init(message: message, onRetry: onRetry, serverError: error.flatMap(APIErrorPayload.from))
    }
}

extension APIErrorPayload {
    /// The payload behind a caught error, or nil when the failure never reached a
    /// server that could classify it — a transport drop, a decode failure or a
    /// cancellation has no HTTP status, so it keeps the default `.retry` grammar.
    ///
    /// It lives beside the banner because the banner is what the answer is for: a
    /// viewmodel that stores only `ErrorMessageResolver.readableMessage(for:)` has
    /// already thrown away the one thing contract §1 keys the recovery affordance
    /// off, and this is the single line that keeps it.
    static func from(_ error: Error) -> APIErrorPayload? {
        guard let apiError = error as? APIError,
              case .serverError(let payload) = apiError else { return nil }
        return payload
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

/// The one VoiceOver announcement channel. Screens that mutate or fail without a
/// focus change — an OTP that submits on its sixth digit, a Home total that
/// refreshes in place — otherwise leave a VoiceOver user in silence. Mirrors the
/// pattern proven in Auth's error text, hoisted to Core so Auth/Home and any other
/// feature speak the same way.
enum AppAccessibility {
    static func announce(_ message: String) {
        guard UIAccessibility.isVoiceOverRunning else { return }
        let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        UIAccessibility.post(notification: .announcement, argument: trimmed)
    }
}

/// Money direction as a redundant, colorblind-safe cue. Color (AppColors.moneyPositive
/// /moneyNegative) and an explicit leading + / - sign are LAYERED on top of the
/// feature's existing Incoming/Outgoing label and arrow glyph — never the only
/// signal. A colorblind user rated the no-color design 4 stars, so this must add
/// to it, not replace it.
enum AppMoney {
    /// The amount formatted with an explicit leading sign: `+` when the money is
    /// incoming (it grows what you're owed / your balance), `-` when it's outgoing.
    /// The magnitude is rendered through the one currency formatter, so grouping,
    /// zero-decimal handling and the "soʻm" label all stay consistent.
    static func signedText(minor: Int, currency: String = "UZS", incoming: Bool) -> String {
        let magnitude = MoneyCodec.currencyString(fromMinorUnits: Swift.abs(minor), code: currency)
        return incoming ? "+\(magnitude)" : "-\(magnitude)"
    }

    /// The hue that matches `signedText`'s sign, for tinting the same figure.
    static func directionColor(incoming: Bool) -> Color {
        incoming ? AppColors.moneyPositive : AppColors.moneyNegative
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let usesActiveAppearance = isEnabled || isLoading
        let foreground = usesActiveAppearance ? AppColors.onPrimary : AppColors.textSecondary
        let background = usesActiveAppearance ? AppColors.primary : AppColors.tertiaryBackground
        let shape = RoundedRectangle(cornerRadius: AppRadius.medium, style: .continuous)

        configuration.label
            .foregroundStyle(foreground)
            .tint(foreground)
            .appControlLabelGeometry(minHeight: 56)
            .frame(maxWidth: .infinity)
            .background(background, in: shape)
            .contentShape(shape)
            .appPressFeedback(isPressed: configuration.isPressed, reduceMotion: reduceMotion)
    }
}

extension ButtonStyle where Self == AppPrimaryButtonStyle {
    static func appPrimary(isLoading: Bool = false) -> Self {
        AppPrimaryButtonStyle(isLoading: isLoading)
    }
}

// `AppPressButtonStyle` / `.appPress` — a ButtonStyle whose whole body was the
// `appPressFeedback` modifier below — was declared here and never used by any
// screen, the DEBUG state catalog or the tests: the buttons that want this
// response reach for `appPressFeedback` directly from inside their own style
// (AppPrimaryButtonStyle, ContactsViewSections).
// The wrapper is gone; the modifier it wrapped is live and stays.

extension View {
    /// Geometry for any control whose label can wrap — which, in this app, is
    /// every control: Uzbek and Russian labels run 1.5–2x their English length,
    /// so "Cancel request" ships as "Soʻrovni bekor qilish" and wraps to three
    /// lines at an accessibility text size.
    ///
    /// The bug this exists to stop is `.padding(.horizontal, …)` plus
    /// `.frame(minHeight: …)` and nothing else. That pair looks correct while
    /// the label is one line and fails the moment it wraps: `minHeight` is only
    /// a floor, so the control grows to exactly the text's height and the
    /// glyphs sit flush against the top and bottom of the capsule, while the
    /// wrapped lines stay leading-aligned inside a centred shape and read as a
    /// ragged block.
    ///
    /// So: centre the lines, let the label report its true wrapped height, and
    /// pad vertically as well as horizontally. `minHeight` stays as the 44pt
    /// tap-target floor for the single-line case it was always meant for.
    func appControlLabelGeometry(
        minHeight: CGFloat,
        horizontalPadding: CGFloat = AppSpacing.medium,
        verticalPadding: CGFloat = AppSpacing.small
    ) -> some View {
        multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, verticalPadding)
            .frame(minHeight: minHeight)
    }

    /// The one press response: a 0.985 settle plus a small dim, animated with
    /// `AppMotion.quick` so press and release do not snap between two frames.
    /// Reduce Motion keeps the dim and drops the scale.
    func appPressFeedback(isPressed: Bool, reduceMotion: Bool) -> some View {
        scaleEffect(reduceMotion || !isPressed ? 1 : 0.985)
            .opacity(isPressed ? 0.86 : 1)
            .animation(reduceMotion ? nil : AppMotion.quick, value: isPressed)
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

    var surfaceInset: Color {
        AppColors.surfaceInset
    }

    var border: Color {
        AppColors.border
    }

    // `chipFill` / `chipStroke` were read by exactly one thing, the unused
    // `ChatChipModifier`, and went with it. A palette accessor with no consumer
    // is a suggestion to hand-roll a chip that does not match any shipping one.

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
            .overlay(shape.stroke(border ?? palette.border, lineWidth: AppHairline.width(for: colorScheme)))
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

// `ChatChipModifier` / `.chatChipStyle()` and `LiquidCardModifier` /
// `.liquidCardStyle()` used to live here with no call site anywhere in the app,
// the DEBUG state catalog or the tests. Both duplicated a surface the app does
// use — `chatCardStyle` for the card, `AppStatusPill` and the feature-local
// capsules for the chip — so they were removed rather than left advertising a
// third way to draw the same two things.

struct AuthFlowCardModifier: ViewModifier {
    let cornerRadius: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let shadowMetrics = AppSurfaceShadow.raised.metrics(for: colorScheme)

        return content
            .background(AuthFlowPalette.card)
            .overlay(
                shape.stroke(AuthFlowPalette.cardFocus, lineWidth: AppHairline.width(for: colorScheme))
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

    /// The one screen scaffold inset. Use this instead of a per-screen
    /// `.padding(.horizontal, 16/18/20/24)` so the content column keeps the
    /// same width from Home through a list, a detail and a create sheet.
    func appScreenGutter(top: Bool = false) -> some View {
        padding(.horizontal, AppSpacing.screenGutter)
            .padding(.top, top ? AppSpacing.screenTop : 0)
    }

    func authFlowCardStyle(cornerRadius: CGFloat = AppRadius.medium) -> some View {
        modifier(AuthFlowCardModifier(cornerRadius: cornerRadius))
    }

    func authFlowBackground() -> some View {
        background(AuthFlowBackground())
    }

    func chatCardStyle(cornerRadius: CGFloat = AppRadius.medium) -> some View {
        modifier(ChatCardModifier(cornerRadius: cornerRadius))
    }

    func chatBackground() -> some View {
        background(ChatBackground())
    }
}

// MARK: - Apple-native primitives (2026-07-25 adaptation)
// A small leverage layer: each modifier/view below propagates a native pattern the
// app proved once and never spread — a rolling money figure, a selection tick, a
// detented sheet, floating Liquid Glass chrome, a morphing checkmark, and one
// long-press vocabulary. All gate their newer-OS refinements and honour Reduce
// Motion, and all keep the restrained warm-monochrome aesthetic.

extension AppHaptics {
    /// A discrete selection tick for in-place choices — segmented pickers, filter
    /// bars, participant/target rows, toggles. Kept distinct from the three
    /// notification outcomes so a routine selection never borrows a success buzz.
    static func selection() {
        UISelectionFeedbackGenerator().selectionChanged()
    }

    /// A light physical tap for momentary affordances (a swipe crossing its action
    /// threshold, a menu reveal, a sheet commit).
    static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }
}

private struct NumericMoneyModifier<Key: Equatable>: ViewModifier {
    let key: Key
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .monospacedDigit()
            .contentTransition(.numericText())
            .animation(reduceMotion ? nil : AppMotion.standard, value: key)
    }
}

private struct AppSheetChromeModifier: ViewModifier {
    let detents: Set<PresentationDetent>
    let showsDrag: Bool

    func body(content: Content) -> some View {
        let base = content
            .presentationDetents(detents)
            .presentationDragIndicator(showsDrag ? .visible : .hidden)

        if #available(iOS 16.4, *) {
            base
                .presentationBackground(AppColors.background)
                .presentationCornerRadius(AppRadius.xLarge)
                .presentationContentInteraction(.scrolls)
        } else {
            base
        }
    }
}

/// The one selection mark: an empty circle that fills into a checkmark, morphing
/// with a symbol-replace transition on iOS 17+. Unifies the three hand-rolled
/// radios/checks and doubles as the settle-confirmed glyph — the app's signature
/// satisfying moment.
struct AppSelectionGlyph: View {
    let isSelected: Bool
    var tint: Color = AppColors.primary
    /// The mark has to grow with the row it sits beside; a frozen point size left
    /// a 22pt circle next to AX-sized labels.
    @ScaledMetric private var scaledSize: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(isSelected: Bool, size: CGFloat = 22, tint: Color = AppColors.primary) {
        self.isSelected = isSelected
        self.tint = tint
        self._scaledSize = ScaledMetric(wrappedValue: size, relativeTo: .body)
    }

    var body: some View {
        let symbol = isSelected ? "checkmark.circle.fill" : "circle"
        Group {
            if #available(iOS 17, *), !reduceMotion {
                Image(systemName: symbol)
                    .contentTransition(.symbolEffect(.replace))
            } else {
                Image(systemName: symbol)
            }
        }
        .font(.system(size: scaledSize))
        .symbolRenderingMode(.hierarchical)
        .foregroundStyle(isSelected ? tint : AppColors.textSecondary)
        .animation(reduceMotion ? nil : AppMotion.quick, value: isSelected)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

/// One-shot SF Symbol bounce, gated to iOS 17+ AND suppressed under Reduce Motion.
/// Bounces originate here so a per-file helper can't quietly ship an ungated one.
private struct AppSymbolBounceModifier<Value: Equatable>: ViewModifier {
    let value: Value
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if #available(iOS 17, *), !reduceMotion {
            content.symbolEffect(.bounce, options: .nonRepeating, value: value)
        } else {
            content
        }
    }
}

extension View {
    /// The app's one bounce: iOS 17+ only, and silent under Reduce Motion.
    func appSymbolBounce<Value: Equatable>(_ value: Value) -> some View {
        modifier(AppSymbolBounceModifier(value: value))
    }

    /// Rolls a money figure when its value changes, the way the Home total already
    /// does — monospaced digits, a `numericText` transition, Reduce-Motion-gated.
    /// Pass the display string (or the raw amount) as the key so the digits animate
    /// only when the number itself changes.
    func numericMoney<Key: Equatable>(_ key: Key) -> some View {
        modifier(NumericMoneyModifier(key: key))
    }

    /// The one sheet dress: detents so a small task presents small, a visible
    /// grabber (the dark-mode sheet edge is otherwise invisible), the warm app
    /// background and a soft continuous corner. iOS 16.4 refinements degrade to the
    /// system defaults below.
    func appSheetChrome(
        detents: Set<PresentationDetent> = [.medium, .large],
        showsDrag: Bool = true
    ) -> some View {
        modifier(AppSheetChromeModifier(detents: detents, showsDrag: showsDrag))
    }

    /// Floating foreground chrome — FABs, pinned action pills, filter bars — reads
    /// as Liquid Glass on iOS 26 and keeps the app's opaque surface (with a hairline
    /// edge) below it. Glass belongs ONLY on chrome that floats over scrolling
    /// content, never on content cards.
    @ViewBuilder
    func appGlass<S: InsettableShape>(in shape: S) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: shape)
        } else {
            self
                .background(AppColors.surface)
                .clipShape(shape)
                .overlay(shape.strokeBorder(AppColors.border, lineWidth: 0.75))
        }
    }

    /// Standard scroll dress for a bounded/detail scroll surface: hidden indicators
    /// and bounce only when the content actually overflows (iOS 16.4+), so short
    /// screens and one- or two-item rows stop rubber-banding against empty space.
    @ViewBuilder
    func appBoundedScroll() -> some View {
        if #available(iOS 16.4, *) {
            self.scrollIndicators(.hidden).scrollBounceBehavior(.basedOnSize)
        } else {
            self.scrollIndicators(.hidden)
        }
    }

    /// Presentation-safe autofocus: yields once so the field is in the hierarchy and
    /// the sheet has settled before focusing, replacing the fragile `asyncAfter`
    /// autofocus delays the create sheets use today.
    func autoFocus<Value: Hashable>(
        _ binding: FocusState<Value?>.Binding,
        to value: Value
    ) -> some View {
        task {
            await Task.yield()
            binding.wrappedValue = value
        }
    }

    /// The shared long-press vocabulary for any money row or bubble: Pay, View
    /// details, Copy amount, Share, Report, Block, and a role-gated destructive
    /// verb — each shown only when its handler is supplied. The system lifts the
    /// source row as the preview, so the real card floats on long-press.
    /// Trust-critical confirms stay visible on the card; this carries only the
    /// non-blocking shortcuts.
    ///
    /// `onReport` / `onBlock` are App Store Review guideline 1.2 precaution B3:
    /// the flag has to be reachable from the content itself, not only from a
    /// profile screen two taps up the hierarchy. They are two independent slots
    /// rather than an extra use of `destructiveTitle`/`onDestructive` for three
    /// reasons, all of which bit the first draft: that slot's glyph is hard-coded
    /// `"trash"`, it is a single slot where a bubble needs report AND block at
    /// once, and `role: .destructive` is wrong for Report — a red Report stacked
    /// on a red Block reads as two deletions. Reporting destroys nothing of the
    /// reader's, and Messages and Mail both keep their flag actions plain.
    ///
    /// Every parameter stays defaulted so the eleven existing call sites are
    /// untouched by the addition.
    func appMoneyContextMenu(
        onPay: (() -> Void)? = nil,
        payTitle: String? = nil,
        onDetails: (() -> Void)? = nil,
        onDuplicate: (() -> Void)? = nil,
        copyAmount: String? = nil,
        shareText: String? = nil,
        onReport: (() -> Void)? = nil,
        onBlock: (() -> Void)? = nil,
        destructiveTitle: String? = nil,
        onDestructive: (() -> Void)? = nil
    ) -> some View {
        contextMenu {
            if let onPay {
                Button {
                    AppHaptics.selection()
                    onPay()
                } label: {
                    Label(payTitle ?? "menu_pay".localized, systemImage: "arrow.up.right")
                }
            }
            if let onDetails {
                Button {
                    onDetails()
                } label: {
                    Label("chat_view_details".localized, systemImage: "info.circle")
                }
            }
            // §3: opens the matching create form prefilled with the source's
            // terms — a selection tick, not a success buzz, because nothing has
            // been created yet.
            if let onDuplicate {
                Button {
                    AppHaptics.selection()
                    onDuplicate()
                } label: {
                    Label("duplicate_action".localized, systemImage: "plus.square.on.square")
                }
            }
            if let copyAmount {
                Button {
                    UIPasteboard.general.string = copyAmount
                    AppHaptics.selection()
                } label: {
                    Label("copy_amount".localized, systemImage: "doc.on.doc")
                }
            }
            if let shareText {
                ShareLink(item: shareText) {
                    Label("share_action".localized, systemImage: "square.and.arrow.up")
                }
            }
            // The safety verbs sit below the everyday ones, behind a rule, so a
            // long-press aimed at Copy cannot land on Block. The rule is
            // suppressed when nothing precedes them — a menu that opens on a
            // separator reads as a rendering fault.
            if (onReport != nil || onBlock != nil),
               onPay != nil || onDetails != nil || onDuplicate != nil
                   || copyAmount != nil || shareText != nil {
                Divider()
            }
            if let onReport {
                // A selection tick, not a success buzz: this opens the report
                // sheet, it does not file anything. The outcome haptic belongs
                // to the submit, where the server has actually answered.
                Button {
                    AppHaptics.selection()
                    onReport()
                } label: {
                    Label("report_action".localized, systemImage: "flag")
                }
            }
            if let onBlock {
                Button(role: .destructive) {
                    AppHaptics.selection()
                    onBlock()
                } label: {
                    Label("block_action".localized, systemImage: "hand.raised")
                }
            }
            if let onDestructive, let destructiveTitle {
                Divider()
                Button(role: .destructive, action: onDestructive) {
                    Label(destructiveTitle, systemImage: "trash")
                }
            }
        }
    }

    /// The source end of an iOS 18 card→detail zoom: tag the card/row the detail
    /// should appear to grow out of. A no-op below iOS 18.
    @ViewBuilder
    func appZoomSource(id: some Hashable, in namespace: Namespace.ID) -> some View {
        if #available(iOS 18.0, *) {
            self.matchedTransitionSource(id: id, in: namespace)
        } else {
            self
        }
    }

    /// The destination end of an iOS 18 card→detail zoom: the pushed detail grows
    /// from its matching source. A no-op below iOS 18.
    @ViewBuilder
    func appZoomDestination(id: some Hashable, in namespace: Namespace.ID) -> some View {
        if #available(iOS 18.0, *) {
            self.navigationTransition(.zoom(sourceID: id, in: namespace))
        } else {
            self
        }
    }
}

/// Paints the host `UIWindow` so anything the system reveals behind the SwiftUI
/// hierarchy matches the app instead of defaulting to `systemBackground`.
///
/// This is deliberately a zero-size, non-interactive probe rather than a real
/// background: it exists only to get a handle on `view.window`.
struct AppWindowBackgroundProbe: UIViewRepresentable {
    let color: UIColor

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        view.isHidden = true
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        let color = color
        // The window is not attached yet on the first update pass, so this has to
        // land after the current layout cycle rather than during it.
        DispatchQueue.main.async {
            uiView.window?.backgroundColor = color
        }
    }
}

extension View {
    /// Matches the window behind the app to the app's own background, so an
    /// interactive pop or a sheet dismissal never reveals a mismatched frame at
    /// the screen edges.
    func appWindowBackground(_ color: UIColor = AppColors.backgroundUIColor) -> some View {
        background(
            AppWindowBackgroundProbe(color: color)
                .frame(width: 0, height: 0)
                .accessibilityHidden(true)
        )
    }
}

extension View {
    /// A native prominent CTA for floating actions. Applying an interactive glass
    /// effect to a custom label can consume the button action on iOS 26 even though
    /// the glass still animates; the system button style owns both hit testing and
    /// appearance correctly.
    @ViewBuilder
    func appPrimaryGlassButton() -> some View {
        if #available(iOS 26.0, *) {
            self
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.capsule)
                .tint(AppColors.primary)
        } else {
            self
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .tint(AppColors.primary)
        }
    }
}
