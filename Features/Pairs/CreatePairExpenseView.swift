import SwiftUI

struct CreatePairExpenseView: View {
    @ObservedObject var viewModel: ExpensesViewModel
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(AppPreferenceKey.preferredPayCurrencyCode)
    private var preferredPayCurrencyCode = AppPreferenceDefaults.preferredPayCurrencyCodeFallback
    @AppStorage(AppPreferenceKey.supportedCurrencyCodes)
    private var supportedCurrencyCodesStorage = AppPreferenceDefaults.supportedCurrencyCodes

    private enum Field: Hashable {
        case title
        case amount
        case note
    }

    @State private var draft = CreatePairExpenseDraft()
    @State private var pairUsers: [PairUser] = []
    /// True from the first frame, because `.task` unconditionally runs the pair
    /// fetch on appear. Starting false meant the frame before that task ran was
    /// indistinguishable from a failed fetch, so a brand-new sheet flashed
    /// "Couldn't load the people in this pair" — now that the Create button is
    /// blocked on those ids for every split type, not just Custom.
    @State private var isLoadingParticipants = true
    @State private var showDiscardDialog = false
    @State private var showsOptions = false
    @FocusState private var focusedField: Field?
    /// The §0.0.2b pre-contract review. Owned here rather than by the sheet
    /// because the minted token has to outlive a dismissal and a failed create.
    @StateObject private var review = ExpenseReviewFlow()

    /// `prefill` is the §3 Duplicate channel: a draft built by
    /// `CreatePairExpenseDraft.duplicating(_:currentUserId:)` opens the form
    /// pre-filled for review — seeded at init, never via `onAppear` mutation.
    init(
        viewModel: ExpensesViewModel,
        prefill: CreatePairExpenseDraft? = nil
    ) {
        _viewModel = ObservedObject(wrappedValue: viewModel)
        if let prefill {
            _draft = State(initialValue: prefill)
        }
    }

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    private var participantNamesById: [Int: String] {
        Dictionary(
            pairUsers.compactMap { user in
                guard let name = user.fullName?.trimmingCharacters(in: .whitespacesAndNewlines),
                      !name.isEmpty else { return nil }
                return (user.id, name)
            },
            uniquingKeysWith: { current, _ in current }
        )
    }

    private var participantIds: [Int] {
        Array(Set(pairUsers.map(\.id))).sorted()
    }

    private var customSharesMatchAmount: Bool {
        draft.customSharesMatchAmount(participantIds: participantIds)
    }

    /// Set only while the typed total cannot be split evenly — the exact condition
    /// `ExpenseCreationSupport.validateInput:73-80` rejects, which this form used
    /// to let through to a tap that only painted a red line.
    private var equalSplitCorrection: EqualSplitCorrection? {
        draft.equalSplitCorrection(participantIds: participantIds)
    }

    /// Both ids come from an async `fetchPairParticipants()`. Nothing here can be
    /// validated or submitted before they land, so the state has to be nameable.
    private var hasResolvedParticipants: Bool {
        participantIds.count == 2
    }

    private var isFormValid: Bool {
        draft.isFormValid(participantIds: participantIds)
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
                                placeholder: "placeholder_dinner".localized,
                                text: $draft.title,
                                // `max:255` (`CreatePairExpenseController.php:36`).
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

                            // Uneven splits are a first-class choice; buried inside
                            // "More options" they have no visible affordance.
                            VStack(alignment: .leading, spacing: AppSpacing.small) {
                                Text("split_type".localized)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(palette.textSecondary)

                                Picker("split_type".localized, selection: $draft.splitType) {
                                    ForEach(SplitType.allCases, id: \.self) { type in
                                        Text(type.title).tag(type)
                                    }
                                }
                                .pickerStyle(.segmented)
                                .padding(AppSpacing.xSmall)
                                .background(palette.surfaceAlt)
                                .clipShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
                                .pairSelectionFeedback(draft.splitType)
                            }

                            // Who actually handed over the money. The backend
                            // makes the payer the creditor of every obligation
                            // and names them in the signed acceptance document,
                            // and nothing can change it afterwards — so it has to
                            // be asked here, not defaulted to whoever is typing.
                            if participantIds.count > 1 {
                                CreateExpensePayerPicker(
                                    participantIds: participantIds,
                                    participantNamesById: participantNamesById,
                                    currentUserId: appState.currentUser?.id,
                                    paidByUserId: $draft.paidByUserId,
                                    palette: palette
                                )
                            }

                            // Every split type needs both ids: the equal-split
                            // divisibility test divides by their count, and the
                            // custom card allocates to them by name. A failed fetch
                            // used to leave an equal split with nothing but a dead
                            // Create button — the custom card carried the only
                            // retry on the screen.
                            if !isLoadingParticipants, !hasResolvedParticipants, draft.splitType != .custom {
                                AppErrorBanner(
                                    message: "error_load_participants".localized,
                                    onRetry: { Task { await loadPairParticipants() } }
                                )
                            }

                            if let equalShareText {
                                Text(equalShareText)
                                    .font(.footnote.weight(.medium))
                                    .foregroundStyle(palette.textSecondary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .numericMoney(equalShareText)
                            }

                            // The total does not divide, so there is no per-head
                            // figure to show. Say so where the preview would have
                            // been and offer the nearest legal total as one tap,
                            // exactly as the group sheet does
                            // (CreateExpenseSections.swift:205-226) — rather than
                            // leaving the user to work it out from a red banner
                            // after a tap that never even reached `isLoading`.
                            if let equalSplitRefusalText {
                                VStack(alignment: .leading, spacing: AppSpacing.small) {
                                    Label(equalSplitRefusalText, systemImage: "exclamationmark.circle")
                                        .font(.footnote.weight(.medium))
                                        .foregroundStyle(palette.textSecondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .frame(maxWidth: .infinity, alignment: .leading)

                                    if let equalSplitRoundActionTitle {
                                        Button(action: roundTotalToDivisibleAmount) {
                                            Text(equalSplitRoundActionTitle)
                                                .font(.footnote.weight(.semibold))
                                                .foregroundStyle(AppColors.primary)
                                                .frame(maxWidth: .infinity, alignment: .leading)
                                                .frame(minHeight: AppIconSize.medium)
                                                .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }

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

                                    pairDraftField(
                                        title: "label_period".localized,
                                        placeholder: "placeholder_period".localized,
                                        text: $draft.period,
                                        // `max:255` (`CreatePairExpenseController.php:39`).
                                        characterLimit: CreateDebtFieldLimits.period,
                                        contentNotice: contentNotice(
                                            for: draft.period,
                                            field: ComposerContentCheck.Field.period
                                        )
                                    )

                                    AppDueDateField(
                                        title: "label_due_date".localized,
                                        isoDate: $draft.dueDate,
                                        titleColor: palette.textSecondary
                                    )

                                    // `note` is `max:2000`
                                    // (`CreatePairExpenseController.php:38`) and
                                    // travels into the acceptance document the
                                    // counterparty signs, which carries a "Note"
                                    // line that was blank on every pair expense
                                    // because the request hard-coded nil. Same
                                    // field, same place, as the sibling pair debt
                                    // sheet. The cap is new: this was
                                    // `nullable|string` with no ceiling until the
                                    // content-safety release.
                                    pairDraftField(
                                        title: "label_note_optional".localized,
                                        placeholder: "placeholder_note".localized,
                                        text: $draft.note,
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

                        if draft.splitType == .custom {
                            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                                Text("custom_shares".localized)
                                    .font(.title2.weight(.bold))
                                    .foregroundStyle(.primary)

                                if isLoadingParticipants {
                                    HStack(spacing: AppSpacing.small) {
                                        ProgressView()
                                            .tint(.primary)
                                        Text("loading_members".localized)
                                            .font(.subheadline)
                                            .foregroundStyle(palette.textSecondary)
                                    }
                                } else if participantIds.isEmpty {
                                    // The sentence ends in "please try again", so it
                                    // has to carry a way to try: the only other
                                    // re-fetch trigger is toggling the split control
                                    // back to Equal and returning, which nothing on
                                    // screen suggests, and Create stays disabled
                                    // until the two participants resolve.
                                    AppErrorBanner(
                                        message: "error_load_participants".localized,
                                        onRetry: { Task { await loadPairParticipants() } }
                                    )
                                } else {
                                    ForEach(Array(participantIds.enumerated()), id: \.element) { index, userId in
                                        if index > 0 {
                                            Divider()
                                        }

                                        ViewThatFits(in: .horizontal) {
                                            HStack(spacing: AppSpacing.medium) {
                                                participantName(userId)
                                                Spacer(minLength: AppSpacing.medium)
                                                customShareAmountField(userId)
                                                    .frame(minWidth: 112, idealWidth: 140, maxWidth: 160)
                                            }

                                            VStack(alignment: .leading, spacing: AppSpacing.small) {
                                                participantName(userId)
                                                customShareAmountField(userId)
                                            }
                                        }
                                        .padding(.vertical, AppSpacing.xSmall)
                                    }
                                }

                                // The confirm moment must not happen blind: show a
                                // live running total while shares are being typed.
                                if let allocatedSummaryText {
                                    Text(allocatedSummaryText)
                                        .font(.footnote.weight(.medium))
                                        .foregroundStyle(palette.textSecondary)
                                        .numericMoney(allocatedSummaryText)
                                }

                                if !customSharesMatchAmount && !draft.amount.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                    Text("custom_shares_total_mismatch".localized)
                                        .font(.subheadline)
                                        .foregroundStyle(AppColors.error)
                                }
                            }
                            .padding(AppSpacing.xLarge)
                            .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
                        }

                    }
                    .padding(.horizontal, AppSpacing.screenGutter)
                    .padding(.top, AppSpacing.medium)
                    .padding(.bottom, AppSpacing.xxLarge)
                }
                .appBoundedScroll()
                .scrollDismissesKeyboard(.interactively)
                .autoFocus($focusedField, to: .title)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: AppSpacing.xSmall) {
                    // A submit failure explains the button that just stopped
                    // spinning, so it rides with the button instead of sitting
                    // below the fold at the end of a long form — with More
                    // options open and a custom-shares card expanded, the
                    // explanation for the dead button was off screen.
                    if let error = viewModel.errorMessage, !error.isEmpty {
                        AppErrorBanner(message: error)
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
                }
                .padding(.horizontal, AppSpacing.screenGutter)
                .padding(.vertical, AppSpacing.small)
                .background(AppColors.background)
            }
            .navigationTitle("new_expense_title".localized)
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
        .task {
            // Loaded unconditionally now: the payer picker needs both names, and
            // it is offered on an equal split too.
            guard pairUsers.isEmpty else { return }
            await loadPairParticipants()
        }
        .onChange(of: draft.splitType) { newValue in
            guard newValue == .custom, pairUsers.isEmpty else { return }
            Task { await loadPairParticipants() }
        }
        .onChange(of: supportedCurrencyCodesStorage) { _ in
            ensureValidCurrency()
        }
        .onChange(of: preferredPayCurrencyCode) { _ in
            ensureValidCurrency()
        }
        // A content refusal names the exact text that was sent; one keystroke
        // later it accuses a field the user has already corrected.
        .onChange(of: draft.title) { _ in clearContentRefusals(); review.invalidate() }
        .onChange(of: draft.period) { _ in clearContentRefusals(); review.invalidate() }
        .onChange(of: draft.note) { _ in clearContentRefusals(); review.invalidate() }
        // Any change to the terms invalidates the minted token: the document the
        // server hashed describes the OLD figures, and `accepted_document_hash`
        // is checked against exactly that text. Same rule, same reason, as the
        // cash-loan record sheet.
        .onChange(of: draft.amount) { _ in review.invalidate() }
        .onChange(of: draft.currencyCode) { _ in review.invalidate() }
        .onChange(of: draft.dueDate) { _ in review.invalidate() }
        .onChange(of: draft.splitType) { _ in review.invalidate() }
        .onChange(of: draft.paidByUserId) { _ in review.invalidate() }
        .onChange(of: draft.customShareInputs) { _ in review.invalidate() }
        .sheet(isPresented: $review.isPresentingTerms) {
            termsSheet
        }
        .onAppear {
            // errorMessage is shared with the chat-scoped view model, so a
            // failed list fetch must not greet a brand-new form — all the more
            // now that the banner rides pinned above the Create button.
            viewModel.errorMessage = nil
            viewModel.objectionableFields = []
            ensureValidCurrency()
        }
        .discardChangesDialog(isPresented: $showDiscardDialog) {
            dismiss()
        }
        // A dirty form may only leave through Cancel, which routes into the
        // discard-changes dialog; swipe-down must not silently destroy input.
        .interactiveDismissDisabled(viewModel.isLoading || hasUnsavedChanges)
    }

    /// The fields both calls of the §0.0.2b round trip are built from — the
    /// review and the create — so the document that was signed and the body that
    /// was posted describe the same split by construction.
    private var submissionFields: ExpenseSubmissionFields? {
        guard let submission = draft.submission(participantIds: participantIds) else { return nil }
        return ExpenseSubmissionFields(
            title: submission.title,
            amount: submission.amount,
            splitType: submission.splitType,
            participants: submission.participants,
            customSharesByUserId: submission.customSharesByUserId,
            currencyCode: submission.currencyCode,
            period: submission.period,
            dueDate: submission.dueDate,
            note: submission.note,
            paidByUserId: submission.paidByUserId
        )
    }

    private var submitButton: some View {
        Button {
            Task { await presentTerms() }
        } label: {
            HStack(spacing: AppSpacing.small) {
                if isBusy {
                    ProgressView()
                    Text("status_creating".localized)
                        .font(.headline.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                } else {
                    // Named for what the tap does now: it opens the terms this
                    // expense is created under, and the expense is written only
                    // once they are agreed to.
                    Text("expense_review_cta".localized)
                        .font(.headline.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }
            }
        }
        .buttonStyle(.appPrimary(isLoading: isBusy))
        .disabled(!isFormValid || isBusy || isLoadingParticipants)
    }

    private var isBusy: Bool { viewModel.isLoading || review.isCommitting }

    /// Step 1: put the server's own reading of the split, and the document that
    /// covers it, in front of the creator before anything is written.
    private func presentTerms() async {
        guard let fields = submissionFields else { return }

        switch await review.presentTerms(viewModel: viewModel, fields: fields) {
        case .presentedTerms:
            break
        case .failed:
            // Nothing was written. The form's own banner carries the reason —
            // this used to have a third arm that created the expense unsigned
            // when the review route answered 404, which is the one outcome a
            // button labelled "review the terms" must never produce. The route
            // exists now (§0.0.2b), so a failure here is a real fault.
            AppHaptics.error()
        }
    }

    /// Step 2: create against the signed terms.
    private func commit(acceptedDocumentHash: String) async {
        // The currency comes off the REVIEWED body, not the form: the flow
        // creates from what was reviewed, so the preference this writes has to
        // name the same money.
        let currencyCode = review.reviewedFields?.currencyCode ?? submissionFields?.currencyCode
        if await review.commit(
            viewModel: viewModel,
            acceptedDocumentHash: acceptedDocumentHash
        ) {
            finishCreated(currencyCode: currencyCode ?? CurrencyPreferences.defaultSelectionFromDefaults())
        } else if review.reminted {
            // A silent re-mint: the token was dead, nothing was written, and
            // fresh terms are already on screen. Not an error to report.
            //
            // Read off the flag the flow sets for exactly this, not off "is the
            // sheet still up". The two agree today only because every failing
            // branch now takes the sheet down, and inferring an outcome from a
            // presentation state is how a future branch that keeps it up gets
            // its hard failure reported with the gentle haptic.
            AppHaptics.warning()
        } else {
            AppHaptics.error()
        }
    }

    private func finishCreated(currencyCode: String) {
        // The currency is only a lasting preference once it has actually been
        // used to create something; mid-edit exploration must not rewrite the
        // app-wide default. It used to be written from an onChange, so tapping
        // USD to see what a figure looked like and then cancelling left every
        // future debt, expense and pay sheet denominated in dollars.
        preferredPayCurrencyCode = currencyCode
        AppHaptics.success()
        dismiss()
    }

    @ViewBuilder
    private var termsSheet: some View {
        if let pending = review.pending {
            ExpenseReviewSheet(
                document: pending.document,
                terms: pending.terms,
                reviewExpiresAt: pending.expiresAt,
                confirmTitle: "expense_review_confirm_cta".localized,
                isSubmitting: review.isCommitting,
                onConfirm: { hash in Task { await commit(acceptedDocumentHash: hash) } },
                onCancel: { review.isPresentingTerms = false }
            )
            // Identity keyed on the hash so a silently re-minted review
            // (`ExpenseReviewRecovery.remint`) rebuilds the sheet from scratch.
            // Without it the checkbox is `@State` on a view whose identity never
            // changed, so it would stay ON for a document the reader has not
            // seen — an accepted signature on unread terms, which is the one
            // thing this whole flow exists to prevent.
            .id(pending.document.contentHash)
        }
    }

    private var disabledReason: String? {
        guard !isFormValid, !isLoadingParticipants else { return nil }
        if draft.normalizedTitle.isEmpty {
            return "form_reason_enter_title".localized
        }
        if draft.amountMinor == nil {
            return "form_reason_enter_amount".localized
        }
        if !hasResolvedParticipants {
            // No longer custom-only: an equal split is now blocked on the same
            // fetch, because its divisibility test divides by the participant
            // count. Without this branch the shares message would be shown for a
            // rule the user cannot satisfy — the people never loaded.
            return "error_load_participants".localized
        }
        // Name the fix, not the rule: a total that does not divide has exactly two
        // ways out, and one of them is a figure the form can state.
        if let equalSplitCorrection, let amountMinor = draft.amountMinor {
            return String(
                format: "form_reason_equal_split_round".localized,
                MoneyCodec.currencyString(
                    fromMinorUnits: equalSplitCorrection.nearestMinor(to: amountMinor),
                    code: draft.currencyCode
                )
            )
        }
        if draft.splitType == .custom {
            // A 0 against one person and the whole bill against the other still
            // sums to the total, so `customSharesMatchAmount` is true while
            // `isFormValid` refuses that zero share: the mismatch sentence would
            // be a lie and the branch below would hand back nil, leaving exactly
            // the silently gray button this line exists to prevent. Same split
            // the group sheet already makes (CreateExpenseView.swift:482-486).
            return customSharesMatchAmount
                ? "custom_share_invalid".localized
                : "custom_shares_total_mismatch".localized
        }
        return nil
    }

    private func loadPairParticipants() async {
        isLoadingParticipants = true
        pairUsers = await viewModel.fetchPairParticipants()
        isLoadingParticipants = false
    }

    // Equal split (the default) must show what each person will owe before
    // the user commits; a pair always splits between exactly two people.
    //
    // The halving happens in `minorStep` units, not in raw minor units, for the
    // same reason the group form quantises (CreateExpenseView.swift:87-96): UZS
    // prints no fractional part, so 7 soʻm / 2 rendered as "≈ 4 soʻm" — two
    // people paying 8 on a 7 soʻm bill — because the sub-soʻm half was rounded
    // UP on the way to the screen. Flooring to a payable unit first keeps the
    // preview at or below the real share.
    private var equalShareText: String? {
        guard draft.splitType == .equal,
              let amountMinor = draft.amountMinor, amountMinor > 0 else {
            return nil
        }
        // No preview at all for a total the validator will refuse: it used to
        // promise "each of 2 pays ≈ 22 500 soʻm" for exactly the amounts that
        // cannot be submitted, so the form looked its most confident at the moment
        // Create was guaranteed to fail.
        guard equalSplitCorrection == nil else { return nil }
        let code = MoneyCodec.normalizedCurrencyCode(draft.currencyCode) ?? "UZS"
        let step = MoneyCodec.minorStep(for: code)
        let share = MoneyCodec.currencyString(
            fromMinorUnits: ((amountMinor / step) / 2) * step,
            code: code
        )
        return String(format: "split_each_pays".localized, 2, share)
    }

    /// The inline refusal that replaces the preview, naming the two ways out and
    /// offering one of them as a figure rather than restating the rule.
    private var equalSplitRefusalText: String? {
        guard let equalSplitCorrection, let amountMinor = draft.amountMinor else { return nil }
        return String(
            format: "split_not_divisible_notice".localized,
            MoneyCodec.currencyString(fromMinorUnits: amountMinor, code: draft.currencyCode),
            participantIds.count,
            MoneyCodec.currencyString(
                fromMinorUnits: equalSplitCorrection.nearestMinor(to: amountMinor),
                code: draft.currencyCode
            )
        )
    }

    private var equalSplitRoundActionTitle: String? {
        guard let equalSplitCorrection, let amountMinor = draft.amountMinor else { return nil }
        return String(
            format: "action_round_amount".localized,
            MoneyCodec.currencyString(
                fromMinorUnits: equalSplitCorrection.nearestMinor(to: amountMinor),
                code: draft.currencyCode
            )
        )
    }

    private func roundTotalToDivisibleAmount() {
        guard let equalSplitCorrection, let amountMinor = draft.amountMinor else { return }
        draft.amount = MoneyInput.normalizedForDisplay(
            MoneyCodec.inputString(fromMinorUnits: equalSplitCorrection.nearestMinor(to: amountMinor)),
            currencyCode: draft.currencyCode
        )
        AppHaptics.selection()
    }

    private var allocatedSummaryText: String? {
        guard draft.splitType == .custom,
              let amountMinor = draft.amountMinor,
              !participantIds.isEmpty else {
            return nil
        }
        let code = MoneyCodec.normalizedCurrencyCode(draft.currencyCode) ?? "UZS"
        let allocated = participantIds
            .compactMap { draft.customShareInputs[$0].flatMap { MoneyCodec.minorUnits(fromMajorString: $0) } }
            .reduce(0, +)
        return String(
            format: "custom_split_allocated".localized,
            MoneyCodec.currencyString(fromMinorUnits: allocated, code: code),
            MoneyCodec.currencyString(fromMinorUnits: amountMinor, code: code)
        )
    }

    @ViewBuilder
    private var currencyPicker: some View {
        if currencyOptions.count <= 3 {
            Picker("label_currency".localized, selection: $draft.currencyCode) {
                ForEach(currencyOptions, id: \.self) { code in
                    Text(code).tag(code)
                }
            }
            .pickerStyle(.segmented)
        } else {
            Picker("label_currency".localized, selection: $draft.currencyCode) {
                ForEach(currencyOptions, id: \.self) { code in
                    Text(code).tag(code)
                }
            }
            .pickerStyle(.menu)
        }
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
        if hasUnsavedChanges {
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

    private func participantName(_ userId: Int) -> some View {
        Text(displayName(for: userId))
            .font(.headline.weight(.semibold))
            .foregroundStyle(.primary)
            .lineLimit(2)
            // The share field beside it already announces the person's name,
            // so the visible caption is decoration for VoiceOver.
            .accessibilityHidden(true)
    }

    private func customShareAmountField(_ userId: Int) -> some View {
        TextField("0", text: Binding(
            get: { draft.customShareInputs[userId] ?? "" },
            set: { draft.customShareInputs[userId] = $0 }
        ))
        .font(.body.weight(.semibold))
        .monospacedDigit()
        .foregroundStyle(.primary)
        .multilineTextAlignment(.trailing)
        .padding(.horizontal, AppSpacing.medium)
        .frame(minHeight: 48)
        .background(palette.surfaceAlt)
        .clipShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                .stroke(palette.border, lineWidth: AppHairline.width(for: colorScheme))
        )
        .keyboardType(.decimalPad)
        // Without this every share field in the list announces itself as "0",
        // so VoiceOver cannot tell whose share is being typed.
        .accessibilityLabel(displayName(for: userId))
        // Shares are read against a grouped running total right below them and
        // are submitted as their own `amount` strings, so they take the same
        // pass as the total: currency fraction rule, domain ceiling, then a cap
        // at the whole bill — one person's share can never exceed it.
        .onChange(of: draft.customShareInputs[userId] ?? "") { newValue in
            let normalized = MoneyInput.normalizedForDisplay(
                newValue,
                currencyCode: draft.currencyCode,
                capMinor: draft.amountMinor
            )
            if normalized != newValue { draft.customShareInputs[userId] = normalized }
        }
        // Switching the currency after the shares are typed would otherwise
        // leave sub-units the new currency cannot express in the payload.
        .onChange(of: draft.currencyCode) { newCode in
            let current = draft.customShareInputs[userId] ?? ""
            guard !current.isEmpty else { return }
            let normalized = MoneyInput.normalizedForDisplay(
                current,
                currencyCode: newCode,
                capMinor: draft.amountMinor
            )
            if normalized != current { draft.customShareInputs[userId] = normalized }
        }
    }

    private func displayName(for userId: Int) -> String {
        if let user = pairUsers.first(where: { $0.id == userId }) {
            let trimmed = user.fullName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return trimmed.isEmpty ? "user_default_name".localized : trimmed
        }
        return "user_default_name".localized
    }

    private func clearContentRefusals() {
        guard !viewModel.objectionableFields.isEmpty else { return }
        viewModel.objectionableFields = []
    }

    /// Title, period and note all land on the acceptance document the other
    /// person signs, so all three are screened and each carries its own notice.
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
        /// This copy of the component shipped with no clamp machinery at all
        /// while its pair-debt twin had it, so the same field was stopped at the
        /// cap on one sheet and bounced back as a 422 on the other.
        characterLimit: Int? = nil,
        multiline: Bool = false,
        contentNotice: ComposerContentNotice? = nil,
        field: Field? = nil
    ) -> some View {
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
                // The .decimalPad hands a ru/uz keyboard a comma, and the
                // expense endpoint's `amount` regex takes neither a comma nor a
                // grouping space, so every keystroke goes through the one shared
                // pass (which also groups for display and holds the ceiling).
                .onChange(of: text.wrappedValue) { newValue in
                    guard showCurrency else { return }
                    let normalized = MoneyInput.normalizedForDisplay(
                        newValue,
                        currencyCode: draft.currencyCode
                    )
                    if normalized != newValue { text.wrappedValue = normalized }
                }
                // Re-running it on the currency is the point: "12.34" typed
                // under USD must not survive a switch to UZS, which cannot carry
                // tiyin (422 amount.sub_unit_not_allowed).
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

            if let counterText {
                Text(counterText)
                    .font(.footnote.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(palette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    // A live hint on a field the user is already reading;
                    // VoiceOver gets the cap through the field's own value.
                    .accessibilityHidden(true)
            }

            if let contentNotice {
                ComposerContentNoticeLabel(notice: contentNotice)
            }
        }
    }
}
