import SwiftUI
import UIKit

private enum MyIDDetailsField {
    case birthDate
    case passData
}

struct AuthMyIDDetailsView: View {
    @ObservedObject var viewModel: AuthViewModel
    @State private var focusedField: MyIDDetailsField?
    @State private var birthDateDigits = ""
    @State private var passDataText = ""

    private var birthDateBinding: Binding<String> {
        Binding(
            get: { birthDateDigits },
            set: { updateBirthDate($0) }
        )
    }

    private var passDataBinding: Binding<String> {
        Binding(
            get: { passDataText },
            set: { updatePassData($0) }
        )
    }

    private var isBirthDateComplete: Bool {
        birthDateDigits.count == 8
    }

    private var isBirthDateValid: Bool {
        AuthViewModel.isValidMyIDBirthDate(formattedBirthDateText)
    }

    private var formattedBirthDateText: String {
        AuthViewModel.formattedBirthDateInput(from: birthDateDigits)
    }

    private var isPassDataValid: Bool {
        AuthViewModel.isValidMyIDPassData(passDataText)
    }

    private var primaryButtonTitle: String {
        if !isBirthDateComplete { return "Enter birth date" }
        if !isBirthDateValid { return "Check birth date" }
        if passDataText.count < 9 { return "Enter passport data" }
        if !isPassDataValid { return "Use format AD1234567" }
        if !viewModel.acceptedLegalTerms { return "Accept terms to continue" }
        return "Continue to MyID"
    }

    var body: some View {
        AuthScaffold(
            step: 3,
            totalSteps: 6,
            showBackButton: true,
            showLogo: true,
            showsBottomSurface: true,
            onBack: { viewModel.goBack() }
        ) { metrics in
            VStack(alignment: .leading, spacing: metrics.sectionSpacing) {
                AuthTitleBlock(
                    title: "Verify with MyID",
                    subtitle: "Enter the passport details you will use in MyID.",
                    metrics: metrics
                )

                AuthCard(metrics: metrics) {
                    VStack(alignment: .leading, spacing: 16) {
                        MyIDInputRow(
                            icon: "calendar",
                            title: "Date of birth",
                            text: birthDateBinding,
                            prompt: "YYYY-MM-DD",
                            isComplete: isBirthDateValid,
                            inputKind: .birthDate,
                            focusedField: $focusedField,
                            field: .birthDate
                        )

                        Rectangle()
                            .fill(OnboardingColors.cardFocus)
                            .frame(height: 1)

                        MyIDInputRow(
                            icon: "person.text.rectangle",
                            title: "Passport data",
                            text: passDataBinding,
                            prompt: "AD1234567",
                            isComplete: isPassDataValid,
                            inputKind: .passport,
                            focusedField: $focusedField,
                            field: .passData
                        )
                    }
                }

                AuthCard(metrics: metrics) {
                    VStack(alignment: .leading, spacing: 14) {
                        if viewModel.isLoading && viewModel.requiredLegalDocuments.isEmpty {
                            HStack(spacing: 10) {
                                ProgressView()
                                Text("Loading terms...")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(OnboardingColors.textSecondary)
                            }
                        } else if viewModel.requiredLegalDocuments.isEmpty {
                            Text("No required legal documents were returned for auth.")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(OnboardingColors.textSecondary)
                        } else {
                            ForEach(viewModel.requiredLegalDocuments) { document in
                                MyIDLegalDocumentSummary(document: document)
                            }
                        }

                        Toggle(isOn: $viewModel.acceptedLegalTerms) {
                            Text(viewModel.requiredLegalDocuments.first?.acceptanceText ?? "I have read and accept the required terms.")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(OnboardingColors.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .toggleStyle(.switch)
                    }
                }

                AuthErrorText(viewModel.errorMessage)
            }
            .task {
                await viewModel.loadRequiredLegalDocuments()
            }
        } bottom: { metrics in
            AuthPrimaryButton(
                title: primaryButtonTitle,
                isLoading: viewModel.isLoading,
                isEnabled: viewModel.canStartMyIDSession,
                metrics: metrics,
                action: startMyID
            )
        }
        .keyboardToolbar()
        .onAppear {
            syncInputFields()
            focusBirthDateFirst()
        }
        .onChange(of: viewModel.myIDBirthDate) { newValue in
            let digits = Self.birthDateDigits(from: newValue)
            guard birthDateDigits != digits else { return }
            birthDateDigits = digits
        }
        .onChange(of: viewModel.myIDPassData) { newValue in
            guard passDataText != newValue else { return }
            passDataText = newValue
        }
    }

    private func startMyID() {
        Task { await viewModel.startMyIDSession() }
    }

    private func syncInputFields() {
        birthDateDigits = Self.birthDateDigits(from: viewModel.myIDBirthDate)
        passDataText = viewModel.myIDPassData
    }

    private func focusBirthDateFirst() {
        focusedField = .birthDate
    }

    private func updateBirthDate(_ rawValue: String) {
        let previousCount = birthDateDigits.count
        let digits = Self.birthDateDigits(from: rawValue)
        let formatted = AuthViewModel.formattedBirthDateInput(from: digits)
        let shouldMoveToPassport = previousCount < 8 && AuthViewModel.isValidMyIDBirthDate(formatted)
        birthDateDigits = digits
        viewModel.setMyIDBirthDate(from: formatted)

        if shouldMoveToPassport {
            DispatchQueue.main.async {
                focusedField = .passData
            }
        }
    }

    private static func birthDateDigits(from rawValue: String) -> String {
        String(rawValue.filter(\.isNumber).prefix(8))
    }

    private func updatePassData(_ rawValue: String) {
        let normalized = AuthViewModel.normalizedPassDataInput(from: rawValue)
        passDataText = normalized
        viewModel.setMyIDPassData(from: normalized)
    }
}

private struct MyIDLegalDocumentSummary: View {
    let document: LegalDocument

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(document.title)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(OnboardingColors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            if let summary = document.summary {
                ForEach(summary, id: \.self) { item in
                    Text("• \(item)")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(OnboardingColors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if let body = document.body?.trimmingCharacters(in: .whitespacesAndNewlines),
               !body.isEmpty {
                DisclosureGroup("Full terms") {
                    Text(body)
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(OnboardingColors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                        .padding(.top, 8)
                }
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(OnboardingColors.textPrimary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private enum MyIDInputKind {
    case birthDate
    case passport

    func normalizedText(from rawValue: String) -> String {
        switch self {
        case .birthDate:
            return String(rawValue.filter(\.isNumber).prefix(8))
        case .passport:
            return AuthViewModel.normalizedPassDataInput(from: rawValue)
        }
    }

    func displayText(for normalizedValue: String) -> String {
        switch self {
        case .birthDate:
            return AuthViewModel.formattedBirthDateInput(from: normalizedValue)
        case .passport:
            return normalizedValue
        }
    }

    func keyboardType(for normalizedValue: String) -> UIKeyboardType {
        switch self {
        case .birthDate:
            return .numberPad
        case .passport:
            return normalizedValue.count < 2 ? .asciiCapable : .numberPad
        }
    }

    var autocapitalizationType: UITextAutocapitalizationType {
        switch self {
        case .birthDate:
            return .none
        case .passport:
            return .allCharacters
        }
    }
}

private struct MyIDInputRow: View {
    let icon: String
    let title: String
    @Binding var text: String
    let prompt: String
    let isComplete: Bool
    let inputKind: MyIDInputKind
    let focusedField: Binding<MyIDDetailsField?>
    let field: MyIDDetailsField

    private var isFocused: Bool {
        focusedField.wrappedValue == field
    }

    init(
        icon: String,
        title: String,
        text: Binding<String>,
        prompt: String,
        isComplete: Bool,
        inputKind: MyIDInputKind,
        focusedField: Binding<MyIDDetailsField?>,
        field: MyIDDetailsField
    ) {
        self.icon = icon
        self.title = title
        _text = text
        self.prompt = prompt
        self.isComplete = isComplete
        self.inputKind = inputKind
        self.focusedField = focusedField
        self.field = field
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(isFocused ? AppColors.primary : OnboardingColors.textSecondary)
                .frame(width: 32, height: 44)

            VStack(alignment: .leading, spacing: 7) {
                AuthFieldLabel(title)

                MyIDMaskedTextField(
                    text: $text,
                    placeholder: prompt,
                    inputKind: inputKind,
                    isFocused: isFocused,
                    onFocusChange: updateFocus(isActive:)
                )
                .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                .accessibilityValue(inputKind.displayText(for: text))
            }

            Image(systemName: isComplete ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(isComplete ? AppColors.success : OnboardingColors.textSecondary.opacity(0.45))
                .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            focusedField.wrappedValue = field
        }
    }

    private func updateFocus(isActive: Bool) {
        if isActive {
            focusedField.wrappedValue = field
        } else if focusedField.wrappedValue == field {
            focusedField.wrappedValue = nil
        }
    }
}

private struct MyIDMaskedTextField: UIViewRepresentable {
    @Binding var text: String
    let placeholder: String
    let inputKind: MyIDInputKind
    let isFocused: Bool
    let onFocusChange: (Bool) -> Void

    func makeUIView(context: Context) -> UITextField {
        let textField = UITextField(frame: .zero)
        textField.delegate = context.coordinator
        textField.textColor = UIColor(OnboardingColors.textPrimary)
        textField.tintColor = UIColor(OnboardingColors.textPrimary)
        textField.font = UIFont.monospacedDigitSystemFont(ofSize: 20, weight: .semibold)
        textField.adjustsFontSizeToFitWidth = true
        textField.minimumFontSize = 15
        textField.clearButtonMode = .never
        textField.backgroundColor = .clear
        textField.borderStyle = .none
        textField.autocorrectionType = .no
        textField.spellCheckingType = .no
        textField.smartDashesType = .no
        textField.smartQuotesType = .no
        textField.smartInsertDeleteType = .no
        textField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        textField.setContentHuggingPriority(.defaultLow, for: .horizontal)
        applyConfiguration(to: textField)
        context.coordinator.applyCurrentValue(to: textField)
        context.coordinator.syncFocus(on: textField)
        return textField
    }

    func updateUIView(_ textField: UITextField, context: Context) {
        context.coordinator.parent = self
        applyConfiguration(to: textField)
        context.coordinator.applyCurrentValue(to: textField)
        context.coordinator.syncFocus(on: textField)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    private func applyConfiguration(to textField: UITextField) {
        let keyboardType = inputKind.keyboardType(for: text)
        if textField.keyboardType != keyboardType {
            textField.keyboardType = keyboardType
            if textField.isFirstResponder {
                textField.reloadInputViews()
            }
        }

        textField.autocapitalizationType = inputKind.autocapitalizationType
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
        var parent: MyIDMaskedTextField

        init(parent: MyIDMaskedTextField) {
            self.parent = parent
        }

        func applyCurrentValue(to textField: UITextField) {
            let displayText = parent.inputKind.displayText(for: parent.text)
            guard textField.text != displayText else { return }
            textField.text = displayText
            moveCursorToEnd(in: textField)
        }

        func syncFocus(on textField: UITextField) {
            if parent.isFocused, !textField.isFirstResponder {
                DispatchQueue.main.async { [weak self, weak textField] in
                    guard let self,
                          self.parent.isFocused,
                          let textField,
                          textField.window != nil,
                          !textField.isFirstResponder else {
                        return
                    }

                    textField.becomeFirstResponder()
                }
            } else if !parent.isFocused, textField.isFirstResponder {
                DispatchQueue.main.async { [weak textField] in
                    textField?.resignFirstResponder()
                }
            }
        }

        func textFieldDidBeginEditing(_ textField: UITextField) {
            parent.onFocusChange(true)
            moveCursorToEnd(in: textField)
        }

        func textFieldShouldBeginEditing(_ textField: UITextField) -> Bool {
            parent.onFocusChange(true)
            return true
        }

        func textFieldDidEndEditing(_ textField: UITextField) {
            parent.onFocusChange(false)
        }

        func textField(
            _ textField: UITextField,
            shouldChangeCharactersIn range: NSRange,
            replacementString string: String
        ) -> Bool {
            let current = textField.text ?? ""
            guard let textRange = Range(range, in: current) else { return false }

            let rawValue = current.replacingCharacters(in: textRange, with: string)
            apply(rawValue: rawValue, to: textField)
            return false
        }

        private func apply(rawValue: String, to textField: UITextField) {
            let normalized = parent.inputKind.normalizedText(from: rawValue)
            let displayText = parent.inputKind.displayText(for: normalized)

            if parent.text != normalized {
                parent.text = normalized
            }

            if textField.text != displayText {
                textField.text = displayText
            }

            let keyboardType = parent.inputKind.keyboardType(for: normalized)
            if textField.keyboardType != keyboardType {
                textField.keyboardType = keyboardType
                textField.reloadInputViews()
            }

            moveCursorToEnd(in: textField)
        }

        private func moveCursorToEnd(in textField: UITextField) {
            let end = textField.endOfDocument
            textField.selectedTextRange = textField.textRange(from: end, to: end)
        }
    }
}
