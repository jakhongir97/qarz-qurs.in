import SwiftUI

enum AuthNavDirection { case forward, back }

struct AuthMetrics {
    var size: CGSize
    var safeAreaTop: CGFloat
    var safeAreaBottom: CGFloat

    var isCompact: Bool { size.height < 740 || size.width < 360 }

    var hPad: CGFloat { isCompact ? 16 : 24 }
    var contentWidth: CGFloat { max(0, min(size.width - hPad * 2, 520)) }

    var headerTopPad: CGFloat { isCompact ? 8 : 12 }
    var headerBottomPad: CGFloat { isCompact ? 10 : 14 }

    var sectionSpacing: CGFloat { isCompact ? 16 : 20 }
    var contentTopInset: CGFloat {
        isCompact ? 8 : 14
    }

    var logoSize: CGFloat { isCompact ? 48 : 56 }
    var headerLogoSize: CGFloat { isCompact ? 26 : 30 }
    var titleSize: CGFloat { isCompact ? 28 : 32 }
    var subtitleSize: CGFloat { isCompact ? 14 : 16 }

    var fieldHeight: CGFloat { isCompact ? 56 : 64 }

    var otpBoxHeight: CGFloat { isCompact ? 48 : 56 }

    var cardRadius: CGFloat { 20 }
    var cardPaddingHorizontal: CGFloat { 16 }
    var cardPaddingVertical: CGFloat { isCompact ? 10 : 12 }

    var buttonHeight: CGFloat { isCompact ? 50 : 56 }
    var buttonRadius: CGFloat { 18 }

    var keypadButtonHeight: CGFloat { isCompact ? 52 : 60 }
    var keypadSpacing: CGFloat { isCompact ? 12 : 16 }
    var keypadToButtonSpacing: CGFloat { isCompact ? 12 : 18 }

    var bottomSpacing: CGFloat { isCompact ? 10 : 14 }
    var bottomSurfaceBottomPadding: CGFloat {
        max(safeAreaBottom, isCompact ? 10 : 14)
    }
}

struct AuthScaffold<Content: View, Bottom: View>: View {
    let step: Int
    let totalSteps: Int
    let showBackButton: Bool
    let onBack: (() -> Void)?
    let showLogo: Bool

    @ViewBuilder var content: (AuthMetrics) -> Content
    @ViewBuilder var bottom: (AuthMetrics) -> Bottom

    init(
        step: Int,
        totalSteps: Int,
        showBackButton: Bool,
        showLogo: Bool = true,
        onBack: (() -> Void)?,
        @ViewBuilder content: @escaping (AuthMetrics) -> Content,
        @ViewBuilder bottom: @escaping (AuthMetrics) -> Bottom
    ) {
        self.step = step
        self.totalSteps = totalSteps
        self.showBackButton = showBackButton
        self.showLogo = showLogo
        self.onBack = onBack
        self.content = content
        self.bottom = bottom
    }

    var body: some View {
        GeometryReader { geo in
            let metrics = AuthMetrics(
                size: geo.size,
                safeAreaTop: geo.safeAreaInsets.top,
                safeAreaBottom: geo.safeAreaInsets.bottom
            )

            ZStack {
                OnboardingColors.background.ignoresSafeArea()

                VStack(spacing: 0) {
                    AuthHeader(
                        step: step,
                        totalSteps: totalSteps,
                        showBackButton: showBackButton,
                        showLogo: showLogo,
                        onBack: onBack,
                        metrics: metrics
                    )
                    .frame(maxWidth: .infinity)
                    .background(OnboardingColors.background)

                    VStack(alignment: .leading, spacing: metrics.sectionSpacing) {
                        content(metrics)
                    }
                    .frame(maxWidth: metrics.contentWidth, alignment: .leading)
                    .padding(.horizontal, metrics.hPad)
                    .padding(.top, metrics.contentTopInset)
                    .padding(.bottom, metrics.sectionSpacing)
                    .frame(maxWidth: .infinity, alignment: .center)

                    Spacer(minLength: 0)

                    AuthBottomSurface(metrics: metrics) {
                        bottom(metrics)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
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

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                if showBackButton {
                    Button { onBack?() } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(OnboardingColors.textPrimary)
                            .frame(width: 36, height: 36)
                            .background(OnboardingColors.card)
                            .clipShape(Circle())
                    }
                }

                Spacer()
            }

            if showLogo {
                ViewThatFits(in: .horizontal) {
                    QarzQursLogo(size: metrics.headerLogoSize, variant: .lockup, animateWordmark: false)
                        .foregroundStyle(OnboardingColors.textPrimary)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, metrics.hPad)
        .padding(.top, metrics.safeAreaTop + metrics.headerTopPad)
        .padding(.bottom, metrics.headerBottomPad)
    }
}

private struct AuthBottomSurface<Content: View>: View {
    let metrics: AuthMetrics
    let content: Content

    init(metrics: AuthMetrics, @ViewBuilder content: () -> Content) {
        self.metrics = metrics
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 0) {
            content
        }
        .frame(maxWidth: metrics.contentWidth)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, metrics.hPad)
        .padding(.top, 0)
        .padding(.bottom, metrics.bottomSurfaceBottomPadding)
        .background(OnboardingColors.background)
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
                        .tint(Color(UIColor.systemBackground))
                } else {
                    Text(title)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: metrics.buttonHeight)
            .background(Color.primary)
            .foregroundStyle(Color(UIColor.systemBackground))
            .clipShape(RoundedRectangle(cornerRadius: metrics.buttonRadius, style: .continuous))
            .opacity(isEnabled ? 1 : 0.5)
        }
        .disabled(!isEnabled || isLoading)
    }
}

struct AuthSecondaryButton: View {
    let title: String
    let metrics: AuthMetrics
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundStyle(OnboardingColors.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: metrics.buttonHeight)
                .background(OnboardingColors.card)
                .clipShape(RoundedRectangle(cornerRadius: metrics.buttonRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: metrics.buttonRadius, style: .continuous)
                        .stroke(OnboardingColors.cardFocus, lineWidth: 1)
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
            removal   = .move(edge: .leading).combined(with: .opacity)
        case .back:
            insertion = .move(edge: .leading).combined(with: .opacity)
            removal   = .move(edge: .trailing).combined(with: .opacity)
        }

        return .asymmetric(insertion: insertion, removal: removal)
    }
}
