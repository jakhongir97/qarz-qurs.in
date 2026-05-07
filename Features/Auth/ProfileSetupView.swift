import SwiftUI

struct ProfileSetupView: View {
    @ObservedObject var viewModel: AuthViewModel
    @EnvironmentObject var appState: AppState
    @FocusState private var isNameFocused: Bool
    var shouldFetchCurrentUser = true
    var autoFocusNameField = false

    var body: some View {
        AuthScaffold(step: 5, totalSteps: 6, showBackButton: true, onBack: { viewModel.goBack() }) { metrics in
            VStack(alignment: .leading, spacing: metrics.sectionSpacing) {
                AuthHeroBadge(icon: "person.crop.circle.badge.plus", metrics: metrics)

                AuthTitleBlock(
                    title: "set_name".localized,
                    subtitle: "name_visible_message".localized,
                    metrics: metrics
                )

                AuthCard(metrics: metrics) {
                    VStack(alignment: .leading, spacing: 8) {
                        AuthFieldLabel("full_name".localized)

                        TextField(
                            "",
                            text: $viewModel.fullName,
                            prompt: Text("enter_full_name".localized).foregroundColor(OnboardingColors.textSecondary)
                        )
                        .font(.system(size: 19, weight: .semibold, design: .rounded))
                        .foregroundStyle(OnboardingColors.textPrimary)
                        .tint(OnboardingColors.textPrimary)
                        .textInputAutocapitalization(.words)
                        .textContentType(.name)
                        .submitLabel(.done)
                        .focused($isNameFocused)
                    }
                }

                AuthErrorText(viewModel.errorMessage)
            }
            .onAppear(perform: handleAppear)
            .onTapGesture(perform: dismissNameFocus)
        } bottom: { metrics in
            VStack(spacing: metrics.bottomSpacing) {
                AuthPrimaryButton(
                    title: "continue".localized,
                    isLoading: viewModel.isLoading,
                    isEnabled: !viewModel.fullName.isEmpty,
                    metrics: metrics,
                    action: continueProfileSetup
                )

                AuthSecondaryButton(title: "skip_for_now".localized, metrics: metrics, action: skipProfileSetup)
            }
        }
        .keyboardToolbar()
    }

    private func handleAppear() {
        if shouldFetchCurrentUser {
            Task { await viewModel.fetchCurrentUser() }
        }
        if autoFocusNameField {
            DispatchQueue.main.async {
                isNameFocused = true
            }
        }
    }

    private func dismissNameFocus() {
        isNameFocused = false
    }

    private func continueProfileSetup() {
        Task { await viewModel.updateProfile(appState: appState) }
    }

    private func skipProfileSetup() {
        Task { await viewModel.skipProfileSetup(appState: appState) }
    }
}
