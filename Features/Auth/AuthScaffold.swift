import SwiftUI
import UIKit

enum AuthNavDirection { case forward, back }

enum AuthScrollTarget: Hashable {
    case top
    case phone
    case otp
    case birthDate
    case passport
    case profileName
}

struct AuthMetrics {
    let size: CGSize
    let safeAreaTop: CGFloat
    let safeAreaBottom: CGFloat
    let isKeyboardPresented: Bool

    init(
        size: CGSize,
        safeAreaTop: CGFloat,
        safeAreaBottom: CGFloat,
        isKeyboardPresented: Bool = false
    ) {
        self.size = CGSize(
            width: Self.sanitizedDimension(size.width),
            height: Self.sanitizedDimension(size.height)
        )
        self.safeAreaTop = Self.sanitizedInset(safeAreaTop)
        self.safeAreaBottom = Self.sanitizedInset(safeAreaBottom)
        self.isKeyboardPresented = isKeyboardPresented
    }

    var isCompactWidth: Bool { size.width < 390 }
    var isCompactHeight: Bool { !isKeyboardPresented && size.height < 760 }
    var isCondensed: Bool { isCompactWidth || isCompactHeight }

    var horizontalPadding: CGFloat { isCompactWidth ? AppSpacing.large : AppSpacing.xLarge }
    var contentWidth: CGFloat {
        min(max(size.width - horizontalPadding * 2, 1), 560)
    }

    var headerTopPadding: CGFloat { isCondensed ? AppSpacing.xSmall : 8 }
    var headerBottomPadding: CGFloat { isCondensed ? AppSpacing.xSmall : AppSpacing.small }
    var headerButtonSize: CGFloat { AppIconSize.medium }
    var headerHeight: CGFloat { headerTopPadding + headerButtonSize + headerBottomPadding }

    var sectionSpacing: CGFloat {
        isKeyboardPresented ? AppSpacing.medium : (isCondensed ? AppSpacing.large : AppSpacing.xLarge)
    }
    var contentTopInset: CGFloat {
        isKeyboardPresented ? AppSpacing.xSmall : (isCondensed ? AppSpacing.small : AppSpacing.large)
    }

    var titleTextStyle: Font.TextStyle { isCondensed ? .title : .largeTitle }
    var subtitleTextStyle: Font.TextStyle { isCondensed ? .subheadline : .body }

    var fieldHeight: CGFloat { isCondensed ? 56 : 64 }
    var otpBoxHeight: CGFloat { isCondensed ? 56 : 64 }

    var cardRadius: CGFloat { isCondensed ? AppRadius.medium : AppRadius.large }
    var cardPaddingHorizontal: CGFloat { isCompactWidth ? AppSpacing.large : AppSpacing.xLarge }
    var cardPaddingVertical: CGFloat { isCondensed ? AppSpacing.medium : AppSpacing.large }

    var buttonHeight: CGFloat { isCondensed ? 52 : 56 }
    var buttonRadius: CGFloat { AppRadius.medium }

    var keypadButtonHeight: CGFloat { 60 }
    var keypadSpacing: CGFloat { AppSpacing.medium }
    var keypadToButtonSpacing: CGFloat { AppSpacing.large }

    var bottomSpacing: CGFloat { isCondensed ? AppSpacing.xSmall : AppSpacing.small }
    var bottomTopPadding: CGFloat { isCondensed ? AppSpacing.xSmall : AppSpacing.small }
    var bottomBottomPadding: CGFloat { isCondensed ? AppSpacing.xSmall : AppSpacing.small }

    private static func sanitizedDimension(_ value: CGFloat) -> CGFloat {
        value.isFinite ? max(value, 1) : 1
    }

    private static func sanitizedInset(_ value: CGFloat) -> CGFloat {
        value.isFinite ? max(value, 0) : 0
    }
}

struct AuthScaffold<Content: View, Bottom: View>: View {
    let step: Int
    let totalSteps: Int
    let showBackButton: Bool
    let onBack: (() -> Void)?
    let showLogo: Bool
    let showsBottomSurface: Bool
    let focusedContent: AuthScrollTarget?

    @ViewBuilder var content: (AuthMetrics) -> Content
    @ViewBuilder var bottom: (AuthMetrics) -> Bottom

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isKeyboardPresented = false

    init(
        step: Int,
        totalSteps: Int,
        showBackButton: Bool,
        showLogo: Bool = true,
        showsBottomSurface: Bool = true,
        focusedContent: AuthScrollTarget? = nil,
        onBack: (() -> Void)?,
        @ViewBuilder content: @escaping (AuthMetrics) -> Content,
        @ViewBuilder bottom: @escaping (AuthMetrics) -> Bottom
    ) {
        self.step = step
        self.totalSteps = totalSteps
        self.showBackButton = showBackButton
        self.showLogo = showLogo
        self.showsBottomSurface = showsBottomSurface
        self.focusedContent = focusedContent
        self.onBack = onBack
        self.content = content
        self.bottom = bottom
    }

    var body: some View {
        GeometryReader { geo in
            let metrics = AuthMetrics(
                size: geo.size,
                safeAreaTop: geo.safeAreaInsets.top,
                safeAreaBottom: geo.safeAreaInsets.bottom,
                isKeyboardPresented: isKeyboardPresented
            )

            ZStack(alignment: .top) {
                ChatBackground()

                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        Color.clear
                            .frame(height: 0)
                            .id(AuthScrollTarget.top)

                        content(metrics)
                            .frame(maxWidth: metrics.contentWidth, alignment: .leading)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.horizontal, metrics.horizontalPadding)
                            .padding(.top, metrics.contentTopInset)
                            .padding(.bottom, metrics.sectionSpacing)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { notification in
                        updateKeyboard(
                            isPresented: true,
                            notification: notification,
                            proxy: proxy
                        )
                    }
                    .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { notification in
                        updateKeyboard(
                            isPresented: false,
                            notification: notification,
                            proxy: proxy
                        )
                    }
                    .onChange(of: focusedContent) { target in
                        guard isKeyboardPresented, let target else { return }
                        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.22)) {
                            proxy.scrollTo(target, anchor: .center)
                        }
                    }
                }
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
        }
    }

    private func updateKeyboard(
        isPresented: Bool,
        notification: Notification,
        proxy: ScrollViewProxy
    ) {
        let duration = notification.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double ?? 0.25
        let curveRawValue = notification.userInfo?[UIResponder.keyboardAnimationCurveUserInfoKey] as? Int
        let animation: Animation? = reduceMotion ? nil : keyboardAnimation(
            curve: curveRawValue.flatMap { UIView.AnimationCurve(rawValue: $0) },
            duration: duration
        )
        withAnimation(animation) {
            isKeyboardPresented = isPresented
            guard isPresented else { return }
            let target = focusedContent ?? .top
            proxy.scrollTo(target, anchor: target == .top ? .top : .center)
        }
    }

    private func keyboardAnimation(curve: UIView.AnimationCurve?, duration: Double) -> Animation {
        switch curve {
        case .easeInOut: .easeInOut(duration: duration)
        case .easeIn: .easeIn(duration: duration)
        case .linear: .linear(duration: duration)
        case .easeOut, nil: .easeOut(duration: duration)
        @unknown default: .easeOut(duration: duration)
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
        HStack {
            if showBackButton {
                backButton
            } else {
                Color.clear
                    .frame(width: metrics.headerButtonSize, height: metrics.headerButtonSize)
            }

            Spacer()

            AuthStepProgress(step: step, totalSteps: totalSteps)
        }
        .overlay {
            if showLogo {
                QarzQursLogo(size: 28, variant: .icon, animateWordmark: false)
                    .foregroundStyle(.primary)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Qarz Qurs")
            }
        }
        .padding(.horizontal, metrics.horizontalPadding)
        .padding(.top, metrics.headerTopPadding)
        .padding(.bottom, metrics.headerBottomPadding)
    }

    @ViewBuilder
    private var backButton: some View {
        if #available(iOS 26.0, *) {
            backButtonLabel
                .buttonStyle(.glass)
        } else {
            backButtonLabel
                .buttonStyle(.plain)
        }
    }

    private var backButtonLabel: some View {
        Button { onBack?() } label: {
            Image(systemName: "chevron.left")
                .font(.body.weight(.semibold))
                .foregroundStyle(.primary)
                .frame(width: metrics.headerButtonSize, height: metrics.headerButtonSize)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("back".localized)
    }
}

private struct AuthStepProgress: View {
    let step: Int
    let totalSteps: Int

    var body: some View {
        ProgressView(value: progress)
            .progressViewStyle(.linear)
            .tint(AppColors.primary)
            .frame(width: 64)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(String(format: "auth_step_progress".localized, step, totalSteps))
    }

    private var progress: Double {
        guard totalSteps > 0 else { return 0 }
        return min(max(Double(step) / Double(totalSteps), 0), 1)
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
        content
            .frame(maxWidth: metrics.contentWidth)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, metrics.horizontalPadding)
            .padding(.top, metrics.bottomTopPadding)
            .padding(.bottom, metrics.bottomBottomPadding)
    }
}

struct AuthPrimaryButton: View {
    let title: String
    let isLoading: Bool
    let isEnabled: Bool
    let metrics: AuthMetrics
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            ZStack {
                if isLoading {
                    ProgressView()
                        .tint(AppColors.onPrimary)
                        .transition(.opacity)
                } else {
                    Text(title)
                        .font(.headline.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, AppSpacing.medium)
            .padding(.vertical, AppSpacing.medium)
            .frame(minHeight: metrics.buttonHeight)
            .background(AppColors.primary)
            .foregroundStyle(AppColors.onPrimary)
            .clipShape(RoundedRectangle(cornerRadius: metrics.buttonRadius, style: .continuous))
            .opacity(isEnabled ? 1 : 0.32)
        }
        .disabled(!isEnabled || isLoading)
        .buttonStyle(AuthPrimaryButtonStyle(reduceMotion: reduceMotion))
        .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: isLoading)
    }
}

private struct AuthPrimaryButtonStyle: ButtonStyle {
    let reduceMotion: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(reduceMotion || !configuration.isPressed ? 1 : 0.985)
            .animation(
                reduceMotion ? nil : .easeOut(duration: 0.10),
                value: configuration.isPressed
            )
    }
}

struct AuthSecondaryButton: View {
    let title: String
    let metrics: AuthMetrics
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

extension AnyTransition {
    static func authSlide(_ direction: AuthNavDirection, reduceMotion: Bool) -> AnyTransition {
        if reduceMotion {
            return .opacity
        }

        let insertionX: CGFloat
        let removalX: CGFloat
        switch direction {
        case .forward:
            insertionX = 20
            removalX = -12
        case .back:
            insertionX = -20
            removalX = 12
        }

        return .asymmetric(
            insertion: .offset(x: insertionX).combined(with: .opacity),
            removal: .offset(x: removalX).combined(with: .opacity)
        )
    }
}
