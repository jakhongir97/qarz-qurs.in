import SwiftUI

struct ProfileSetupView: View {
    @ObservedObject var viewModel: AuthViewModel
    @EnvironmentObject var appState: AppState
    @FocusState private var isNameFocused: Bool
    var shouldFetchCurrentUser = true
    var autoFocusNameField = true

    private var hasValidName: Bool {
        !viewModel.fullName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        AuthScaffold(
            step: 5,
            totalSteps: 6,
            showBackButton: true,
            onBack: goBackToIdentityStep
        ) { metrics in
            VStack(alignment: .leading, spacing: metrics.sectionSpacing) {
                AuthHeroBadge(icon: "person.crop.circle.badge.plus", metrics: metrics)

                AuthTitleBlock(
                    title: "set_name".localized,
                    subtitle: "name_visible_message".localized,
                    metrics: metrics
                )

                AuthCard(metrics: metrics) {
                    VStack(alignment: .leading, spacing: 8) {
                        // This step writes `display_name`, not the legal name —
                        // the passport first/last name is owned by MyID and is
                        // not editable anywhere in the app. Labelling it "Full
                        // name" invited people to retype their passport name and
                        // wonder why it did not stick. Same vocabulary and same
                        // keys as EditNameView, which edits the very same field.
                        AuthFieldCaption("placeholder_display_name".localized)

                        // A name is one logical value, so the field stays a
                        // single line: a vertical (multiline) field turns Return
                        // into a newline, making the Done key — and its
                        // dismiss-on-submit — a no-op.
                        // Routed through the view model's setter rather than bound
                        // straight at `fullName`, so the server's 100-scalar ceiling on
                        // `display_name` is enforced as the person types. A binding
                        // that writes the raw value lets them fill a field that the
                        // save can only refuse — with a codeless 422 that reads as
                        // "profile didn't save" and names no reason.
                        TextField(
                            "",
                            text: Binding(
                                get: { viewModel.fullName },
                                set: { viewModel.setFullName(from: $0) }
                            ),
                            prompt: Text("enter_display_name".localized).foregroundColor(OnboardingColors.textSecondary)
                        )
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(OnboardingColors.textPrimary)
                        .tint(OnboardingColors.textPrimary)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .textContentType(.name)
                        .submitLabel(.done)
                        .focused($isNameFocused)
                        .onSubmit(dismissNameFocus)
                        .lineLimit(1)
                        .frame(minHeight: 44)

                        // Only mention the separate passport name when MyID actually
                        // supplied one. A user who skipped verification has no legal
                        // MyID name yet, so claiming otherwise makes the optional path
                        // look as if it silently verified them.
                        if appState.identityProfileState == .verified {
                            Text("edit_display_name_subtitle".localized)
                                .font(.footnote)
                                .foregroundStyle(OnboardingColors.textTertiary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                AuthErrorText(viewModel.errorMessage)
            }
            .onAppear(perform: handleAppear)
        } bottom: { metrics in
            VStack(spacing: AppSpacing.small) {
                AuthPrimaryButton(
                    title: viewModel.isLoading ? "auth_continuing".localized : "continue".localized,
                    isLoading: viewModel.isLoading,
                    isEnabled: hasValidName,
                    metrics: metrics,
                    action: continueProfileSetup
                )

                AuthSecondaryButton(title: "skip_for_now".localized, metrics: metrics, action: skipProfileSetup)
                    .disabled(viewModel.isLoading)
                    .opacity(viewModel.isLoading ? 0.55 : 1)
            }
        }
    }

    private func handleAppear() {
        if shouldFetchCurrentUser {
            Task { await viewModel.fetchCurrentUser() }
        }
        if autoFocusNameField {
            Task { @MainActor in
                await Task.yield()
                isNameFocused = true
            }
        }
    }

    /// The step had an empty back slot, so "Continue" (which needs a name) and
    /// "Skip for now" were the only exits and the identity step could not be
    /// revisited. Step 4 is only worth returning to while its SDK session is still
    /// alive; once MyID has completed or been skipped the details step is the last
    /// one the user can actually act on.
    private func goBackToIdentityStep() {
        guard !viewModel.isLoading else { return }
        viewModel.go(to: viewModel.myIDSDKSession == nil ? 3 : 4)
    }

    private func dismissNameFocus() {
        isNameFocused = false
        dismissKeyboard()
    }

    private func continueProfileSetup() {
        dismissNameFocus()
        Task { await viewModel.updateProfile(appState: appState) }
    }

    private func skipProfileSetup() {
        dismissNameFocus()
        Task { await viewModel.skipProfileSetup(appState: appState) }
    }
}
