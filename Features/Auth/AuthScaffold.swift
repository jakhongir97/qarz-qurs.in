import SwiftUI

enum AuthNavDirection { case forward, back }

struct AuthMetrics {
    let size: CGSize
    let safeAreaTop: CGFloat
    let safeAreaBottom: CGFloat

    init(
        size: CGSize,
        safeAreaTop: CGFloat,
        safeAreaBottom: CGFloat
    ) {
        self.size = CGSize(
            width: Self.sanitizedDimension(size.width),
            height: Self.sanitizedDimension(size.height)
        )
        self.safeAreaTop = Self.sanitizedInset(safeAreaTop)
        self.safeAreaBottom = Self.sanitizedInset(safeAreaBottom)
    }

    var isCompactWidth: Bool { size.width <= 390 }
    var isCompactHeight: Bool { size.height < 760 }
    var isCondensed: Bool { isCompactWidth || isCompactHeight }

    var horizontalPadding: CGFloat { isCompactWidth ? AppSpacing.large : AppSpacing.xLarge }
    var contentWidth: CGFloat {
        min(max(size.width - horizontalPadding * 2, 1), 560)
    }

    var headerTopPadding: CGFloat { isCondensed ? AppSpacing.xSmall : 8 }
    var headerBottomPadding: CGFloat { isCondensed ? AppSpacing.xSmall : AppSpacing.small }
    var headerButtonSize: CGFloat { AppIconSize.medium }
    var headerHeight: CGFloat { headerTopPadding + headerButtonSize + headerBottomPadding }

    var sectionSpacing: CGFloat { isCondensed ? AppSpacing.large : AppSpacing.xLarge }
    var contentTopInset: CGFloat { isCondensed ? AppSpacing.small : AppSpacing.large }

    var titleTextStyle: Font.TextStyle { isCondensed ? .title : .largeTitle }
    var subtitleTextStyle: Font.TextStyle { isCondensed ? .subheadline : .body }

    var fieldHeight: CGFloat { isCondensed ? 56 : 64 }
    var otpBoxHeight: CGFloat { isCondensed ? 56 : 64 }

    var cardRadius: CGFloat { isCondensed ? AppRadius.medium : AppRadius.large }
    var cardPaddingHorizontal: CGFloat { isCompactWidth ? AppSpacing.large : AppSpacing.xLarge }
    var cardPaddingVertical: CGFloat { isCondensed ? AppSpacing.medium : AppSpacing.large }

    var buttonHeight: CGFloat { isCondensed ? 52 : 56 }
    var buttonRadius: CGFloat { AppRadius.medium }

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
    let isBackEnabled: Bool
    let onBack: (() -> Void)?
    let showLogo: Bool
    let showsBottomSurface: Bool
    /// Whether the "n / N" counter and its progress bar are drawn.
    ///
    /// False for the post-login verification sheet, which is not a step in
    /// any sequence: a modal that offers identity verification as an option
    /// must not wear the furniture of a mandatory multi-step flow. Signup keeps
    /// it, because there the steps are real.
    let showsStepProgress: Bool

    @ViewBuilder var content: (AuthMetrics) -> Content
    @ViewBuilder var bottom: (AuthMetrics) -> Bottom
    @Environment(\.colorScheme) private var colorScheme

    init(
        step: Int,
        totalSteps: Int,
        showBackButton: Bool,
        showLogo: Bool = true,
        showsBottomSurface: Bool = true,
        showsStepProgress: Bool = true,
        isBackEnabled: Bool = true,
        onBack: (() -> Void)?,
        @ViewBuilder content: @escaping (AuthMetrics) -> Content,
        @ViewBuilder bottom: @escaping (AuthMetrics) -> Bottom
    ) {
        self.step = step
        self.totalSteps = totalSteps
        self.showBackButton = showBackButton
        self.isBackEnabled = isBackEnabled
        self.showLogo = showLogo
        self.showsBottomSurface = showsBottomSurface
        self.showsStepProgress = showsStepProgress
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

            ZStack(alignment: .top) {
                ChatBackground()

                ScrollView {
                    VStack(alignment: .leading, spacing: metrics.sectionSpacing) {
                        content(metrics)
                    }
                    .frame(maxWidth: metrics.contentWidth, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.horizontal, metrics.horizontalPadding)
                    .padding(.top, metrics.contentTopInset)
                    .padding(.bottom, metrics.sectionSpacing)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                AuthHeader(
                    step: step,
                    totalSteps: totalSteps,
                    showBackButton: showBackButton,
                    isBackEnabled: isBackEnabled,
                    showLogo: showLogo,
                    showsStepProgress: showsStepProgress,
                    onBack: onBack,
                    metrics: metrics
                )
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                // Pinned outside the scroll view so the primary CTA (and any
                // consent controls in the bottom slot) stay visible above the
                // keyboard and home indicator on every step.
                if showsBottomSurface {
                    bottomBar(metrics: metrics)
                }
            }
        }
    }

    private func bottomBar(metrics: AuthMetrics) -> some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        return bottom(metrics)
            .frame(maxWidth: metrics.contentWidth)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, metrics.horizontalPadding)
            .padding(.top, AppSpacing.small)
            .padding(.bottom, AppSpacing.xSmall)
            .background(
                palette.background
                    .overlay(alignment: .top) {
                        Rectangle()
                            .fill(palette.border.opacity(0.9))
                            .frame(height: 1)
                    }
                    // Extend the opaque fill through the home-indicator strip so the
                    // last scroll item (e.g. the consent toggle) can't peek out
                    // beneath the pinned CTA.
                    .ignoresSafeArea(.container, edges: .bottom)
            )
    }
}

private struct AuthHeader: View {
    let step: Int
    let totalSteps: Int
    let showBackButton: Bool
    let isBackEnabled: Bool
    let showLogo: Bool
    let showsStepProgress: Bool
    let onBack: (() -> Void)?
    let metrics: AuthMetrics

    var body: some View {
        // One header geometry for every step: two identical slots around the
        // centered mark, with the progress cluster centered beneath it. A bar
        // anchored in one corner reads as a stray rule, not as progress.
        //
        // The trailing slot carries the language menu on every step. It used to be
        // hand-placed on the welcome page and on step 1 only, so from the code step
        // onward — through the consent document, the MyID camera and the name
        // step — the app could not be re-read in another language without first
        // finishing the whole signup.
        VStack(spacing: AppSpacing.xSmall) {
            HStack {
                if showBackButton {
                    backButton
                } else {
                    headerSlotPlaceholder
                }

                Spacer()

                AuthLanguageMenu()
            }
            .overlay {
                if showLogo {
                    QarzQursLogo(size: 28, variant: .icon, animateWordmark: false)
                        .foregroundStyle(.primary)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Qarz Qurs")
                }
            }

            if showsStepProgress {
                AuthStepProgress(step: step, totalSteps: totalSteps)
            }
        }
        .padding(.horizontal, metrics.horizontalPadding)
        .padding(.top, metrics.headerTopPadding)
        .padding(.bottom, metrics.headerBottomPadding)
    }

    private var headerSlotPlaceholder: some View {
        Color.clear
            .frame(width: metrics.headerButtonSize, height: metrics.headerButtonSize)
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
        // Busy steps keep the control mounted and visibly disabled instead of
        // dropping it, so the chrome never changes shape mid-flow.
        .disabled(!isBackEnabled)
        .opacity(isBackEnabled ? 1 : 0.35)
        .accessibilityLabel("back".localized)
    }
}

private struct AuthStepProgress: View {
    let step: Int
    let totalSteps: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: AppSpacing.small) {
            ProgressView(value: progress)
                .progressViewStyle(.linear)
                .tint(AppColors.primary)
                .frame(width: 64)

            // The step count was VoiceOver-only, so sighted users had to judge
            // remaining effort from a sliver of bar. The current step rolls
            // rather than snaps as the flow advances, matching the app's
            // established numericText treatment.
            Text(verbatim: "\(step) / \(totalSteps)")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(AppColors.textSecondary)
                // iOS-16-safe rolling counter (no-arg numericText + gated animation).
                .numericMoney(step)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(format: "auth_step_progress".localized, step, totalSteps))
    }

    private var progress: Double {
        guard totalSteps > 0 else { return 0 }
        return min(max(Double(step) / Double(totalSteps), 0), 1)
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
        let fill = isEnabled ? AppColors.primary : AppColors.tertiaryBackground
        let foreground = isEnabled ? AppColors.onPrimary : AppColors.textSecondary

        Button(action: action) {
            HStack(spacing: AppSpacing.small) {
                if isLoading {
                    // Keep the label alongside the spinner: a bare spinner on
                    // the inverse pill reads as a blank, dead button.
                    ProgressView()
                        .tint(foreground)
                        .transition(.opacity)
                }

                Text(title)
                    .font(.headline.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, AppSpacing.medium)
            .padding(.vertical, AppSpacing.medium)
            .frame(minHeight: metrics.buttonHeight)
            .background(fill)
            .foregroundStyle(foreground)
            .clipShape(RoundedRectangle(cornerRadius: metrics.buttonRadius, style: .continuous))
        }
        .disabled(!isEnabled || isLoading)
        .buttonStyle(AuthPrimaryButtonStyle(reduceMotion: reduceMotion))
        .animation(reduceMotion ? nil : AppMotion.standard, value: isLoading)
    }
}

private struct AuthPrimaryButtonStyle: ButtonStyle {
    let reduceMotion: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(reduceMotion || !configuration.isPressed ? 1 : 0.985)
            .animation(
                reduceMotion ? nil : AppMotion.quick,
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
                // Padding before contentShape so a wrapped Skip label keeps a tap
                // target with room around it rather than one flush to the glyphs.
                .padding(.vertical, AppSpacing.small)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

extension View {
    /// Selection haptic for auth pickers/consent toggles: `.sensoryFeedback` on
    /// iOS 17+, keyed to the value so it fires on change. On iOS 16 the call
    /// site's own change closure supplies the `AppHaptics.selection()` fallback.
    @ViewBuilder
    func authSelectionFeedback<Value: Equatable>(_ value: Value) -> some View {
        if #available(iOS 17, *) {
            self.sensoryFeedback(.selection, trigger: value)
        } else {
            self
        }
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
