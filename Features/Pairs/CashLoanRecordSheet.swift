import SwiftUI

/// The lender records cash that has already changed hands.
///
/// Not a direction flag on the borrow sheet — a different pair of endpoints.
/// `POST /pairs/{pair}/cash-loan-records/review` (`routes/api.php:310-311`)
/// writes nothing durable: it mints a 15-minute token and returns the acceptance
/// document the lender is about to sign, and takes **no** `Idempotency-Key`
/// because there is nothing to replay. `POST /pairs/{pair}/cash-loan-records`
/// (`:312-313`) is the write, and takes one. So this is two screens by
/// construction, not by taste: the terms are normalized and rendered by the
/// server before anybody signs anything.
///
/// The debt still does not exist when this sheet closes. The record lands in
/// AWAITING_BORROWER_RECEIPT and only the borrower's confirmation creates the
/// obligation, which is why the footer says so rather than congratulating anyone.
struct CashLoanRecordSheet: View {
    /// Called on a successful commit with whether the server replayed an earlier
    /// write rather than making a new one. Optional so the sheet stays usable
    /// from a caller that has nowhere to say it.
    var onCommitted: ((Bool) -> Void)? = nil
    @ObservedObject var viewModel: PairDetailViewModel
    /// The borrower's display name, when the pair snapshot has landed.
    var counterpartyName: String?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var amount = ""
    @State private var title = ""
    @State private var note = ""
    @State private var handedOverOn = CashLoanRecordSheet.latestSelectableHandoverDate()
    @State private var repaymentType: CashLoanRepaymentType = .onDemand
    @State private var dueDate = CashLoanRecordSheet.latestSelectableHandoverDate()
    @State private var pendingReview: PendingCashLoanReview?
    @State private var isShowingDocument = false
    @State private var showDiscardDialog = false
    @FocusState private var focusedField: PairLoanDraftFieldID?

    /// Not a choice. `CreatePairCashLoanReviewController.php:42` validates
    /// `currency_code` with `Rule::in(['UZS'])`.
    private let currencyCode = CreateBorrowRequestRequest.requiredCurrencyCode

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    /// Both free-text fields land inside the document the lender signs and the
    /// borrower reads, so both are screened
    /// (`CreatePairCashLoanReviewController.php:60-61`, `new NotObjectionable`).
    private func contentNotice(for text: String, field: String) -> ComposerContentNotice? {
        ComposerContentCheck.notice(
            for: text,
            field: field,
            refusedFields: viewModel.objectionableFields
        )
    }

    /// A refusal describes the exact text that was sent; a keystroke later it is
    /// accusing a field the lender has already rewritten.
    private func clearContentRefusals() {
        guard !viewModel.objectionableFields.isEmpty else { return }
        viewModel.objectionableFields = []
    }

    @ViewBuilder
    private func fieldFooter(for text: String, limit: Int, field: String) -> some View {
        let counterText = ComposerTextClamp.counterText(for: text, limit: limit)
        let notice = contentNotice(for: text, field: field)

        // Nothing at all rather than an empty container: the card is a spaced
        // VStack, so a zero-height child still opens a gap under the field.
        if counterText != nil || notice != nil {
            VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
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

                if let notice {
                    ComposerContentNoticeLabel(notice: notice)
                }
            }
        }
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            ZStack {
                ChatBackground()

                ScrollView {
                    VStack(spacing: AppSpacing.xxLarge) {
                        introBlock
                        formCard

                        if let error = viewModel.errorMessage, !error.isEmpty {
                            AppErrorBanner(message: error)
                        }
                    }
                    .appScreenGutter(top: true)
                    .padding(.bottom, AppSpacing.xxLarge)
                }
                .appBoundedScroll()
                .scrollDismissesKeyboard(.interactively)
                .autoFocus($focusedField, to: .amount)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                bottomBar
            }
            .navigationTitle("loan_record_sheet_title".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("cancel".localized) { handleDismiss() }
                        .foregroundStyle(.secondary)
                        .disabled(viewModel.isLoading)
                }
            }
            .onAppear {
                // errorMessage is the chat-scoped view model's, shared with the
                // thread behind this sheet, so an empty form must not open
                // accusing the user of a failure that happened elsewhere. Same
                // rule, same reason, as PairBorrowRequestSheet.
                viewModel.errorMessage = nil
                viewModel.objectionableFields = []
            }
        }
        // Any change to the terms invalidates the minted token: the document the
        // server hashed describes the OLD figures, and `accepted_document_hash`
        // is checked against exactly that text
        // (`BuildCashLoanAcceptanceDocumentAction.php:440-464`).
        .onChange(of: amount) { _ in invalidateReview() }
        .onChange(of: handedOverOn) { _ in
            // `after_or_equal:cash_handed_over_on` is validated against this
            // field, so a due date that was legal a moment ago may not be now.
            if dueDate < Calendar.current.startOfDay(for: handedOverOn) {
                dueDate = handedOverOn
            }
            invalidateReview()
        }
        .onChange(of: repaymentType) { _ in invalidateReview() }
        .onChange(of: dueDate) { _ in invalidateReview() }
        // `title` is `max:255` and `note` is `max:2000`
        // (`CreatePairCashLoanReviewController.php:60-61`) — the same two caps
        // every other composer holds, which is why they now come from the one
        // limits namespace instead of two locals whose doc comment had drifted
        // into contradicting itself. Stopping at the cap keeps a pasted
        // paragraph from becoming a 422, or a silent truncation, after the user
        // has already filled the rest of the form.
        .onChange(of: title) { newValue in
            let clamped = ComposerTextClamp.clamped(newValue, to: CreateDebtFieldLimits.title)
            if clamped != newValue { title = clamped }
            invalidateReview()
            clearContentRefusals()
        }
        .onChange(of: note) { newValue in
            let clamped = ComposerTextClamp.clamped(newValue, to: CreateDebtFieldLimits.note)
            if clamped != newValue { note = clamped }
            invalidateReview()
            clearContentRefusals()
        }
        .sheet(isPresented: $isShowingDocument) {
            documentStep
        }
        .appSheetChrome(detents: [.large])
        .keyboardToolbar()
        .discardChangesDialog(isPresented: $showDiscardDialog) {
            dismiss()
        }
        .interactiveDismissDisabled(viewModel.isLoading || hasUnsavedChanges)
    }

    // MARK: - Step 1

    private var introBlock: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
            Text("loan_record_intro".localized)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text("loan_record_step_hint".localized)
                .font(.footnote.weight(.medium))
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var formCard: some View {
        VStack(spacing: AppSpacing.large) {
            PairLoanDraftField(
                title: "label_amount".localized,
                placeholder: "0",
                text: $amount,
                keyboard: .decimalPad,
                showCurrency: true,
                currencyCode: currencyCode,
                field: .amount,
                focusedField: $focusedField
            )

            VStack(alignment: .leading, spacing: AppSpacing.small) {
                Text("loan_label_handed_over_on".localized)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.textSecondary)

                DatePicker(
                    "loan_label_handed_over_on".localized,
                    selection: $handedOverOn,
                    in: ...Self.latestSelectableHandoverDate(),
                    displayedComponents: .date
                )
                .datePickerStyle(.compact)
                .labelsHidden()
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityLabel("loan_label_handed_over_on".localized)
                .accessibilityIdentifier("loan_handed_over_on")
            }

            VStack(alignment: .leading, spacing: AppSpacing.small) {
                Text("loan_label_repayment".localized)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.textSecondary)

                Picker("loan_label_repayment".localized, selection: $repaymentType) {
                    ForEach(CashLoanRepaymentType.allCases, id: \.self) { type in
                        Text(type.title).tag(type)
                    }
                }
                .pickerStyle(.segmented)
                .padding(AppSpacing.xSmall)
                .background(palette.surfaceAlt)
                .clipShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
                .pairSelectionFeedback(repaymentType)
                .accessibilityIdentifier("loan_record_repayment_type")

                if repaymentType == .fixedDate {
                    // The floor is the handover date, NOT today: this records a
                    // loan that may have been given weeks ago, and
                    // `CreatePairCashLoanReviewController.php:50` asks only for
                    // `after_or_equal:cash_handed_over_on`. A past due date on an
                    // old loan is legal and meaningful — it is already overdue.
                    DatePicker(
                        "label_due_date".localized,
                        selection: $dueDate,
                        in: Calendar.current.startOfDay(for: handedOverOn)...,
                        displayedComponents: .date
                    )
                    .datePickerStyle(.compact)
                    .accessibilityIdentifier("loan_record_due_date")
                }
            }

            PairLoanDraftField(
                title: "label_title_optional".localized,
                placeholder: "placeholder_loan".localized,
                text: $title,
                field: .title,
                submitLabel: .next,
                onSubmit: { focusedField = .note },
                focusedField: $focusedField
            )

            // The counter and the notice ride as siblings rather than inside
            // `PairLoanDraftField`: that component is shared with the borrow
            // sheet and belongs to the pair-chat presentation file, so the two
            // screens are not made to agree here by editing it.
            fieldFooter(
                for: title,
                limit: CreateDebtFieldLimits.title,
                field: ComposerContentCheck.Field.title
            )

            PairLoanDraftField(
                title: "label_note_optional".localized,
                placeholder: "placeholder_note".localized,
                text: $note,
                multiline: true,
                field: .note,
                // Focusable, so Return on the title lands here — but the return
                // key must stay a return key. A `.done` label on a `.vertical`
                // field promises a submit that the field does not perform: it
                // inserts a newline and the sheet appears to ignore the tap.
                submitLabel: .`return`,
                focusedField: $focusedField
            )

            fieldFooter(
                for: note,
                limit: CreateDebtFieldLimits.note,
                field: ComposerContentCheck.Field.note
            )
        }
        .padding(AppSpacing.xLarge)
        .appSurface(cornerRadius: AppRadius.xLarge, shadow: .raised)
    }

    private var bottomBar: some View {
        VStack(spacing: AppSpacing.xSmall) {
            // A disabled CTA must explain itself; a silently gray button reads
            // as a broken form.
            if let disabledReason, !viewModel.isLoading {
                Text(disabledReason)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(palette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .multilineTextAlignment(.center)
            }

            Button {
                Task { await presentTerms() }
            } label: {
                HStack(spacing: AppSpacing.small) {
                    if viewModel.isLoading {
                        ProgressView()
                    }
                    Text(viewModel.isLoading
                         ? "status_working".localized
                         : "loan_record_review_cta".localized)
                        .font(.headline.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }
            }
            .buttonStyle(.appPrimary(isLoading: viewModel.isLoading))
            .disabled(!isFormValid || viewModel.isLoading)
            .accessibilityIdentifier("loan_record_review")

            Text(confirmationNote)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, AppSpacing.screenGutter)
        .padding(.vertical, AppSpacing.small)
        .background(AppColors.background)
    }

    // MARK: - Step 2

    @ViewBuilder
    private var documentStep: some View {
        if let pendingReview {
            CashLoanAcceptanceSheet(
                document: pendingReview.document,
                reviewExpiresAt: pendingReview.expiresAt,
                confirmTitle: "loan_record_commit_cta".localized,
                onConfirm: { hash in
                    Task { await commit(pendingReview, hash: hash) }
                },
                onCancel: { isShowingDocument = false }
            )
        }
    }

    // MARK: - Validation

    private var amountMinor: Int? {
        let value = MoneyCodec.minorUnits(
            fromMajorString: MoneyInput.sanitize(
                amount.trimmingCharacters(in: .whitespacesAndNewlines),
                currencyCode: currencyCode
            )
        )
        guard let value, value > 0 else { return nil }
        return value
    }

    /// Every rule the review endpoint enforces, checked here so the CTA is
    /// disabled rather than the submission refused. The two date rules are the
    /// ones worth stating: the handover may not be in the future
    /// (`before_or_equal:today`), and a fixed due date may not fall before the
    /// handover (`after_or_equal:cash_handed_over_on`).
    private var isFormValid: Bool {
        guard amountMinor != nil else { return false }
        guard Calendar.current.startOfDay(for: handedOverOn)
                <= Self.latestSelectableHandoverDate() else { return false }
        guard repaymentType == .fixedDate else { return true }
        return Calendar.current.startOfDay(for: dueDate)
            >= Calendar.current.startOfDay(for: handedOverOn)
    }

    private var disabledReason: String? {
        guard !isFormValid else { return nil }
        if amountMinor == nil {
            return "form_reason_enter_amount".localized
        }
        if Calendar.current.startOfDay(for: handedOverOn) > Self.latestSelectableHandoverDate() {
            return "loan_reason_handover_not_future".localized
        }
        return "loan_reason_due_date_after_handover".localized
    }

    private var normalizedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var normalizedNote: String {
        note.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var hasUnsavedChanges: Bool {
        !amount.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !normalizedTitle.isEmpty
            || !normalizedNote.isEmpty
    }

    private var confirmationNote: String {
        guard let name = counterpartyName?.trimmingCharacters(in: .whitespacesAndNewlines),
              !name.isEmpty else {
            return "loan_record_partner_confirms_note".localized
        }
        return String(format: "loan_record_partner_confirms_note_named".localized, name)
    }

    // MARK: - Actions

    /// Step 1 → step 2. Re-uses a live token rather than minting a second one:
    /// the review row is cheap but the commit's `Idempotency-Key` is derived from
    /// the token (`PairDetailViewModel.swift:794`), and a fresh token would give
    /// the server a fresh key for the same cash.
    private func presentTerms() async {
        guard isFormValid, !viewModel.isLoading else { return }
        viewModel.errorMessage = nil

        if let live = pendingReview, !live.isExpired() {
            isShowingDocument = true
            return
        }

        pendingReview = nil
        guard let response = await viewModel.reviewCashLoanRecord(
            principalAmount: amount,
            cashHandedOverOn: CashLoanRepaymentInput.wireDate(handedOverOn),
            repayment: repaymentInput,
            title: normalizedTitle.isEmpty ? nil : normalizedTitle,
            note: normalizedNote.isEmpty ? nil : normalizedNote
        ) else {
            AppHaptics.error()
            return
        }

        // No document means nothing signable. Posting a hash of app-rendered
        // copy is the one thing this flow must never do.
        guard let document = response.data.acceptanceDocument else {
            viewModel.errorMessage = "loan_document_unavailable".localized
            AppHaptics.error()
            return
        }

        pendingReview = PendingCashLoanReview(
            token: response.data.reviewToken,
            expiresAt: response.expiresAt,
            document: document
        )
        isShowingDocument = true
    }

    private func commit(_ review: PendingCashLoanReview, hash: String) async {
        isShowingDocument = false

        // Pin the locale the document was rendered under. The `content_hash`
        // covers exactly one language, so if the app language changed between
        // reading and signing, the standing `X-Locale` would no longer describe
        // the text that was signed and the server answers 409.
        let outcome = await viewModel.commitCashLoanRecord(
            reviewToken: review.token,
            acceptedDocumentHash: hash,
            documentLocale: review.document.displayLocale
        )

        switch outcome {
        case .committed:
            AppHaptics.success()
            // A replay is a success that recorded nothing just now — the write
            // landed on an earlier attempt whose response was lost. Saying
            // "recorded" for both leaves a lender who tapped twice wondering
            // whether they have created two loans.
            onCommitted?(viewModel.lastCommandWasReplay)
            dismiss()

        // The server is finished with this token, or the document behind it no
        // longer matches. Re-presenting it would earn the same refusal forever,
        // so the sheet returns to step 1 and the next tap mints a fresh review.
        case .reviewSpent:
            AppHaptics.error()
            pendingReview = nil

        // Everything else keeps the token, including a local clock that thinks it
        // expired: only the same token reproduces the same `Idempotency-Key`, and
        // a failure here may be a timeout on a write that actually landed. Minting
        // a new one would record the same cash a second time.
        case .retryable:
            AppHaptics.error()
        }
    }

    private var repaymentInput: CashLoanRepaymentInput {
        CashLoanRepaymentInput(
            type: repaymentType,
            // `prohibited_unless:repayment.type,fixed_date` — the key is omitted,
            // not sent as null, on the on-demand path.
            dueDate: repaymentType == .fixedDate ? CashLoanRepaymentInput.wireDate(dueDate) : nil
        )
    }

    private func invalidateReview() {
        if viewModel.errorMessage != nil {
            viewModel.errorMessage = nil
        }
        guard pendingReview != nil else { return }
        pendingReview = nil
    }

    private func handleDismiss() {
        guard !viewModel.isLoading else { return }
        if hasUnsavedChanges {
            showDiscardDialog = true
        } else {
            dismiss()
        }
    }

    // MARK: - Dates

    /// The latest day the handover may be declared on.
    ///
    /// `before_or_equal:today` (`CreatePairCashLoanReviewController.php:43`) and
    /// the `isAfter(today())` guard behind it
    /// (`CreatePairCashLoanReviewAction.php:56-62`) are both evaluated in the
    /// server's timezone, which is UTC (`config/app.php:74`), while the date on
    /// the wire is serialized from the device's calendar
    /// (`CashLoanRepaymentInput.wireDate`). In Tashkent (UTC+5) the two disagree
    /// between midnight and 05:00 local, so "today" would be the future to the
    /// validator — a 422 at the end of a two-step signed flow. Capping at
    /// whichever of the two days is earlier closes that window; anywhere the
    /// device is behind UTC the local day already wins and nothing changes.
    static func latestSelectableHandoverDate(now: Date = Date()) -> Date {
        let calendar = Calendar.current
        let localToday = calendar.startOfDay(for: now)

        var utcCalendar = Calendar(identifier: .gregorian)
        guard let utc = TimeZone(secondsFromGMT: 0) else { return localToday }
        utcCalendar.timeZone = utc
        let utcParts = utcCalendar.dateComponents([.year, .month, .day], from: now)
        // Re-anchored in the device's own timezone but explicitly on the
        // Gregorian calendar, not `Calendar.current`: that one follows
        // Settings > Language & Region > Calendar, and reading Gregorian
        // year/month/day numbers back through an Islamic or Buddhist calendar
        // resolves to a date centuries away — which would then win `min` and
        // pin the picker's ceiling, and its initial value, outside any range
        // the user can correct. Same hazard, same guard, as
        // `CashLoanRepaymentInput.wireDate` (`Models/CashLoan.swift:504`).
        var localCalendar = Calendar(identifier: .gregorian)
        localCalendar.timeZone = .current
        guard let serverToday = localCalendar.date(from: DateComponents(
            year: utcParts.year,
            month: utcParts.month,
            day: utcParts.day
        )) else {
            return localToday
        }

        return min(localToday, calendar.startOfDay(for: serverToday))
    }
}

/// The minted review, held across a dismissal of the document sheet.
///
/// It survives a failed commit on purpose — see `commit(_:hash:)`.
private struct PendingCashLoanReview {
    let token: String
    let expiresAt: Date?
    let document: CashLoanAcceptanceDocument

    /// Nil `review_expires_at` is treated as still-live rather than dead: the
    /// server is the authority on the TTL and answers `cash_loan.review_expired`
    /// if it disagrees, whereas guessing "expired" here would strand the user on
    /// a token that is perfectly good.
    func isExpired(now: Date = Date()) -> Bool {
        guard let expiresAt else { return false }
        return expiresAt <= now
    }
}
