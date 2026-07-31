import SwiftUI

struct RequestOTPView: View {
    @StateObject private var viewModel = AuthViewModel()
    @EnvironmentObject var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasSeenWelcome = false

    // One screen of value proposition before the phone ask: the welcome page
    // shows only ahead of step 1, never when onboarding resumes mid-flow.
    private var showsWelcome: Bool {
        !hasSeenWelcome && viewModel.currentStep == 1
    }

    var body: some View {
        NavigationStack {
            ZStack {
                if showsWelcome {
                    AuthWelcomeView {
                        hasSeenWelcome = true
                    }
                    .transition(.authSlide(.forward, reduceMotion: reduceMotion))
                } else if viewModel.currentStep == 1 {
                    Step1PhoneView(viewModel: viewModel)
                        .transition(.authSlide(viewModel.navDirection, reduceMotion: reduceMotion))
                } else if viewModel.currentStep == 2 {
                    Step2PhoneCodeView(viewModel: viewModel)
                        .transition(.authSlide(viewModel.navDirection, reduceMotion: reduceMotion))
                } else if viewModel.currentStep == 3 {
                    // No "skip for now" on either identity step: MyID completion is
                    // the only thing that mints a bearer, so skipping it leaves the
                    // name and contacts steps calling `auth:sanctum` routes with no
                    // token. Starting over from the number is the honest exit.
                    AuthMyIDDetailsView(
                        viewModel: viewModel,
                        step: 3,
                        totalSteps: 6,
                        onRestart: viewModel.restartVerificationFromPhone
                    )
                    .transition(.authSlide(viewModel.navDirection, reduceMotion: reduceMotion))
                } else if viewModel.currentStep == 4 {
                    VerifyOTPView(
                        viewModel: viewModel,
                        step: 4,
                        totalSteps: 6,
                        // Close, on the §2.5 wall that says to use a different
                        // number, is the one control that stays live there.
                        onCancel: viewModel.restartVerificationFromPhone
                    )
                    .transition(.authSlide(viewModel.navDirection, reduceMotion: reduceMotion))
                } else if viewModel.currentStep == 5 {
                    ProfileSetupView(viewModel: viewModel)
                        .transition(.authSlide(viewModel.navDirection, reduceMotion: reduceMotion))
                } else {
                    Step4ContactsSyncView(viewModel: viewModel)
                        .transition(.authSlide(viewModel.navDirection, reduceMotion: reduceMotion))
                }
            }
            .animation(
                reduceMotion ? AppMotion.quick : AppMotion.emphasized,
                value: viewModel.currentStep
            )
            .animation(
                reduceMotion ? AppMotion.quick : AppMotion.emphasized,
                value: hasSeenWelcome
            )
            .toolbar(.hidden, for: .navigationBar)
            .onAppear {
                viewModel.bootstrap(appState: appState)
            }
            .onChange(of: appState.sessionState) { state in
                if case .signedOut = state {
                    viewModel.bootstrap(appState: appState)
                }
            }
        }
    }
}

/// MyID is intentionally separate from sign-in: an authenticated user enters
/// this two-step flow from Profile or when a protected money action needs it.
struct IdentityVerificationFlowView: View {
    @StateObject private var viewModel = AuthViewModel()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let onVerified: () -> Void
    let onCancel: () -> Void

    init(
        onVerified: @escaping () -> Void = {},
        onCancel: @escaping () -> Void = {}
    ) {
        self.onVerified = onVerified
        self.onCancel = onCancel
    }

    var body: some View {
        NavigationStack {
            ZStack {
                if viewModel.currentStep == 4 {
                    VerifyOTPView(
                        viewModel: viewModel,
                        onVerified: onVerified,
                        onCancel: onCancel
                    )
                    .transition(.authSlide(viewModel.navDirection, reduceMotion: reduceMotion))
                } else {
                    AuthMyIDDetailsView(
                        viewModel: viewModel,
                        onCancel: onCancel
                    )
                    .transition(.authSlide(viewModel.navDirection, reduceMotion: reduceMotion))
                }
            }
            .animation(
                reduceMotion ? AppMotion.quick : AppMotion.emphasized,
                value: viewModel.currentStep
            )
            .toolbar(.hidden, for: .navigationBar)
            .onAppear {
                guard viewModel.currentStep != 3, viewModel.currentStep != 4 else { return }
                viewModel.go(to: 3)
            }
        }
    }
}

/// The first thing a new user sees: what Qarz Qurs is and why it is worth a
/// phone number — before any field, consent, or identity step.
struct AuthWelcomeView: View {
    let onContinue: () -> Void
    @ObservedObject private var localization = LocalizationManager.shared

    // One constant, one test. This used to be an inlined mirror of
    // ProfileLegalSupport.privacyPolicyURL to keep Auth from reaching into the
    // Profile feature — but the two could drift, and the only test covered the
    // Profile copy, leaving the URL App Review actually sees on the welcome
    // screen unasserted. Both live in one app module, so the coupling is
    // nominal and the duplication was not.
    private static var privacyPolicyURL: URL { ProfileLegalSupport.privacyPolicyURL }

    var body: some View {
        GeometryReader { geo in
            let metrics = AuthMetrics(
                size: geo.size,
                safeAreaTop: geo.safeAreaInsets.top,
                safeAreaBottom: geo.safeAreaInsets.bottom
            )

            ZStack {
                ChatBackground()

                VStack(alignment: .leading, spacing: metrics.sectionSpacing) {
                    HStack {
                        Spacer()
                        AuthLanguageMenu()
                    }

                    Spacer(minLength: 0)

                    VStack(alignment: .leading, spacing: metrics.isCondensed ? AppSpacing.large : AppSpacing.xLarge) {
                        QarzQursLogo(size: metrics.isCondensed ? 34 : 40, variant: .lockup)
                            .foregroundStyle(AppColors.onPrimary)

                        Text("auth_welcome_value".localized)
                            .font(.system(.title3, design: .rounded, weight: .semibold))
                            .foregroundStyle(AppColors.onPrimary)
                            .lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, metrics.cardPaddingHorizontal)
                    .padding(.vertical, metrics.isCondensed ? AppSpacing.xLarge : AppSpacing.xxLarge)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: metrics.cardRadius, style: .continuous)
                            .fill(AppColors.primary)
                    )
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Qarz Qurs. \("auth_welcome_value".localized)")

                    // Set the expectation up front: MyID is optional for
                    // sign-in and requested once when money features need it.
                    // The privacy policy remains reachable before sign-in.
                    //
                    // This block is a SIBLING of the primary-filled card above,
                    // so it sits on AppColors.background, not on the accent
                    // fill. It must use on-page ink: onPrimary here was the
                    // inverse ink for the card and rendered at ~1.05:1 in light
                    // mode and at exactly 1:1 in dark mode (onPrimary dark and
                    // background dark are both #151311), i.e. invisible.
                    VStack(alignment: .leading, spacing: AppSpacing.small) {
                        HStack(alignment: .firstTextBaseline, spacing: AppSpacing.xSmall) {
                            Image(systemName: "person.text.rectangle")
                                .accessibilityHidden(true)

                            Text("auth_welcome_requirements".localized)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(AppColors.textSecondary)

                        Link(destination: Self.privacyPolicyURL) {
                            HStack(spacing: AppSpacing.xSmall) {
                                Text("privacy_policy".localized)
                                Image(systemName: "arrow.up.right")
                                    .font(.caption2.weight(.bold))
                            }
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(AppColors.primary)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .accessibilityHint("privacy_policy_link_hint".localized)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Spacer(minLength: 0)
                }
                .frame(maxWidth: metrics.contentWidth)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, metrics.horizontalPadding)
                .padding(.top, metrics.contentTopInset)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                AuthPrimaryButton(
                    title: "auth_get_started".localized,
                    isLoading: false,
                    isEnabled: true,
                    metrics: metrics,
                    action: onContinue
                )
                .frame(maxWidth: metrics.contentWidth)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, metrics.horizontalPadding)
                .padding(.top, AppSpacing.small)
                .padding(.bottom, AppSpacing.xSmall)
            }
        }
    }
}

/// Compact globe menu so the app language can be changed before sign-in —
/// the Profile switcher is only reachable after the whole onboarding.
struct AuthLanguageMenu: View {
    @ObservedObject private var localization = LocalizationManager.shared

    var body: some View {
        Menu {
            Picker("language_title".localized, selection: $localization.language) {
                ForEach(LocalizationManager.Language.allCases, id: \.self) { language in
                    Text(language.displayName).tag(language)
                }
            }
        } label: {
            HStack(spacing: AppSpacing.xSmall) {
                Image(systemName: "globe")
                Text(localization.language.displayName)
            }
            // `.footnote` on a control that changes the language of every screen
            // after it read as decoration; the menu is a primary affordance before
            // sign-in, so it carries the app's normal secondary control size.
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(OnboardingColors.textSecondary)
            .padding(.horizontal, AppSpacing.small)
            .padding(.vertical, AppSpacing.xSmall)
            // A floating control over the hero/welcome art: Liquid Glass on
            // iOS 26, an opaque warm pill with a hairline below, so the
            // language affordance stays legible over colored content.
            .appGlass(in: Capsule())
            .contentShape(Capsule())
        }
        .accessibilityLabel("language_title".localized)
        .onChange(of: localization.language) { _ in
            // iOS 16 fallback; iOS 17+ gets the tap via `.authSelectionFeedback`.
            if #unavailable(iOS 17) { AppHaptics.selection() }
        }
        .authSelectionFeedback(localization.language)
    }
}
