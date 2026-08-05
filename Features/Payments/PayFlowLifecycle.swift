import SwiftUI

private struct PayFlowLifecycleModifier: ViewModifier {
    @Binding var form: PayFlowFormState
    @Binding var preferredPayCurrencyCode: String
    let defaultAmount: Int?
    let defaultPayCurrencyCode: String?
    let defaultSourceCurrencyCode: String?
    let currencyOptions: [String]
    let allowTargetSelection: Bool
    let fixedTarget: PayTarget?
    let targetOptions: [PayTargetOption]
    let onFetchTargetOptions: (Bool) -> Void
    let onSyncSelectedTargetOption: () -> Void
    let onInvalidateReviewState: () -> Void

    func body(content: Content) -> some View {
        content
            .onAppear {
                form.applyInitialSelections(
                    defaultAmount: defaultAmount,
                    defaultPayCurrencyCode: defaultPayCurrencyCode,
                    defaultSourceCurrencyCode: defaultSourceCurrencyCode,
                    preferredPayCurrencyCode: preferredPayCurrencyCode,
                    currencyOptions: currencyOptions
                )
                // Fixed-target flows fetch the same balances feed so the
                // pre-chosen obligation can be named (context card + review
                // headline) instead of leaving the payer amount-only context.
                if fixedTarget != nil || allowTargetSelection {
                    onFetchTargetOptions(false)
                }
            }
            .onChange(of: form.targetType) { _ in
                onInvalidateReviewState()
                onSyncSelectedTargetOption()
            }
            .onChange(of: form.mode) { _ in
                onInvalidateReviewState()
                if form.mode == .target {
                    if allowTargetSelection, fixedTarget == nil {
                        onFetchTargetOptions(targetOptions.isEmpty)
                    }
                    onSyncSelectedTargetOption()
                }
            }
            .onChange(of: targetOptions) { _ in
                onSyncSelectedTargetOption()
            }
            .onChange(of: form.payCurrencySelection) { newValue in
                onInvalidateReviewState()
                // A caller-forced default is not a user choice. `applyInitialSelections`
                // seeds `payCurrencySelection` from `defaultPayCurrencyCode` on appear,
                // and that seed arrives here indistinguishable from a picker tap — so
                // persisting it would silently rewrite the currency the user actually
                // chose, just because they opened a sheet from a pair whose balances
                // are denominated elsewhere. Only a move AWAY from the forced value is
                // a real preference.
                guard newValue != MoneyCodec.normalizedCurrencyCode(defaultPayCurrencyCode) else { return }
                // Nor is the cash-loan pin a user choice. When the target is a
                // BORROW_REQUEST, `PayFlowDetailsStageContent` writes the
                // obligation's own currency into the form because the server
                // refuses any other one for it — and that write arrives here
                // byte-identical to a picker tap. Persisting it would leave the
                // next sheet that has no forced default labelled in a currency
                // the payer never picked, and the typed number is interpreted in
                // whatever the label says.
                guard newValue != PayFlowCashLoanCurrency.pinnedPayCurrencyCode(
                    fixedTarget: fixedTarget,
                    form: form,
                    targetOptions: targetOptions
                ) else { return }
                preferredPayCurrencyCode = newValue
            }
            .onChange(of: form.sourceCurrencySelection) { _ in
                onInvalidateReviewState()
            }
            .onChange(of: form.selectedTargetOptionId) { _ in
                onInvalidateReviewState()
            }
            .onChange(of: form.amountText) { _ in
                onInvalidateReviewState()
            }
    }
}

extension View {
    func payFlowLifecycle(
        form: Binding<PayFlowFormState>,
        preferredPayCurrencyCode: Binding<String>,
        defaultAmount: Int?,
        defaultPayCurrencyCode: String?,
        defaultSourceCurrencyCode: String?,
        currencyOptions: [String],
        allowTargetSelection: Bool,
        fixedTarget: PayTarget?,
        targetOptions: [PayTargetOption],
        onFetchTargetOptions: @escaping (Bool) -> Void,
        onSyncSelectedTargetOption: @escaping () -> Void,
        onInvalidateReviewState: @escaping () -> Void
    ) -> some View {
        modifier(
            PayFlowLifecycleModifier(
                form: form,
                preferredPayCurrencyCode: preferredPayCurrencyCode,
                defaultAmount: defaultAmount,
                defaultPayCurrencyCode: defaultPayCurrencyCode,
                defaultSourceCurrencyCode: defaultSourceCurrencyCode,
                currencyOptions: currencyOptions,
                allowTargetSelection: allowTargetSelection,
                fixedTarget: fixedTarget,
                targetOptions: targetOptions,
                onFetchTargetOptions: onFetchTargetOptions,
                onSyncSelectedTargetOption: onSyncSelectedTargetOption,
                onInvalidateReviewState: onInvalidateReviewState
            )
        )
    }
}
