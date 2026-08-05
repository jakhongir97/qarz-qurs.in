import SwiftUI
import UIKit

private enum PhoneCodeField {
    case code
}

/// One label for both places a send is locked out: step 1's CTA after a refused
/// request, and step 2's resend button.
///
/// The hourly SMS cap (`max_sends_per_hour = 5`) answers with a `retry_after` of up to
/// 3600 seconds, and "Resend code in 3593 s" reads as an arbitrary broken number rather
/// than "about an hour" — and it is the only place the wait is communicated at all. So
/// seconds are used only where seconds are the natural unit, and anything longer is
/// stated in whole minutes.
private enum AuthResendWaitLabel {
    static func title(remaining: Int, idleTitle: String) -> String {
        guard remaining > 0 else { return idleTitle }

        if remaining < 60 {
            return String(format: "resend_code_in".localized, remaining)
        }

        // Round up: with 61 seconds left, "about 1 min" would run out before the
        // button does.
        let minutes = (remaining + 59) / 60
        return String(format: "resend_code_in_minutes".localized, minutes)
    }
}

struct Step1PhoneView: View {
    @ObservedObject var viewModel: AuthViewModel
    // Re-renders the localized copy immediately when the pre-sign-in
    // language menu changes the app language.
    @ObservedObject private var localization = LocalizationManager.shared
    @Environment(\.authLaunchAnimationActive) private var isLaunchAnimationActive
    @State private var isPhoneFocused = false
    @State private var phoneText = ""

    private var canAutoFocusPhone: Bool {
        !isLaunchAnimationActive && !RuntimeEnvironment.isRunningTests
    }

    /// A code is already out for this exact number — `setPhoneDigits` drops the sent
    /// state the moment a digit changes — so the step forward is free, while "Send
    /// code" would spend another SMS from the hourly allowance on a code the user
    /// already has (and, inside the cooldown, would simply be refused).
    private var hasLiveCode: Bool {
        viewModel.isPhoneOTPSent && viewModel.canRequestOTP
    }

    private func sendWaitRemaining(at date: Date) -> Int {
        guard let availableAt = viewModel.resendAvailableAt else { return 0 }
        return max(0, Int(availableAt.timeIntervalSince(date).rounded(.up)))
    }

    var body: some View {
        AuthScaffold(
            step: 1,
            totalSteps: 6,
            showBackButton: false,
            onBack: nil
        ) { metrics in
            VStack(alignment: .leading, spacing: metrics.sectionSpacing) {
                // The language menu lives in the scaffold header now, so every step
                // carries it rather than this one alone.
                AuthHeroBadge(icon: "phone.fill", metrics: metrics)

                AuthTitleBlock(
                    title: "enter_phone".localized,
                    subtitle: "secure_code_message".localized,
                    metrics: metrics
                )

                if viewModel.showsVerificationRestartNotice {
                    // Relaunching mid-verification drops every field; saying so
                    // keeps the reset from reading as a bug.
                    HStack(alignment: .firstTextBaseline, spacing: AppSpacing.small) {
                        Image(systemName: "info.circle.fill")
                            .accessibilityHidden(true)

                        Text("auth_verification_restarted".localized)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(OnboardingColors.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                AuthCard(metrics: metrics, verticalPadding: AppSpacing.small) {
                    VStack(alignment: .leading, spacing: 2) {
                        AuthFieldCaption("phone_number".localized)

                        HStack(alignment: .center, spacing: AppSpacing.xSmall) {
                            // A fixed prefix, not a country picker: a labelled
                            // column with no chevron only implies a control
                            // that does not exist.
                            Text("+998")
                                .font(.system(.title3, design: .rounded, weight: .semibold))
                                .foregroundStyle(OnboardingColors.textSecondary)
                                .monospacedDigit()
                                .lineLimit(1)
                                .accessibilityHidden(true)

                            PhoneNumberTextField(
                                text: $phoneText,
                                isFocused: $isPhoneFocused,
                                placeholder: "00 000 00 00",
                                accessibilityLabel: "phone_number".localized,
                                // The +998 above is decoration to VoiceOver, so the
                                // only place the country context can be heard is the
                                // field itself. It goes in the hint rather than the
                                // label: a label is re-read on every focus and on
                                // every digit typed, and "+998" repeated after each
                                // keystroke is noisier than the gap it closes.
                                accessibilityHint: "auth_phone_input_hint".localized
                            )
                            .frame(minHeight: 44)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
                AuthErrorText(viewModel.errorMessage)
            }
        } bottom: { metrics in
            if hasLiveCode {
                AuthPrimaryButton(
                    title: "auth_enter_code_cta".localized,
                    isLoading: viewModel.isLoading,
                    isEnabled: !viewModel.isLoading,
                    metrics: metrics,
                    action: continueToCodeStep
                )
            } else {
                // A refused send is the one answer that states the real wait
                // (`auth.otp_resend_cooldown` / `otp_resend_limit` carry `retry_after`,
                // stored into `resendAvailableAt`). Step 2 already shows it; step 1 is
                // where the refusal actually happens, so leaving the CTA enabled here
                // only invited the identical 429 for up to an hour.
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let remaining = sendWaitRemaining(at: context.date)

                    AuthPrimaryButton(
                        title: AuthResendWaitLabel.title(
                            remaining: remaining,
                            idleTitle: "send_code".localized
                        ),
                        isLoading: viewModel.isLoading,
                        isEnabled: viewModel.canRequestOTP && remaining == 0,
                        metrics: metrics,
                        action: requestOTP
                    )
                    .monospacedDigit()
                }
            }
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

    private func continueToCodeStep() {
        viewModel.go(to: 2)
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

/// Formatting the number on every keystroke through a SwiftUI `TextField`
/// reassigns its text, which snaps the caret to the end — so correcting one
/// digit in the middle of "90 123 45 67" was impossible. A UIKit field lets the
/// caret be restored to the same digit after the grouping spaces are re-added.
private struct PhoneNumberTextField: UIViewRepresentable {
    @Binding var text: String
    @Binding var isFocused: Bool
    let placeholder: String
    let accessibilityLabel: String
    let accessibilityHint: String

    func makeUIView(context: Context) -> UITextField {
        let field = UITextField()
        field.delegate = context.coordinator
        field.keyboardType = .numberPad
        field.textContentType = .telephoneNumber
        field.font = Self.inputFont
        field.adjustsFontForContentSizeCategory = true
        field.textColor = UIColor.label
        field.tintColor = UIColor.label
        field.attributedPlaceholder = NSAttributedString(
            string: placeholder,
            attributes: [.foregroundColor: UIColor(OnboardingColors.textSecondary)]
        )
        field.accessibilityLabel = accessibilityLabel
        field.accessibilityHint = accessibilityHint
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.addTarget(
            context.coordinator,
            action: #selector(Coordinator.editingChanged(_:)),
            for: .editingChanged
        )
        field.text = text
        return field
    }

    func updateUIView(_ uiView: UITextField, context: Context) {
        context.coordinator.parent = self

        // Both strings are resolved by the caller, and the pre-sign-in language menu
        // sits on this same screen — so a switch re-runs `body` with new copy but
        // reuses this UITextField. Without re-applying them here the field would keep
        // announcing itself in the language the app launched in.
        if uiView.accessibilityLabel != accessibilityLabel {
            uiView.accessibilityLabel = accessibilityLabel
        }
        if uiView.accessibilityHint != accessibilityHint {
            uiView.accessibilityHint = accessibilityHint
        }

        if uiView.text != text {
            uiView.text = text
        }

        if isFocused, !uiView.isFirstResponder {
            uiView.becomeFirstResponder()
        } else if !isFocused, uiView.isFirstResponder {
            uiView.resignFirstResponder()
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    /// Dynamic Type on a UIKit field needs a descriptor that keeps its text
    /// style, so the rounded semibold face still grows with the user setting.
    private static var inputFont: UIFont {
        let traits: [UIFontDescriptor.TraitKey: Any] = [.weight: UIFont.Weight.semibold]
        let attributes: [UIFontDescriptor.AttributeName: Any] = [.traits: traits]
        let base = UIFont.preferredFont(forTextStyle: .title3)
            .fontDescriptor
            .addingAttributes(attributes)
        let descriptor = base.withDesign(.rounded) ?? base
        return UIFont(descriptor: descriptor, size: 0)
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: PhoneNumberTextField

        init(_ parent: PhoneNumberTextField) {
            self.parent = parent
        }

        @objc func editingChanged(_ field: UITextField) {
            let raw = field.text ?? ""
            let caretOffset = field.selectedTextRange.map {
                field.offset(from: field.beginningOfDocument, to: $0.start)
            } ?? raw.count
            // Count digits, not characters: the grouping spaces move around.
            let digitsBeforeCaret = raw.prefix(caretOffset).filter(\.isNumber).count
            let formatted = AuthViewModel.formattedPhoneDigits(
                AuthViewModel.normalizedPhoneDigits(from: raw)
            )

            if field.text != formatted {
                field.text = formatted
            }
            restoreCaret(in: field, after: digitsBeforeCaret, of: formatted)

            if parent.text != formatted {
                parent.text = formatted
            }
        }

        func textFieldDidBeginEditing(_ textField: UITextField) {
            guard !parent.isFocused else { return }
            parent.isFocused = true
        }

        func textFieldDidEndEditing(_ textField: UITextField) {
            guard parent.isFocused else { return }
            parent.isFocused = false
        }

        private func restoreCaret(in field: UITextField, after digitCount: Int, of formatted: String) {
            var offset = 0
            var seenDigits = 0
            for character in formatted {
                if seenDigits >= digitCount { break }
                if character.isNumber { seenDigits += 1 }
                offset += 1
            }

            guard let position = field.position(from: field.beginningOfDocument, offset: offset) else {
                return
            }
            field.selectedTextRange = field.textRange(from: position, to: position)
        }
    }
}

struct Step2PhoneCodeView: View {
    @ObservedObject var viewModel: AuthViewModel
    @EnvironmentObject private var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var focusedField: PhoneCodeField?
    @State private var autoSubmittedCode: String?
    @State private var codeSentConfirmationUntil: Date?

    private struct CodeNotice {
        let icon: String
        let text: String
        let isConfirmation: Bool
    }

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
            onBack: goBackToPhone
        ) { metrics in
            VStack(alignment: .leading, spacing: metrics.sectionSpacing) {
                // Every other step opens on the badge; dropping it here made
                // the title jump vertically mid-flow.
                AuthHeroBadge(icon: "message.fill", metrics: metrics)

                AuthTitleBlock(
                    title: "verify_phone".localized,
                    subtitle: String(format: "enter_code_sent_to".localized, "+998 \(viewModel.formattedPhone)"),
                    metrics: metrics
                )

                ZStack {
                    // Decorative display only; the invisible field below is the
                    // single accessible element so VoiceOver reads one control.
                    OTPRow(
                        code: viewModel.otpCode,
                        metrics: metrics,
                        isFocused: focusedField == .code
                    )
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

                if viewModel.showsOTPAttemptLimitWarning {
                    // Deliberately NOT announced: the wrong-code sentence above already
                    // posts an announcement on the same event, and a second one would
                    // simply cut the first off. This is a standing rule rather than a
                    // new fact, so it is left to be read in place.
                    HStack(alignment: .firstTextBaseline, spacing: AppSpacing.small) {
                        Image(systemName: "info.circle.fill")
                            .accessibilityHidden(true)

                        Text("auth_otp_attempts_warning".localized)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(AuthFlowPalette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let remaining = resendSecondsRemaining(at: context.date)

                    VStack(spacing: AppSpacing.xSmall) {
                        // Whether a resend actually went out, and how long the
                        // code stays valid, were both invisible before.
                        if let notice = codeNotice(at: context.date) {
                            HStack(spacing: AppSpacing.xSmall) {
                                // The notice glyph changes with state (sent →
                                // counting down → expired); morph it rather than
                                // hard-cut when the run replaces the symbol.
                                Group {
                                    if #available(iOS 17, *) {
                                        Image(systemName: notice.icon)
                                            .contentTransition(.symbolEffect(.replace))
                                    } else {
                                        Image(systemName: notice.icon)
                                    }
                                }
                                .accessibilityHidden(true)
                                Text(notice.text)
                                    .multilineTextAlignment(.center)
                                    // The embedded m:ss rolls down instead of
                                    // snapping as the code's validity ticks away.
                                    .contentTransition(.numericText(countsDown: true))
                                    .animation(reduceMotion ? nil : AppMotion.standard, value: notice.text)
                            }
                            .font(.footnote.weight(.medium))
                            .monospacedDigit()
                            .foregroundStyle(
                                notice.isConfirmation
                                    ? OnboardingColors.textPrimary
                                    : AuthFlowPalette.textSecondary
                            )
                            .frame(maxWidth: .infinity)
                        }

                        AuthSecondaryButton(
                            title: AuthResendWaitLabel.title(
                                remaining: remaining,
                                idleTitle: "resend_code".localized
                            ),
                            metrics: metrics,
                            action: resendCode
                        )
                        .monospacedDigit()
                        // Each second of the resend lock rolls downward rather
                        // than snapping, matching the app's numericText timers.
                        .contentTransition(.numericText(countsDown: true))
                        .animation(reduceMotion ? nil : AppMotion.standard, value: remaining)
                        .disabled(viewModel.isLoading || remaining > 0)
                        .opacity(viewModel.isLoading || remaining > 0 ? 0.55 : 1)
                    }
                }
            }
        } bottom: { metrics in
            // The step used to have no submit control at all: six digits fired the
            // automatic submission once, and any refusal left the user with nothing
            // to press. Auto-submit still runs; this is what a second attempt uses.
            AuthPrimaryButton(
                title: viewModel.isLoading ? "auth_continuing".localized : "verify".localized,
                isLoading: viewModel.isLoading,
                isEnabled: viewModel.otpCode.count == 6 && !viewModel.isLoading,
                metrics: metrics,
                action: verifyCode
            )
        }
        .onAppear {
            focusCodeFieldAfterTransition()
            submitOTPIfComplete(viewModel.otpCode)
        }
        .onChange(of: viewModel.otpCode) { code in
            submitOTPIfComplete(code)
        }
        // The expiry/resend notices tick silently. Rather than announce every
        // second (which VoiceOver would spam), speak only the discrete "code
        // expired" moment; "new code sent" is announced from resendCode().
        .task(id: viewModel.phoneConfirmationExpiresAt) {
            await announceCodeExpiryWhenReached()
        }
    }

    private func announceCodeExpiryWhenReached() async {
        guard let expiresAt = viewModel.phoneConfirmationExpiresDate else { return }
        let interval = expiresAt.timeIntervalSinceNow
        guard interval > 0 else { return }
        try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
        guard !Task.isCancelled, viewModel.currentStep == 2 else { return }
        AppAccessibility.announce("auth_code_expired".localized)
    }

    private func codeNotice(at date: Date) -> CodeNotice? {
        if let confirmationUntil = codeSentConfirmationUntil, date < confirmationUntil {
            return CodeNotice(
                // A calm secondary notice, not an error surface: plain glyphs
                // (checkmark / clock / exclamation-circle) keep the only strong
                // accents on the active digits and the resend button.
                icon: "checkmark.circle",
                text: "auth_code_sent".localized,
                isConfirmation: true
            )
        }

        guard let expiresAt = viewModel.phoneConfirmationExpiresDate else { return nil }
        let remaining = Int(expiresAt.timeIntervalSince(date).rounded(.up))
        guard remaining > 0 else {
            return CodeNotice(
                icon: "exclamationmark.circle",
                text: "auth_code_expired".localized,
                isConfirmation: false
            )
        }

        return CodeNotice(
            icon: "clock",
            text: String(format: "auth_code_expires_in".localized, Self.clockLabel(for: remaining)),
            isConfirmation: false
        )
    }

    private static func clockLabel(for seconds: Int) -> String {
        String(format: "%d:%02d", seconds / 60, seconds % 60)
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
              autoSubmittedCode != code else {
            return
        }

        // After 5 wrong codes the challenge is dead and even a correct code is refused
        // (§2.2), so the view model drops the sent state. Auto-submitting into that
        // would spend the user's next correct guess on nothing — but the step has no
        // Verify button either, so six digits would otherwise produce no spinner, no
        // error and no movement at all. Say why instead of going quiet.
        guard viewModel.isPhoneOTPSent else {
            autoSubmittedCode = code
            viewModel.errorMessage = "auth_otp_attempts_exhausted".localized
            return
        }

        // Past `expires_at` the server answers with the same 422 a wrong code earns
        // (`VerifyPhoneOtpAction.php:61-77`), so the step would print "That code is
        // incorrect" while its own notice below already says the code has expired —
        // and the wrong one of those would be counted against the attempt limit. The
        // deadline is known here, and no attempt is spent by not asking.
        guard !viewModel.isPhoneCodeExpired else {
            autoSubmittedCode = code
            viewModel.errorMessage = "auth_code_expired".localized
            return
        }

        guard !viewModel.isLoading else { return }

        autoSubmittedCode = code
        Task {
            await viewModel.verifyOTP(appState: appState)
            guard viewModel.currentStep == 2 else { return }

            if viewModel.errorMessage != nil {
                autoSubmittedCode = nil
            }
        }
    }

    /// The manual path. It marks the code as submitted for the same reason the
    /// automatic one does — so the `onChange` that follows a refused-then-retyped
    /// digit does not fire a second identical request behind this one.
    private func verifyCode() {
        guard viewModel.otpCode.count == 6, !viewModel.isLoading else { return }
        // Same reason as the automatic path: an expired code is refused as a wrong one.
        guard !viewModel.isPhoneCodeExpired else {
            viewModel.errorMessage = "auth_code_expired".localized
            return
        }
        autoSubmittedCode = viewModel.otpCode
        Task {
            await viewModel.verifyOTP(appState: appState)
            guard viewModel.currentStep == 2 else { return }

            if viewModel.errorMessage != nil {
                autoSubmittedCode = nil
            }
        }
    }

    private func goBackToPhone() {
        guard !viewModel.isLoading else { return }
        // A message about the code has no meaning under the phone field. Cleared here
        // rather than in `go(to:)`, because several deliberate paths (a spent
        // confirmation token, a details mismatch) set a line and then navigate
        // backwards on purpose — this button is the one case that carries nothing.
        viewModel.errorMessage = nil
        viewModel.goBack()
    }

    private func resendSecondsRemaining(at date: Date) -> Int {
        guard let availableAt = viewModel.resendAvailableAt else { return 0 }
        return max(0, Int(availableAt.timeIntervalSince(date).rounded(.up)))
    }

    private func resendCode() {
        Task {
            await viewModel.requestOTP()
            if viewModel.errorMessage == nil {
                codeSentConfirmationUntil = Date().addingTimeInterval(4)
                // The green "New code sent" confirmation is a visual-only flash;
                // mirror it to VoiceOver so a resend is acknowledged aloud.
                AppAccessibility.announce("auth_code_sent".localized)
            }
            focusCodeFieldAfterTransition()
        }
    }
}
