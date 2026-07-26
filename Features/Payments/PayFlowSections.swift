import SwiftUI
import UIKit

/// Anchors the scroll has to be able to reach on its own: the payer must never
/// tap a pinned button and see nothing change because the answer landed
/// off-screen.
private enum PayFlowScrollAnchor: Hashable {
    case stage
    case execution
    case error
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
    let onDisputeCashRequest: (Int) -> Void
    let amountText: (Int, String) -> String
    let allocationLabel: (PayAllocation) -> String

    /// What the server did, so the same fact drives the hero and the result card
    /// and the two can never contradict each other.
    private var executionOutcome: PayExecutionOutcome? {
        viewModel.execution.map(PayFlowComponentSupport.executionOutcome(for:))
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
                                    targetLoadError: viewModel.targetLoadError,
                                    debugSeed: debugSeed,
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
                        guard hasExecution else { return }
                        scroll(proxy, to: .execution, anchor: .top)
                    }
                    .onChange(of: visibleErrorMessage) { message in
                        guard let message, !message.isEmpty else { return }
                        scroll(proxy, to: .error, anchor: .bottom)
                        // A failure the payer cannot see reads as a dead button.
                        UIAccessibility.post(notification: .announcement, argument: message)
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
    let currentUserId: Int?
    let counterpartyName: String?
    let isLoading: Bool
    let onConfirm: (Int) -> Void
    let onCancel: (Int) -> Void
    let onDispute: (Int) -> Void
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
        switch outcome {
        case .awaitingConfirmation: return "pay_cash_confirmation_pending".localized
        case .recorded: return "pay_recorded".localized
        case .notRecorded: return "pay_cash_not_recorded".localized
        case .mixed: return "pay_cash_mixed_title".localized
        case .inconsistent: return "pay_cash_no_request_title".localized
        }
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
    }

    private func pendingCashRequestRow(_ request: CashPaymentRequest, palette: ChatPalette) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            HStack(alignment: .firstTextBaseline) {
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
                Spacer(minLength: AppSpacing.small)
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
                        // The money is the point of the card: it keeps its width
                        // and lets the status column truncate rather than the
                        // figure scaling down to share space.
                        .layoutPriority(1)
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
            get: { pendingCashAction != nil && pendingCashRequestID != nil },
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

    private func perform(_ action: CashPaymentRequestUserAction, requestID: Int) {
        switch action {
        case .confirm:
            onConfirm(requestID)
        case .dispute:
            onDispute(requestID)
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
    let targetLoadError: String?
    let debugSeed: PayFlowDebugSeed?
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
            if fixedTarget != nil, let fixedTargetOption {
                PayFlowFixedTargetContextCard(
                    colorScheme: colorScheme,
                    option: fixedTargetOption,
                    amountText: amountText
                )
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
                defaultPayCurrencyCode: defaultPayCurrencyCode
            )
        }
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
                PayFlowReviewDetailsCard(colorScheme: colorScheme, rows: detailRows)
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
