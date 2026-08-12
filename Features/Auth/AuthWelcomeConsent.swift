import SwiftUI

/// The agreement, and the tick that unlocks Get Started, on the welcome screen.
///
/// App Review guideline 1.2 asks for the EULA to be "presented to users before
/// registering or logging in", and build 47 shipped consent at onboarding step 3
/// — after the phone number and after the SMS code, i.e. after registering. This
/// card is the fix: it is the first thing above the primary button, it carries an
/// affirmative control rather than a "by continuing you agree" footnote, and the
/// full text opens in the app rather than in Safari.
struct AuthWelcomeConsentCard: View {
    @ObservedObject var viewModel: AuthViewModel
    let metrics: AuthMetrics
    /// Observed even though nothing here reads it directly. Its parent observes
    /// the same object, but neither of this view's inputs changes when the
    /// language does, so SwiftUI had no reason to re-invoke this body — the
    /// agreement card kept the language it was first drawn in while the screen
    /// around it switched. On the one screen whose entire job is informed
    /// consent, that meant ticking a box under text in the wrong language.
    @ObservedObject private var localization = LocalizationManager.shared

    var body: some View {
        AuthCard(metrics: metrics) {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                Text("auth_welcome_agreement_title".localized)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(OnboardingColors.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                if viewModel.preAuthLegalDocuments.isEmpty {
                    // Only ever the first moment of the screen: every terminated
                    // load — success, empty answer, or failure — leaves a document
                    // behind (`AuthViewModel.loadPreAuthLegalDocuments`), so this
                    // state has no error arm and needs no retry.
                    HStack(spacing: AppSpacing.small) {
                        ProgressView()
                        Text("auth_loading_terms".localized)
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(OnboardingColors.textSecondary)
                    }
                } else {
                    ForEach(viewModel.preAuthLegalDocuments) { document in
                        MyIDLegalDocumentSummary(document: document)
                    }

                    if viewModel.preAuthLegalSource == .bundled {
                        // A reader agreeing to a cached document is entitled to know
                        // it is cached. Said plainly and without a retry button: the
                        // gate is not blocked on the network, and the tick is asked
                        // for either way.
                        Text("auth_welcome_terms_offline".localized)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(OnboardingColors.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    consentToggle
                }
            }
        }
    }

    private var consentToggle: some View {
        Toggle(isOn: $viewModel.hasAcceptedPreAuthLegalTerms) {
            Text(acceptanceText)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(OnboardingColors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .toggleStyle(AuthConsentCheckboxToggleStyle())
        .onChange(of: viewModel.hasAcceptedPreAuthLegalTerms) { _ in
            // iOS 16 fallback; iOS 17+ gets the same tap via
            // `.authSelectionFeedback` below. Same shape as the step-3 toggle.
            if #unavailable(iOS 17) { AppHaptics.selection() }
        }
        .authSelectionFeedback(viewModel.hasAcceptedPreAuthLegalTerms)
    }

    /// The server writes the sentence the tick means
    /// (`config/legal.php` `acceptance_text`, which names the zero-tolerance rule
    /// explicitly). The generic fallback is the same one the step-3 toggle and the
    /// re-acceptance gate use, so all three read alike when it is missing.
    private var acceptanceText: String {
        viewModel.preAuthLegalDocuments.first?.display().acceptanceText
            ?? "legal_accept_fallback".localized
    }
}

/// A checkbox, not a switch, for the one control that is legally load-bearing.
///
/// The app's consent controls are otherwise `.appSwitch`
/// (`Core/DesignSystem.swift:953-965`), and this deliberately is not. Two reasons,
/// both about this screen specifically: a switch on a four-line agreement parks a
/// small target at the far right of a tall row, leaving the sentence itself
/// untappable, and a switch reads as a preference — App Review is looking for an
/// affirmative agreement control, which is a box that is ticked.
///
/// Built as a `ToggleStyle` so the call site stays an ordinary `Toggle` binding,
/// and hands VoiceOver a real switch through `accessibilityRepresentation` — a
/// bare `Button` here would announce "button" with no on/off value at all, which
/// on a consent control is the state that matters most. The representation's own
/// `.toggleStyle(.switch)` is load-bearing: without it the inner `Toggle` would
/// inherit this style out of the environment and recurse.
struct AuthConsentCheckboxToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(alignment: .top, spacing: AppSpacing.small) {
                checkbox(isOn: configuration.isOn)

                configuration.label
            }
            // The whole row, agreement sentence included, is the target — and
            // `contentShape` after the padding so the gaps between the box and
            // the text are live rather than dead pixels between two controls.
            .padding(.vertical, AppSpacing.xSmall)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) {
                configuration.label
            }
            .toggleStyle(.switch)
        }
    }

    private func checkbox(isOn: Bool) -> some View {
        Image(systemName: isOn ? "checkmark.square.fill" : "square")
            .font(.title3.weight(.semibold))
            .foregroundStyle(isOn ? AppColors.primary : OnboardingColors.textSecondary)
            // A fixed box so the glyph sits level with the first line of a
            // wrapping sentence rather than hanging above its cap height, and so
            // ticking it cannot reflow the row.
            .frame(width: 26, height: 26)
            .appSymbolBounce(isOn)
            .accessibilityHidden(true)
    }
}
