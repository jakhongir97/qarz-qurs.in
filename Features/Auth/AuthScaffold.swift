import SwiftUI

enum AuthNavDirection { case forward, back }

struct AuthMetrics {
    let size: CGSize
    let safeAreaTop: CGFloat
    let safeAreaBottom: CGFloat

    var isCompactWidth: Bool { size.width < 375 }
    var isCompactHeight: Bool { size.height < 760 }

    var horizontalPadding: CGFloat { isCompactWidth ? 18 : 24 }
    var contentWidth: CGFloat { max(1, min(size.width - horizontalPadding * 2, 560)) }

    var headerTopPadding: CGFloat { 8 }
    var headerBottomPadding: CGFloat { isCompactHeight ? 8 : 12 }
    var headerButtonSize: CGFloat { 44 }
    var headerHeight: CGFloat { headerTopPadding + headerButtonSize + headerBottomPadding }

    var sectionSpacing: CGFloat { isCompactHeight ? 14 : 20 }
    var contentTopInset: CGFloat { isCompactHeight ? 8 : 16 }

    var titleSize: CGFloat { isCompactHeight ? 28 : 34 }
    var subtitleSize: CGFloat { isCompactHeight ? 14 : 16 }

    var fieldHeight: CGFloat { isCompactHeight ? 58 : 66 }
    var otpBoxHeight: CGFloat { isCompactHeight ? 52 : 60 }

    var cardRadius: CGFloat { 24 }
    var cardPaddingHorizontal: CGFloat { isCompactWidth ? 14 : 18 }
    var cardPaddingVertical: CGFloat { isCompactHeight ? 12 : 14 }

    var buttonHeight: CGFloat { isCompactHeight ? 50 : 56 }
    var buttonRadius: CGFloat { 18 }

    var keypadButtonHeight: CGFloat { isCompactHeight ? 50 : 60 }
    var keypadSpacing: CGFloat { isCompactHeight ? 10 : 16 }
    var keypadToButtonSpacing: CGFloat { isCompactHeight ? 12 : 18 }

    var bottomSpacing: CGFloat { isCompactHeight ? 10 : 14 }
    var bottomTopPadding: CGFloat { isCompactHeight ? 12 : 16 }
    var bottomBottomPadding: CGFloat { isCompactHeight ? 10 : 14 }
}

struct AuthScaffold<Content: View, Bottom: View>: View {
    let step: Int
    let totalSteps: Int
    let showBackButton: Bool
    let onBack: (() -> Void)?
    let showLogo: Bool
    let showsBottomSurface: Bool

    @ViewBuilder var content: (AuthMetrics) -> Content
    @ViewBuilder var bottom: (AuthMetrics) -> Bottom

    init(
        step: Int,
        totalSteps: Int,
        showBackButton: Bool,
        showLogo: Bool = true,
        showsBottomSurface: Bool = true,
        onBack: (() -> Void)?,
        @ViewBuilder content: @escaping (AuthMetrics) -> Content,
        @ViewBuilder bottom: @escaping (AuthMetrics) -> Bottom
    ) {
        self.step = step
        self.totalSteps = totalSteps
        self.showBackButton = showBackButton
        self.showLogo = showLogo
        self.showsBottomSurface = showsBottomSurface
        self.onBack = onBack
        self.content = content
        self.bottom = bottom
    }

    var body: some View {
        GeometryReader { geo in
            if geo.size.width.isFinite,
               geo.size.height.isFinite,
               geo.size.width > 1,
               geo.size.height > 1 {
                let metrics = AuthMetrics(
                    size: geo.size,
                    safeAreaTop: geo.safeAreaInsets.top,
                    safeAreaBottom: geo.safeAreaInsets.bottom
                )

                ZStack(alignment: .top) {
                    ChatBackground()

                    ScrollView(showsIndicators: false) {
                        VStack(spacing: metrics.sectionSpacing) {
                            content(metrics)
                        }
                        .frame(maxWidth: metrics.contentWidth, alignment: .leading)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.horizontal, metrics.horizontalPadding)
                        .padding(.top, metrics.contentTopInset)
                        .padding(.bottom, metrics.sectionSpacing)
                    }
                    .scrollDismissesKeyboard(.interactively)
                }
                .safeAreaInset(edge: .top, spacing: 0) {
                    AuthHeader(
                        step: step,
                        totalSteps: totalSteps,
                        showBackButton: showBackButton,
                        showLogo: showLogo,
                        onBack: onBack,
                        metrics: metrics
                    )
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if showsBottomSurface {
                        AuthBottomSurface(metrics: metrics) {
                            bottom(metrics)
                        }
                    }
                }
            } else {
                ChatBackground()
            }
        }
    }
}

private struct AuthHeader: View {
    let step: Int
    let totalSteps: Int
    let showBackButton: Bool
    let showLogo: Bool
    let onBack: (() -> Void)?
    let metrics: AuthMetrics
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        HStack {
            if showBackButton {
                Button { onBack?() } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.primary)
                        .appToolbarIconStyle(size: metrics.headerButtonSize)
                }
                .buttonStyle(.plain)
            } else {
                Color.clear
                    .frame(width: metrics.headerButtonSize, height: metrics.headerButtonSize)
            }

            Spacer()

            AuthStepBadge(step: step, totalSteps: totalSteps)
        }
        .overlay {
            if showLogo {
                QarzQursLogo(size: metrics.isCompactHeight ? 24 : 28, variant: .lockup, animateWordmark: true)
                    .foregroundStyle(.primary)
            }
        }
        .padding(.horizontal, metrics.horizontalPadding)
        .padding(.top, metrics.headerTopPadding)
        .padding(.bottom, metrics.headerBottomPadding)
        .background(
            LinearGradient(
                colors: [palette.background, palette.background.opacity(0.92), .clear],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }
}

private struct AuthStepBadge: View {
    let step: Int
    let totalSteps: Int
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        Text("\(step)/\(totalSteps)")
            .font(.system(size: 11, weight: .bold))
            .tracking(1.2)
            .foregroundStyle(palette.textSecondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(palette.surface)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(palette.border, lineWidth: 1)
            )
    }
}

private struct AuthBottomSurface<Content: View>: View {
    let metrics: AuthMetrics
    let content: Content
    @Environment(\.colorScheme) private var colorScheme

    init(metrics: AuthMetrics, @ViewBuilder content: () -> Content) {
        self.metrics = metrics
        self.content = content()
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(spacing: 0) {
            content
                .frame(maxWidth: metrics.contentWidth)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, metrics.horizontalPadding)
                .padding(.top, metrics.bottomTopPadding)
                .padding(.bottom, metrics.bottomBottomPadding)
        }
        .background(alignment: .bottom) {
            Rectangle()
                .fill(palette.background)
                .ignoresSafeArea(edges: .bottom)
        }
        .overlay(alignment: .top) {
            Rectangle()
                .fill(palette.border.opacity(0.85))
                .frame(height: 1)
        }
    }
}

struct AuthPrimaryButton: View {
    let title: String
    let isLoading: Bool
    let isEnabled: Bool
    let metrics: AuthMetrics
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                if isLoading {
                    ProgressView()
                        .tint(AppColors.background)
                } else {
                    Text(title)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: metrics.buttonHeight)
            .background(AppColors.primary)
            .foregroundStyle(AppColors.background)
            .clipShape(RoundedRectangle(cornerRadius: metrics.buttonRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: metrics.buttonRadius, style: .continuous)
                    .stroke(AppColors.primary.opacity(0.16), lineWidth: 1)
            )
            .opacity(isEnabled ? 1 : 0.5)
        }
        .disabled(!isEnabled || isLoading)
    }
}

struct AuthSecondaryButton: View {
    let title: String
    let metrics: AuthMetrics
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        Button(action: action) {
            Text(title)
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity)
                .frame(height: metrics.buttonHeight)
                .background(palette.surface)
                .clipShape(RoundedRectangle(cornerRadius: metrics.buttonRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: metrics.buttonRadius, style: .continuous)
                        .stroke(palette.border, lineWidth: 1)
                )
        }
    }
}

extension AnyTransition {
    static func authSlide(_ direction: AuthNavDirection, reduceMotion: Bool) -> AnyTransition {
        if reduceMotion {
            return .opacity
        }

        let insertion: AnyTransition
        let removal: AnyTransition

        switch direction {
        case .forward:
            insertion = .move(edge: .trailing).combined(with: .opacity)
            removal = .move(edge: .leading).combined(with: .opacity)
        case .back:
            insertion = .move(edge: .leading).combined(with: .opacity)
            removal = .move(edge: .trailing).combined(with: .opacity)
        }

        return .asymmetric(insertion: insertion, removal: removal)
    }
}
