import SwiftUI

/// Identifiable payload for the §3 duplicate sheet — the prefilled draft the
/// create form opens on. Item-driven so the seed travels with the presentation.
struct PairDuplicateDebtRequest: Identifiable {
    let id = UUID()
    let draft: CreatePairDebtDraft
}

private struct PairChatPresentationModifier: ViewModifier {
    let pairId: Int
    let scopeContext: ScopeContext
    let counterpartyName: String?
    let defaultPayAmount: Int
    /// The currency `defaultPayAmount` is denominated in — `pair.balances_currency_code`
    /// (`ShowPairAction.php:72`). The prefill is the pair's FX-converted net, so
    /// without this the sheet fell back to "UZS": it labelled a converted figure
    /// with the wrong code AND, since `pay_currency_code` became explicit, sent
    /// that wrong code to `POST /payments`. Nil until the pair snapshot lands,
    /// which `PayFlowView` reads as "no opinion" and resolves itself.
    let defaultPayCurrencyCode: String?
    let debtsViewModel: DebtsViewModel
    let expensesViewModel: ExpensesViewModel
    let pairDetailViewModel: PairDetailViewModel
    @Binding var selectedSummary: ChatSummaryItem?
    @Binding var targetedPayRequest: MoneyChatTargetedPayRequest?
    @Binding var showPaySheet: Bool
    /// Set when a commit turned out to be a replay of an earlier write, so the
    /// lender is told the loan was already on file rather than that they just
    /// recorded it.
    @State private var loanRecordReplayNotice: String?
    @Binding var showCreateExpenseSheet: Bool
    @Binding var showCreateDebtSheet: Bool
    /// §3 Duplicate from a history row: the seeded draft captured at the tap.
    /// `sheet(item:)` because a Bool flag carries no payload.
    @Binding var duplicateDebtRequest: PairDuplicateDebtRequest?
    /// §5: the creditor-side receive-cash sheet, scoped to this pair.
    @Binding var showReceiveCashSheet: Bool
    let counterpartyUserId: Int?
    @Binding var showBorrowRequestSheet: Bool
    @Binding var showCashLoanRecordSheet: Bool
    @Binding var showConsolidationSheet: Bool
    @Binding var detailNavigationTarget: PairChatView.DetailNavigationTarget?
    let presentPendingTargetedPayIfNeeded: () -> Void
    let scheduleRefresh: () -> Void

    /// Set by the borrow sheet's "record it instead" affordance. Two sheets
    /// cannot be on screen at once, so the switch is remembered here and acted on
    /// once the first one has finished dismissing.
    @State private var requestedCashLoanRecord = false

    func body(content: Content) -> some View {
        content
            .moneyChatCommonSheets(
                scopeContext: scopeContext,
                selectedSummary: $selectedSummary,
                targetedPayRequest: $targetedPayRequest,
                presentPendingTargetedPayIfNeeded: presentPendingTargetedPayIfNeeded,
                scheduleRefresh: scheduleRefresh
            )
            .sheet(isPresented: $showPaySheet, onDismiss: scheduleRefresh) {
                PayFlowView(
                    scope: scopeContext,
                    allowTargetSelection: true,
                    defaultAmount: defaultPayAmount,
                    defaultMode: .all,
                    defaultPayCurrencyCode: defaultPayCurrencyCode
                )
            }
            .sheet(isPresented: $showCreateExpenseSheet, onDismiss: scheduleRefresh) {
                CreatePairExpenseView(viewModel: expensesViewModel)
            }
            .sheet(isPresented: $showCreateDebtSheet, onDismiss: scheduleRefresh) {
                CreatePairDebtView(
                    viewModel: debtsViewModel,
                    counterpartyName: counterpartyName
                )
            }
            .sheet(item: $duplicateDebtRequest, onDismiss: scheduleRefresh) { request in
                CreatePairDebtView(
                    viewModel: debtsViewModel,
                    counterpartyName: counterpartyName,
                    prefill: request.draft
                )
            }
            .sheet(isPresented: $showReceiveCashSheet, onDismiss: scheduleRefresh) {
                if let counterpartyUserId {
                    ReceiveCashSheet(
                        counterpartyUserId: counterpartyUserId,
                        counterpartyName: counterpartyName,
                        // ScopeType integers per the wire: 1 = group, 2 = pair.
                        scopeType: 2,
                        scopeId: pairId,
                        defaultCurrencyCode: defaultPayCurrencyCode
                    )
                }
            }
            .sheet(isPresented: $showBorrowRequestSheet, onDismiss: handleBorrowSheetDismissal) {
                PairBorrowRequestSheet(
                    viewModel: pairDetailViewModel,
                    onRecordInstead: { requestedCashLoanRecord = true }
                )
            }
            .sheet(isPresented: $showCashLoanRecordSheet, onDismiss: scheduleRefresh) {
                CashLoanRecordSheet(
                    onCommitted: { wasReplay in
                        // Only worth a word when it was a replay. A first write
                        // needs no announcement — the record appears in the thread.
                        loanRecordReplayNotice = wasReplay
                            ? "loan_record_already_recorded".localized
                            : nil
                    },
                    viewModel: pairDetailViewModel,
                    counterpartyName: counterpartyName
                )
            }
            .alert(
                "loan_record_already_recorded_title".localized,
                isPresented: Binding(
                    get: { loanRecordReplayNotice != nil },
                    set: { if !$0 { loanRecordReplayNotice = nil } }
                )
            ) {
                Button("ok".localized, role: .cancel) { loanRecordReplayNotice = nil }
            } message: {
                Text(loanRecordReplayNotice ?? "")
            }
            .sheet(isPresented: $showConsolidationSheet, onDismiss: scheduleRefresh) {
                PairConsolidationSheet(viewModel: pairDetailViewModel)
            }
            .navigationDestination(
                isPresented: MoneyChatNavigationSupport.detailNavigationBinding(
                    target: $detailNavigationTarget
                )
            ) {
                // A second in-thread push replaces one debt id with another while
                // the presented Bool never moves, and `.debt` → `.debt` stays the
                // same `_ConditionalContent` branch — so `DebtDetailView` keeps
                // debt A's loaded snapshot while its Pay button reads the live id.
                // The target's own stable id is the identity, so a different
                // record rebuilds the leaf; the same record leaves it alone.
                PairChatDetailDestination(
                    pairId: pairId,
                    detailNavigationTarget: detailNavigationTarget,
                    pairDetailViewModel: pairDetailViewModel
                )
                .id(detailNavigationTarget?.id)
            }
    }

    /// Hands the thread over from "I want to borrow" to "I already gave the cash".
    ///
    /// Raising the second sheet inside `onDismiss` itself lands in the same
    /// runloop turn as the first sheet's teardown and UIKit silently drops the
    /// presentation, so the flag is consumed on the next turn instead.
    private func handleBorrowSheetDismissal() {
        scheduleRefresh()
        guard requestedCashLoanRecord else { return }
        requestedCashLoanRecord = false
        DispatchQueue.main.async {
            showCashLoanRecordSheet = true
        }
    }
}

private struct PairChatDetailDestination: View {
    let pairId: Int
    let detailNavigationTarget: PairChatView.DetailNavigationTarget?
    let pairDetailViewModel: PairDetailViewModel

    var body: some View {
        switch detailNavigationTarget {
        case .expense(let expenseId):
            ExpenseDetailView(scope: .pair(pairId), expenseId: expenseId)
        case .debt(let debtId):
            DebtDetailView(scope: .pair(pairId), debtId: debtId)
        case .consolidation(let proposalId):
            PairConsolidationDetailView(
                proposalId: proposalId,
                viewModel: pairDetailViewModel
            )
        case .none:
            EmptyView()
        }
    }
}

/// The quiet half of a CTA pair. It borrows `AppPrimaryButtonStyle`'s geometry
/// — 56pt tall, `AppRadius.medium` continuous — so a secondary action reads as
/// the same family of control instead of a shorter system capsule.
private struct PairSecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorScheme) private var colorScheme

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: AppRadius.medium, style: .continuous)
        let foreground = isEnabled ? AppColors.textPrimary : AppColors.textSecondary

        return configuration.label
            .foregroundStyle(foreground)
            .tint(foreground)
            .appControlLabelGeometry(minHeight: 56)
            .frame(maxWidth: .infinity)
            .background(
                isEnabled ? AppColors.surfaceHighlight : AppColors.tertiaryBackground,
                in: shape
            )
            .overlay(
                shape.stroke(AppColors.border, lineWidth: AppHairline.width(for: colorScheme))
            )
            .contentShape(shape)
            .opacity(configuration.isPressed ? 0.82 : 1)
    }
}

/// Focus targets shared by the two cash-loan create sheets, so the one draft
/// field below can drive both without being generic over each sheet's own enum.
enum PairLoanDraftFieldID: Hashable {
    case title
    case amount
    case note
}

/// The text control both cash-loan create sheets are built from.
///
/// Shared rather than copied because the hero amount field carries rules the
/// endpoints actually enforce: `.decimalPad` on a ru/uz keyboard produces a
/// comma and the display adds grouping spaces, and both
/// `CreatePairBorrowRequestController.php` and
/// `CreatePairCashLoanReviewController.php:40` validate the amount with
/// `regex:/^\d+(?:\.\d{1,2})?$/`, which takes neither. A second copy of that
/// pass would drift from this one the first time either endpoint moved.
struct PairLoanDraftField: View {
    let title: String
    let placeholder: String
    @Binding var text: String
    var keyboard: UIKeyboardType = .default
    var showCurrency: Bool = false
    var currencyCode: String = CreateBorrowRequestRequest.requiredCurrencyCode
    var multiline: Bool = false
    var field: PairLoanDraftFieldID? = nil
    var submitLabel: SubmitLabel = .done
    var onSubmit: (() -> Void)? = nil
    @FocusState.Binding var focusedField: PairLoanDraftFieldID?
    @Environment(\.colorScheme) private var colorScheme

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
            HStack(spacing: AppSpacing.small) {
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

            input
        }
    }

    private var currencyBadge: some View {
        Text(currencyCode)
            .font(.system(.caption, design: .rounded, weight: .bold))
            .padding(.horizontal, AppSpacing.xSmall)
            .padding(.vertical, 2)
            .background(palette.surfaceAlt)
            .clipShape(Capsule())
            // The amount field's own label already names the currency; read
            // twice it becomes chatter.
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var input: some View {
        let control = TextField(
            "",
            text: $text,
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
                    ? String(format: "a11y_pay_amount_field".localized, currencyCode)
                    : title
            )
            // The .decimalPad hands a ru/uz keyboard a comma, and the
            // endpoint's `amount` regex takes neither a comma nor a grouping
            // space, so every keystroke goes through the one shared pass.
            .onChange(of: text) { newValue in
                guard showCurrency else { return }
                let normalized = MoneyInput.normalizedForDisplay(newValue, currencyCode: currencyCode)
                if normalized != newValue { text = normalized }
            }
            // Re-running it on the currency is the point: "12.34" typed
            // under USD must not survive a switch to UZS, which cannot
            // carry tiyin (422 amount.sub_unit_not_allowed).
            .onChange(of: currencyCode) { newCode in
                guard showCurrency else { return }
                let current = text
                let normalized = MoneyInput.normalizedForDisplay(current, currencyCode: newCode)
                if normalized != current { text = normalized }
            }

        if let field {
            control
                .focused($focusedField, equals: field)
                .submitLabel(submitLabel)
                .onSubmit { onSubmit?() }
        } else {
            control
        }
    }
}

/// The way into the lender's flow.
///
/// It lives at the top of the borrow sheet because the ask-to-borrow sheet is
/// the only surface that names cash loans, and "I already gave the cash" is the
/// commoner of the two local cases — it must not be the one nobody can find.
private struct PairLoanRecordEntryRow: View {
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: AppSpacing.small) {
                Image(systemName: "banknote.fill")
                    .foregroundStyle(AppColors.primary)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text("loan_record_switch_prompt".localized)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("loan_record_switch_cta".localized)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(AppColors.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            .multilineTextAlignment(.leading)
            .padding(AppSpacing.medium)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                AppColors.surfaceHighlight,
                in: RoundedRectangle(cornerRadius: AppRadius.medium, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: AppRadius.medium, style: .continuous)
                    .stroke(AppColors.border, lineWidth: AppHairline.width(for: colorScheme))
            )
            // On iOS 26 a background alone establishes no hit region, so the tap
            // target collapses to the label's own rect.
            .contentShape(RoundedRectangle(cornerRadius: AppRadius.medium, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("loan_record_switch")
    }
}

/// Third sibling of the "Add" menu. It used to be a stock grouped `Form`, so
/// the app's design language dropped away mid-flow; it now carries the same
/// warm background, hero amount field, 34pt card and pinned CTA as the
/// create-expense and create-debt sheets.
private struct PairBorrowRequestSheet: View {
    @ObservedObject var viewModel: PairDetailViewModel
    /// Opens the lender-records-cash flow instead. Two different endpoints, not a
    /// direction flag: this sheet posts `POST /pairs/{pair}/borrow-requests`,
    /// which creates a PENDING ask, while the other posts the review → record
    /// pair (`routes/api.php:310-313`), which creates a signed record of cash
    /// that has already moved.
    let onRecordInstead: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var title = ""
    @State private var amount = ""
    @State private var note = ""
    /// Not a choice. `CreatePairBorrowRequestController.php:36` validates
    /// `currency_code` with `Rule::in(['UZS'])`, so every other code the global
    /// currency list offers is a guaranteed 422.
    private let currencyCode = CreateBorrowRequestRequest.requiredCurrencyCode
    @State private var repaymentType: CashLoanRepaymentType = .onDemand
    @State private var dueDate = Date()
    @State private var showDiscardDialog = false
    @State private var pendingSwitchToRecord = false
    @FocusState private var focusedField: PairLoanDraftFieldID?

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    private var normalizedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var amountMinor: Int? {
        let value = MoneyCodec.minorUnits(
            fromMajorString: amount.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        guard let value, value > 0 else { return nil }
        return value
    }

    // An amount that cannot be parsed is not a valid request; gating the CTA
    // on it keeps the failure message off the common path. The repayment terms
    // are gated for the same reason: `repayment` is required and a fixed date
    // must not be in the past, so both are refused here rather than by a 422.
    private var isFormValid: Bool {
        guard !normalizedTitle.isEmpty, amountMinor != nil else { return false }
        guard repaymentType == .fixedDate else { return true }
        return Calendar.current.startOfDay(for: dueDate) >= Calendar.current.startOfDay(for: Date())
    }

    private var repaymentInput: CashLoanRepaymentInput {
        CashLoanRepaymentInput(
            type: repaymentType,
            dueDate: repaymentType == .fixedDate ? CashLoanRepaymentInput.wireDate(dueDate) : nil
        )
    }

    private var hasUnsavedChanges: Bool {
        !normalizedTitle.isEmpty
            || !amount.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var disabledReason: String? {
        guard !isFormValid else { return nil }
        if normalizedTitle.isEmpty {
            return "form_reason_enter_title".localized
        }
        return "form_reason_enter_amount".localized
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ChatBackground()

                ScrollView {
                    VStack(spacing: AppSpacing.xxLarge) {
                        // The lender's flow has no other way in. It is the more
                        // common local case ("I already gave the cash, record
                        // it"), so it sits above the form rather than under it.
                        PairLoanRecordEntryRow(action: switchToRecord)

                        VStack(spacing: AppSpacing.large) {
                            PairLoanDraftField(
                                title: "label_title".localized,
                                placeholder: "placeholder_loan".localized,
                                text: $title,
                                field: .title,
                                submitLabel: .next,
                                onSubmit: { focusedField = .amount },
                                focusedField: $focusedField
                            )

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
                                .accessibilityIdentifier("loan_repayment_type")

                                if repaymentType == .fixedDate {
                                    DatePicker(
                                        "label_due_date".localized,
                                        selection: $dueDate,
                                        in: Date()...,
                                        displayedComponents: .date
                                    )
                                    .datePickerStyle(.compact)
                                    .accessibilityIdentifier("loan_due_date")
                                }
                            }

                            PairLoanDraftField(
                                title: "label_note_optional".localized,
                                placeholder: "placeholder_note".localized,
                                text: $note,
                                multiline: true,
                                focusedField: $focusedField
                            )
                        }
                        .padding(AppSpacing.xLarge)
                        .appSurface(cornerRadius: AppRadius.xLarge, shadow: .raised)

                        if let error = viewModel.errorMessage, !error.isEmpty {
                            AppErrorBanner(message: error)
                        }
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
                    // A disabled CTA must explain itself; a silently gray button
                    // reads as a broken form.
                    if let disabledReason, !viewModel.isLoading {
                        Text(disabledReason)
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(palette.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .multilineTextAlignment(.center)
                    }

                    Button {
                        Task { await createRequest() }
                    } label: {
                        HStack(spacing: AppSpacing.small) {
                            if viewModel.isLoading {
                                ProgressView()
                            }
                            Text(viewModel.isLoading
                                 ? "status_creating".localized
                                 : "borrow_request_send_button".localized)
                                .font(.headline.weight(.semibold))
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                        }
                    }
                    .buttonStyle(.appPrimary(isLoading: viewModel.isLoading))
                    .disabled(!isFormValid || viewModel.isLoading)

                    Text("borrow_request_partner_accepts_note".localized)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                }
                .padding(.horizontal, AppSpacing.screenGutter)
                .padding(.vertical, AppSpacing.small)
                .background(AppColors.background)
            }
            .navigationTitle("menu_borrow_request_plain".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("cancel".localized) { handleDismiss() }
                        .foregroundStyle(.secondary)
                        .disabled(viewModel.isLoading)
                }
            }
            .onAppear {
                // errorMessage is shared with the chat-scoped view model — a
                // failed history load, a 403 on a borrow decision or a cash
                // confirm that just failed all write it — so an empty form must
                // not open accusing the user of something they have not done
                // yet. Same rule, same reason, as CreatePairDebtView.
                viewModel.errorMessage = nil
            }
        }
        // ...and a stale validation error must stop accusing a field the user
        // has already corrected, or the sheet just trades an on-open banner for
        // a post-submit one.
        // Clamped here rather than in `PairLoanDraftField`: that component is
        // shared with `CashLoanRecordSheet`, which already clamps the same text
        // itself, and adding a limit to the component would cut it twice.
        //
        // `title` is `max:255` and `note` is `max:2000` on every create endpoint —
        // handoff §0.3: "`note` is now capped at 2000 characters on every create
        // endpoint. It was previously unbounded." This was the last create form
        // without either, so an over-long note was silently truncated at submit by
        // the view model's backstop and the writer was never told.
        .onChange(of: title) { newValue in
            let clamped = ComposerTextClamp.clamped(newValue, to: CreateDebtFieldLimits.title)
            if clamped != newValue { title = clamped }
            clearStaleError()
        }
        .onChange(of: amount) { _ in clearStaleError() }
        .onChange(of: note) { newValue in
            let clamped = ComposerTextClamp.clamped(newValue, to: CreateDebtFieldLimits.note)
            if clamped != newValue { note = clamped }
            clearStaleError()
        }
        // The quick-ask case opens at medium and expands when the note field
        // needs the room; the grabber comes with the shared sheet chrome.
        .appSheetChrome(detents: [.medium, .large])
        .keyboardToolbar()
        .discardChangesDialog(isPresented: $showDiscardDialog) {
            completeExit()
        }
        // A dirty form may only leave through Cancel, which routes into the
        // discard-changes dialog; swipe-down must not silently destroy input.
        .interactiveDismissDisabled(viewModel.isLoading || hasUnsavedChanges)
    }

    /// The two sheets share one presentation slot, so this one steps aside and the
    /// host raises the other once the dismissal has settled. Typed input still
    /// routes through the discard dialog first — the record form asks for
    /// different facts and cannot carry this draft over.
    private func switchToRecord() {
        guard !viewModel.isLoading else { return }
        pendingSwitchToRecord = true
        if hasUnsavedChanges {
            showDiscardDialog = true
        } else {
            completeExit()
        }
    }

    private func clearStaleError() {
        guard viewModel.errorMessage != nil else { return }
        viewModel.errorMessage = nil
    }

    private func handleDismiss() {
        guard !viewModel.isLoading else { return }
        // Cancel means cancel, even if the discard dialog was raised a moment ago
        // by the record-instead affordance.
        pendingSwitchToRecord = false
        if hasUnsavedChanges {
            showDiscardDialog = true
        } else {
            dismiss()
        }
    }

    private func completeExit() {
        if pendingSwitchToRecord {
            pendingSwitchToRecord = false
            onRecordInstead()
        }
        dismiss()
    }

    private func createRequest() async {
        let success = await viewModel.createBorrowRequest(
            title: title,
            amount: amount,
            note: note,
            repayment: repaymentInput
        )
        if success {
            AppHaptics.success()
            dismiss()
        } else {
            AppHaptics.error()
        }
    }
}

private struct PairConsolidationSheet: View {
    @ObservedObject var viewModel: PairDetailViewModel
    @AppStorage(AppPreferenceKey.supportedCurrencyCodes)
    private var supportedCurrencyCodesStorage = AppPreferenceDefaults.supportedCurrencyCodes
    @State private var currencyCode = "UZS"
    @State private var includeDueDate = false
    @State private var dueDate = Date()
    @State private var preview: ConsolidationProposal?
    @State private var previewInput: ConsolidationPreviewRequest?

    private var currencyOptions: [String] {
        PayFlowCurrencySupport.currencyOptions(from: supportedCurrencyCodesStorage)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.large) {
                    VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                        Text("menu_consolidate_plain".localized)
                            .font(.system(.title2, design: .rounded, weight: .bold))
                            .foregroundStyle(.primary)
                        Text("desc_consolidate_plain".localized)
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: AppSpacing.medium) {
                        Picker("label_target_currency".localized, selection: $currencyCode) {
                            ForEach(currencyOptions, id: \.self) { code in
                                Text(code).tag(code)
                            }
                        }
                        .pickerStyle(.segmented)
                        .pairSelectionFeedback(currencyCode)

                        Toggle("label_set_due_date".localized, isOn: $includeDueDate)
                            .pairSelectionFeedback(includeDueDate)
                        if includeDueDate {
                            DatePicker("label_due_date".localized, selection: $dueDate, displayedComponents: .date)
                        }
                    }
                    .padding(AppSpacing.cardInset)
                    .chatCardStyle(cornerRadius: AppRadius.small)

                    if let proposal = preview {
                        PairConsolidationPreviewCard(proposal: proposal)
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                    } else {
                        Text("consolidation_preview_first".localized)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }

                    if let error = viewModel.errorMessage {
                        AppErrorBanner(message: error)
                    }
                }
                .appScreenGutter(top: true)
                .padding(.bottom, 90)
            }
            .appBoundedScroll()
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                // Creating a consolidation proposal is as consequential as any
                // other create flow, so its CTA pair carries the same 56pt
                // anatomy — not two default-size system controls.
                HStack(spacing: AppSpacing.small) {
                    Button {
                        Task { await previewProposal() }
                    } label: {
                        Text("button_preview".localized)
                            .font(.headline.weight(.semibold))
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                    }
                    .buttonStyle(PairSecondaryButtonStyle())
                    .disabled(viewModel.isLoading)

                    Button {
                        Task { await createProposal() }
                    } label: {
                        Text(viewModel.isLoading ? "status_working".localized : "button_create".localized)
                            .font(.headline.weight(.semibold))
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                    }
                    .buttonStyle(.appPrimary(isLoading: viewModel.isLoading))
                    .disabled(viewModel.isLoading || !canCreateReviewedProposal)
                }
                .padding(.horizontal, AppSpacing.screenGutter)
                .padding(.vertical, AppSpacing.medium)
                .background(AppColors.background)
            }
            .navigationTitle("menu_consolidate_plain".localized)
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                // Shared chat-scoped errorMessage again: this sheet's banner
                // must report this sheet's failures, not the chat's last one.
                viewModel.errorMessage = nil
                if !currencyOptions.contains(currencyCode) {
                    currencyCode = currencyOptions.first ?? "UZS"
                }
            }
            .onChange(of: currencyCode) { _ in invalidatePreview() }
            .onChange(of: includeDueDate) { _ in invalidatePreview() }
            .onChange(of: dueDate) { _ in invalidatePreview() }
        }
        .appSheetChrome(detents: [.large])
    }

    private func previewProposal() async {
        let input = currentInput
        let result = await viewModel.previewConsolidation(
            targetCurrencyCode: input.targetCurrencyCode,
            obligationIds: input.obligationIds,
            dueDate: input.dueDate
        )
        guard input == currentInput else { return }
        // The reviewed terms slide up into place rather than snapping, so the
        // two-step preview→create flow reads as intentional.
        withAnimation(AppMotion.standard) {
            preview = result
        }
        previewInput = result == nil ? nil : input
    }

    private func createProposal() async {
        guard canCreateReviewedProposal,
              let reviewedProposal = preview,
              let input = previewInput else { return }
        guard let obligationIds = PairConsolidationPresentationSupport.reviewedObligationIds(
            proposal: reviewedProposal,
            reviewedInput: input,
            currentInput: currentInput
        ) else { return }

        preview = await viewModel.createConsolidation(
            targetCurrencyCode: input.targetCurrencyCode,
            obligationIds: obligationIds,
            dueDate: input.dueDate
        )
        previewInput = nil
    }

    private var currentInput: ConsolidationPreviewRequest {
        ConsolidationPreviewRequest(
            targetCurrencyCode: MoneyCodec.normalizedCurrencyCode(currencyCode) ?? currencyCode,
            obligationIds: nil,
            dueDate: dueDateString
        )
    }

    private var canCreateReviewedProposal: Bool {
        guard let preview, let previewInput else { return false }
        return PairConsolidationPresentationSupport.reviewedObligationIds(
            proposal: preview,
            reviewedInput: previewInput,
            currentInput: currentInput
        ) != nil
    }

    private func invalidatePreview() {
        withAnimation(AppMotion.standard) {
            preview = nil
        }
        previewInput = nil
    }

    private var dueDateString: String? {
        guard includeDueDate else { return nil }
        return Self.dateFormatter.string(from: dueDate)
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()
}

private struct PairConsolidationPreviewCard: View {
    let proposal: ConsolidationProposal

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            Text(proposal.id > 0 ? "label_consolidation".localized : "button_preview".localized)
                .font(.system(.subheadline, design: .rounded, weight: .bold))
                .foregroundStyle(.primary)

            if let total = proposal.targetTotal {
                Text(PairConsolidationPresentationSupport.amountText(total, currencyCode: proposal.targetCurrencyCode))
                    .font(.system(.title2, design: .rounded, weight: .bold))
                    .foregroundStyle(.primary)
                    // The preview total re-rolls each time the currency or set of
                    // obligations changes and a new preview lands.
                    .numericMoney(total)
            }

            PairConsolidationTermsView(proposal: proposal)
        }
        .padding(AppSpacing.cardInset)
        .chatCardStyle(cornerRadius: AppRadius.small)
    }
}

struct PairConsolidationTermsView: View {
    let proposal: ConsolidationProposal
    var currentUserId: Int? = nil
    /// Read-only surfaces (preview, detail) restate the acceptance sentence;
    /// the proposal card turns it into a real Toggle and switches this off so
    /// the sentence is never shown twice.
    var showsAcceptanceCheckbox: Bool = true
    @State private var showsAgreementReference = false

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            // `proposal.statusLabel` is deliberately unused. Contract §1: the
            // payload's prose is English the server may reword at will —
            // `ObligationConsolidationStatusEnum::label()` returns "Pending",
            // "Accepted", … — so a ru or uz reader met an English word on the
            // one card that rewrites every debt in the thread. The numeric code
            // is the fact, and `PairTimelineStatusCopy.consolidation` (the same
            // 1…5 mapping the timeline rows already use) turns it into copy in
            // the reader's language; an unmapped code renders no pill at all.
            if let status = PairTimelineStatusCopy.consolidation(proposal.status) {
                AppStatusPill(status, systemImage: "doc.text.magnifyingglass", tint: AppColors.primary)
            }

            if let dueDate = proposal.dueDate {
                Text(String(format: "due_date_value".localized, Self.readableDate(dueDate)))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            // Plain-language direction instead of legalese "Debtor: Member"
            // rows that read like a database dump.
            if let directionText {
                Text(directionText)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)
            }

            if let summary = proposal.acceptanceDocument?.summary, !summary.isEmpty {
                VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                    ForEach(summary, id: \.self) { item in
                        Text("• \(item)")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if let items = proposal.items, !items.isEmpty {
                VStack(alignment: .leading, spacing: AppSpacing.small) {
                    ForEach(items) { item in
                        VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                            Text(item.title?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
                                 ? item.title ?? ""
                                 : item.sourceType?.title ?? "type_debt".localized)
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.primary)

                            if let originalAmount = item.originalAmount {
                                termLine(
                                    "consolidation_original_amount".localized,
                                    PairConsolidationPresentationSupport.amountText(
                                        originalAmount,
                                        currencyCode: item.currencyCode
                                    )
                                )
                            }
                            if let remainingAmount = item.remainingAmount {
                                termLine(
                                    "remaining".localized,
                                    PairConsolidationPresentationSupport.amountText(
                                        remainingAmount,
                                        currencyCode: item.currencyCode
                                    )
                                )
                            }
                            if let convertedAmount = item.convertedAmount {
                                termLine(
                                    "consolidation_converted_amount".localized,
                                    PairConsolidationPresentationSupport.amountText(
                                        convertedAmount,
                                        currencyCode: item.targetCurrencyCode ?? proposal.targetCurrencyCode
                                    )
                                )
                            }
                            // A conversion rate only means something when the
                            // item is actually being converted.
                            if let fxLine = fxRateLine(for: item) {
                                termLine("label_exchange_rate".localized, fxLine)
                            }
                            if let period = item.period?.trimmingCharacters(in: .whitespacesAndNewlines),
                               !period.isEmpty {
                                termLine("label_period".localized, period)
                            }
                            if let dueDate = item.dueDate?.trimmingCharacters(in: .whitespacesAndNewlines),
                               !dueDate.isEmpty {
                                termLine("label_due_date".localized, Self.readableDate(dueDate))
                            }
                        }
                        .padding(AppSpacing.small)
                        .appSurface(cornerRadius: AppRadius.small, shadow: .none)
                    }
                }
            }

            if let document = proposal.acceptanceDocument {
                if let acceptanceText = document.acceptanceText {
                    Text(acceptanceText)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.primary)
                }
                // A "checkmark.square" glyph on a static line reads as a
                // control the user must tick; here the sentence is only being
                // quoted, so it stays plain text.
                if showsAcceptanceCheckbox {
                    let checkboxLabel = document.checkboxLabelOrDefault
                    Text(checkboxLabel)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let legalNote = document.legalNote {
                    Text(legalNote)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                }

                // The raw content hash is a developer internal; keep it
                // reachable for support, but off the card by default.
                DisclosureGroup(isExpanded: $showsAgreementReference) {
                    Text(document.contentHash)
                        .font(.system(.caption2, design: .monospaced, weight: .regular))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                        .padding(.top, AppSpacing.xSmall)
                } label: {
                    Text("consolidation_agreement_reference".localized)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.secondary)
                }
                .tint(AppColors.primary)
            }
        }
    }

    private var directionText: String? {
        guard let currentUserId else { return nil }
        if proposal.debtorId == currentUserId {
            return "consolidation_direction_you_owe".localized
        }
        if proposal.creditorId == currentUserId {
            return "consolidation_direction_owed_to_you".localized
        }
        return nil
    }

    // Server strings are wire-format "yyyy-MM-dd"; users get their locale's
    // date rendering instead.
    static func readableDate(_ rawValue: String) -> String {
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let date = Self.wireDateFormatter.date(from: trimmed) else {
            return trimmed
        }
        return AppDateFormat.date(date)
    }

    private static let wireDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    private func fxRateLine(for item: ConsolidationProposalItem) -> String? {
        guard let raw = item.fxRate?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty else {
            return nil
        }

        let sourceCode = MoneyCodec.normalizedCurrencyCode(item.currencyCode)
        let targetCode = MoneyCodec.normalizedCurrencyCode(
            item.targetCurrencyCode ?? proposal.targetCurrencyCode
        )

        // Same-currency items are not converted; a rate row is pure noise.
        if let sourceCode, let targetCode, sourceCode == targetCode {
            return nil
        }

        guard let sourceCode,
              let targetCode,
              let rate = Decimal(string: raw, locale: Locale(identifier: "en_US_POSIX")) else {
            return raw
        }

        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        // The rate row sat beside amounts formatted with the in-app locale while
        // taking its own decimal mark from the device — two conventions in one
        // sentence. Grouping matches MoneyCodec.currencyString for the same reason.
        formatter.locale = LocalizationManager.shared.locale
        formatter.usesGroupingSeparator = true
        formatter.groupingSeparator = " "
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 4
        let rateText = formatter.string(from: rate as NSDecimalNumber) ?? raw
        return "1 \(sourceCode) = \(rateText) \(targetCode)"
    }

    private func termLine(_ title: String, _ value: String) -> some View {
        // Label and value stay on one line only while both actually fit. At an
        // accessibility size they do not: the value is served width first, so a
        // long localized label ("Konvertatsiya qilingan summa") was left with a
        // few characters and broke inside a word. The label then takes the line
        // and the figure sits under it — the same two candidates the debt detail
        // fact row uses (DebtDetailSections.swift:441).
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: AppSpacing.small) {
                termTitle(title)
                Spacer(minLength: AppSpacing.small)
                // The value (amount, FX rate, date) shrinks to fit rather than
                // colliding with a long localized label on a narrow card.
                termValue(value)
                    .multilineTextAlignment(.trailing)
                    .layoutPriority(1)
            }

            VStack(alignment: .leading, spacing: 2) {
                termTitle(title)
                termValue(value)
                    .multilineTextAlignment(.leading)
            }
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(.secondary)
    }

    private func termTitle(_ title: String) -> some View {
        Text(title)
            .lineLimit(2)
    }

    private func termValue(_ value: String) -> some View {
        Text(value)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
    }
}

enum PairConsolidationPresentationSupport {
    static func amountText(_ amount: Int, currencyCode: String?) -> String {
        guard let currencyCode = MoneyCodec.normalizedCurrencyCode(currencyCode) else {
            return MoneyCodec.decimalString(fromMinorUnits: amount)
        }
        return MoneyCodec.currencyString(fromMinorUnits: amount, code: currencyCode)
    }

    static func reviewedObligationIds(
        proposal: ConsolidationProposal,
        reviewedInput: ConsolidationPreviewRequest,
        currentInput: ConsolidationPreviewRequest
    ) -> [Int]? {
        guard reviewedInput == currentInput,
              let items = proposal.items,
              !items.isEmpty else { return nil }
        let ids = items.compactMap(\.obligationId)
        guard ids.count == items.count,
              ids.allSatisfy({ $0 > 0 }),
              Set(ids).count == ids.count else { return nil }
        return ids
    }
}

private struct PairConsolidationDetailView: View {
    let proposalId: Int
    @ObservedObject var viewModel: PairDetailViewModel
    @State private var proposal: ConsolidationProposal?
    @State private var isLoading = true

    var body: some View {
        ZStack {
            ChatBackground()

            if isLoading {
                ProgressView("loading".localized)
                    .tint(.primary)
            } else if let proposal {
                ScrollView {
                    VStack(alignment: .leading, spacing: AppSpacing.large) {
                        Text("label_consolidation".localized)
                            .font(.system(.title2, design: .rounded, weight: .bold))

                        if let total = proposal.targetTotal {
                            Text(PairConsolidationPresentationSupport.amountText(
                                total,
                                currencyCode: proposal.targetCurrencyCode
                            ))
                            .font(.system(.largeTitle, design: .rounded, weight: .bold))
                        }

                        PairConsolidationTermsView(proposal: proposal)
                            .padding(AppSpacing.large)
                            .chatCardStyle(cornerRadius: AppRadius.medium)
                    }
                    .appScreenGutter(top: true)
                    .padding(.bottom, AppSpacing.xLarge)
                }
                .appBoundedScroll()
            } else {
                // The on-brand tinted-circle empty state, matching the app's
                // other failure surfaces, instead of a hand-rolled stack.
                AppEmptyState(
                    systemImage: "doc.text.magnifyingglass",
                    title: "title_consolidation_proposal".localized,
                    subtitle: viewModel.errorMessage ?? "error_try_again".localized
                )
                .padding(AppSpacing.xLarge)
            }
        }
        .navigationTitle("title_consolidation_proposal".localized)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: proposalId) {
            isLoading = true
            proposal = await viewModel.consolidationProposal(id: proposalId)
            isLoading = false
        }
    }
}

extension View {
    func pairChatPresentations(
        pairId: Int,
        scopeContext: ScopeContext,
        counterpartyName: String?,
        defaultPayAmount: Int,
        defaultPayCurrencyCode: String?,
        debtsViewModel: DebtsViewModel,
        expensesViewModel: ExpensesViewModel,
        selectedSummary: Binding<ChatSummaryItem?>,
        targetedPayRequest: Binding<MoneyChatTargetedPayRequest?>,
        showPaySheet: Binding<Bool>,
        showCreateExpenseSheet: Binding<Bool>,
        showCreateDebtSheet: Binding<Bool>,
        duplicateDebtRequest: Binding<PairDuplicateDebtRequest?>,
        showReceiveCashSheet: Binding<Bool>,
        counterpartyUserId: Int?,
        showBorrowRequestSheet: Binding<Bool>,
        showCashLoanRecordSheet: Binding<Bool>,
        showConsolidationSheet: Binding<Bool>,
        pairDetailViewModel: PairDetailViewModel,
        detailNavigationTarget: Binding<PairChatView.DetailNavigationTarget?>,
        presentPendingTargetedPayIfNeeded: @escaping () -> Void,
        scheduleRefresh: @escaping () -> Void
    ) -> some View {
        modifier(
            PairChatPresentationModifier(
                pairId: pairId,
                scopeContext: scopeContext,
                counterpartyName: counterpartyName,
                defaultPayAmount: defaultPayAmount,
                defaultPayCurrencyCode: defaultPayCurrencyCode,
                debtsViewModel: debtsViewModel,
                expensesViewModel: expensesViewModel,
                pairDetailViewModel: pairDetailViewModel,
                selectedSummary: selectedSummary,
                targetedPayRequest: targetedPayRequest,
                showPaySheet: showPaySheet,
                showCreateExpenseSheet: showCreateExpenseSheet,
                showCreateDebtSheet: showCreateDebtSheet,
                duplicateDebtRequest: duplicateDebtRequest,
                showReceiveCashSheet: showReceiveCashSheet,
                counterpartyUserId: counterpartyUserId,
                showBorrowRequestSheet: showBorrowRequestSheet,
                showCashLoanRecordSheet: showCashLoanRecordSheet,
                showConsolidationSheet: showConsolidationSheet,
                detailNavigationTarget: detailNavigationTarget,
                presentPendingTargetedPayIfNeeded: presentPendingTargetedPayIfNeeded,
                scheduleRefresh: scheduleRefresh
            )
        )
    }
}
