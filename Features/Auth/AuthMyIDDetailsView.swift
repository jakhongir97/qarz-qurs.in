import SwiftUI
import UIKit

private enum MyIDDetailsField: Hashable {
    case birthDate
    case passData
}

struct AuthMyIDDetailsView: View {
    @ObservedObject var viewModel: AuthViewModel
    @FocusState private var focusedField: MyIDDetailsField?
    @State private var birthDateDigits = ""
    @State private var passDataText = ""

    private var birthDateBinding: Binding<String> {
        Binding(
            get: { formattedBirthDateText },
            set: { updateBirthDate($0) }
        )
    }

    private var passDataBinding: Binding<String> {
        Binding(
            get: { passDataText },
            set: { updatePassData($0) }
        )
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

    private var inlineValidationMessage: String? {
        if birthDateDigits.count == 8 && !isBirthDateValid {
            return "auth_birth_date_format_error".localized
        }
        if isBirthDateValid && passDataText.count == 9 && !isPassDataValid {
            return "auth_passport_format_error".localized
        }
        if isBirthDateValid && isPassDataValid && !viewModel.acceptedLegalTerms {
            return "auth_accept_required_terms".localized
        }
        return nil
    }

    private var focusedContent: AuthScrollTarget? {
        switch focusedField {
        case .birthDate: .birthDate
        case .passData: .passport
        case nil: nil
        }
    }

    var body: some View {
        AuthScaffold(
            step: 3,
            totalSteps: 6,
            showBackButton: true,
            showLogo: true,
            showsBottomSurface: true,
            focusedContent: focusedContent,
            onBack: goBack
        ) { metrics in
            VStack(alignment: .leading, spacing: metrics.sectionSpacing) {
                AuthTitleBlock(
                    title: "auth_verify_with_myid".localized,
                    subtitle: "auth_myid_details_subtitle".localized,
                    metrics: metrics
                )

                AuthCard(metrics: metrics) {
                    VStack(alignment: .leading, spacing: AppSpacing.large) {
                        MyIDInputRow(
                            icon: "calendar",
                            title: "auth_date_of_birth".localized,
                            text: birthDateBinding,
                            prompt: "DD.MM.YYYY",
                            isComplete: isBirthDateValid,
                            inputKind: .birthDate,
                            focusedField: $focusedField,
                            field: .birthDate
                        )
                        .id(AuthScrollTarget.birthDate)

                        Rectangle()
                            .fill(AppColors.tertiaryBackground)
                            .frame(height: 1)

                        MyIDInputRow(
                            icon: "person.text.rectangle",
                            title: "auth_passport_data".localized,
                            text: passDataBinding,
                            prompt: "AD1234567",
                            isComplete: isPassDataValid,
                            inputKind: .passport,
                            focusedField: $focusedField,
                            field: .passData
                        )
                        .id(AuthScrollTarget.passport)
                    }
                }

                AuthCard(metrics: metrics) {
                    VStack(alignment: .leading, spacing: AppSpacing.large) {
                        if viewModel.isLoading && viewModel.requiredLegalDocuments.isEmpty {
                            HStack(spacing: 10) {
                                ProgressView()
                                Text("auth_loading_terms".localized)
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(OnboardingColors.textSecondary)
                            }
                        } else if viewModel.requiredLegalDocuments.isEmpty {
                            Text("auth_no_legal_documents".localized)
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(OnboardingColors.textSecondary)
                        } else {
                            ForEach(viewModel.requiredLegalDocuments) { document in
                                MyIDLegalDocumentSummary(document: document)
                            }
                        }

                        Toggle(isOn: $viewModel.acceptedLegalTerms) {
                            Text(viewModel.requiredLegalDocuments.first?.acceptanceText ?? "legal_accept_fallback".localized)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(OnboardingColors.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .toggleStyle(.switch)
                        .tint(AppColors.primary)
                    }
                }

                if let inlineValidationMessage {
                    Text(inlineValidationMessage)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(OnboardingColors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("auth_inline_validation")
                }

                AuthErrorText(viewModel.errorMessage)
            }
            .task {
                await viewModel.loadRequiredLegalDocuments()
            }
        } bottom: { metrics in
            AuthPrimaryButton(
                title: "continue".localized,
                isLoading: viewModel.isLoading,
                isEnabled: viewModel.canStartMyIDSession,
                metrics: metrics,
                action: startMyID
            )
        }
        .onAppear {
            syncInputFields()
        }
        .task {
            await focusBirthDateAfterTransition()
        }
        .onChange(of: viewModel.myIDBirthDate) { newValue in
            guard focusedField != .birthDate else { return }
            let digits = AuthViewModel.birthDateInputDigits(from: newValue)
            guard birthDateDigits != digits else { return }
            birthDateDigits = digits
        }
        .onChange(of: viewModel.myIDPassData) { newValue in
            guard passDataText != newValue else { return }
            passDataText = newValue
        }
    }

    private func startMyID() {
        focusedField = nil
        dismissKeyboard()
        Task { await viewModel.startMyIDSession() }
    }

    private func goBack() {
        guard !viewModel.isLoading else { return }
        viewModel.go(to: 1)
    }

    private func syncInputFields() {
        birthDateDigits = AuthViewModel.birthDateInputDigits(from: viewModel.myIDBirthDate)
        passDataText = viewModel.myIDPassData
    }

    private func focusBirthDateAfterTransition() async {
        guard !RuntimeEnvironment.isRunningTests else { return }
        await Task.yield()
        guard !Task.isCancelled, viewModel.currentStep == 3 else { return }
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
        AuthViewModel.birthDateInputDigits(from: rawValue)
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
                .font(.headline.weight(.bold))
                .foregroundStyle(OnboardingColors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            if let summary = document.summary {
                ForEach(summary, id: \.self) { item in
                    Text("• \(item)")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(OnboardingColors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if let body = document.body?.trimmingCharacters(in: .whitespacesAndNewlines),
               !body.isEmpty {
                DisclosureGroup("auth_full_terms".localized) {
                    Text(body)
                        .font(.footnote)
                        .foregroundStyle(OnboardingColors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                        .padding(.top, 8)
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(OnboardingColors.textPrimary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private enum MyIDInputKind {
    case birthDate
    case passport
}

private struct MyIDInputRow: View {
    let icon: String
    let title: String
    @Binding var text: String
    let prompt: String
    let isComplete: Bool
    let inputKind: MyIDInputKind
    let focusedField: FocusState<MyIDDetailsField?>.Binding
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
        focusedField: FocusState<MyIDDetailsField?>.Binding,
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
                .font(.body.weight(.semibold))
                .foregroundStyle(isFocused ? AppColors.primary : OnboardingColors.textSecondary)
                .frame(width: 32, height: 44)

            VStack(alignment: .leading, spacing: 7) {
                AuthFieldCaption(title)

                inputField
            }

            Image(systemName: isComplete ? "checkmark.circle.fill" : "circle")
                .font(.title3.weight(.semibold))
                .foregroundStyle(isComplete ? AppColors.success : OnboardingColors.textSecondary.opacity(0.45))
                .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            focusedField.wrappedValue = field
        }
    }

    @ViewBuilder
    private var inputField: some View {
        switch inputKind {
        case .birthDate:
            TextField(
                "",
                text: $text,
                prompt: Text(prompt)
                    .foregroundColor(OnboardingColors.textSecondary.opacity(0.55))
            )
            .font(.system(.title3, design: .rounded, weight: .semibold))
            .foregroundStyle(OnboardingColors.textPrimary)
            .tint(OnboardingColors.textPrimary)
            .keyboardType(.numberPad)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .monospacedDigit()
            .focused(focusedField, equals: field)
            .submitLabel(.next)
            .onSubmit(advanceFocus)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .accessibilityLabel(title)

        case .passport:
            MyIDPassportTextField(
                text: $text,
                placeholder: prompt,
                accessibilityLabel: title,
                isFocused: isFocused,
                onFocusChange: updateFocus
            )
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        }
    }

    private func updateFocus(_ isActive: Bool) {
        if isActive {
            focusedField.wrappedValue = field
        } else if focusedField.wrappedValue == field {
            focusedField.wrappedValue = nil
        }
    }

    private func advanceFocus() {
        switch field {
        case .birthDate:
            focusedField.wrappedValue = .passData
        case .passData:
            focusedField.wrappedValue = nil
        }
    }
}

private struct MyIDPassportTextField: UIViewRepresentable {
    @Binding var text: String
    let placeholder: String
    let accessibilityLabel: String
    let isFocused: Bool
    let onFocusChange: (Bool) -> Void

    func makeUIView(context: Context) -> UITextField {
        let textField = UITextField(frame: .zero)
        textField.delegate = context.coordinator
        textField.backgroundColor = .clear
        textField.borderStyle = .none
        textField.clearButtonMode = .never
        textField.autocorrectionType = .no
        textField.spellCheckingType = .no
        textField.smartDashesType = .no
        textField.smartQuotesType = .no
        textField.smartInsertDeleteType = .no
        textField.autocapitalizationType = .allCharacters
        textField.adjustsFontForContentSizeCategory = true
        textField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        textField.setContentHuggingPriority(.defaultLow, for: .horizontal)
        configureAppearance(of: textField)
        context.coordinator.applyExternalValue(to: textField)
        context.coordinator.applyKeyboard(to: textField, reloadIfNeeded: false)
        context.coordinator.syncFocus(on: textField)
        return textField
    }

    func updateUIView(_ textField: UITextField, context: Context) {
        context.coordinator.parent = self
        configureAppearance(of: textField)
        context.coordinator.applyExternalValue(to: textField)
        context.coordinator.applyKeyboard(to: textField, reloadIfNeeded: true)
        context.coordinator.syncFocus(on: textField)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    private func configureAppearance(of textField: UITextField) {
        let baseFont = UIFont.systemFont(ofSize: 20, weight: .semibold)
        let scaledFont = UIFontMetrics(forTextStyle: .title3).scaledFont(for: baseFont)
        textField.font = scaledFont
        textField.textColor = UIColor(OnboardingColors.textPrimary)
        textField.tintColor = UIColor(OnboardingColors.textPrimary)
        textField.accessibilityLabel = accessibilityLabel
        textField.accessibilityHint = "auth_passport_input_hint".localized
        textField.accessibilityIdentifier = "auth_passport_field"
        textField.attributedPlaceholder = NSAttributedString(
            string: placeholder,
            attributes: [
                .foregroundColor: UIColor(OnboardingColors.textSecondary.opacity(0.55)),
                .font: scaledFont,
            ]
        )
    }

    @MainActor
    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: MyIDPassportTextField

        init(parent: MyIDPassportTextField) {
            self.parent = parent
        }

        func applyExternalValue(to textField: UITextField) {
            let normalized = AuthViewModel.normalizedPassDataInput(from: parent.text)
            if parent.text != normalized {
                parent.text = normalized
            }
            if textField.text != normalized {
                textField.text = normalized
                moveCursorToEnd(in: textField)
            }
        }

        func applyKeyboard(to textField: UITextField, reloadIfNeeded: Bool) {
            let desiredKeyboard: UIKeyboardType = parent.text.count < 2 ? .asciiCapable : .numberPad
            guard textField.keyboardType != desiredKeyboard else { return }
            textField.keyboardType = desiredKeyboard

            guard reloadIfNeeded, textField.isFirstResponder else { return }
            DispatchQueue.main.async { [weak textField] in
                guard let textField,
                      textField.isFirstResponder,
                      textField.keyboardType == desiredKeyboard else {
                    return
                }
                textField.reloadInputViews()
            }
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
                textField.resignFirstResponder()
            }
        }

        func textFieldDidBeginEditing(_ textField: UITextField) {
            parent.onFocusChange(true)
            moveCursorToEnd(in: textField)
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
            let candidate = current.replacingCharacters(in: textRange, with: string)
            let normalized = AuthViewModel.normalizedPassDataInput(from: candidate)

            if parent.text != normalized {
                parent.text = normalized
            }
            if textField.text != normalized {
                textField.text = normalized
            }
            applyKeyboard(to: textField, reloadIfNeeded: true)
            moveCursorToEnd(in: textField)
            return false
        }

        private func moveCursorToEnd(in textField: UITextField) {
            let end = textField.endOfDocument
            textField.selectedTextRange = textField.textRange(from: end, to: end)
        }
    }
}
