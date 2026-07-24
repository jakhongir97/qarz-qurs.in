import SwiftUI

struct PayFlowView: View {
    let scope: ScopeContext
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
        PayFlowFeedbackSupport.isNothingToPay(
            preview: viewModel.preview,
            errorMessage: viewModel.errorMessage
        )
    }

    private var visibleErrorMessage: String? {
        PayFlowFeedbackSupport.visibleErrorMessage(
            errorMessage: viewModel.errorMessage,
            isNothingToPayState: isNothingToPayState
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
        self.scope = scope
        self.allowTargetSelection = allowTargetSelection
        self.defaultAmount = defaultAmount
        self.defaultMode = defaultMode
        self.fixedTarget = fixedTarget
        self.defaultPayCurrencyCode = defaultPayCurrencyCode
        self.defaultSourceCurrencyCode = defaultSourceCurrencyCode
        self.debugSeed = debugSeed
        _viewModel = StateObject(wrappedValue: PayViewModel(scope: scope))
        _form = State(initialValue: PayFlowFormState(defaultMode: defaultMode, fixedTarget: fixedTarget))
    }

    var body: some View {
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
                debugSeed: debugSeed,
                currentUserId: appState.currentUser?.id,
                form: $form,
                viewModel: viewModel,
                onClose: { dismiss() },
                onPreview: { Task { await runPreview() } },
                onExecute: { Task { await runExecute() } },
                onEditDetails: invalidateReviewState,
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
                onCancelCashRequest: { id in
                    Task {
                        if await viewModel.cancelCashPaymentRequest(id: id) {
                            AppHaptics.warning()
                        } else {
                            AppHaptics.error()
                        }
                    }
                },
                onDisputeCashRequest: { id in
                    Task {
                        if await viewModel.disputeCashPaymentRequest(id: id) {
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
            return fixedTargetOption?.title ?? "desc_target_payment".localized
        }
        if let target = input.target,
           let option = viewModel.targetOptions.first(where: { $0.target == target }) {
            return option.title
        }
        guard input.target != nil else { return nil }
        return fixedTargetOption?.title ?? "desc_target_payment".localized
    }

    private var defaultDisplayCurrencyCode: String {
        form.defaultDisplayCurrencyCode(defaultPayCurrencyCode: defaultPayCurrencyCode)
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
            form.stage = .review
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
                scope: scope,
                amount: amount,
                mode: form.mode,
                target: target,
                payCurrencyCode: form.selectedPayCurrencyCode,
                sourceCurrencyCode: form.resolvedSourceCurrencyCode(
                    fixedTarget: fixedTarget,
                    defaultSourceCurrencyCode: defaultSourceCurrencyCode
                )
            )
        case .invalid(let messageKey):
            viewModel.errorMessage = messageKey.localized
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
        viewModel.invalidateReview()
        form.invalidateReviewStage()
    }
}

private struct PayFlowUnavailableScreen: View {
    let onClose: () -> Void

    var body: some View {
        NavigationStack {
            VStack(spacing: AppSpacing.large) {
                Image(systemName: "creditcard.trianglebadge.exclamationmark")
                    .font(.largeTitle)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)

                VStack(spacing: AppSpacing.small) {
                    Text("payments_unavailable_title".localized)
                        .font(.title2.bold())
                        .multilineTextAlignment(.center)

                    Text("payments_unavailable_message".localized)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

            }
            .frame(maxWidth: 420)
            .padding(AppSpacing.xLarge)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .navigationTitle("title_send_payment".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("close".localized, action: onClose)
                }
            }
        }
    }
}
