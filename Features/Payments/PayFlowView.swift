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
    @Environment(\.openURL) private var openURL
    @EnvironmentObject private var appState: AppState
    @AppStorage(AppPreferenceKey.preferredPayCurrencyCode)
    private var preferredPayCurrencyCode = AppPreferenceDefaults.preferredPayCurrencyCodeFallback
    @AppStorage(AppPreferenceKey.supportedCurrencyCodes)
    private var supportedCurrencyCodesStorage = AppPreferenceDefaults.supportedCurrencyCodes

    @State private var form: PayFlowFormState
    @State private var intentStatusPollingTask: Task<Void, Never>?
    @State private var isIntentStatusAutoRefreshing = false
    @State private var lastOpenedExternalIntentURLKey: String?
    @StateObject private var applePayController = ApplePayController()

    private var isApplePayAvailable: Bool {
        ApplePaySupport.isAvailable()
    }

    private var availableExecutionChannels: [PayExecutionChannel] {
        PayExecutionChannel.supportedCases(applePayAvailable: isApplePayAvailable)
    }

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
        PayFlowCurrencySupport.currencyOptions(from: supportedCurrencyCodesStorage)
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
        PayFlowScreen(
            colorScheme: colorScheme,
            allowTargetSelection: allowTargetSelection,
            fixedTarget: fixedTarget,
            defaultDisplayCurrencyCode: defaultDisplayCurrencyCode,
            availableExecutionChannels: availableExecutionChannels,
            currencyOptions: currencyOptions,
            filteredTargetOptions: filteredTargetOptions,
            reviewTargetTitle: reviewTargetTitle,
            isNothingToPayState: isNothingToPayState,
            visibleErrorMessage: visibleErrorMessage,
            isIntentStatusAutoRefreshing: isIntentStatusAutoRefreshing,
            debugSeed: debugSeed,
            currentUserId: appState.currentUser?.id,
            form: $form,
            viewModel: viewModel,
            onClose: { dismiss() },
            onPreview: { Task { await runPreview() } },
            onExecute: { Task { await runExecute() } },
            onEditDetails: { invalidateReviewState(clearPreview: false) },
            onRefreshExternalIntent: { Task { await viewModel.refreshExternalIntentStatus() } },
            onSelectTargetOption: { _ in
                viewModel.errorMessage = nil
            },
            onConfirmCashRequest: { id in
                Task { _ = await viewModel.confirmCashPaymentRequest(id: id) }
            },
            onCancelCashRequest: { id in
                Task { _ = await viewModel.cancelCashPaymentRequest(id: id) }
            },
            onDisputeCashRequest: { id in
                Task { _ = await viewModel.disputeCashPaymentRequest(id: id) }
            },
            amountText: { amount in
                formatCurrency(amount)
            },
            allocationLabel: label(for:)
        )
        .payFlowLifecycle(
            form: $form,
            preferredPayCurrencyCode: $preferredPayCurrencyCode,
            availableExecutionChannels: availableExecutionChannels,
            defaultAmount: defaultAmount,
            defaultPayCurrencyCode: defaultPayCurrencyCode,
            defaultSourceCurrencyCode: defaultSourceCurrencyCode,
            currencyOptions: currencyOptions,
            allowTargetSelection: allowTargetSelection,
            fixedTarget: fixedTarget,
            targetOptions: viewModel.targetOptions,
            isApplePayAvailable: isApplePayAvailable,
            externalIntentID: viewModel.externalIntent?.id,
            externalIntentStatus: viewModel.externalIntent?.status,
            externalIntentURLString: viewModel.externalIntent?.nextAction?.resolvedURLString,
            onFetchTargetOptions: scheduleTargetOptionsFetch(forceRefresh:),
            onSyncSelectedTargetOption: syncSelectedTargetOption,
            onInvalidateReviewState: { invalidateReviewState() },
            onExternalIntentIdentityChanged: handleExternalIntentIdentityChanged,
            onExternalIntentStatusChanged: restartExternalIntentStatusPollingIfNeeded,
            onExternalIntentURLChanged: maybeOpenExternalPaymentLink,
            onStopExternalIntentPolling: stopExternalIntentStatusPolling
        )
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

    private var reviewTargetTitle: String? {
        form.reviewTargetTitle(
            selectedTargetOption: selectedTargetOption,
            fixedTarget: fixedTarget
        )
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
        let target = resolvedTarget()
        let amountResolution = PayFlowAmountSupport.requestAmount(
            mode: form.mode,
            amountText: form.amountText,
            target: target,
            requiresAmountForAllMode: form.executionChannel.requiresAmountForAllMode
        )
        switch amountResolution {
        case .value(let requestAmount):
            let previewSucceeded = await viewModel.previewPay(
                input: PayOperationInput(
                    scope: scope,
                    amount: requestAmount,
                    mode: form.mode,
                    target: target,
                    payCurrencyCode: form.selectedPayCurrencyCode,
                    sourceCurrencyCode: form.selectedSourceCurrencyCode,
                    settlementStrategy: form.settlementStrategy
                )
            )
            if previewSucceeded {
                form.stage = .review
            }
        case .invalid(let messageKey):
            viewModel.errorMessage = messageKey.localized
        }
    }

    private func runExecute() async {
        guard !viewModel.isLoading else { return }
        if isNothingToPayState { return }
        let target = resolvedTarget()

        let amountResolution = PayFlowAmountSupport.requestAmount(
            mode: form.mode,
            amountText: form.amountText,
            target: target,
            requiresAmountForAllMode: form.executionChannel.requiresAmountForAllMode
        )
        let requestAmount: Int?
        switch amountResolution {
        case .value(let value):
            requestAmount = value
        case .invalid(let messageKey):
            viewModel.errorMessage = messageKey.localized
            return
        }

        if PayFlowExecutionSupport.requiresFreshPreview(
            stage: form.stage,
            preview: viewModel.preview,
            errorMessage: viewModel.errorMessage
        ) {
            let previewSucceeded = await viewModel.previewPay(
                input: PayOperationInput(
                    scope: scope,
                    amount: requestAmount,
                    mode: form.mode,
                    target: target,
                    payCurrencyCode: form.selectedPayCurrencyCode,
                    sourceCurrencyCode: form.selectedSourceCurrencyCode,
                    settlementStrategy: form.settlementStrategy
                )
            )
            guard previewSucceeded else { return }
        }

        guard PayFlowFeedbackSupport.hasExecutableAllocations(preview: viewModel.preview) else {
            viewModel.errorMessage = "payment_already_paid_subtitle".localized
            form.stage = .review
            return
        }

        let operationInput = PayOperationInput(
            scope: scope,
            amount: requestAmount,
            mode: form.mode,
            target: target,
            payCurrencyCode: form.selectedPayCurrencyCode,
            sourceCurrencyCode: form.selectedSourceCurrencyCode,
            settlementStrategy: form.settlementStrategy
        )

        switch form.executionChannel {
        case .direct:
            if await viewModel.executePay(
                input: operationInput,
                paymentChannel: form.executionChannel.paymentChannel
            ) {
                dismissIfLedgerSettledImmediately()
            }
        case .applePayIntent:
            guard let preview = viewModel.preview else {
                viewModel.errorMessage = "apple_pay_unavailable_error".localized
                return
            }
            guard operationInput.amount != nil else {
                viewModel.errorMessage = "enter_valid_amount".localized
                return
            }

            do {
                let configuration = try ApplePaySupport.buildSheetConfiguration(
                    preview: preview,
                    targetTitle: reviewTargetTitle
                )
                try applePayController.present(
                    configuration: configuration,
                    createIntent: {
                        try await viewModel.createExternalIntentResult(input: operationInput, method: .applePay)
                    },
                    completion: { status, _, error in
                        Task { @MainActor in
                            switch status {
                            case .success:
                                _ = await viewModel.refreshExternalIntentStatus()
                                if ExternalIntentStatusClassifier.isSucceeded(viewModel.externalIntent?.status) {
                                    dismiss()
                                }
                            case .error:
                                if let error {
                                    viewModel.errorMessage = ErrorMessageResolver.readableMessage(for: error)
                                }
                            case .userCancellation:
                                break
                            @unknown default:
                                break
                            }
                        }
                    }
                )
            } catch {
                viewModel.errorMessage = ErrorMessageResolver.readableMessage(for: error)
            }
        case .localRedirectIntent:
            guard operationInput.amount != nil else {
                viewModel.errorMessage = "enter_valid_amount".localized
                return
            }
            _ = await viewModel.createExternalIntent(input: operationInput, method: .localRedirect)
        case .cashOffline:
            if await viewModel.executePay(
                input: operationInput,
                paymentChannel: .cashOffline
            ) {
                dismissIfLedgerSettledImmediately()
            }
        }
    }

    private func dismissIfLedgerSettledImmediately() {
        if viewModel.execution?.cashPaymentRequests?.isEmpty == false {
            form.stage = .review
            return
        }
        dismiss()
    }

    private func resolvedTarget() -> PayTarget? {
        form.resolvedTarget(
            allowTargetSelection: allowTargetSelection,
            fixedTarget: fixedTarget,
            selectedTargetOption: selectedTargetOption
        )
    }

    private func formatCurrency(_ amount: Int, code: String = "UZS") -> String {
        MoneyCodec.currencyString(fromMinorUnits: amount, code: code)
    }

    private func label(for allocation: PayAllocation) -> String {
        PayFlowTargetSupport.targetDescription(for: allocation)
    }

    private func handleExternalIntentIdentityChanged() {
        maybeOpenExternalPaymentLink()
        restartExternalIntentStatusPollingIfNeeded()
    }

    private func restartExternalIntentStatusPollingIfNeeded() {
        intentStatusPollingTask?.cancel()

        guard PayFlowExternalIntentSupport.shouldAutoRefresh(intent: viewModel.externalIntent) else {
            isIntentStatusAutoRefreshing = false
            intentStatusPollingTask = nil
            return
        }

        intentStatusPollingTask = Task { @MainActor in
            isIntentStatusAutoRefreshing = true
            defer {
                isIntentStatusAutoRefreshing = false
                intentStatusPollingTask = nil
            }

            let secondsToNanoseconds: UInt64 = 1_000_000_000

            for delay in PayFlowExternalIntentSupport.autoRefreshDelaysInSeconds {
                do {
                    try await Task.sleep(nanoseconds: delay * secondsToNanoseconds)
                } catch {
                    return
                }

                if Task.isCancelled {
                    return
                }

                let refreshed = await viewModel.refreshExternalIntentStatus()
                if !refreshed || ExternalIntentStatusClassifier.isTerminal(viewModel.externalIntent?.status) {
                    return
                }
            }
        }
    }

    private func stopExternalIntentStatusPolling() {
        intentStatusPollingTask?.cancel()
        intentStatusPollingTask = nil
        isIntentStatusAutoRefreshing = false
    }

    private func maybeOpenExternalPaymentLink() {
        guard let request = PayFlowExternalIntentSupport.openRequest(
            intent: viewModel.externalIntent,
            lastOpenedURLKey: lastOpenedExternalIntentURLKey
        ) else { return }

        lastOpenedExternalIntentURLKey = request.urlKey
        openURL(request.url)
    }

    private func invalidateReviewState(clearPreview: Bool = true) {
        viewModel.resetTransientState(clearPreview: clearPreview)
        lastOpenedExternalIntentURLKey = nil
        form.invalidateReviewStage()
        stopExternalIntentStatusPolling()
    }
}
