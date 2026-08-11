import SwiftUI

struct CreatePairDebtView: View {
    @ObservedObject var viewModel: DebtsViewModel
    /// Name of the pair partner. Whether they are the one who must accept
    /// depends on the direction: under `i_owe_them` the creator is the debtor
    /// and signs their own document.
    var counterpartyName: String? = nil
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(AppPreferenceKey.preferredPayCurrencyCode)
    private var preferredPayCurrencyCode = AppPreferenceDefaults.preferredPayCurrencyCodeFallback
    @AppStorage(AppPreferenceKey.supportedCurrencyCodes)
    private var supportedCurrencyCodesStorage = AppPreferenceDefaults.supportedCurrencyCodes

    private enum Field: Hashable {
        case title
        case amount
        case period
        case note
    }

    @State private var draft = CreatePairDebtDraft()
    @State private var showDiscardDialog = false
    @State private var showsOptions = false
    @State private var createdDebtId: Int?
    @State private var showApprovalPrompt = false
    @State private var finalizeFailureMessage: String?
    @FocusState private var focusedField: Field?

    /// `prefill` is the §3 Duplicate channel: a draft built by
    /// `CreatePairDebtDraft.duplicating(_:)` opens the form pre-filled for
    /// review — seeded at init (`State(initialValue:)`), never mutated in
    /// `onAppear`, which also runs currency validation this must not race.
    init(
        viewModel: DebtsViewModel,
        counterpartyName: String? = nil,
        prefill: CreatePairDebtDraft? = nil
    ) {
        _viewModel = ObservedObject(wrappedValue: viewModel)
        self.counterpartyName = counterpartyName
        if let prefill {
            _draft = State(initialValue: prefill)
        }
    }

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    // The two-sided contract is stated in words before submit, not discovered
    // later in chat — and it names the right signer. The debtor is the party who
    // accepts, so under `i_owe_them` that is the creator, not the partner. The
    // old copy always promised the partner would accept and left the creator
    // waiting for an approval that was in fact sitting in their own inbox.
    private var acceptanceFootnote: String {
        guard draft.direction == .theyOweMe else {
            return "debt_must_accept_self".localized
        }
        let name = trimmedCounterpartyName
        if !name.isEmpty {
            return String(format: "debt_must_accept_named".localized, name)
        }
        return "debt_must_accept_partner".localized
    }

    private var trimmedCounterpartyName: String {
        counterpartyName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    /// The partner's name used to appear only inside the direction sentence, below
    /// the amount hero — so while the amount was being typed, the moment a mistake
    /// costs the most, nothing on screen said who this debt was for.
    private var navigationTitleText: String {
        let name = trimmedCounterpartyName
        guard !name.isEmpty else { return "new_debt_title".localized }
        return String(format: "title_with_context".localized, "new_debt_title".localized, name)
    }

    // Who ends up owing, read from the direction the request actually carries —
    // never from the settlement mode, which answers a different question.
    private var directionText: String {
        let name = trimmedCounterpartyName
        let base: String
        switch draft.direction {
        case .theyOweMe:
            if !name.isEmpty {
                base = String(format: "debt_direction_lend".localized, name)
            } else {
                base = "pair_debt_direction_lend".localized
            }
        case .iOweThem:
            if !name.isEmpty {
                base = String(format: "debt_direction_borrow".localized, name)
            } else {
                base = "pair_debt_direction".localized
            }
        }
        // Under REPAY_EXACT the sentence above is only the first half of the
        // contract: the same amount comes back the other way once this leg is
        // collected. Stating the promise without its return leg is what let a
        // plain loan be recorded on a mode that reverses it. Composed exactly as
        // DebtDetailSupport.swift:650 already does on the detail screen.
        guard draft.mode == .repayExact else { return base }
        return base + " " + "debt_dir_repay_exact_stage_note".localized
    }

    private var directionSymbol: String {
        CreateDebtDirectionCopy.symbol(for: draft.direction)
    }

    private var isFormValid: Bool {
        draft.isFormValid
    }

    private var currencyOptions: [String] {
        CurrencySelectionSupport.options(from: supportedCurrencyCodesStorage)
    }

    private var hasUnsavedChanges: Bool {
        draft.hasUnsavedChanges
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ChatBackground()

                ScrollView {
                    VStack(spacing: AppSpacing.xxLarge) {
                        VStack(spacing: AppSpacing.large) {
                            pairDraftField(
                                title: "title".localized,
                                placeholder: "placeholder_borrowed_rent".localized,
                                text: $draft.title,
                                // `title` is `max:255` on the endpoint
                                // (`CreatePairDebtController.php:53`); without the
                                // clamp only the server said so, after submit.
                                characterLimit: CreateDebtFieldLimits.title,
                                contentNotice: contentNotice(
                                    for: draft.title,
                                    field: ComposerContentCheck.Field.title
                                ),
                                field: .title
                            )

                            pairDraftField(
                                title: "label_amount".localized,
                                placeholder: "0",
                                text: $draft.amount,
                                keyboard: .decimalPad,
                                showCurrency: true,
                                field: .amount
                            )

                            // The direction ("they owe me" vs "I owe them") is
                            // the debt's most consequential fact, so it is an
                            // up-front, always-visible choice. It writes only
                            // `direction`: it used to double as the settlement
                            // mode switch, so choosing "They owe me" quietly
                            // changed how the debt would be repaid.
                            CreateDebtDirectionPicker(
                                selection: $draft.direction,
                                palette: palette
                            )

                            // The single most important fact of a debt — who will owe
                            // whom — stated in words, following the chosen direction.
                            Label(directionText, systemImage: directionSymbol)
                                .font(.footnote.weight(.medium))
                                .foregroundStyle(palette.textSecondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .animation(AppMotion.standard, value: draft.direction)

                            // The settlement rule is not a secondary choice: it
                            // decides whether the money ever has to come back.
                            // COLLECT_ONLY closes when the amount is handed over,
                            // while REPAY_EXACT opens a reverse obligation and
                            // holds the debtor to returning the exact sum. It sat
                            // inside a collapsed More Options here long after the
                            // group form had been fixed, so the two surfaces
                            // disclosed the same load-bearing choice unequally.
                            // Keep it inline, directly after the direction, in
                            // order of consequence — mirroring
                            // CreateDebtSections.swift:139.
                            CreateDebtModePicker(
                                title: "label_mode".localized,
                                selection: $draft.mode,
                                palette: palette
                            )

                            DisclosureGroup(isExpanded: $showsOptions) {
                                VStack(spacing: AppSpacing.large) {
                                    VStack(alignment: .leading, spacing: AppSpacing.small) {
                                        Text("label_currency".localized)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(palette.textSecondary)

                                        currencyPicker
                                            .padding(AppSpacing.xSmall)
                                            .background(palette.surfaceAlt)
                                            .clipShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
                                            .pairSelectionFeedback(draft.currencyCode)
                                    }

                                    // Period and Due date sit next to each other and
                                    // both land as separate labelled lines in the
                                    // signed acceptance document; nothing used to
                                    // say which was which.
                                    pairDraftField(
                                        title: "label_period".localized,
                                        placeholder: "placeholder_duration_months".localized,
                                        text: $draft.period,
                                        characterLimit: CreateDebtFieldLimits.period,
                                        caption: "caption_period_hint".localized,
                                        contentNotice: contentNotice(
                                            for: draft.period,
                                            field: ComposerContentCheck.Field.period
                                        ),
                                        field: .period
                                    )

                                    AppDueDateField(
                                        title: "label_due_date".localized,
                                        isoDate: $draft.dueDate,
                                        titleColor: palette.textSecondary,
                                        caption: "caption_due_date_hint".localized
                                    )

                                    // `note` travels into the acceptance document
                                    // the counterparty signs, which carries a "Note"
                                    // line that was blank on every debt this app has
                                    // created because no form offered the field.
                                    pairDraftField(
                                        title: "label_note_optional".localized,
                                        placeholder: "placeholder_note".localized,
                                        text: $draft.note,
                                        // `max:2000` since the content-safety
                                        // release (`CreatePairDebtController.php:51`);
                                        // it was unbounded here.
                                        characterLimit: CreateDebtFieldLimits.note,
                                        multiline: true,
                                        contentNotice: contentNotice(
                                            for: draft.note,
                                            field: ComposerContentCheck.Field.note
                                        ),
                                        field: .note
                                    )
                                }
                                .padding(.top, AppSpacing.large)
                            } label: {
                                Label("label_more_options".localized, systemImage: "slider.horizontal.3")
                                    .font(.headline.weight(.semibold))
                                    .foregroundStyle(.primary)
                            }
                            .tint(AppColors.primary)
                        }
                        .padding(AppSpacing.xLarge)
                        .appSurface(cornerRadius: AppRadius.xLarge, shadow: .raised)
                    }
                    .appScreenGutter(top: true)
                    .padding(.bottom, AppSpacing.xxLarge)
                }
                .appBoundedScroll()
                .scrollDismissesKeyboard(.interactively)
                .autoFocus($focusedField, to: .title)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: AppSpacing.xSmall) {
                    // A failed submit has to be visible at the moment of the
                    // tap, so the message sits with the button, not below a
                    // scroll the keyboard is covering.
                    if let error = viewModel.errorMessage, !error.isEmpty {
                        AppErrorBanner(message: error)
                            .padding(.bottom, AppSpacing.xSmall)
                    }

                    // A disabled CTA must explain itself; a silently gray button
                    // reads as a broken form.
                    if let disabledReason, !viewModel.isLoading {
                        Text(disabledReason)
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(palette.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .multilineTextAlignment(.center)
                    }

                    submitButton

                    Text(acceptanceFootnote)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)

                    // A 1:1 debt is now marked for legal evidence exactly as the
                    // group one always was (`DebtCreationSupport.buildPairRequest`
                    // sends `legalization_requested: true`). That consequence used
                    // to be discovered only at acceptance, in the document's own
                    // prose; it is stated at creation instead.
                    Text("debt_legalization_note".localized)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                }
                .appScreenGutter()
                .padding(.vertical, AppSpacing.small)
                .background(AppColors.background)
                .animation(AppMotion.standard, value: viewModel.errorMessage)
                .animation(AppMotion.standard, value: disabledReason)
            }
            .navigationTitle(navigationTitleText)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("cancel".localized) { handleDismiss() }
                        .foregroundStyle(.secondary)
                        .disabled(viewModel.isLoading)
                }
            }
        }
        .appSheetChrome(detents: [.large])
        .keyboardToolbar()
        .onChange(of: supportedCurrencyCodesStorage) { _ in
            ensureValidCurrency()
        }
        .onChange(of: preferredPayCurrencyCode) { _ in
            ensureValidCurrency()
        }
        // A stale validation error must stop accusing a form the user has
        // already corrected.
        .onChange(of: draft.title) { _ in clearStaleError() }
        .onChange(of: draft.amount) { _ in clearStaleError() }
        // The period and the note are screened too, and a refusal keyed on one of
        // them must stop pointing at text that has since been rewritten.
        .onChange(of: draft.period) { _ in clearStaleError() }
        .onChange(of: draft.note) { _ in clearStaleError() }
        .onAppear {
            // errorMessage is shared with the chat-scoped view model, so a
            // failed list fetch must not greet a brand-new form.
            viewModel.errorMessage = nil
            viewModel.objectionableFields = []
            ensureValidCurrency()
        }
        .discardChangesDialog(isPresented: $showDiscardDialog) {
            dismiss()
        }
        // A dirty form may only leave through Cancel, which routes into the
        // discard-changes dialog; swipe-down must not silently destroy input.
        .interactiveDismissDisabled(
            viewModel.isLoading || (createdDebtId == nil && hasUnsavedChanges)
        )
        // Creating only saves a draft; without this prompt the partner is never
        // asked and the user leaves believing the debt was already sent.
        .alert(
            "debt_created_draft_title".localized,
            isPresented: $showApprovalPrompt
        ) {
            Button("debt_send_for_approval".localized) {
                sendForApproval()
            }
            Button("debt_keep_as_draft".localized, role: .cancel) {
                dismiss()
            }
        } message: {
            Text(acceptanceFootnote + "\n" + "debt_send_now_question".localized)
        }
        .alert(
            "action_failed_title".localized,
            isPresented: Binding(
                get: { finalizeFailureMessage != nil },
                set: { if !$0 { finalizeFailureMessage = nil } }
            )
        ) {
            // The debt itself was created; only sending failed, so leaving the
            // sheet is safe — the draft stays available in the chat.
            Button("ok".localized, role: .cancel) { dismiss() }
        } message: {
            Text(
                [finalizeFailureMessage, "debt_draft_kept_note".localized]
                    .compactMap { $0 }
                    .joined(separator: "\n")
            )
        }
    }

    private var submitButton: some View {
        Button {
            Task { await submitDebt() }
        } label: {
            HStack(spacing: AppSpacing.small) {
                if viewModel.isLoading {
                    ProgressView()
                    Text("status_creating".localized)
                        .font(.headline.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                } else {
                    // Same CTA anatomy as the sibling expense and group-debt
                    // forms; a create button should not change shape per screen.
                    Image(systemName: "checkmark.circle.fill")
                    Text("create_debt_button".localized)
                        .font(.headline.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }
            }
        }
        .buttonStyle(.appPrimary(isLoading: viewModel.isLoading))
        .disabled(!isFormValid || viewModel.isLoading || createdDebtId != nil)
    }

    private func clearStaleError() {
        // The content refusal is a statement about the exact text that was sent;
        // one keystroke later it accuses a field the user has already corrected.
        if !viewModel.objectionableFields.isEmpty {
            viewModel.objectionableFields = []
        }
        guard viewModel.errorMessage != nil else { return }
        viewModel.errorMessage = nil
    }

    private func submitDebt() async {
        guard createdDebtId == nil, let submission = draft.submission() else {
            return
        }

        let created = await viewModel.createPairDebt(
            title: submission.title,
            amount: submission.amount,
            direction: submission.direction,
            mode: submission.mode,
            note: submission.note,
            currencyCode: submission.currencyCode,
            period: submission.period,
            dueDate: submission.dueDate
        )

        guard created else {
            AppHaptics.error()
            return
        }

        // The currency is only a lasting preference once it has actually been used
        // to create something; mid-edit exploration must not rewrite the app-wide
        // default. This used to be written from an onChange, so tapping USD to see
        // what a figure looked like and then cancelling left every future debt,
        // expense and pay sheet denominated in dollars — and the sibling expense
        // sheet, one tap away in the same menu, already behaved the other way.
        preferredPayCurrencyCode = MoneyCodec.normalizedCurrencyCode(submission.currencyCode)
            ?? submission.currencyCode

        AppHaptics.success()
        // createPairDebt inserts the freshly created debt at the front of the list.
        if let debtId = viewModel.debts.first?.id {
            createdDebtId = debtId
            showApprovalPrompt = true
        } else {
            dismiss()
        }
    }

    private func sendForApproval() {
        guard let debtId = createdDebtId else {
            dismiss()
            return
        }
        Task {
            if await viewModel.finalizeDebt(debtId: debtId) {
                AppHaptics.success()
                dismiss()
            } else {
                AppHaptics.error()
                finalizeFailureMessage = viewModel.errorMessage
                    ?? ErrorMessageResolver.fallbackMessage
            }
        }
    }

    private var disabledReason: String? {
        guard !isFormValid else { return nil }
        if draft.normalizedTitle.isEmpty {
            return "form_reason_enter_title".localized
        }
        if draft.amountMinor == nil {
            return "form_reason_enter_amount".localized
        }
        return nil
    }

    // The one shared currency control, the same one the group form uses through
    // `CreateDebtCurrencyPicker`. The hand-rolled `if count <= 3 ? .segmented :
    // .menu` this replaces stopped at a pull-down, so once `/enums` widened the
    // list to the backend's 76 codes this form served a 76-row menu with no search
    // while the sibling group form got the searchable sheet.
    // `CurrencyPickerPresentation.resolve` keeps that threshold a single decision.
    private var currencyPicker: some View {
        CurrencyPickerControl(
            selection: $draft.currencyCode,
            options: currencyOptions,
            title: "label_currency".localized
        )
    }

    private func ensureValidCurrency() {
        draft.currencyCode = CurrencySelectionSupport.validatedSelection(
            current: draft.currencyCode,
            preferredRaw: preferredPayCurrencyCode,
            supportedRaw: supportedCurrencyCodesStorage
        )
    }

    private func handleDismiss() {
        guard !viewModel.isLoading else { return }
        if createdDebtId == nil, hasUnsavedChanges {
            showDiscardDialog = true
        } else {
            dismiss()
        }
    }

    private var currencyBadge: some View {
        Text(draft.currencyCode)
            .font(.system(.caption, design: .rounded, weight: .bold))
            .padding(.horizontal, AppSpacing.xSmall)
            .padding(.vertical, 2)
            .background(palette.surfaceAlt)
            .clipShape(Capsule())
            // The amount field's own label already names the currency; read
            // twice it becomes chatter.
            .accessibilityHidden(true)
    }

    /// The screened free-text fields on this sheet. All three are copied verbatim
    /// into the acceptance document the counterparty signs, so all three reach
    /// another person and all three are screened.
    private func contentNotice(for text: String, field: String) -> ComposerContentNotice? {
        ComposerContentCheck.notice(
            for: text,
            field: field,
            refusedFields: viewModel.objectionableFields
        )
    }

    @ViewBuilder
    private func pairDraftField(
        title: String,
        placeholder: String,
        text: Binding<String>,
        keyboard: UIKeyboardType = .default,
        showCurrency: Bool = false,
        /// The endpoint's own `max:` for this field, from `CreateDebtFieldLimits`.
        /// `nil` leaves it uncapped, which now applies only to the amount field —
        /// `note` gained a `max:2000` in the content-safety release.
        characterLimit: Int? = nil,
        caption: String? = nil,
        multiline: Bool = false,
        contentNotice: ComposerContentNotice? = nil,
        field: Field? = nil
    ) -> some View {
        // The clamp and the counter used to be a verbatim copy of
        // `CreateDebtDraftField`'s, threshold constant and all. They are one
        // namespace now: two copies is how a note ends up capped on the group
        // sheet and unbounded on the pair sheet that sits beside it in the menu.
        let clampedText = text.composerClamped(to: characterLimit)
        let counterText = ComposerTextClamp.counterText(
            for: text.wrappedValue,
            limit: characterLimit
        )

        VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
            HStack(spacing: AppSpacing.small) {
                // The caption is a plain label; the live currency is carried by
                // the badge beside it, never patched into the translated string.
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.textSecondary)
                    // The field itself carries the label, so the caption must
                    // not be announced as a separate element.
                    .accessibilityHidden(true)
                if showCurrency {
                    currencyBadge
                }
            }

            let input = TextField(
                "",
                text: clampedText,
                prompt: Text(placeholder).foregroundColor(
                    showCurrency ? AppColors.onPrimary.opacity(0.62) : palette.textSecondary
                ),
                axis: multiline ? .vertical : .horizontal
            )
                .lineLimit(multiline ? 2...4 : 1...1)
                .font(showCurrency ? .system(.largeTitle, design: .rounded, weight: .bold) : .body.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(showCurrency ? AppColors.onPrimary : Color.primary)
                .padding(.horizontal, AppSpacing.medium)
                .padding(.vertical, multiline ? AppSpacing.medium : 0)
                .frame(minHeight: showCurrency ? 82 : 58)
                .background(showCurrency ? AppColors.primary : palette.surfaceAlt)
                .clipShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                        .stroke(
                            showCurrency ? AppColors.primary : palette.border,
                            lineWidth: AppHairline.width(for: colorScheme)
                        )
                )
                // The global tint equals this field's background on the inverse
                // amount field; without an explicit override the caret vanishes.
                .tint(showCurrency ? AppColors.onPrimary : AppColors.primary)
                .keyboardType(keyboard)
                // The caption sits in a sibling view, so without this the
                // placeholder becomes the label and the amount field
                // announces itself as "0".
                .accessibilityLabel(
                    showCurrency
                        ? String(format: "a11y_pay_amount_field".localized, draft.currencyCode)
                        : title
                )
                // The .decimalPad hands a ru/uz keyboard a comma, and the debt
                // endpoint's `amount` regex takes neither a comma nor a grouping
                // space — a typed "1000,5" reached the server as "1000.50" and
                // came back as a code-less 422 (`amount.sub_unit_not_allowed`)
                // that reads as a connection failure. Every keystroke goes
                // through the one shared pass, which also groups for display and
                // holds the ceiling, exactly as the sibling expense sheet does.
                .onChange(of: text.wrappedValue) { newValue in
                    guard showCurrency else { return }
                    let normalized = MoneyInput.normalizedForDisplay(
                        newValue,
                        currencyCode: draft.currencyCode
                    )
                    if normalized != newValue { text.wrappedValue = normalized }
                }
                // Reachable: the currency picker lives under More options, so a
                // "12.34" typed under USD must not survive a switch to UZS,
                // which cannot carry tiyin (422 amount.sub_unit_not_allowed).
                // `normalizedForDisplay` is idempotent, so re-running it on an
                // already-clean value costs nothing.
                .onChange(of: draft.currencyCode) { newCode in
                    guard showCurrency else { return }
                    let current = text.wrappedValue
                    let normalized = MoneyInput.normalizedForDisplay(current, currencyCode: newCode)
                    if normalized != current { text.wrappedValue = normalized }
                }

            if let field {
                // Title advances to the amount on Return; the amount closes the
                // keyboard, matching the sibling group create sheets.
                input
                    .focused($focusedField, equals: field)
                    .submitLabel(field == .title ? .next : .done)
                    .onSubmit {
                        if field == .title { focusedField = .amount }
                    }
            } else {
                input
            }

            if caption != nil || counterText != nil {
                HStack(alignment: .firstTextBaseline, spacing: AppSpacing.small) {
                    if let caption {
                        Text(caption)
                            .font(.footnote)
                            .foregroundStyle(palette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        Spacer(minLength: 0)
                    }

                    if let counterText {
                        Text(counterText)
                            .font(.footnote.weight(.medium))
                            .monospacedDigit()
                            .foregroundStyle(palette.textSecondary)
                            // A live hint on a field the user is already reading;
                            // VoiceOver gets the cap through the field's own value.
                            .accessibilityHidden(true)
                    }
                }
            }

            if let contentNotice {
                ComposerContentNoticeLabel(notice: contentNotice)
            }
        }
    }
}
