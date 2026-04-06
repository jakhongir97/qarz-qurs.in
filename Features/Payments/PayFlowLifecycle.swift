import SwiftUI

private struct PayFlowLifecycleModifier: ViewModifier {
    @Binding var form: PayFlowFormState
    @Binding var preferredPayCurrencyCode: String
    let availableExecutionChannels: [PayExecutionChannel]
    let defaultAmount: Int?
    let defaultPayCurrencyCode: String?
    let defaultSourceCurrencyCode: String?
    let currencyOptions: [String]
    let allowTargetSelection: Bool
    let fixedTarget: PayTarget?
    let targetOptions: [PayTargetOption]
    let isApplePayAvailable: Bool
    let externalIntentID: String?
    let externalIntentStatus: String?
    let externalIntentURLString: String?
    let onFetchTargetOptions: (Bool) -> Void
    let onSyncSelectedTargetOption: () -> Void
    let onInvalidateReviewState: () -> Void
    let onExternalIntentIdentityChanged: () -> Void
    let onExternalIntentStatusChanged: () -> Void
    let onExternalIntentURLChanged: () -> Void
    let onStopExternalIntentPolling: () -> Void

    func body(content: Content) -> some View {
        content
            .onAppear {
                form.applyInitialSelections(
                    availableExecutionChannels: availableExecutionChannels,
                    defaultAmount: defaultAmount,
                    defaultPayCurrencyCode: defaultPayCurrencyCode,
                    defaultSourceCurrencyCode: defaultSourceCurrencyCode,
                    preferredPayCurrencyCode: preferredPayCurrencyCode,
                    currencyOptions: currencyOptions
                )
                if allowTargetSelection, fixedTarget == nil {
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
                preferredPayCurrencyCode = newValue
            }
            .onChange(of: form.sourceCurrencySelection) { _ in
                onInvalidateReviewState()
            }
            .onChange(of: form.settlementStrategy) { _ in
                onInvalidateReviewState()
            }
            .onChange(of: form.executionChannel) { _ in
                onInvalidateReviewState()
            }
            .onChange(of: isApplePayAvailable) { isAvailable in
                guard !isAvailable, form.executionChannel == .applePayIntent else { return }
                form.executionChannel = .direct
            }
            .onChange(of: form.selectedTargetOptionId) { _ in
                onInvalidateReviewState()
            }
            .onChange(of: form.amountText) { _ in
                onInvalidateReviewState()
            }
            .onChange(of: externalIntentID) { _ in
                onExternalIntentIdentityChanged()
            }
            .onChange(of: externalIntentStatus) { _ in
                onExternalIntentStatusChanged()
            }
            .onChange(of: externalIntentURLString) { _ in
                onExternalIntentURLChanged()
            }
            .onDisappear(perform: onStopExternalIntentPolling)
    }
}

extension View {
    func payFlowLifecycle(
        form: Binding<PayFlowFormState>,
        preferredPayCurrencyCode: Binding<String>,
        availableExecutionChannels: [PayExecutionChannel],
        defaultAmount: Int?,
        defaultPayCurrencyCode: String?,
        defaultSourceCurrencyCode: String?,
        currencyOptions: [String],
        allowTargetSelection: Bool,
        fixedTarget: PayTarget?,
        targetOptions: [PayTargetOption],
        isApplePayAvailable: Bool,
        externalIntentID: String?,
        externalIntentStatus: String?,
        externalIntentURLString: String?,
        onFetchTargetOptions: @escaping (Bool) -> Void,
        onSyncSelectedTargetOption: @escaping () -> Void,
        onInvalidateReviewState: @escaping () -> Void,
        onExternalIntentIdentityChanged: @escaping () -> Void,
        onExternalIntentStatusChanged: @escaping () -> Void,
        onExternalIntentURLChanged: @escaping () -> Void,
        onStopExternalIntentPolling: @escaping () -> Void
    ) -> some View {
        modifier(
            PayFlowLifecycleModifier(
                form: form,
                preferredPayCurrencyCode: preferredPayCurrencyCode,
                availableExecutionChannels: availableExecutionChannels,
                defaultAmount: defaultAmount,
                defaultPayCurrencyCode: defaultPayCurrencyCode,
                defaultSourceCurrencyCode: defaultSourceCurrencyCode,
                currencyOptions: currencyOptions,
                allowTargetSelection: allowTargetSelection,
                fixedTarget: fixedTarget,
                targetOptions: targetOptions,
                isApplePayAvailable: isApplePayAvailable,
                externalIntentID: externalIntentID,
                externalIntentStatus: externalIntentStatus,
                externalIntentURLString: externalIntentURLString,
                onFetchTargetOptions: onFetchTargetOptions,
                onSyncSelectedTargetOption: onSyncSelectedTargetOption,
                onInvalidateReviewState: onInvalidateReviewState,
                onExternalIntentIdentityChanged: onExternalIntentIdentityChanged,
                onExternalIntentStatusChanged: onExternalIntentStatusChanged,
                onExternalIntentURLChanged: onExternalIntentURLChanged,
                onStopExternalIntentPolling: onStopExternalIntentPolling
            )
        )
    }
}
