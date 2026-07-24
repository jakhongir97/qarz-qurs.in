import SwiftUI

private enum PhoneCodeField {
    case code
}

struct Step1PhoneView: View {
    @ObservedObject var viewModel: AuthViewModel
    // Re-renders the localized copy immediately when the pre-sign-in
    // language menu changes the app language.
    @ObservedObject private var localization = LocalizationManager.shared
    @Environment(\.authLaunchAnimationActive) private var isLaunchAnimationActive
    @FocusState private var isPhoneFocused: Bool
    @State private var phoneText = ""

    private var canAutoFocusPhone: Bool {
        !isLaunchAnimationActive && !RuntimeEnvironment.isRunningTests
    }

    var body: some View {
        AuthScaffold(
            step: 1,
            totalSteps: 6,
            showBackButton: false,
            onBack: nil
        ) { metrics in
            VStack(alignment: .leading, spacing: metrics.sectionSpacing) {
                AuthHeroBadge(icon: "phone.fill", metrics: metrics)
                    .overlay(alignment: .trailing) {
                        // Language stays choosable before any consent or
                        // identity step, not only in post-login Profile.
                        AuthLanguageMenu()
                    }

                AuthTitleBlock(
                    title: "enter_phone".localized,
                    subtitle: "secure_code_message".localized,
                    metrics: metrics
                )

                AuthCard(metrics: metrics, verticalPadding: AppSpacing.small) {
                    HStack(alignment: .top, spacing: AppSpacing.xSmall) {
                        VStack(alignment: .leading, spacing: 2) {
                            AuthFieldCaption("region".localized)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            Text("+998")
                                .font(.system(.title3, design: .rounded, weight: .semibold))
                                .foregroundStyle(OnboardingColors.textPrimary)
                                .monospacedDigit()
                                .lineLimit(1)
                                .frame(height: 44)
                        }
                        .fixedSize(horizontal: true, vertical: false)

                        Rectangle()
                            .fill(AppColors.tertiaryBackground)
                            .frame(width: 1, height: 52)
                            .padding(.top, AppSpacing.xSmall)

                        VStack(alignment: .leading, spacing: 2) {
                            AuthFieldCaption("phone_number".localized)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            TextField(
                                "",
                                text: $phoneText,
                                prompt: Text("00 000 00 00")
                                    .foregroundColor(OnboardingColors.textSecondary)
                            )
                            .font(.system(.title3, design: .rounded, weight: .semibold))
                            .foregroundStyle(OnboardingColors.textPrimary)
                            .tint(OnboardingColors.textPrimary)
                            .keyboardType(.numberPad)
                            .textContentType(.telephoneNumber)
                            .monospacedDigit()
                            .focused($isPhoneFocused)
                            .lineLimit(1)
                            .frame(height: 44)
                            .accessibilityLabel("phone_number".localized)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                AuthErrorText(viewModel.errorMessage)
            }
        } bottom: { metrics in
            AuthPrimaryButton(
                title: "send_code".localized,
                isLoading: viewModel.isLoading,
                isEnabled: viewModel.canRequestOTP,
                metrics: metrics,
                action: requestOTP
            )
        }
        .onAppear(perform: focusPhoneIfReady)
        .onAppear(perform: syncPhoneText)
        .onChange(of: isLaunchAnimationActive) { _ in
            focusPhoneIfReady()
        }
        .onChange(of: phoneText) { rawValue in
            updatePhoneText(rawValue)
        }
        .onChange(of: viewModel.phone) { _ in
            syncPhoneText()
        }
    }

    private func requestOTP() {
        Task { await viewModel.requestOTP() }
    }

    private func updatePhoneText(_ rawValue: String) {
        viewModel.setPhoneDigits(from: rawValue)
        syncPhoneText()
    }

    private func syncPhoneText() {
        let formatted = viewModel.formattedPhone
        guard phoneText != formatted else { return }
        phoneText = formatted
    }

    private func focusPhoneIfReady() {
        guard canAutoFocusPhone else { return }
        Task { @MainActor in
            await Task.yield()
            guard canAutoFocusPhone else { return }
            isPhoneFocused = true
        }
    }
}

struct Step2PhoneCodeView: View {
    @ObservedObject var viewModel: AuthViewModel
    @FocusState private var focusedField: PhoneCodeField?
    @State private var autoSubmittedCode: String?

    private var otpBinding: Binding<String> {
        Binding(
            get: { viewModel.otpCode },
            set: {
                guard !viewModel.isLoading else { return }
                viewModel.setOTPCode(from: $0)
            }
        )
    }

    var body: some View {
        AuthScaffold(
            step: 2,
            totalSteps: 6,
            showBackButton: true,
            showsBottomSurface: false,
            onBack: goBackToPhone
        ) { metrics in
            VStack(alignment: .leading, spacing: metrics.sectionSpacing) {
                AuthTitleBlock(
                    title: "verify_phone".localized,
                    subtitle: String(format: "enter_code_sent_to".localized, "+998 \(viewModel.formattedPhone)"),
                    metrics: metrics
                )

                ZStack {
                    // Decorative display only; the invisible field below is the
                    // single accessible element so VoiceOver reads one control.
                    OTPRow(code: viewModel.otpCode, metrics: metrics)
                        .opacity(viewModel.isLoading ? 0.28 : 1)
                        .accessibilityHidden(true)

                    TextField("", text: otpBinding)
                        .keyboardType(.numberPad)
                        .textContentType(.oneTimeCode)
                        .focused($focusedField, equals: .code)
                        .foregroundStyle(.clear)
                        .accentColor(.clear)
                        .frame(maxWidth: .infinity, minHeight: metrics.otpBoxHeight)
                        .opacity(0.02)
                        .accessibilityLabel("auth_otp_code".localized)
                        .accessibilityValue(viewModel.otpCode)
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    if !viewModel.isLoading {
                        focusedField = .code
                    }
                }

                if viewModel.isLoading {
                    // Below the digit run — an overlaid spinner reads as a
                    // stray seventh glyph wedged between cells.
                    HStack(spacing: AppSpacing.small) {
                        ProgressView()
                            .tint(AppColors.primary)
                        Text("verify".localized)
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(AuthFlowPalette.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .combine)
                }

                AuthErrorText(viewModel.errorMessage)

                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let remaining = resendSecondsRemaining(at: context.date)
                    AuthSecondaryButton(
                        title: remaining > 0
                            ? String(format: "resend_code_in".localized, remaining)
                            : "resend_code".localized,
                        metrics: metrics,
                        action: resendCode
                    )
                    .monospacedDigit()
                    .disabled(viewModel.isLoading || remaining > 0)
                    .opacity(viewModel.isLoading || remaining > 0 ? 0.55 : 1)
                }
            }
        } bottom: { _ in
            EmptyView()
        }
        .onAppear {
            focusCodeFieldAfterTransition()
            submitOTPIfComplete(viewModel.otpCode)
        }
        .onChange(of: viewModel.otpCode) { code in
            submitOTPIfComplete(code)
        }
    }

    private func focusCodeFieldAfterTransition() {
        guard !RuntimeEnvironment.isRunningTests else { return }
        Task { @MainActor in
            await Task.yield()
            guard viewModel.currentStep == 2 else { return }
            focusedField = .code
        }
    }

    private func submitOTPIfComplete(_ code: String) {
        if code.count < 6 {
            autoSubmittedCode = nil
            return
        }

        guard viewModel.currentStep == 2,
              code.count == 6,
              !viewModel.isLoading,
              autoSubmittedCode != code else {
            return
        }

        autoSubmittedCode = code
        Task {
            await viewModel.verifyOTP()
            guard viewModel.currentStep == 2 else { return }

            if viewModel.errorMessage != nil {
                autoSubmittedCode = nil
            }
        }
    }

    private func goBackToPhone() {
        guard !viewModel.isLoading else { return }
        viewModel.goBack()
    }

    private func resendSecondsRemaining(at date: Date) -> Int {
        guard let availableAt = viewModel.resendAvailableAt else { return 0 }
        return max(0, Int(availableAt.timeIntervalSince(date).rounded(.up)))
    }

    private func resendCode() {
        Task {
            await viewModel.requestOTP()
            focusCodeFieldAfterTransition()
        }
    }
}
