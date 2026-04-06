import SwiftUI

struct VerifyOTPView: View {
    @ObservedObject var viewModel: AuthViewModel
    @EnvironmentObject var appState: AppState
    @FocusState private var isOTPFieldFocused: Bool

    private var otpBinding: Binding<String> {
        Binding(
            get: { viewModel.otpCode },
            set: { viewModel.setOTPCode(from: $0) }
        )
    }

    var body: some View {
        AuthScaffold(step: 2, totalSteps: 4, showBackButton: true, onBack: { viewModel.goBack() }) { metrics in
            VStack(alignment: .leading, spacing: metrics.sectionSpacing) {
                AuthHeroBadge(icon: "lock.shield.fill", metrics: metrics)

                AuthTitleBlock(
                    title: "verify_phone".localized,
                    subtitle: String(format: "enter_code_sent_to".localized, "+998 \(viewModel.formattedPhone)"),
                    metrics: metrics
                )

                ZStack {
                    OTPRow(code: viewModel.otpCode, metrics: metrics)

                    TextField("", text: otpBinding)
                        .keyboardType(.numberPad)
                        .textContentType(.oneTimeCode)
                        .focused($isOTPFieldFocused)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .foregroundStyle(.clear)
                        .accentColor(.clear)
                        .frame(maxWidth: .infinity, minHeight: metrics.otpBoxHeight)
                        .opacity(0.02)
                }
                .contentShape(Rectangle())
                .onTapGesture(perform: focusOTPField)

                AuthErrorText(viewModel.errorMessage)
            }
            .onAppear(perform: requestInitialFocusIfNeeded)
        } bottom: { metrics in
            VStack(spacing: metrics.bottomSpacing) {
                AuthSecondaryButton(title: "resend_code".localized, metrics: metrics, action: resendCode)

                AuthPrimaryButton(
                    title: "verify".localized,
                    isLoading: viewModel.isLoading,
                    isEnabled: viewModel.otpCode.count == 6,
                    metrics: metrics,
                    action: verifyCode
                )
            }
        }
        .keyboardToolbar()
    }

    private func focusOTPField() {
        isOTPFieldFocused = true
    }

    private func requestInitialFocusIfNeeded() {
        guard !RuntimeEnvironment.isRunningTests else { return }
        DispatchQueue.main.async {
            isOTPFieldFocused = true
        }
    }

    private func resendCode() {
        Task { await viewModel.requestOTP() }
    }

    private func verifyCode() {
        Task { await viewModel.verifyOTP(appState: appState) }
    }
}
