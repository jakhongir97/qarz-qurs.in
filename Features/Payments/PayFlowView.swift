import SwiftUI

struct PayFlowView: View {
    /// What this sheet settles (§5.7): one scope, one counterparty across every
    /// scope, or everything the payer owes.
    let selection: PaySelection
    let allowTargetSelection: Bool
    let defaultAmount: Int?
    let defaultMode: PayMode
    let fixedTarget: PayTarget?
    let defaultPayCurrencyCode: String?
    let defaultSourceCurrencyCode: String?
    let debugSeed: PayFlowDebugSeed?

    @StateObject private var viewModel: PayViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var appState: AppState
    @AppStorage(AppPreferenceKey.preferredPayCurrencyCode)
    private var preferredPayCurrencyCode = AppPreferenceDefaults.preferredPayCurrencyCodeFallback
    @AppStorage(AppPreferenceKey.supportedCurrencyCodes)
    private var supportedCurrencyCodesStorage = AppPreferenceDefaults.supportedCurrencyCodes

    @State private var form: PayFlowFormState

    private var isNothingToPayState: Bool {
        PayFlowFeedbackSupport.isNothingToPay(preview: viewModel.preview)
    }

    /// The server refused with "nothing open to pay". Distinct from the state above:
    /// this one keeps its banner, because a failed preview never reaches the review
    /// stage where the calm card lives, and silence is not an answer.
    private var isNothingToPayRefusal: Bool {
        PayFlowFeedbackSupport.isNothingToPayRefusal(errorCode: viewModel.errorCode)
    }

    private var visibleErrorMessage: String? {
        PayFlowFeedbackSupport.visibleErrorMessage(
            errorMessage: viewModel.errorMessage,
            isNothingToPayState: isNothingToPayState
        )
    }

    /// What the details stage is still missing, if anything — the same rule
    /// `operationInput()` would have failed on, said out loud while the button
    /// is grey instead of after a tap that appears to do nothing.
    private var reviewIncompleteReason: String? {
        guard form.stage == .details else { return nil }
        // A server that has just said "there is nothing open to pay" is also a
        // reason the button cannot continue — and the most useful one to show.
        // Without this the CTA re-armed at full strength under the banner, so the
        // payer's only feedback for tapping it again was another failed round trip.
        if isNothingToPayRefusal {
            return "error_code_nothing_to_pay".localized
        }
        return PayFlowComponentSupport.detailsIncompleteReason(
            mode: form.mode,
            amountText: form.amountText,
            target: resolvedTarget()
        )
    }

    private var currencyOptions: [String] {
        PayFlowCurrencySupport.currencyOptions(
            from: supportedCurrencyCodesStorage,
            including: [defaultPayCurrencyCode, defaultSourceCurrencyCode].compactMap { $0 }
        )
    }

    init(
        scope: ScopeContext,
        allowTargetSelection: Bool = true,
        defaultAmount: Int? = nil,
        defaultMode: PayMode = .all,
        fixedTarget: PayTarget? = nil,
        defaultPayCurrencyCode: String? = nil,
        defaultSourceCurrencyCode: String? = nil,
        debugSeed: PayFlowDebugSeed? = nil
    ) {
        self.init(
            selection: .scope(scope),
            allowTargetSelection: allowTargetSelection,
            defaultAmount: defaultAmount,
            defaultMode: defaultMode,
            fixedTarget: fixedTarget,
            defaultPayCurrencyCode: defaultPayCurrencyCode,
            defaultSourceCurrencyCode: defaultSourceCurrencyCode,
            debugSeed: debugSeed
        )
    }

    /// The scopeless forms of §5.7: "settle up with Bekzod", which spans every
    /// scope the two share, and "pay everything you owe", which names no filter
    /// at all.
    init(
        selection: PaySelection,
        allowTargetSelection: Bool = true,
        defaultAmount: Int? = nil,
        defaultMode: PayMode = .all,
        fixedTarget: PayTarget? = nil,
        defaultPayCurrencyCode: String? = nil,
        defaultSourceCurrencyCode: String? = nil,
        debugSeed: PayFlowDebugSeed? = nil
    ) {
        self.selection = selection
        self.allowTargetSelection = allowTargetSelection
        self.defaultAmount = defaultAmount
        self.defaultMode = defaultMode
        self.fixedTarget = fixedTarget
        self.defaultPayCurrencyCode = defaultPayCurrencyCode
        self.defaultSourceCurrencyCode = defaultSourceCurrencyCode
        self.debugSeed = debugSeed
        _viewModel = StateObject(wrappedValue: PayViewModel(selection: selection))
        _form = State(initialValue: PayFlowFormState(defaultMode: defaultMode, fixedTarget: fixedTarget))
    }

    var body: some View {
        switch appState.identityAccessState {
        // No Verify action. A suspended account can complete MyID and still be
        // refused, so the button would only spend a real verification attempt
        // on a gate that does not read identification.
        case .accountRestricted:
            PayFlowIdentityGateScreen(
                isChecking: false,
                onVerify: nil,
                onClose: { dismiss() }
            )

        // Read tier (§2.2): the sheet's own content is built from reads
        // (balances, previews of nothing yet), so `.required` and `.unknown`
        // render the flow instead of a wall. Every entry point that opens this
        // sheet is already wrapped in `performAfterIdentityVerification`, so a
        // phone-only session normally meets the MyID sheet at the tap and never
        // gets here; if one arrives anyway (deep link, debug seed), the execute
        // POST answers 403 `identity.verification_required` and the reactive
        // handler raises the same sheet — belt and braces, not a second gate.
        case .verified, .required, .unknown:
            payFlowContent
        }
    }

    @ViewBuilder
    private var payFlowContent: some View {
        // Read from `/enums` on every launch, not baked into the build: the flag lives
        // in the `feature_flags` table behind a one-minute cache
        // (`FeatureFlagResolver`), so an operator can take payments down between two
        // launches. `AppCapabilities` prefers `features.payments.direct_enabled`
        // (handoff §15.1) and falls back to the deprecated `payments.features.*` alias
        // — a partial `features` node must not blank this sheet, because this is one
        // of nine presentation sites and the only feedback here is an empty state.
        //
        // Fails closed on purpose: the server enforces the same flag with a 503
        // `payments.direct.disabled` (`EnsurePaymentFeatureEnabledAction`), so showing
        // the form when we could not read `/enums` would only spend the user's time on
        // a submit that cannot succeed.
        if appState.capabilities.paymentsDirectEnabled {
            PayFlowScreen(
                colorScheme: colorScheme,
                allowTargetSelection: allowTargetSelection,
                fixedTarget: fixedTarget,
                fixedTargetOption: fixedTargetOption,
                defaultDisplayCurrencyCode: defaultDisplayCurrencyCode,
                currencyOptions: currencyOptions,
                filteredTargetOptions: filteredTargetOptions,
                reviewTargetTitle: reviewTargetTitle,
                isNothingToPayState: isNothingToPayState,
                visibleErrorMessage: visibleErrorMessage,
                incompleteReason: reviewIncompleteReason,
                debugSeed: debugSeed,
                currentUserId: appState.currentUser?.id,
                defaultPayCurrencyCode: resolvedDefaultPayCurrencyCode,
                form: $form,
                viewModel: viewModel,
                onClose: { dismiss() },
                onPreview: { Task { await runPreview() } },
                onExecute: { Task { await runExecute() } },
                onEditDetails: invalidateReviewState,
                onRetryTargets: { scheduleTargetOptionsFetch(forceRefresh: true) },
                onSelectTargetOption: { _ in
                    viewModel.errorMessage = nil
                },
                onConfirmCashRequest: { id in
                    Task {
                        if await viewModel.confirmCashPaymentRequest(id: id) {
                            AppHaptics.success()
                        } else {
                            AppHaptics.error()
                        }
                    }
                },
                onCancelCashRequest: { id, reason in
                    Task {
                        if await viewModel.cancelCashPaymentRequest(id: id, reason: reason) {
                            AppHaptics.warning()
                        } else {
                            AppHaptics.error()
                        }
                    }
                },
                onDisputeCashRequest: { id, reason in
                    Task {
                        if await viewModel.disputeCashPaymentRequest(id: id, reason: reason) {
                            AppHaptics.warning()
                        } else {
                            AppHaptics.error()
                        }
                    }
                },
                amountText: { amount, currencyCode in
                    formatCurrency(amount, code: currencyCode)
                },
                allocationLabel: label(for:)
            )
            // Form-heavy money flow: the app's one sheet dress (grabber, warm
            // background, soft corner) at full height, matching the create forms.
            .appSheetChrome(detents: [.large])
            .payFlowScopeCreditorPrompt(viewModel: viewModel) { creditor in
                viewModel.chooseScopeCreditor(creditor)
                Task { await runPreview() }
            }
            .payFlowLifecycle(
                form: $form,
                preferredPayCurrencyCode: $preferredPayCurrencyCode,
                defaultAmount: defaultAmount,
                defaultPayCurrencyCode: defaultPayCurrencyCode,
                defaultSourceCurrencyCode: defaultSourceCurrencyCode,
                currencyOptions: currencyOptions,
                allowTargetSelection: allowTargetSelection,
                fixedTarget: fixedTarget,
                targetOptions: viewModel.targetOptions,
                onFetchTargetOptions: scheduleTargetOptionsFetch(forceRefresh:),
                onSyncSelectedTargetOption: syncSelectedTargetOption,
                onInvalidateReviewState: { invalidateReviewState() }
            )
        } else {
            PayFlowUnavailableScreen(onClose: { dismiss() })
        }
    }

    private var filteredTargetOptions: [PayTargetOption] {
        PayFlowTargetSupport.filteredOptions(
            targetOptions: viewModel.targetOptions,
            targetType: form.targetType
        )
    }

    private var selectedTargetOption: PayTargetOption? {
        guard let selectedTargetOptionId = form.selectedTargetOptionId else { return nil }
        return viewModel.targetOptions.first { $0.id == selectedTargetOptionId }
    }

    /// Quick-pay presenters pass only a bare (type, id) target; the human
    /// context (title, counterparty, remaining amount) is client-resolved
    /// from the same balances feed the picker uses.
    private var fixedTargetOption: PayTargetOption? {
        guard let fixedTarget else { return nil }
        return viewModel.targetOptions.first { $0.target == fixedTarget }
    }

    private var reviewTargetTitle: String? {
        guard let input = viewModel.reviewedSnapshot?.input else { return nil }
        if input.mode == .all {
            guard fixedTarget != nil else { return nil }
            // A mode description is not a title; name the thing being settled.
            return fixedTargetOption?.title ?? "pay_hero_title_selected_item".localized
        }
        if let target = input.target,
           let option = viewModel.targetOptions.first(where: { $0.target == target }) {
            return option.title
        }
        guard input.target != nil else { return nil }
        // A mode description is not a title; name the thing being settled.
        return fixedTargetOption?.title ?? "pay_hero_title_selected_item".localized
    }

    private var defaultDisplayCurrencyCode: String {
        form.defaultDisplayCurrencyCode(defaultPayCurrencyCode: defaultPayCurrencyCode)
    }

    /// What the "Default" pay-currency option resolves to, independent of the
    /// current selection, so the picker can name it instead of saying
    /// "Default" and leaving the payer to guess.
    ///
    /// Since B3 this is also what goes on the wire when the payer never touched
    /// the picker, so the literal is no longer only cosmetic: it stands in for
    /// the server's `config('currency.default_code')`
    /// (wepay app/Domain/Payments/Actions/Core/PreparePayAmountAction.php:52-55,
    /// `CURRENCY_DEFAULT_CODE`, today UZS). Callers that know the real value
    /// must pass it as `defaultPayCurrencyCode` rather than let this guess:
    /// `GET /pairs/{id}` and `GET /groups/{id}` both publish it as
    /// `balances_currency_code` (wepay app/Domain/Pairs/Actions/ShowPairAction.php:44,72
    /// and app/Domain/Groups/Actions/ShowGroupAction.php:35), and it is the
    /// currency their `current_user_owes_sum` scalar is already converted into —
    /// so a sheet prefilled from that scalar has to be labelled with it.
    private var resolvedDefaultPayCurrencyCode: String {
        MoneyCodec.normalizedCurrencyCode(defaultPayCurrencyCode) ?? "UZS"
    }

    private func syncSelectedTargetOption() {
        form.syncSelectedTargetOption(filteredTargetOptions: filteredTargetOptions)
    }

    private func scheduleTargetOptionsFetch(forceRefresh: Bool) {
        Task {
            await viewModel.fetchTargetOptions(forceRefresh: forceRefresh)
            syncSelectedTargetOption()
        }
    }

    private func runPreview() async {
        guard !viewModel.isLoading else { return }
        guard let input = operationInput() else { return }
        if await viewModel.previewPay(input: input) {
            // A stage swap is a step forward, not a jump cut.
            withAnimation(AppMotion.standard) {
                form.stage = .review
            }
            // The review is ready: a quiet forward tick, so success is felt and
            // not only failure (which already buzzes below).
            AppHaptics.selection()
        } else if !viewModel.scopeCreditorPrompt.isEmpty {
            // Not a failure the payer has to fix — the sheet has re-aimed the
            // refusal (§0.0.10) into a question and is waiting on the answer.
            AppHaptics.selection()
        } else {
            AppHaptics.error()
        }
    }

    private func runExecute() async {
        guard !viewModel.isLoading else { return }
        guard viewModel.execution == nil else { return }
        if isNothingToPayState { return }
        guard let input = operationInput() else { return }
        guard viewModel.canExecuteReviewed(input: input) else {
            invalidateReviewState()
            viewModel.errorMessage = "error_try_again".localized
            return
        }
        guard PayFlowFeedbackSupport.hasExecutableAllocations(preview: viewModel.reviewedSnapshot?.preview) else {
            viewModel.errorMessage = "payment_already_paid_subtitle".localized
            form.stage = .review
            return
        }

        if await viewModel.executeReviewedPay(
            matching: input,
            paymentChannel: .cashOffline
        ) {
            // Always land on the result card — an immediately settled payment
            // deserves its success moment, not a vanishing sheet.
            AppHaptics.success()
        } else {
            AppHaptics.error()
        }
    }

    private func resolvedTarget() -> PayTarget? {
        form.resolvedTarget(
            allowTargetSelection: allowTargetSelection,
            fixedTarget: fixedTarget,
            selectedTargetOption: selectedTargetOption
        )
    }

    private func operationInput() -> PayOperationInput? {
        let target = resolvedTarget()
        switch PayFlowAmountSupport.requestAmount(
            mode: form.mode,
            amountText: form.amountText,
            target: target
        ) {
        case .value(let amount):
            return PayOperationInput(
                selection: selection,
                amount: amount,
                mode: form.mode,
                target: target,
                // Never `form.selectedPayCurrencyCode` on its own. That is nil on
                // "Default", `encodeIfPresent` then drops `pay_currency_code` from
                // the body, and the server falls back to
                // config('currency.default_code') — wepay
                // app/Domain/Payments/Actions/Core/PreparePayAmountAction.php:52-55 —
                // which is the one currency the sheet never had to agree with.
                // Sending what the field actually says is the only way the suffix
                // the payer typed under and the currency the ledger books in can
                // be the same fact.
                //
                // Note the deliberate absence of `resolvedDefaultPayCurrencyCode`
                // here: that property ends in a client-invented `?? "UZS"`, and a
                // guess must never reach the wire. When a caller genuinely knows
                // the code we send it (closing B3); when nobody does we send
                // nothing and let the server apply `config('currency.default_code')`
                // itself. That distinction is what makes a mixed-currency bundle —
                // which passes nil on purpose — send no currency rather than a
                // wrong one.
                payCurrencyCode: form.selectedPayCurrencyCode
                    ?? MoneyCodec.normalizedCurrencyCode(defaultPayCurrencyCode),
                sourceCurrencyCode: form.resolvedSourceCurrencyCode(
                    fixedTarget: fixedTarget,
                    defaultSourceCurrencyCode: defaultSourceCurrencyCode
                )
            )
        case .invalid(let messageKey):
            viewModel.errorMessage = messageKey.localized
            // The banner may be a scroll away; the refusal still has to be felt.
            AppHaptics.error()
            return nil
        }
    }

    private func formatCurrency(_ amount: Int, code: String) -> String {
        MoneyCodec.currencyString(fromMinorUnits: amount, code: code)
    }

    private func label(for allocation: PayAllocation) -> String {
        PayFlowTargetSupport.targetDescription(for: allocation)
    }

    private func invalidateReviewState() {
        withAnimation(AppMotion.standard) {
            viewModel.invalidateReview()
            form.invalidateReviewStage()
        }
    }
}

/// "Who do you want to settle with?" — the §0.0.10 re-aim, asked rather than
/// assumed.
///
/// A dialog and not an inline card because it is a fork in the payment itself:
/// the scoped selection the payer chose is gone, and the only ways forward are
/// one creditor or none. Cancel leaves the sheet exactly as it was, refusal and
/// all, which is the honest alternative — never a quiet unfiltered retry, which
/// would settle everything the payer owes anybody.
private struct PayFlowScopeCreditorPrompt: ViewModifier {
    @ObservedObject var viewModel: PayViewModel
    let onChoose: (PayScopeCreditor) -> Void

    private var isPresented: Binding<Bool> {
        Binding(
            get: { !viewModel.scopeCreditorPrompt.isEmpty },
            set: { presented in
                guard !presented else { return }
                viewModel.scopeCreditorPrompt = []
            }
        )
    }

    func body(content: Content) -> some View {
        content.confirmationDialog(
            "pay_left_group_choose_creditor_title".localized,
            isPresented: isPresented,
            titleVisibility: .visible
        ) {
            ForEach(viewModel.scopeCreditorPrompt) { creditor in
                Button(creditor.displayName) { onChoose(creditor) }
            }
            Button("cancel".localized, role: .cancel) {}
        } message: {
            Text("pay_left_group_choose_creditor_note".localized)
        }
    }
}

private extension View {
    func payFlowScopeCreditorPrompt(
        viewModel: PayViewModel,
        onChoose: @escaping (PayScopeCreditor) -> Void
    ) -> some View {
        modifier(PayFlowScopeCreditorPrompt(viewModel: viewModel, onChoose: onChoose))
    }
}

private struct PayFlowIdentityGateScreen: View {
    let isChecking: Bool
    let onVerify: (() -> Void)?
    let onClose: () -> Void

    var body: some View {
        NavigationStack {
            ZStack {
                ChatBackground()

                if isChecking {
                    VStack(spacing: AppSpacing.small) {
                        ProgressView()
                        Text("loading".localized)
                            .font(.subheadline)
                            .foregroundStyle(AppColors.textSecondary)
                    }
                } else {
                    AppEmptyState(
                        systemImage: "person.badge.shield.checkmark",
                        title: "auth_verify_with_myid".localized,
                        subtitle: "error_code_identity_verification_required".localized,
                        actionTitle: onVerify == nil ? nil : "verify".localized,
                        action: onVerify
                    )
                    .appScreenGutter()
                }
            }
            .navigationTitle("title_send_payment".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("close".localized, action: onClose)
                }
            }
        }
        .appSheetChrome(detents: [.medium])
    }
}

private struct PayFlowUnavailableScreen: View {
    let onClose: () -> Void

    var body: some View {
        NavigationStack {
            ZStack {
                ChatBackground()

                // The app's one empty state, so this dead end reads as designed
                // rather than broken — same glyph treatment as every other.
                AppEmptyState(
                    systemImage: "banknote",
                    title: "payments_unavailable_title".localized,
                    subtitle: "payments_unavailable_message".localized
                )
                .appScreenGutter()
            }
            .navigationTitle("title_send_payment".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    // Read-only sheet: "Close" is the right verb here.
                    Button("close".localized, action: onClose)
                }
            }
        }
        // One paragraph does not earn a full-height sheet.
        .appSheetChrome(detents: [.medium])
    }
}
