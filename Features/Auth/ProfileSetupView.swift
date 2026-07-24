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
            showBackButton: false,
            onBack: nil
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
                        AuthFieldCaption("full_name".localized)

                        // A name is one logical value, so the field stays a
                        // single line: a vertical (multiline) field turns Return
                        // into a newline, making the Done key — and its
                        // dismiss-on-submit — a no-op.
                        TextField(
                            "",
                            text: $viewModel.fullName,
                            prompt: Text("enter_full_name".localized).foregroundColor(OnboardingColors.textSecondary)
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
