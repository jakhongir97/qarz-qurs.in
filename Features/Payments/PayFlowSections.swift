import SwiftUI
import UIKit

/// Anchors the scroll has to be able to reach on its own: the payer must never
/// tap a pinned button and see nothing change because the answer landed
/// off-screen.
private enum PayFlowScrollAnchor: Hashable {
    case stage
    case execution
    case error
    /// The debt-currency row. Reached by the multi-currency refusal, whose only
    /// remedy lives there and nowhere else on the screen.
    case sourceCurrency
}

struct PayFlowScreen: View {
    /// Reduce Motion turns the stage advance into a plain cross-fade: the step is
    /// still legible from the progress bar without translating the whole screen.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func stageTransition(_ insertion: Edge, _ removal: Edge) -> AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .move(edge: insertion).combined(with: .opacity),
            removal: .move(edge: removal).combined(with: .opacity)
        )
    }

    let colorScheme: ColorScheme
    let allowTargetSelection: Bool
    let fixedTarget: PayTarget?
    let fixedTargetOption: PayTargetOption?
    let defaultDisplayCurrencyCode: String
    let currencyOptions: [String]
    let filteredTargetOptions: [PayTargetOption]
    let reviewTargetTitle: String?
    let isNothingToPayState: Bool
    let visibleErrorMessage: String?
    /// Why "Review payment" is grey right now, stated before the tap instead
    /// of as an error the payer has to scroll to afterwards.
    let incompleteReason: String?
    let debugSeed: PayFlowDebugSeed?
    let currentUserId: Int?
    let defaultPayCurrencyCode: String
    @Binding var form: PayFlowFormState
    @ObservedObject var viewModel: PayViewModel
    let onClose: () -> Void
    let onPreview: () -> Void
    let onExecute: () -> Void
    let onEditDetails: () -> Void
    let onRetryTargets: () -> Void
    let onSelectTargetOption: (PayTargetOption) -> Void
    let onConfirmCashRequest: (Int) -> Void
    let onCancelCashRequest: (Int) -> Void
    let onDisputeCashRequest: (Int, String) -> Void
    let amountText: (Int, String) -> String
    let allocationLabel: (PayAllocation) -> String

    /// What the server did, so the same fact drives the hero and the result card
    /// and the two can never contradict each other.
    private var executionOutcome: PayExecutionOutcome? {
        viewModel.execution.map(PayFlowComponentSupport.executionOutcome(for:))
    }

    /// The one refusal whose remedy is a specific control rather than a retry.
    private var isMultiCurrencyRefusal: Bool {
        PayFlowFeedbackSupport.isMultiCurrencyRefusal(errorCode: viewModel.errorCode)
    }

    /// Once the payment lands, the hero must stop shouting "REVIEW" — the card
    /// is a receipt now, not a decision. "Recorded" is reserved for a ledger
    /// that actually holds the money; a 200 alone never earns it.
    private var executionEyebrow: String? {
        switch executionOutcome {
        case .awaitingConfirmation:
            return "pay_hero_eyebrow_pending".localized
        case .recorded:
            return "pay_hero_eyebrow_recorded".localized
        case .notRecorded:
            return "pay_hero_eyebrow_not_recorded".localized
        case .mixed:
            return "pay_hero_eyebrow_mixed".localized
        // A result the client cannot characterise gets no badge: the card below
        // carries the whole explanation instead of a one-word verdict.
        case .inconsistent, nil:
            return nil
        }
    }

    private func scroll(
        _ proxy: ScrollViewProxy,
        to target: PayFlowScrollAnchor,
        anchor: UnitPoint
    ) {
        withAnimation(AppMotion.standard) {
            proxy.scrollTo(target, anchor: anchor)
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ChatBackground()

                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: AppSpacing.xLarge) {
                            if form.stage == .details {
                                PayFlowDetailsStageContent(
                                    colorScheme: colorScheme,
                                    allowTargetSelection: allowTargetSelection,
                                    fixedTarget: fixedTarget,
                                    fixedTargetOption: fixedTargetOption,
                                    displayCurrencyCode: defaultDisplayCurrencyCode,
                                    defaultPayCurrencyCode: defaultPayCurrencyCode,
                                    filteredTargetOptions: filteredTargetOptions,
                                    currencyOptions: currencyOptions,
                                    isLoadingTargets: viewModel.isLoadingTargets,
                                    didAttemptTargetLoad: viewModel.didAttemptTargetLoad,
                                    targetLoadError: viewModel.targetLoadError,
                                    debugSeed: debugSeed,
                                    highlightsSourceCurrency: isMultiCurrencyRefusal,
                                    form: $form,
                                    onSelectTargetOption: onSelectTargetOption,
                                    onRetryTargets: onRetryTargets,
                                    amountText: amountText
                                )
                                // Details sits one step before review: it exits
                                // to the leading edge as the flow advances and
                                // re-enters from that edge on Edit details.
                                .transition(stageTransition(.leading, .trailing))
                            } else if let reviewedSnapshot = viewModel.reviewedSnapshot {
                                PayFlowReviewStageContent(
                                    colorScheme: colorScheme,
                                    preview: reviewedSnapshot.preview,
                                    mode: reviewedSnapshot.input.mode,
                                    reviewTargetTitle: reviewTargetTitle,
                                    isNothingToPayState: isNothingToPayState,
                                    executionEyebrow: executionEyebrow,
                                    // Once the payment has landed the result
                                    // card states the same thing; saying it
                                    // twice on one screen is noise.
                                    showsCashHandoverNote: viewModel.execution == nil
                                        && !isNothingToPayState,
                                    counterpartyName: fixedTargetOption?.counterpartyName,
                                    allocationLabel: allocationLabel
                                )
                                // Review is the next step: it advances in from the
                                // trailing edge and retreats that way on Edit.
                                .transition(stageTransition(.trailing, .leading))
                            }

                            if let execution = viewModel.execution {
                                PayFlowExecutionResultCard(
                                    colorScheme: colorScheme,
                                    execution: execution,
                                    reviewedPreview: viewModel.reviewedSnapshot?.preview,
                                    currentUserId: currentUserId,
                                    counterpartyName: fixedTargetOption?.counterpartyName,
                                    isLoading: viewModel.isLoading,
                                    onConfirm: onConfirmCashRequest,
                                    onCancel: onCancelCashRequest,
                                    onDispute: onDisputeCashRequest,
                                    fallbackCurrencyCode: defaultDisplayCurrencyCode
                                )
                                .id(PayFlowScrollAnchor.execution)
                                .transition(.opacity)
                            }

                            if let error = visibleErrorMessage {
                                // No in-banner Retry here: the bottom bar's primary
                                // action is the retry, and a second button would
                                // leave "which one re-runs the payment?" ambiguous.
                                AppErrorBanner(message: error)
                                    .id(PayFlowScrollAnchor.error)
                                    .transition(.opacity)
                            }
                        }
                        .appScreenGutter()
                        .padding(.top, AppSpacing.large)
                        .padding(.bottom, AppSpacing.xxLarge)
                        // The whole column is the "top" anchor: entering review
                        // must start at the hero, not at the offset the taller
                        // form left behind.
                        .id(PayFlowScrollAnchor.stage)
                        // The result card and the failure banner arrive from
                        // async work, so they fade in from here rather than
                        // from a withAnimation at every call site.
                        .animation(AppMotion.standard, value: viewModel.execution == nil)
                        .animation(AppMotion.standard, value: visibleErrorMessage)
                    }
                    // Hidden indicators and bounce only when the content
                    // overflows, so the short review stage stops rubber-banding
                    // against empty background.
                    .appBoundedScroll()
                    // The decimal pad has no return key, so without these the
                    // keyboard covers the rest of the form until the flow ends.
                    .scrollDismissesKeyboard(.interactively)
                    .keyboardToolbar()
                    .onChange(of: form.stage) { stage in
                        // Review is much shorter than the form; keeping the old
                        // offset drops the payer into the middle of the total.
                        guard stage == .review else { return }
                        scroll(proxy, to: .stage, anchor: .top)
                    }
                    .onChange(of: viewModel.execution != nil) { hasExecution in
                        guard hasExecution, let outcome = executionOutcome else { return }
                        scroll(proxy, to: .execution, anchor: .top)
                        // Success used to be the silent branch: the bar swapped to
                        // Done and a card was inserted mid-scroll with no focus
                        // change, so a VoiceOver user heard nothing for the app's
                        // most consequential action while the failure below was
                        // spoken. Posted after the insertion settles — an
                        // announcement made in the same frame as a layout change is
                        // routinely dropped by UIKit.
                        let spoken = PayFlowComponentSupport.outcomeTitle(outcome)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                            AppAccessibility.announce(spoken)
                        }
                    }
                    .onChange(of: visibleErrorMessage) { message in
                        guard let message, !message.isEmpty else { return }
                        // Scroll only. AppErrorBanner announces its own message on
                        // appear and on change (DesignSystem.swift:716-718), so the
                        // hand-rolled post that used to live here made VoiceOver read
                        // every pay-flow failure twice.
                        //
                        // The multi-currency refusal is the exception: its banner
                        // names a control, and landing on the banner leaves that
                        // control off-screen above it. Go to the row instead — the
                        // banner is already read out by then.
                        if isMultiCurrencyRefusal, form.stage == .details {
                            scroll(proxy, to: .sourceCurrency, anchor: .center)
                        } else {
                            scroll(proxy, to: .error, anchor: .bottom)
                        }
                    }
                }
            }
            .navigationTitle("title_send_payment".localized)
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if viewModel.execution == nil {
                    PayFlowBottomActionBar(
                        colorScheme: colorScheme,
                        stage: form.stage,
                        isLoading: viewModel.isLoading,
                        isNothingToPayState: isNothingToPayState,
                        incompleteReason: incompleteReason,
                        onPreview: onPreview,
                        onExecute: onExecute,
                        onEditDetails: onEditDetails
                    )
                } else {
                    // Terminal states keep the bottom slot alive: an explicit
                    // Done instead of an empty half-screen dead end.
                    PayFlowDoneBar(
                        colorScheme: colorScheme,
                        isLoading: viewModel.isLoading,
                        onDone: onClose
                    )
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    // "Cancel" for sheets that abandon input, "Close" only for
                    // read-only ones — and the default bar tint in both cases.
                    Button("cancel".localized, action: onClose)
                }
            }
        }
        // Money mid-flight must not be swiped away: block interactive dismiss
        // while executing and while a two-sided cash confirmation is pending,
        // matching the create-form convention. The explicit Close/Done
        // buttons remain the way out.
        .interactiveDismissDisabled(
            viewModel.isLoading || executionOutcome == .awaitingConfirmation
        )
    }
}

private struct PayFlowExecutionResultCard: View {
    let colorScheme: ColorScheme
    let execution: PayExecutionResult
    /// The quote the payer approved, kept only so the receipt can say when the
    /// executed figure differs from it. `nil` leaves the reconciliation line off.
    let reviewedPreview: PayPreviewResult?
    let currentUserId: Int?
    let counterpartyName: String?
    let isLoading: Bool
    let onConfirm: (Int) -> Void
    let onCancel: (Int) -> Void
    let onDispute: (Int, String) -> Void
    let fallbackCurrencyCode: String
    @State private var pendingCashAction: CashPaymentRequestUserAction?
    @State private var pendingCashRequestID: Int?
    // The result card animates in already-resolved, so the success glyph can't
    // rely on a state change to bounce — a one-shot on-appear latch drives it.
    @State private var didLand = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The single fact the whole card is written from: POST /pay opens cash
    /// requests, it never settles, so the receipt states what the rows say
    /// happened rather than assuming an empty list means "done".
    private var outcome: PayExecutionOutcome {
        PayFlowComponentSupport.executionOutcome(for: execution)
    }

    /// What to call a row's money when the row itself omits its currency.
    ///
    /// Cash requests are denominated in the obligations' own currency —
    /// `createCashRequests` copies `currency_code` straight off the allocation
    /// row (wepay app/Domain/Payments/Actions/Core/ExecutePayCoreAction.php:302) —
    /// so the response's own `source_currency_code`
    /// (wepay app/Domain/Payments/Actions/ExecutePayAction.php:126) is the right
    /// stand-in. The sheet's display currency is the *pay* currency and is only
    /// the last resort: after a conversion the two are different currencies, and
    /// labelling a source-currency figure with the pay code misstates the money.
    private var rowFallbackCurrencyCode: String {
        MoneyCodec.normalizedCurrencyCode(execution.sourceCurrencyCode) ?? fallbackCurrencyCode
    }

    private var outcomeGlyph: String {
        switch outcome {
        case .awaitingConfirmation: return "clock.badge.checkmark"
        case .recorded: return "checkmark.circle.fill"
        case .notRecorded: return "xmark.circle.fill"
        case .mixed: return "exclamationmark.circle.fill"
        case .inconsistent: return "exclamationmark.triangle.fill"
        }
    }

    private var outcomeTint: Color {
        switch outcome {
        case .awaitingConfirmation: return AppColors.warning
        case .recorded: return AppColors.success
        case .mixed: return AppColors.warning
        case .notRecorded, .inconsistent: return AppColors.error
        }
    }

    private var outcomeTitle: String {
        PayFlowComponentSupport.outcomeTitle(outcome)
    }

    /// The receipt's own reconciliation: what the payer approved versus what the
    /// server actually allocated when the payment was executed.
    ///
    /// Nothing ties an execute to the preview that preceded it — `review_token`
    /// and `review_expires_at` do not exist — so the obligations can shrink while
    /// the payer sits on the review screen and `POST /pay` re-runs its own
    /// allocation. Until now the whole card was sourced from the quote, so that
    /// divergence was invisible.
    ///
    /// Guarded on both responses naming the SAME source currency: every money
    /// field on both sides is denominated in `source_currency_code`, and comparing
    /// two figures across different currencies (or against a null code, which is
    /// what a cross-currency fan-out answers) would state a difference that is not
    /// one. When they disagree only on the code, the line is simply omitted.
    private var totalReconciliationText: String? {
        guard let reviewedPreview,
              let executedTotal = execution.totalAllocated,
              executedTotal != reviewedPreview.totalAllocated,
              let executedCode = MoneyCodec.normalizedCurrencyCode(execution.sourceCurrencyCode),
              let reviewedCode = MoneyCodec.normalizedCurrencyCode(reviewedPreview.sourceCurrencyCode),
              executedCode == reviewedCode else {
            return nil
        }

        return String(
            format: "pay_execution_total_differs".localized,
            MoneyCodec.currencyString(fromMinorUnits: reviewedPreview.totalAllocated, code: reviewedCode),
            MoneyCodec.currencyString(fromMinorUnits: executedTotal, code: executedCode)
        )
    }

    /// The same reconciliation for the cash actually leaving the payer's hand.
    ///
    /// The quote is not locked either: `POST /pay` re-derives its own rate, and
    /// `CbuFxRateProvider` falls back to a hardcoded table whenever the live fetch
    /// fails, so the pay-currency figure can move even when the source total does
    /// not — while the hero above still shows the reviewed "You hand over …".
    /// Compared on the converted amount rather than on `fx_rate`, because a rate
    /// move too small to change the money is not news. Skipped when pay and source
    /// are the same currency, where the line above has already said this.
    private var handOverReconciliationText: String? {
        guard let reviewedPreview,
              let reviewedPay = reviewedPreview.totalAllocatedPayAmount,
              let executedPay = execution.totalAllocatedPayAmount,
              executedPay != reviewedPay,
              let executedCode = MoneyCodec.normalizedCurrencyCode(execution.payCurrencyCode),
              let reviewedCode = MoneyCodec.normalizedCurrencyCode(reviewedPreview.payCurrencyCode),
              executedCode == reviewedCode,
              executedCode != MoneyCodec.normalizedCurrencyCode(execution.sourceCurrencyCode) else {
            return nil
        }

        return String(
            format: "pay_execution_hand_over_differs".localized,
            MoneyCodec.currencyString(fromMinorUnits: reviewedPay, code: reviewedCode),
            MoneyCodec.currencyString(fromMinorUnits: executedPay, code: executedCode)
        )
    }

    private var outcomeDescription: String {
        switch outcome {
        case .awaitingConfirmation: return "pay_cash_confirmation_desc".localized
        // Never "The payment was accepted": the ledger holds this money only
        // because a receiver confirmed the handover, and the copy has to say so.
        case .recorded: return "pay_recorded_desc_confirmed".localized
        case .notRecorded: return "pay_cash_not_recorded_desc".localized
        case .mixed: return "pay_cash_mixed_desc".localized
        case .inconsistent: return "pay_cash_no_request_desc".localized
        }
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        let requests = execution.cashPaymentRequests ?? []

        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            HStack(spacing: AppSpacing.medium) {
                Image(systemName: outcomeGlyph)
                    .font(.headline.weight(.bold))
                    // The badge glyph gains depth; the state swap (recorded ↔
                    // pending) morphs instead of hard-cutting on iOS 17+, and the
                    // glyph lands with a single bounce so the confirmation beat
                    // fires alongside the success haptic PayFlowView already plays.
                    .symbolRenderingMode(.hierarchical)
                    .paySymbolReplaceTransition()
                    .payStatusSymbolBounce(didLand, reduceMotion: reduceMotion)
                    .foregroundStyle(outcomeTint)
                    .onAppear { didLand = true }

                VStack(alignment: .leading, spacing: 3) {
                    Text(outcomeTitle)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text(outcomeDescription)
                        .font(.subheadline)
                        .foregroundStyle(palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 8)
            }

            // Above the rows: the payer approved one number and the ledger took
            // another, and that is the first thing the receipt has to say.
            if let totalReconciliationText {
                Text(totalReconciliationText)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(AppColors.warning)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // And the same for the cash itself, when a rate move changed what the
            // payer hands over between the quote they approved and the send.
            if let handOverReconciliationText {
                Text(handOverReconciliationText)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(AppColors.warning)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !requests.isEmpty {
                VStack(spacing: AppSpacing.small) {
                    ForEach(requests) { request in
                        pendingCashRequestRow(request, palette: palette)

                        let actions = CashPaymentRequestActionSupport.availableActions(
                            for: request,
                            currentUserId: currentUserId
                        )
                        if !actions.isEmpty {
                            CashActionButtons(
                                actions: actions,
                                isDisabled: isLoading
                            ) { action in
                                pendingCashAction = action
                                pendingCashRequestID = request.id
                            }
                        }
                    }
                }
            }
        }
        .padding(AppSpacing.large)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
        .confirmationDialog(
            pendingCashAction?.confirmationTitle ?? "",
            isPresented: cashActionConfirmationPresented,
            titleVisibility: .visible
        ) {
            if let action = pendingCashAction {
                if action == .confirm {
                    Button(action.title) { performConfirmedCashAction(action) }
                } else {
                    Button(action.title, role: .destructive) { performConfirmedCashAction(action) }
                }
            }
            Button("cancel".localized, role: .cancel) {}
        } message: {
            Text(confirmationMessageText)
        }
        // Dispute takes the alert instead, because it is the one action that
        // wants an answer back from the reader rather than only a confirmation.
        .cashDisputeReasonAlert(
            isPresented: cashDisputePresented,
            message: confirmationMessageText
        ) { reason in
            performConfirmedCashDispute(reason: reason)
        }
    }

    private func pendingCashRequestRow(_ request: CashPaymentRequest, palette: ChatPalette) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            // The receipt's own ledger row: a three-line status column against a
            // title3 figure. Side by side at an accessibility size the figure
            // takes almost the whole card and the column it is measured before is
            // left with the first few characters of "Naqd to'lov".
            AppAdaptiveMoneyRow(verticalAlignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("type_cash_payment".localized)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.primary)
                        // A single long localized word ("Naqd to'lov") must
                        // truncate, not char-stack, when the bold amount pulls
                        // the width out from under this column.
                        .lineLimit(1)

                    if let dateLabel = DateParser.shortDateLabel(from: request.requestedAt) {
                        Text(dateLabel)
                            .font(.caption)
                            .foregroundStyle(palette.textSecondary)
                            .lineLimit(1)
                    }

                    // Only mapped statuses earn a pill: echoing the raw server
                    // value shows ru/uz payers an English word — or a bare "1".
                    if let statusLabel = PayFlowComponentSupport.cashRequestStatusLabel(request.status) {
                        // A long status ("Tasdiqlash kutilmoqda") wraps into a
                        // vertical letter-stack when the amount crushes it; hold
                        // it to one line so it truncates instead.
                        AppStatusPill(statusLabel, systemImage: "clock", tint: palette.textSecondary)
                            .lineLimit(1)
                    }
                }
            } trailing: { _ in
                // One figure, no column of its own, so the handed alignment has
                // nothing to align and the row places it.
                if let amountText = PayFlowComponentSupport.cashRequestAmountText(
                    request,
                    fallbackCurrencyCode: rowFallbackCurrencyCode
                ) {
                    // The money awaiting two-sided confirmation is the point
                    // of this card; it must not collapse to caption size.
                    Text(amountText)
                        .font(.title3.bold())
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        // No layoutPriority here any more: the row measures its
                        // trailing group first on its own, and stacked there is
                        // no width fight left to win.
                        //
                        // Only a non-destructive Copy: confirm/dispute/cancel are
                        // trust-critical and must stay as visible buttons.
                        .contextMenu {
                            Button {
                                UIPasteboard.general.string = amountText
                            } label: {
                                Label("copy_amount".localized, systemImage: "doc.on.doc")
                            }
                        }
                }
            }

            // A part of the handover the ledger could not take. It outranks the
            // waiting line because it is the one fact that contradicts what the
            // amount above appears to promise.
            if let shortfallText = PayFlowComponentSupport.cashRequestShortfallText(
                request,
                fallbackCurrencyCode: rowFallbackCurrencyCode
            ) {
                Text(shortfallText)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(AppColors.error)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // The disputing receiver's own words — the only thing the payer is
            // ever told beyond "Not recorded".
            if let failureReasonText = PayFlowComponentSupport.cashRequestFailureReasonText(request) {
                Text(failureReasonText)
                    .font(.footnote)
                    .foregroundStyle(palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let counterpartyName, request.payerId == currentUserId {
                Text(String(format: "pay_cash_request_waiting_for".localized, counterpartyName))
                    .font(.footnote)
                    .foregroundStyle(palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(AppSpacing.medium)
        .appSurface(cornerRadius: AppRadius.small, shadow: .none, fill: palette.surfaceAlt)
    }

    private var confirmationMessageText: String {
        guard let action = pendingCashAction else { return "" }
        let request = (execution.cashPaymentRequests ?? [])
            .first { $0.id == pendingCashRequestID }
        let amountText = request.flatMap {
            PayFlowComponentSupport.cashRequestAmountText($0, fallbackCurrencyCode: rowFallbackCurrencyCode)
        }
        return action.confirmationMessage(amountText: amountText)
    }

    private var cashActionConfirmationPresented: Binding<Bool> {
        Binding(
            get: { pendingCashAction != nil && pendingCashAction != .dispute && pendingCashRequestID != nil },
            set: { isPresented in
                if !isPresented {
                    pendingCashAction = nil
                    pendingCashRequestID = nil
                }
            }
        )
    }

    private var cashDisputePresented: Binding<Bool> {
        Binding(
            get: { pendingCashAction == .dispute && pendingCashRequestID != nil },
            set: { isPresented in
                if !isPresented {
                    pendingCashAction = nil
                    pendingCashRequestID = nil
                }
            }
        )
    }

    private func performConfirmedCashAction(_ action: CashPaymentRequestUserAction) {
        guard let requestID = pendingCashRequestID else { return }
        pendingCashAction = nil
        pendingCashRequestID = nil
        perform(action, requestID: requestID)
    }

    private func performConfirmedCashDispute(reason: String) {
        guard let requestID = pendingCashRequestID else { return }
        pendingCashAction = nil
        pendingCashRequestID = nil
        onDispute(requestID, reason)
    }

    private func perform(_ action: CashPaymentRequestUserAction, requestID: Int) {
        switch action {
        case .confirm:
            onConfirm(requestID)
        case .dispute:
            onDispute(requestID, "")
        case .cancel:
            onCancel(requestID)
        }
    }
}

private struct PayFlowDetailsStageContent: View {
    let colorScheme: ColorScheme
    let allowTargetSelection: Bool
    let fixedTarget: PayTarget?
    let fixedTargetOption: PayTargetOption?
    let displayCurrencyCode: String
    let defaultPayCurrencyCode: String
    let filteredTargetOptions: [PayTargetOption]
    let currencyOptions: [String]
    let isLoadingTargets: Bool
    let didAttemptTargetLoad: Bool
    let targetLoadError: String?
    let debugSeed: PayFlowDebugSeed?
    /// A live multi-currency refusal, whose only remedy is the debt-currency row.
    let highlightsSourceCurrency: Bool
    @Binding var form: PayFlowFormState
    let onSelectTargetOption: (PayTargetOption) -> Void
    let onRetryTargets: () -> Void
    let amountText: (Int, String) -> String

    /// The single obligation the amount is being recorded against, if any:
    /// a quick-pay fixed target, or the option chosen in target mode. `.all`
    /// mode without a fixed target settles across every item, so it has no
    /// single balance to cap against.
    private var activeTargetOption: PayTargetOption? {
        if let fixedTargetOption {
            return fixedTargetOption
        }
        guard fixedTarget == nil,
              form.mode == .target,
              let selectedId = form.selectedTargetOptionId else {
            return nil
        }
        return filteredTargetOptions.first { $0.id == selectedId }
    }

    /// Outstanding balance to cap the amount field at — only when the payer is
    /// typing in the *same* currency the balance is denominated in. A converted
    /// pay currency has no 1:1 comparison here, so we skip the cap rather than
    /// clamp against the wrong currency's minor units.
    private var overpaymentCapMinor: Int? {
        guard let option = activeTargetOption else { return nil }
        guard MoneyCodec.normalizedCurrencyCode(displayCurrencyCode)
            == MoneyCodec.normalizedCurrencyCode(option.currencyCode) else {
            return nil
        }
        return option.remainingAmount
    }

    var body: some View {
        VStack(spacing: AppSpacing.large) {
            // The flow records an offline handover — it never moves money.
            // Saying so where the payer starts typing is what keeps the
            // "Cash (offline)" badge at review from reading as a late catch.
            PayFlowChannelHint(colorScheme: colorScheme)

            // Quick-pay flows arrive with the target pre-chosen; name who and
            // what is being paid before asking for a number.
            //
            // The name comes from /me/balances, which quick-pay fetches but never
            // renders a failure for: `PayFlowTargetCard` owns the only error banner
            // and it is gated behind target selection, which no quick-pay presenter
            // can satisfy. So a failed or short-of-this-row fetch used to leave the
            // payer an amount field and nothing else — no obligation named, no
            // error, no retry, and the overpayment cap silently gone. All three
            // outcomes now say what they are.
            if fixedTarget != nil {
                if let fixedTargetOption {
                    PayFlowFixedTargetContextCard(
                        colorScheme: colorScheme,
                        option: fixedTargetOption,
                        amountText: amountText
                    )
                } else if isLoadingTargets || !didAttemptTargetLoad {
                    PayFlowFixedTargetSkeletonCard(colorScheme: colorScheme)
                } else {
                    // A fetch that failed keeps the resolver's own sentence; a fetch
                    // that succeeded without this row needs its own line, because the
                    // list-mode guidance names a type picker and an Everything mode
                    // that a fixed-target sheet does not render.
                    AppErrorBanner(
                        message: targetLoadError ?? "pay_fixed_target_unavailable".localized,
                        onRetry: onRetryTargets
                    )
                }
            }

            PayFlowAmountCard(
                colorScheme: colorScheme,
                amountText: $form.amountText,
                isAmountRequired: form.isAmountRequiredForCurrentSelection,
                guidance: form.amountGuidance,
                currencyCode: displayCurrencyCode,
                autoFocusAmountField: debugSeed?.autoFocusAmountField == true,
                overpaymentCapMinor: overpaymentCapMinor
            )

            if allowTargetSelection && fixedTarget == nil {
                PayFlowModeCard(colorScheme: colorScheme, mode: $form.mode)
            }

            if allowTargetSelection && fixedTarget == nil && form.mode == .target {
                PayFlowTargetCard(
                    colorScheme: colorScheme,
                    targetType: $form.targetType,
                    isLoadingTargets: isLoadingTargets,
                    filteredTargetOptions: filteredTargetOptions,
                    selectedTargetOptionId: $form.selectedTargetOptionId,
                    targetLoadError: targetLoadError,
                    amountText: amountText,
                    onSelectOption: onSelectTargetOption,
                    onRetryTargets: onRetryTargets
                )
            }

            PayFlowPreferencesCard(
                colorScheme: colorScheme,
                payCurrencySelection: $form.payCurrencySelection,
                sourceCurrencySelection: $form.sourceCurrencySelection,
                currencyOptions: currencyOptions,
                isSourceCurrencyLocked: fixedTarget != nil,
                defaultPayCurrencyCode: defaultPayCurrencyCode,
                highlightsSourceCurrency: highlightsSourceCurrency
            )
            .id(PayFlowScrollAnchor.sourceCurrency)
        }
    }
}

/// The shape `PayFlowFixedTargetContextCard` will take, held while /me/balances
/// is in flight. Without it the card pops in mid-typing and shoves the amount
/// field down, and its absence is indistinguishable from a failed fetch.
///
/// Drawn as bars rather than redacted text: a redacted placeholder needs literal
/// copy behind it, and hardcoded English under a blur is still English to
/// VoiceOver and to a screenshot.
private struct PayFlowFixedTargetSkeletonCard: View {
    let colorScheme: ColorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            bar(width: 64, height: 10, palette: palette)
            HStack(alignment: .top, spacing: AppSpacing.medium) {
                VStack(alignment: .leading, spacing: AppSpacing.small) {
                    bar(width: 168, height: 16, palette: palette)
                    bar(width: 112, height: 12, palette: palette)
                }
                Spacer(minLength: AppSpacing.small)
                bar(width: 84, height: 16, palette: palette)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AppSpacing.large)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("loading_pay".localized)
    }

    private func bar(width: CGFloat, height: CGFloat, palette: ChatPalette) -> some View {
        Capsule(style: .continuous)
            .fill(palette.surfaceAlt)
            .frame(width: width, height: height)
    }
}

private struct PayFlowReviewStageContent: View {
    let colorScheme: ColorScheme
    let preview: PayPreviewResult
    let mode: PayMode
    let reviewTargetTitle: String?
    let isNothingToPayState: Bool
    let executionEyebrow: String?
    var showsCashHandoverNote = false
    var counterpartyName: String? = nil
    let allocationLabel: (PayAllocation) -> String

    private var detailRows: [PayFlowLabelValueRow] {
        PayFlowComponentSupport.reviewDetailRows(preview: preview)
    }

    var body: some View {
        VStack(spacing: AppSpacing.large) {
            PayFlowPreviewCard(
                colorScheme: colorScheme,
                preview: preview,
                // All-mode names what is being settled instead of echoing the
                // nav title that sits directly above the card.
                reviewTitle: reviewTargetTitle ?? (mode == .all ? "pay_hero_title_all_items".localized : nil),
                eyebrowTitle: executionEyebrow,
                // The reference rows move out of the hero and down the sheet:
                // the review stage is one short card, and burying its rate and
                // remainder inside it leaves the rest of the screen an empty
                // band between the card and the pinned action.
                showsDetailRows: false,
                allocationLabel: allocationLabel
            )

            if isNothingToPayState {
                PayFlowNothingToPayCard(colorScheme: colorScheme)
            }

            if !detailRows.isEmpty {
                VStack(alignment: .leading, spacing: AppSpacing.small) {
                    PayFlowReviewDetailsCard(colorScheme: colorScheme, rows: detailRows)

                    // The "Not applied" row states a number; on its own the payer
                    // is left to invent a reason for it, and the reason they invent
                    // is "I still owe this". Say the actual fact once, under the row.
                    if preview.amountLeft > 0 {
                        Text("pay_amount_not_allocated_note".localized)
                            .font(.footnote)
                            .foregroundStyle(ChatPalette(colorScheme: colorScheme).textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, AppSpacing.small)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if showsCashHandoverNote {
                PayFlowCashHandoverNote(
                    colorScheme: colorScheme,
                    counterpartyName: counterpartyName
                )
            }
        }
    }
}

private struct PayFlowNothingToPayCard: View {
    let colorScheme: ColorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        HStack(spacing: AppSpacing.medium) {
            Image(systemName: "checkmark.seal.fill")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(AppColors.success)
            VStack(alignment: .leading, spacing: 3) {
                Text("payment_already_paid_title".localized)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.primary)
                Text("payment_already_paid_subtitle".localized)
                    .font(.caption.weight(.regular))
                    .foregroundStyle(palette.textSecondary)
            }
            Spacer(minLength: 8)
        }
        .padding(AppSpacing.large)
        .appSurface(cornerRadius: AppRadius.medium, shadow: .none, fill: palette.surfaceAlt)
    }
}

private extension View {
    /// Symbol-replace transition for a status glyph whose name changes with
    /// state, gated to iOS 17 where the effect exists (no-op below).
    @ViewBuilder
    func paySymbolReplaceTransition() -> some View {
        if #available(iOS 17, *) {
            self.contentTransition(.symbolEffect(.replace))
        } else {
            self
        }
    }

    /// One-shot bounce for a status glyph the moment it lands, gated to iOS 17
    /// where the effect exists and suppressed under Reduce Motion.
    @ViewBuilder
    func payStatusSymbolBounce<Value: Equatable>(_ value: Value, reduceMotion: Bool) -> some View {
        if #available(iOS 17, *), !reduceMotion {
            self.appSymbolBounce(value)
        } else {
            self
        }
    }
}
