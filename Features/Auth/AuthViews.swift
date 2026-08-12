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
                    AuthWelcomeView(viewModel: viewModel) {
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
                    // Skip exists HERE, before the passport form. It used to be
                    // impossible: `POST /legal/acceptances` sat inside
                    // `identity.verified`, so only the `myid/session` 201 could
                    // write the acceptance row and a step-3 skip stranded the
                    // session behind a legal gate it could never satisfy. Since
                    // wepay `94a45d0` the route is plain `auth:sanctum`, so
                    // `skipMyIDBeforeSession` posts the ticked documents on the
                    // phone-only token first and completes onboarding only on the
                    // 2xx — a failure stays on this step, inline. The passport
                    // fields remain required for Continue (they feed MyID) and
                    // for nothing else.
                    AuthMyIDDetailsView(
                        viewModel: viewModel,
                        step: 3,
                        totalSteps: 6,
                        onRestart: viewModel.restartVerificationFromPhone,
                        onSkip: {
                            Task { await viewModel.skipMyIDBeforeSession(appState: appState) }
                        }
                    )
                    .transition(.authSlide(viewModel.navDirection, reduceMotion: reduceMotion))
                } else if viewModel.currentStep == 4 {
                    VerifyOTPView(
                        viewModel: viewModel,
                        step: 4,
                        totalSteps: 6,
                        // Close, on the §2.5 wall that says to use a different
                        // number, is the one control that stays live there.
                        onCancel: viewModel.restartVerificationFromPhone,
                        // Step 4 is the only place skip belongs, because it is the
                        // only step reached by a 201 from `myid/session`
                        // (`AuthViewModel.startMyIDSession`; a resume never lands
                        // here — `AppState.normalizedOnboardingResumeStep` maps 4
                        // back to 3 because an SDK session cannot survive process
                        // death). By this frame the acceptance row exists, so leaving
                        // identity for later cannot raise a gate the session is
                        // unable to satisfy. `canSkipMyIDForNow` re-checks it.
                        onSkip: { viewModel.skipMyIDForNow(appState: appState) }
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
            .onChange(of: appState.sessionState) { _ in
                viewModel.bootstrap(appState: appState)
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
                        onCancel: onCancel,
                        // Not a step in a sequence: this sheet is raised by a
                        // user tap on something that needs identity, and
                        // declining it is a supported answer. The "n / N"
                        // counter would say the opposite.
                        showsStepProgress: false
                    )
                    .transition(.authSlide(viewModel.navDirection, reduceMotion: reduceMotion))
                } else {
                    AuthMyIDDetailsView(
                        viewModel: viewModel,
                        onCancel: onCancel,
                        showsStepProgress: false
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

/// The first thing a new user sees: what Qarz Qurs is, why it is worth a phone
/// number, and the agreement that has to be accepted before any of it starts.
///
/// The agreement is here, and not one screen further on, because App Review
/// guideline 1.2 asks for it "before registering or logging in" and build 47 was
/// rejected for collecting it at onboarding step 3 — after the number and after
/// the SMS code. `onContinue` is therefore gated on the tick rather than being
/// the passive "by continuing you agree" the screen used to imply.
struct AuthWelcomeView: View {
    @ObservedObject var viewModel: AuthViewModel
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
            // The CTA is pinned outside the scroll view, so what is left under it
            // is the page's visible height. Used as a MINIMUM, not a height: the
            // two Spacers still center a short page exactly as before, while the
            // agreement card — or one large Dynamic Type step — grows past it and
            // scrolls instead of clipping the tick off the bottom of the screen.
            let bottomSlotHeight = metrics.buttonHeight
                + AppSpacing.small
                + AppSpacing.xSmall
                + metrics.safeAreaBottom
            let contentMinHeight = max(metrics.size.height - bottomSlotHeight, 0)

            ZStack {
                ChatBackground()

                ScrollView {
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

                        // Set the identity requirement before asking for a phone.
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

                        // The gate itself, on a surface card so the agreement reads
                        // as a document rather than as more welcome copy.
                        AuthWelcomeConsentCard(viewModel: viewModel, metrics: metrics)

                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: metrics.contentWidth)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, metrics.horizontalPadding)
                    .padding(.top, metrics.contentTopInset)
                    .padding(.bottom, AppSpacing.large)
                    .frame(minHeight: contentMinHeight)
                }
                .appBoundedScroll()
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                AuthPrimaryButton(
                    title: "auth_get_started".localized,
                    isLoading: viewModel.isLoadingPreAuthLegalDocuments,
                    // Was hard-coded `true`. Apple's 1.2 letter asks for the
                    // agreement to be presented before registering, and a gate the
                    // primary button can walk past is not one.
                    isEnabled: viewModel.hasAcceptedPreAuthLegalTerms
                        && !viewModel.isLoadingPreAuthLegalDocuments,
                    metrics: metrics,
                    action: continueToPhoneEntry
                )
                // A disabled pill with no label change is silent about why. The
                // sighted reader has the unticked box a few points above it; this
                // is the same sentence for a VoiceOver reader, and it goes away
                // once the box answers for itself.
                .accessibilityHint(
                    viewModel.hasAcceptedPreAuthLegalTerms
                        ? ""
                        : "auth_accept_required_terms".localized
                )
                .frame(maxWidth: metrics.contentWidth)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, metrics.horizontalPadding)
                .padding(.top, AppSpacing.small)
                .padding(.bottom, AppSpacing.xSmall)
            }
            .task {
                await viewModel.loadPreAuthLegalDocuments()
            }
        }
    }

    /// Writes the acceptance down before handing off to the phone field.
    ///
    /// Recorded here rather than on every toggle: the record is evidence of an
    /// agreement, and one written for a box being ticked and unticked is evidence
    /// of nothing. `verify-otp` cannot carry it and `POST /legal/acceptances` is
    /// behind the MyID gate, so it waits on device until step 3 can replay it
    /// through `POST /auth/myid/session` — see `PreAuthLegalAcceptance`.
    private func continueToPhoneEntry() {
        viewModel.confirmPreAuthLegalAcceptance()
        onContinue()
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
