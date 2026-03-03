
import SwiftUI
import UIKit

private extension UIColor {
    static func fromHex(_ hex: String) -> UIColor {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        guard cleaned.count == 6, let int = Int(cleaned, radix: 16) else {
            return .systemBackground
        }

        let red = CGFloat((int >> 16) & 0xFF) / 255.0
        let green = CGFloat((int >> 8) & 0xFF) / 255.0
        let blue = CGFloat(int & 0xFF) / 255.0
        return UIColor(red: red, green: green, blue: blue, alpha: 1.0)
    }

    static func chatDynamic(light lightHex: String, dark darkHex: String) -> UIColor {
        UIColor { traitCollection in
            if traitCollection.userInterfaceStyle == .dark {
                return UIColor.fromHex(darkHex)
            }
            return UIColor.fromHex(lightHex)
        }
    }
}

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
    static let background = Color(UIColor.chatDynamic(light: "F7F7FA", dark: "000000"))
    static let card = Color(UIColor.chatDynamic(light: "FFFFFF", dark: "1C1C1E"))
    static let cardFocus = Color(UIColor.chatDynamic(light: "F2F2F7", dark: "2C2C2E"))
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
    static let error = Color.red
}

struct AuthFlowPalette {
    static let background = OnboardingColors.background
    static let backgroundAlt = Color(UIColor.chatDynamic(light: "FFFFFF", dark: "0C0C0E"))
    static let card = OnboardingColors.card
    static let cardFocus = OnboardingColors.cardFocus
    static let textPrimary = OnboardingColors.textPrimary
    static let textSecondary = OnboardingColors.textSecondary
    static let textTertiary = OnboardingColors.textTertiary
}

struct AppColors {
    // Use system colors for automatic dark/light mode support
    static let background = Color(UIColor.systemBackground)
    static let secondaryBackground = Color(UIColor.secondarySystemBackground)
    static let tertiaryBackground = Color(UIColor.tertiarySystemBackground)
    
    // Text
    static let textPrimary = Color.primary
    static let textSecondary = Color.secondary
    
    // ChatGPT-inspired brand accent used across tab and controls.
    static let accent = Color(hex: "10A37F")
    static let primary = Color(hex: "10A37F")
    
    // Semantic colors
    // Semantic colors
    static let error = Color.red
    static let success = Color.green
    static let warning = Color.orange
    static let info = Color.blue
    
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

struct ChatPalette {
    let colorScheme: ColorScheme

    var background: Color {
        colorScheme == .dark ? Color(hex: "000000") : Color(hex: "F7F7FA")
    }

    var backgroundAlt: Color {
        colorScheme == .dark ? Color(hex: "0C0C0E") : Color(hex: "FFFFFF")
    }

    var surface: Color {
        colorScheme == .dark ? Color(hex: "1C1C1E") : Color.white
    }

    var surfaceAlt: Color {
        colorScheme == .dark ? Color(hex: "2C2C2E") : Color(hex: "F2F2F7")
    }

    var border: Color {
        colorScheme == .dark ? Color.white.opacity(0.12) : Color.black.opacity(0.08)
    }

    var chipFill: Color {
        colorScheme == .dark ? Color(hex: "232326") : Color(hex: "EEF0F3")
    }

    var chipStroke: Color {
        colorScheme == .dark ? Color.white.opacity(0.12) : Color.black.opacity(0.08)
    }

    var composerFill: Color {
        colorScheme == .dark ? Color(hex: "1C1C1E") : Color.white
    }

    var composerStroke: Color {
        colorScheme == .dark ? Color.white.opacity(0.18) : Color.black.opacity(0.12)
    }

    var textSecondary: Color {
        colorScheme == .dark ? Color.white.opacity(0.6) : Color.black.opacity(0.5)
    }
}

struct ChatBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        palette.background.ignoresSafeArea()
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
