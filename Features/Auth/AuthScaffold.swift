//
//  AuthScaffold..swift
//  WePay
//
//  Created by Jakhongir Nematov on 02/02/26.
//

import SwiftUI

enum AuthNavDirection { case forward, back }

struct AuthMetrics {
    var availableHeight: CGFloat

    var isCompact: Bool { availableHeight > 0 && availableHeight < 740 }

    var hPad: CGFloat { isCompact ? 16 : 20 }

    var headerTopPad: CGFloat { isCompact ? 10 : 14 }
    var headerBottomPad: CGFloat { isCompact ? 14 : 18 }

    var logoSize: CGFloat { isCompact ? 52 : 61 }

    var titleSize: CGFloat { isCompact ? 34 : 40 }
    var subtitleSize: CGFloat { isCompact ? 16 : 18 }

    var fieldHeight: CGFloat { 64 }
    var otpBoxHeight: CGFloat { isCompact ? 60 : 68 }

    var cardRadius: CGFloat { 16 }

    var ctaHeight: CGFloat { isCompact ? 52 : 56 }
    var ctaRadius: CGFloat { 16 }

    var bottomSpacing: CGFloat { isCompact ? 12 : 16 }
}

struct AuthScaffold<Content: View, Bottom: View>: View {
    let step: Int
    let totalSteps: Int
    let showBackButton: Bool
    let onBack: (() -> Void)?

    @ViewBuilder var content: (AuthMetrics) -> Content
    @ViewBuilder var bottom: (AuthMetrics) -> Bottom

    @State private var availableHeight: CGFloat = 0

    private var metrics: AuthMetrics { .init(availableHeight: availableHeight) }

    var body: some View {
        ZStack {
            OnboardingColors.background.ignoresSafeArea()

            VStack(spacing: 0) {
                AuthHeader(
                    step: step,
                    totalSteps: totalSteps,
                    showBackButton: showBackButton,
                    onBack: onBack,
                    metrics: metrics
                )

                // Main content
                content(metrics)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, metrics.hPad)
                    .padding(.top, 2)

                Spacer(minLength: 0)
            }
        }
        .readAvailableHeight($availableHeight)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            AuthBottomSurface(metrics: metrics) {
                bottom(metrics)
            }
        }
        .preferredColorScheme(.dark)
    }
}

private struct AuthHeader: View {
    let step: Int
    let totalSteps: Int
    let showBackButton: Bool
    let onBack: (() -> Void)?
    let metrics: AuthMetrics

    var body: some View {
        HStack(spacing: 12) {
            if showBackButton {
                Button { onBack?() } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(OnboardingColors.textPrimary)
                        .frame(width: 40, height: 40)
                        .background(OnboardingColors.card)
                        .clipShape(Circle())
                }
            } else {
                // keep alignment consistent across steps
                Color.clear.frame(width: 40, height: 40)
            }

            Spacer()

            Text("Step \(step) of \(totalSteps)")
                .font(.caption)
                .fontWeight(.bold)
                .textCase(.uppercase)
                .tracking(2)
                .foregroundStyle(OnboardingColors.textTertiary)
        }
        .padding(.horizontal, metrics.hPad)
        .padding(.top, metrics.headerTopPad)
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
        VStack(spacing: metrics.bottomSpacing) {
            content
        }
        .padding(.horizontal, metrics.hPad)
        .padding(.top, metrics.isCompact ? 8 : 10)
        .padding(.bottom, 12)
        .background(
            OnboardingColors.background
                .overlay(
                    Rectangle()
                        .fill(Color.white.opacity(0.08))
                        .frame(height: 1),
                    alignment: .top
                )
        )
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
                    ProgressView().tint(.black)
                } else {
                    Text(title)
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: metrics.ctaHeight)
            .background(Color.white)
            .foregroundStyle(.black)
            .cornerRadius(metrics.ctaRadius)
            .opacity(isEnabled ? 1 : 0.5)
        }
        .disabled(!isEnabled || isLoading)
    }
}

struct AuthTextButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(OnboardingColors.textSecondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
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
