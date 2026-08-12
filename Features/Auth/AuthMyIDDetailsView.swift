import SwiftUI

private enum MyIDDetailsField: Hashable {
    case birthDate
    case passData
}

struct AuthMyIDDetailsView: View {
    @ObservedObject var viewModel: AuthViewModel
    var step = 1
    var totalSteps = 2
    var onCancel: (() -> Void)? = nil
    /// Signup's exit from this step. The chevron used to slide silently to "1 / 6"
    /// — indistinguishable from being thrown back to the start of the flow — and
    /// Send Code there spent another SMS from the hourly allowance. When this is
    /// wired the chevron asks first and then really does start over.
    var onRestart: (() -> Void)? = nil
    /// Signup's "verify later" from this very step
    /// (`AuthViewModel.skipMyIDBeforeSession`): the consent tick is posted as a
    /// real acceptance row on the phone-only token first, so the skipped session
    /// can never land behind a legal gate. Only the signup flow passes this; the
    /// post-login verification sheet leaves it nil and keeps its own dismissal.
    var onSkip: (() -> Void)? = nil
    /// Signup draws its "3 / 6"; the post-login sheet does not. A modal that
    /// exists to OFFER verification must not wear a mandatory flow's progress
    /// bar — a reviewer reading "1 / 2" over a passport form is reading a
    /// requirement, which is the whole of guideline 5.1.1(v).
    var showsStepProgress = true
    @Environment(\.scenePhase) private var scenePhase
    @FocusState private var focusedField: MyIDDetailsField?
    @State private var birthDateText = ""
    @State private var birthDateDigits = ""
    @State private var passDataText = ""
    @State private var showsRestartConfirmation = false

    private var isBirthDateValid: Bool {
        AuthViewModel.isValidMyIDBirthDate(birthDateText)
    }

    private var isPassDataValid: Bool {
        AuthViewModel.isValidMyIDPassData(passDataText)
    }

    /// An empty document list means two opposite things — the server said there is
    /// nothing to accept, or the fetch failed — and one error-flavoured line served
    /// both. `acceptedLegalTerms` separates them: only a successful load carrying
    /// `acceptance_required == false` with an empty list sets it
    /// (`AuthViewModel.loadRequiredLegalDocuments`).
    private enum LegalConsentState {
        case loading
        case documents
        case nothingToAccept
        case unavailable
    }

    /// `isLoadingLegalDocuments`, not `isLoading`: the shared flag is raised by
    /// Continue and by the OTP step too, so the card claimed to be loading terms
    /// during requests that fetch none — and, worse, showed `.unavailable` during
    /// the one request that does, on any path where the shared flag had swallowed
    /// it. This flag is raised by exactly one request, including its retries, so
    /// "Loading terms…" is on screen for the whole time the terms are being
    /// fetched and `.unavailable` only once every attempt has been spent.
    private var legalConsentState: LegalConsentState {
        if !viewModel.requiredLegalDocuments.isEmpty { return .documents }
        if viewModel.isLoadingLegalDocuments { return .loading }
        return viewModel.acceptedLegalTerms ? .nothingToAccept : .unavailable
    }

    private var inlineValidationMessage: String? {
        if birthDateDigits.count == 8 && !isBirthDateValid {
            return "auth_birth_date_format_error".localized
        }
        if isBirthDateValid && passDataText.count == 9 && !isPassDataValid {
            return "auth_passport_format_error".localized
        }
        if isBirthDateValid && isPassDataValid && !viewModel.acceptedLegalTerms {
            switch legalConsentState {
            case .documents:
                return "auth_accept_required_terms".localized
            case .unavailable:
                // Asking someone to accept terms that failed to arrive blames them for
                // a load they cannot influence; name the real obstacle instead.
                return "auth_terms_not_loaded".localized
            case .loading, .nothingToAccept:
                return nil
            }
        }
        return nil
    }

    var body: some View {
        AuthScaffold(
            step: step,
            totalSteps: totalSteps,
            showBackButton: true,
            showLogo: true,
            showsBottomSurface: true,
            showsStepProgress: showsStepProgress,
            onBack: goBack
        ) { metrics in
            VStack(alignment: .leading, spacing: metrics.sectionSpacing) {
                // Steps 1/2/4/5/6 all open on the badge; without it here the
                // title jumped ~70pt during the slide between steps.
                AuthHeroBadge(icon: "person.text.rectangle.fill", metrics: metrics)

                AuthTitleBlock(
                    title: "auth_verify_with_myid".localized,
                    // One plain-language sentence of rationale and reassurance
                    // next to the ask — the legalese below is no substitute.
                    subtitle: "\("auth_myid_details_subtitle".localized) \("auth_myid_details_rationale".localized)",
                    metrics: metrics
                )

                AuthCard(metrics: metrics) {
                    VStack(alignment: .leading, spacing: AppSpacing.large) {
                        MyIDInputRow(
                            icon: "calendar",
                            title: "auth_date_of_birth".localized,
                            text: $birthDateText,
                            // The field auto-formats to day.month.year (see
                            // `formattedBirthDateInput`), so the prompt is a
                            // read-only mnemonic for that order and is never
                            // parsed — which is why it can be spelled in the
                            // reader's own language while the parser keeps
                            // taking plain digits.
                            prompt: "auth_birth_date_placeholder".localized,
                            isComplete: isBirthDateValid,
                            inputKind: .birthDate,
                            focusedField: $focusedField,
                            field: .birthDate
                        )
                        Rectangle()
                            .fill(AppColors.tertiaryBackground)
                            .frame(height: 1)

                        MyIDInputRow(
                            icon: "person.text.rectangle",
                            title: "auth_passport_data".localized,
                            text: $passDataText,
                            prompt: "AD1234567",
                            isComplete: isPassDataValid,
                            inputKind: .passport,
                            focusedField: $focusedField,
                            field: .passData
                        )
                    }
                }

                // When the server answered that nothing needs accepting, the card would
                // have shown a "try again later" line above a consent toggle already
                // switched on — saying nothing is wrong and something is wrong at once.
                // There is nothing to consent to, so there is nothing to show.
                if legalConsentState != .nothingToAccept {
                    AuthCard(metrics: metrics) {
                        VStack(alignment: .leading, spacing: AppSpacing.large) {
                            switch legalConsentState {
                            case .loading:
                                HStack(spacing: 10) {
                                    ProgressView()
                                    Text("auth_loading_terms".localized)
                                        .font(.footnote.weight(.medium))
                                        .foregroundStyle(OnboardingColors.textSecondary)
                                }
                            case .unavailable:
                                VStack(alignment: .leading, spacing: AppSpacing.small) {
                                    Text("auth_no_legal_documents".localized)
                                        .font(.footnote.weight(.medium))
                                        .foregroundStyle(OnboardingColors.textSecondary)
                                        .fixedSize(horizontal: false, vertical: true)

                                    // The toggle below is inert until the documents
                                    // land, so this retry is the only way out of a
                                    // failed fetch.
                                    Button(action: reloadLegalDocuments) {
                                        Text("retry".localized)
                                            .font(.footnote.weight(.semibold))
                                            .foregroundStyle(AppColors.primary)
                                            .frame(minHeight: 44, alignment: .leading)
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                }
                            case .documents:
                                ForEach(viewModel.requiredLegalDocuments) { document in
                                    MyIDLegalDocumentSummary(document: document)
                                }
                            case .nothingToAccept:
                                EmptyView()
                            }

                            Toggle(isOn: $viewModel.acceptedLegalTerms) {
                                Text(viewModel.requiredLegalDocuments.first?.display().acceptanceText ?? "legal_accept_fallback".localized)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(OnboardingColors.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .toggleStyle(.appSwitch)
                            .onChange(of: viewModel.acceptedLegalTerms) { _ in
                                // iOS 16 fallback; iOS 17+ gets the same tap via
                                // `.authSelectionFeedback` below.
                                if #unavailable(iOS 17) { AppHaptics.selection() }
                            }
                            .authSelectionFeedback(viewModel.acceptedLegalTerms)
                            // A tick made while no document is on screen accepts nothing
                            // the user has seen, and Continue re-runs the fetch, whose
                            // success resets the flag — which read as the app un-checking
                            // the box and then refusing with "Accept the required terms".
                            // Only a loaded document set is consentable.
                            .disabled(legalConsentState != .documents)
                            .opacity(legalConsentState == .documents ? 1 : 0.55)

                            // The toggle arrives on when the welcome gate already
                            // collected this exact document set
                            // (`AuthViewModel.redeemPreAuthLegalAcceptance`). Left
                            // unexplained that reads as the app having ticked a
                            // legal box on the user's behalf, which is the opposite
                            // of what the pre-sign-in gate exists to prove. It stays
                            // a live control — untick and Continue refuses, exactly
                            // as it does for a tick made here.
                            if viewModel.legalTermsAcceptedBeforeSignIn,
                               legalConsentState == .documents {
                                HStack(alignment: .firstTextBaseline, spacing: AppSpacing.xSmall) {
                                    Image(systemName: "checkmark.seal.fill")
                                        .foregroundStyle(AppColors.primary)
                                        .accessibilityHidden(true)

                                    Text("auth_legal_accepted_before_signin".localized)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .font(.caption.weight(.medium))
                                .foregroundStyle(OnboardingColors.textSecondary)
                            }
                        }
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
            VStack(spacing: AppSpacing.small) {
                // Continue posts `accepted_legal_documents` inside
                // `POST /auth/myid/session` and starts identity verification; the
                // passport fields are required for it and only for it.
                AuthPrimaryButton(
                    title: "continue".localized,
                    isLoading: viewModel.isLoading,
                    isEnabled: viewModel.canStartMyIDSession
                        && !viewModel.isRecordingPreSessionAcceptance,
                    metrics: metrics,
                    action: startMyID
                )

                // "Verify later", from this very step. Historically forbidden here
                // because `POST /legal/acceptances` lived inside `identity.verified`
                // and a skipped session landed behind a legal gate it could never
                // satisfy. Since wepay `94a45d0` that route is plain `auth:sanctum`,
                // so Skip records the ticked documents on the phone-only token
                // first and only then completes onboarding
                // (`AuthViewModel.skipMyIDBeforeSession`). The passport fields stay
                // reachable but are NOT required to leave: identity unlocks acting
                // on money, not the app. Hidden — not disabled — while the terms
                // fetch has failed: with nothing postable and nothing vouched, the
                // retry above is the only honest affordance.
                // Also offered while the terms fetch has failed
                // (`.unavailable`): `skipMyIDBeforeSession` re-fetches from the
                // tap before deciding, so the button is never dead, and hiding
                // it there was what left a passport form with no way out on a
                // bad connection.
                if let onSkip, viewModel.canSkipMyIDBeforeSession || legalConsentState == .unavailable {
                    AuthSecondaryButton(
                        title: "skip_for_now".localized,
                        metrics: metrics,
                        action: onSkip
                    )
                    .disabled(viewModel.isLoading || viewModel.isRecordingPreSessionAcceptance)
                    .opacity(
                        viewModel.isLoading || viewModel.isRecordingPreSessionAcceptance
                            ? 0.55
                            : 1
                    )
                } else if let onCancel {
                    // The post-login sheet. Its only exits used to be an
                    // unlabelled chevron and a swipe — both real, neither
                    // saying that staying is allowed. Naming the way out is
                    // what makes this an offer rather than a wall, and it is
                    // deliberately NOT inside the `onSkip` branch above:
                    // `canSkipMyIDBeforeSession` is about whether a legal
                    // acceptance row can be written, which has nothing to do
                    // with whether this modal may be dismissed.
                    AuthSecondaryButton(
                        title: "skip_for_now".localized,
                        metrics: metrics,
                        action: onCancel
                    )
                    .disabled(viewModel.isLoading)
                    .opacity(viewModel.isLoading ? 0.55 : 1)
                }
            }
        }
        .onAppear {
            syncInputFields()
        }
        .task {
            await focusBirthDateAfterTransition()
        }
        .onChange(of: birthDateText) { newValue in
            updateBirthDate(newValue)
        }
        .onChange(of: passDataText) { newValue in
            updatePassData(newValue)
        }
        // `.task` fires once per appearance, so a load that failed while the app
        // was in the background — or that ran out of attempts on a connection the
        // user then went off to fix — left the step waiting for a tap it should
        // never have needed. Coming back is the one moment worth re-asking on, and
        // the call no-ops unless the documents are still missing.
        .onChange(of: scenePhase) { phase in
            guard phase == .active else { return }
            reloadLegalDocuments()
        }
        .onChange(of: viewModel.myIDBirthDate) { newValue in
            guard focusedField != .birthDate else { return }
            let digits = AuthViewModel.birthDateInputDigits(from: newValue)
            let formatted = AuthViewModel.formattedBirthDateInput(from: digits)
            birthDateDigits = digits
            guard birthDateText != formatted else { return }
            birthDateText = formatted
        }
        .onChange(of: viewModel.myIDPassData) { newValue in
            guard focusedField != .passData,
                  passDataText != newValue else {
                return
            }
            passDataText = newValue
        }
        // The inline validation line is a plain Text with no focus change, so a
        // VoiceOver user never hears why Continue stays disabled. Speak it the
        // moment it appears or changes.
        .onChange(of: inlineValidationMessage) { message in
            if let message { AppAccessibility.announce(message) }
        }
        .confirmationDialog(
            "auth_start_over_title".localized,
            isPresented: $showsRestartConfirmation,
            titleVisibility: .visible
        ) {
            Button("auth_start_over_confirm".localized, role: .destructive) {
                onRestart?()
            }
            Button("cancel".localized, role: .cancel) {}
        } message: {
            Text("auth_start_over_message".localized)
        }
    }

    private func startMyID() {
        focusedField = nil
        dismissKeyboard()
        Task { await viewModel.startMyIDSession() }
    }

    private func reloadLegalDocuments() {
        Task { await viewModel.loadRequiredLegalDocuments() }
    }

    private func goBack() {
        guard !viewModel.isLoading else { return }
        viewModel.errorMessage = nil
        if let onCancel {
            onCancel()
        } else if onRestart != nil {
            // Going back from here really does mean starting the whole
            // verification again — the code is spent and the next Send Code costs
            // another SMS from the 5/hour allowance — so it is asked, not assumed.
            showsRestartConfirmation = true
        } else {
            viewModel.go(to: 1)
        }
    }

    private func syncInputFields() {
        birthDateDigits = AuthViewModel.birthDateInputDigits(from: viewModel.myIDBirthDate)
        birthDateText = AuthViewModel.formattedBirthDateInput(from: birthDateDigits)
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
        let digits = AuthViewModel.birthDateInputDigits(from: rawValue)
        let formatted = AuthViewModel.formattedBirthDateInput(from: digits)
        let shouldMoveToPassport = previousCount < 8 && AuthViewModel.isValidMyIDBirthDate(formatted)
        birthDateDigits = digits
        if birthDateText != formatted {
            birthDateText = formatted
        }
        viewModel.setMyIDBirthDate(from: formatted)

        guard shouldMoveToPassport else { return }
        DispatchQueue.main.async {
            guard focusedField == .birthDate else { return }
            focusedField = .passData
        }
    }

    private func updatePassData(_ rawValue: String) {
        let normalized = AuthViewModel.normalizedPassDataInput(from: rawValue)
        viewModel.setMyIDPassData(from: normalized)
        guard passDataText != normalized else { return }
        passDataText = normalized
    }
}

/// Internal rather than `private` because the pre-authentication gate on the
/// welcome screen renders the same agreement, and App Review's 1.2 letter asks
/// for the full text in the app rather than in Safari. Copying it a fourth time
/// (`QarzQursApp.LegalDocumentReviewCard`, `ProfileLegalDocumentCard`, this one)
/// would have meant three of the four surfaces that render a `LegalDocument`
/// carrying the sheet fix and the English-only notice, and one silently not.
struct MyIDLegalDocumentSummary: View {
    let document: LegalDocument
    @State private var showsFullTerms = false
    /// See `AuthWelcomeConsentCard`: `document` does not change when the reader
    /// switches language, but `display()` resolves against that language, so
    /// without this the translation is chosen once and then frozen.
    @ObservedObject private var localization = LocalizationManager.shared

    /// The document in the reader's language when this build carries a
    /// translation pinned to exactly this text, and the server's English
    /// otherwise. Acceptance is still recorded from `document` itself.
    private var display: LegalDocumentDisplay { document.display() }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(display.title)
                .font(.headline.weight(.bold))
                .foregroundStyle(OnboardingColors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            if let summary = display.summary {
                ForEach(summary, id: \.self) { item in
                    // A hanging indent: an inlined "• " lets wrapped lines fall
                    // back to the bullet's own margin, which reads as a ragged
                    // left edge on a card that carries legal weight.
                    HStack(alignment: .firstTextBaseline, spacing: AppSpacing.xSmall) {
                        Text(verbatim: "•")
                            .accessibilityHidden(true)

                        Text(item)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(OnboardingColors.textSecondary)
                }
            }

            // `config/legal.php` carries a single English document with no
            // per-locale variant, so the one tick that is legally load-bearing
            // used to land in English in the middle of a fully translated
            // screen. This build ships the Uzbek and Russian renderings itself
            // (`LegalDocumentTranslations`, pinned to the document's content
            // hash) — so the line says either "this is a translation, English
            // prevails" or, when no pinned translation matches, the older
            // "English only". Either way the reader is told which language they
            // are agreeing in.
            Text((display.isTranslation
                  ? "auth_legal_translation_notice"
                  : "auth_legal_language_notice").localized)
                .font(.caption.weight(.medium))
                .foregroundStyle(OnboardingColors.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            if let body = display.renderableBody {
                // Reading legal text is a transient task, so the full body opens
                // in a dismissible sheet instead of expanding the step's card
                // inline and pushing the consent toggle off-screen.
                Button {
                    showsFullTerms = true
                } label: {
                    HStack(spacing: AppSpacing.xSmall) {
                        Text("auth_full_terms".localized)
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.bold))
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(AppColors.primary)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                // "Full terms" alone does not say where it goes, and the privacy
                // link two rows away on the welcome screen opens Safari. Naming
                // the difference is the whole point on a 1.2 review: the
                // agreement is readable without leaving the app.
                .accessibilityHint("auth_full_terms_hint".localized)
                .sheet(isPresented: $showsFullTerms) {
                    fullTermsSheet(body: body)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func fullTermsSheet(body: AttributedString) -> some View {
        NavigationStack {
            ScrollView {
                Text(body)
                    .font(.footnote)
                    .foregroundStyle(OnboardingColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(AppSpacing.large)
            }
            .appBoundedScroll()
            .navigationTitle(display.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("done".localized) { showsFullTerms = false }
                }
            }
        }
        .appSheetChrome(detents: [.medium, .large])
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isFocused: Bool {
        focusedField.wrappedValue == field
    }

    // The valid-field checkmark gets a one-shot bounce the moment it appears,
    // marking the field as done without adding a control.
    @ViewBuilder
    private var completionCheck: some View {
        let image = Image(systemName: "checkmark")
            .font(.subheadline.weight(.bold))
            .foregroundStyle(AppColors.primary)
            .opacity(isComplete ? 1 : 0)

        if #available(iOS 17, *), !reduceMotion {
            image.appSymbolBounce(isComplete)
        } else {
            image
        }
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

            // Status, not a control: a filled/empty circle pair reads as a
            // selection the user is expected to tap. A bare checkmark that
            // appears once the field is valid says the same thing quietly.
            completionCheck
                .frame(width: 20)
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
                    .foregroundColor(OnboardingColors.textSecondary)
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
            // The DD.MM.YYYY order is invisible to VoiceOver (the passport
            // sibling below already spells its format out); say the day-first
            // order so a scan of "15.03.1990" isn't mistaken for MM.DD.
            .accessibilityHint("auth_birth_date_input_hint".localized)

        case .passport:
            TextField(
                "",
                text: $text,
                prompt: Text(prompt)
                    .foregroundColor(OnboardingColors.textSecondary)
            )
            .font(.system(.title3, design: .rounded, weight: .semibold))
            .foregroundStyle(OnboardingColors.textPrimary)
            .tint(OnboardingColors.textPrimary)
            .keyboardType(.asciiCapable)
            .textInputAutocapitalization(.characters)
            .autocorrectionDisabled()
            .focused(focusedField, equals: field)
            .submitLabel(.done)
            .onSubmit(advanceFocus)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .accessibilityLabel(title)
            .accessibilityHint("auth_passport_input_hint".localized)
            .accessibilityIdentifier("auth_passport_field")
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
