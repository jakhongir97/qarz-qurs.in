import SwiftUI

struct Step1PhoneView: View {
    @ObservedObject var viewModel: AuthViewModel
    @FocusState private var isPhoneFieldFocused: Bool

    private var phoneBinding: Binding<String> {
        Binding(
            get: { viewModel.formattedPhone },
            set: { viewModel.setPhoneDigits(from: $0) }
        )
    }

    var body: some View {
        AuthScaffold(step: 1, totalSteps: 4, showBackButton: false, onBack: nil) { metrics in
            VStack(alignment: .leading, spacing: metrics.sectionSpacing) {
                AuthHeroBadge(icon: "phone.fill", metrics: metrics)

                AuthTitleBlock(
                    title: "enter_phone".localized,
                    subtitle: "secure_code_message".localized,
                    metrics: metrics
                )

                AuthCard(metrics: metrics) {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 6) {
                            AuthFieldLabel("region".localized)
                            Text("+998")
                                .font(.system(size: 19, weight: .semibold, design: .rounded))
                                .foregroundStyle(OnboardingColors.textPrimary)
                                .monospacedDigit()
                        }
                        .frame(width: 88, alignment: .leading)

                        Rectangle()
                            .fill(OnboardingColors.cardFocus)
                            .frame(width: 1, height: metrics.fieldHeight)

                        VStack(alignment: .leading, spacing: 6) {
                            AuthFieldLabel("phone_number".localized)
                            TextField(
                                "",
                                text: phoneBinding,
                                prompt: Text("00 000 00 00").foregroundColor(OnboardingColors.textSecondary.opacity(0.55))
                            )
                            .font(.system(size: 20, weight: .semibold, design: .rounded))
                            .foregroundStyle(OnboardingColors.textPrimary)
                            .monospacedDigit()
                            .lineLimit(1)
                            .keyboardType(.numberPad)
                            .textContentType(.telephoneNumber)
                            .focused($isPhoneFieldFocused)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(height: metrics.fieldHeight)
                }
                .onTapGesture(perform: focusPhoneField)

                AuthErrorText(viewModel.errorMessage)
            }
            .onAppear(perform: requestInitialFocusIfNeeded)
        } bottom: { metrics in
            AuthPrimaryButton(
                title: "send_code".localized,
                isLoading: viewModel.isLoading,
                isEnabled: viewModel.phone.count >= 9,
                metrics: metrics,
                action: requestOTP
            )
        }
        .keyboardToolbar()
    }

    private func focusPhoneField() {
        isPhoneFieldFocused = true
    }

    private func requestInitialFocusIfNeeded() {
        guard !RuntimeEnvironment.isRunningTests else { return }
        DispatchQueue.main.async {
            isPhoneFieldFocused = true
        }
    }

    private func requestOTP() {
        Task { await viewModel.requestOTP() }
    }
}
