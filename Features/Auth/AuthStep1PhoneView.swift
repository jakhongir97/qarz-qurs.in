import SwiftUI
import UIKit

private enum PhoneCodeField {
    case code
}

struct Step1PhoneView: View {
    @ObservedObject var viewModel: AuthViewModel
    @Environment(\.authLaunchAnimationActive) private var isLaunchAnimationActive
    @State private var phoneText = ""

    private var phoneBinding: Binding<String> {
        Binding(
            get: { phoneText },
            set: { updatePhoneText($0) }
        )
    }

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
                            PrefixlessPhoneTextField(
                                text: phoneBinding,
                                placeholder: "00 000 00 00",
                                autoFocus: canAutoFocusPhone,
                                focusDelay: 0.72
                            )
                            .frame(height: 30)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(height: metrics.fieldHeight)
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
        .keyboardToolbar()
        .onAppear(perform: syncPhoneText)
        .onChange(of: viewModel.phone) { _ in
            syncPhoneText()
        }
    }

    private func updatePhoneText(_ rawValue: String) {
        let normalized = AuthViewModel.normalizedPhoneDigits(from: rawValue)
        viewModel.setPhoneDigits(from: normalized)
        let formatted = AuthViewModel.formattedPhoneDigits(normalized)
        if phoneText != formatted {
            phoneText = formatted
        }
    }

    private func syncPhoneText() {
        let formatted = AuthViewModel.formattedPhoneDigits(viewModel.phone)
        guard phoneText != formatted else { return }
        phoneText = formatted
    }

    private func requestOTP() {
        dismissKeyboard()
        Task { await viewModel.requestOTP() }
    }
}

struct Step2PhoneCodeView: View {
    @ObservedObject var viewModel: AuthViewModel
    @FocusState private var focusedField: PhoneCodeField?
    @State private var autoSubmittedCode: String?

    private var otpBinding: Binding<String> {
        Binding(
            get: { viewModel.otpCode },
            set: { viewModel.setOTPCode(from: $0) }
        )
    }

    var body: some View {
        AuthScaffold(
            step: 2,
            totalSteps: 6,
            showBackButton: true,
            onBack: goBackToPhone
        ) { metrics in
            VStack(alignment: .leading, spacing: metrics.sectionSpacing) {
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
                        .focused($focusedField, equals: .code)
                        .foregroundStyle(.clear)
                        .accentColor(.clear)
                        .frame(maxWidth: .infinity, minHeight: metrics.otpBoxHeight)
                        .opacity(0.02)
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    focusedField = .code
                }

                if viewModel.isLoading {
                    HStack(spacing: 10) {
                        ProgressView()
                            .tint(AppColors.primary)

                        Text("verify".localized)
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundStyle(OnboardingColors.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                    .accessibilityElement(children: .combine)
                }

                AuthErrorText(viewModel.errorMessage)
            }
        } bottom: { metrics in
            AuthSecondaryButton(title: "resend_code".localized, metrics: metrics, action: resendCode)
                .disabled(viewModel.isLoading)
                .opacity(viewModel.isLoading ? 0.55 : 1)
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
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.42) {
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
            focusedField = .code

            if viewModel.errorMessage != nil {
                autoSubmittedCode = nil
            }
        }
    }

    private func goBackToPhone() {
        focusedField = nil
        dismissKeyboard()
        viewModel.goBack()
    }

    private func resendCode() {
        Task {
            await viewModel.requestOTP()
            focusCodeFieldAfterTransition()
        }
    }
}

private struct PrefixlessPhoneTextField: UIViewRepresentable {
    @Binding var text: String
    let placeholder: String
    let autoFocus: Bool
    let focusDelay: TimeInterval

    func makeUIView(context: Context) -> UITextField {
        let textField = UITextField(frame: .zero)
        textField.delegate = context.coordinator
        textField.keyboardType = .numberPad
        textField.textContentType = .telephoneNumber
        textField.textColor = UIColor(OnboardingColors.textPrimary)
        textField.tintColor = UIColor(OnboardingColors.textPrimary)
        textField.font = UIFont.monospacedDigitSystemFont(ofSize: 20, weight: .semibold)
        textField.adjustsFontSizeToFitWidth = true
        textField.minimumFontSize = 16
        textField.clearButtonMode = .never
        textField.backgroundColor = .clear
        textField.borderStyle = .none
        textField.accessibilityLabel = "phone_number".localized
        textField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        textField.setContentHuggingPriority(.defaultLow, for: .horizontal)
        textField.addTarget(context.coordinator, action: #selector(Coordinator.textDidChange(_:)), for: .editingChanged)
        applyPlaceholder(to: textField)
        context.coordinator.focusIfNeeded(textField)
        return textField
    }

    func updateUIView(_ textField: UITextField, context: Context) {
        context.coordinator.parent = self
        applyPlaceholder(to: textField)

        if textField.text != text {
            textField.text = text
        }

        context.coordinator.focusIfNeeded(textField)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    private func applyPlaceholder(to textField: UITextField) {
        textField.attributedPlaceholder = NSAttributedString(
            string: placeholder,
            attributes: [
                .foregroundColor: UIColor(OnboardingColors.textSecondary.opacity(0.55)),
                .font: UIFont.monospacedDigitSystemFont(ofSize: 20, weight: .semibold)
            ]
        )
    }

    @MainActor
    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: PrefixlessPhoneTextField
        private var didAutoFocus = false

        init(parent: PrefixlessPhoneTextField) {
            self.parent = parent
        }

        func focusIfNeeded(_ textField: UITextField) {
            guard parent.autoFocus else {
                didAutoFocus = false
                return
            }

            guard !didAutoFocus, !textField.isFirstResponder else { return }
            didAutoFocus = true

            DispatchQueue.main.asyncAfter(deadline: .now() + parent.focusDelay) { [weak self, weak textField] in
                guard let self,
                      self.parent.autoFocus,
                      let textField,
                      textField.window != nil,
                      !textField.isFirstResponder else {
                    return
                }

                textField.becomeFirstResponder()
            }
        }

        func textFieldDidEndEditing(_ textField: UITextField) {
            applySanitizedText(from: textField.text ?? "", to: textField)
        }

        @objc func textDidChange(_ textField: UITextField) {
            applySanitizedText(from: textField.text ?? "", to: textField)
        }

        func textField(
            _ textField: UITextField,
            shouldChangeCharactersIn range: NSRange,
            replacementString string: String
        ) -> Bool {
            let current = textField.text ?? ""
            guard let textRange = Range(range, in: current) else { return false }

            let rawValue = current.replacingCharacters(in: textRange, with: string)
            applySanitizedText(from: rawValue, to: textField)
            return false
        }

        private func applySanitizedText(from rawValue: String, to textField: UITextField) {
            let normalized = AuthViewModel.normalizedPhoneDigits(from: rawValue)
            let formatted = AuthViewModel.formattedPhoneDigits(normalized)

            if parent.text != formatted {
                parent.text = formatted
            }

            if textField.text != formatted {
                textField.text = formatted
            }

            let end = textField.endOfDocument
            textField.selectedTextRange = textField.textRange(from: end, to: end)
        }
    }
}
