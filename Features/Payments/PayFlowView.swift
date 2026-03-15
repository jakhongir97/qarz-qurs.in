import SwiftUI

enum PayExecutionChannel: String, CaseIterable, Identifiable {
    case direct
    case applePayIntent
    case localRedirectIntent
    case cashOffline

    static func supportedCases(applePayAvailable: Bool) -> [PayExecutionChannel] {
        if applePayAvailable {
            return [.direct, .applePayIntent, .localRedirectIntent, .cashOffline]
        }
        return [.direct, .localRedirectIntent, .cashOffline]
    }

    var id: String { rawValue }

    var title: String {
        switch self {
        case .direct:
            return "pay_channel_direct".localized
        case .applePayIntent:
            return "pay_channel_apple_pay_intent".localized
        case .localRedirectIntent:
            return "pay_channel_local_redirect_intent".localized
        case .cashOffline:
            return "pay_channel_cash_offline".localized
        }
    }

    var actionTitle: String {
        switch self {
        case .direct:
            return "button_pay_now".localized
        case .applePayIntent:
            return "pay_action_create_apple_pay_intent".localized
        case .localRedirectIntent:
            return "pay_action_create_redirect_intent".localized
        case .cashOffline:
            return "pay_action_record_cash_payment".localized
        }
    }

    var requiresAmountForAllMode: Bool {
        switch self {
        case .direct:
            return false
        case .applePayIntent, .localRedirectIntent, .cashOffline:
            return true
        }
    }

    var paymentChannel: PaymentChannel {
        switch self {
        case .direct:
            return .direct
        case .applePayIntent:
            return .applePay
        case .localRedirectIntent:
            return .localRedirect
        case .cashOffline:
            return .cashOffline
        }
    }
}

enum PayFlowStage {
    case details
    case review
}

struct PayFlowDebugSeed {
    let autoFocusAmountField: Bool

    init(autoFocusAmountField: Bool = false) {
        self.autoFocusAmountField = autoFocusAmountField
    }
}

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
    @AppStorage(AppPreferenceKey.preferredPayCurrencyCode)
    private var preferredPayCurrencyCode = AppPreferenceDefaults.preferredPayCurrencyCodeFallback
    @AppStorage(AppPreferenceKey.supportedCurrencyCodes)
    private var supportedCurrencyCodesStorage = AppPreferenceDefaults.supportedCurrencyCodes

    @State private var amountText: String = ""
    @State private var mode: PayMode
    @State private var targetType: ObligationSourceType = .expense
    @State private var selectedTargetOptionId: String?
    @State private var payCurrencySelection: String = "DEFAULT"
    @State private var sourceCurrencySelection: String = "AUTO"
    @State private var settlementStrategy: SettlementStrategy = .simplified
    @State private var executionChannel: PayExecutionChannel = .direct
    @State private var intentStatusPollingTask: Task<Void, Never>?
    @State private var isIntentStatusAutoRefreshing = false
    @State private var lastOpenedExternalIntentURLKey: String?
    @State private var stage: PayFlowStage = .details
    @StateObject private var applePayController = ApplePayController()

    private var isAmountRequiredForCurrentSelection: Bool {
        mode == .target || executionChannel.requiresAmountForAllMode
    }

    private var isApplePayAvailable: Bool {
        ApplePaySupport.isAvailable()
    }

    private var availableExecutionChannels: [PayExecutionChannel] {
        PayExecutionChannel.supportedCases(applePayAvailable: isApplePayAvailable)
    }

    private var amountGuidance: String? {
        guard mode == .all else { return nil }
        if executionChannel.requiresAmountForAllMode {
            return "pay_amount_required_external_hint".localized
        }
        return "pay_amount_optional_all_hint".localized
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
        _mode = State(initialValue: fixedTarget == nil ? defaultMode : .target)
        if let fixedTarget {
            _targetType = State(initialValue: fixedTarget.sourceType)
        }
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        NavigationStack {
            ZStack {
                ChatBackground()

                ScrollView {
                    VStack(spacing: 20) {
                        PayFlowHeroCard(
                            colorScheme: colorScheme,
                            isNothingToPayState: isNothingToPayState,
                            hasFixedTarget: fixedTarget != nil
                        )
                        if stage == .details {
                            PayFlowAmountCard(
                                colorScheme: colorScheme,
                                amountText: $amountText,
                                isAmountRequired: isAmountRequiredForCurrentSelection,
                                guidance: amountGuidance,
                                autoFocusAmountField: debugSeed?.autoFocusAmountField == true
                            )

                            Text(fixedTarget == nil
                                 ? "desc_auto_allocate".localized
                                 : "desc_target_payment".localized)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(12)
                                .chatCardStyle(cornerRadius: 14)

                            if allowTargetSelection && fixedTarget == nil {
                                PayFlowModeCard(colorScheme: colorScheme, mode: $mode)
                            }

                            if allowTargetSelection && fixedTarget == nil && mode == .target {
                                PayFlowTargetCard(
                                    colorScheme: colorScheme,
                                    targetType: $targetType,
                                    isLoadingTargets: viewModel.isLoadingTargets,
                                    filteredTargetOptions: filteredTargetOptions,
                                    selectedTargetOptionId: $selectedTargetOptionId,
                                    targetLoadError: viewModel.targetLoadError,
                                    amountText: { amount in
                                        formatCurrency(amount)
                                    }
                                ) { _ in
                                    viewModel.errorMessage = nil
                                }
                            }

                            PayFlowPreferencesCard(
                                colorScheme: colorScheme,
                                executionChannel: $executionChannel,
                                settlementStrategy: $settlementStrategy,
                                payCurrencySelection: $payCurrencySelection,
                                sourceCurrencySelection: $sourceCurrencySelection,
                                currencyOptions: currencyOptions,
                                availableExecutionChannels: availableExecutionChannels
                            )
                        } else if let preview = viewModel.preview {
                            PayFlowReviewSummaryCard(
                                colorScheme: colorScheme,
                                modeTitle: mode == .all ? "mode_all".localized : "mode_target".localized,
                                targetTitle: reviewTargetTitle,
                                executionChannelTitle: executionChannel.title,
                                settlementStrategyTitle: settlementStrategy.title,
                                payCurrencyCode: selectedPayCurrencyCode ?? defaultDisplayCurrencyCode,
                                sourceCurrencyCode: selectedSourceCurrencyCode
                            )

                            if isNothingToPayState {
                                HStack(spacing: 10) {
                                    Image(systemName: "checkmark.seal.fill")
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundStyle(AppColors.success)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("payment_already_paid_title".localized)
                                            .font(.system(size: 14, weight: .bold))
                                            .foregroundStyle(.primary)
                                        Text("payment_already_paid_subtitle".localized)
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundStyle(palette.textSecondary)
                                    }
                                    Spacer(minLength: 8)
                                }
                                .padding(14)
                                .chatCardStyle(cornerRadius: 16)
                            }

                            PayFlowPreviewCard(
                                colorScheme: colorScheme,
                                preview: preview,
                                allocationLabel: label(for:)
                            )
                        }

                        if let intent = viewModel.externalIntent {
                            PayFlowExternalIntentCard(
                                colorScheme: colorScheme,
                                intent: intent,
                                isAutoRefreshing: isIntentStatusAutoRefreshing,
                                isLoadingIntentStatus: viewModel.isLoadingIntentStatus
                            ) {
                                Task { await viewModel.refreshExternalIntentStatus() }
                            }
                        }

                        if let error = visibleErrorMessage {
                            Text(error)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(AppColors.error)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(24)
                    .padding(.bottom, 110)
                }
            }
            .navigationTitle("title_send_payment".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbarColorScheme(colorScheme, for: .navigationBar)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                PayFlowBottomActionBar(
                    colorScheme: colorScheme,
                    stage: stage,
                    isLoading: viewModel.isLoading,
                    isNothingToPayState: isNothingToPayState,
                    executionChannel: executionChannel,
                    executeActionTitle: executionChannel.actionTitle
                ) {
                    Task { await runPreview() }
                } onExecute: {
                    Task { await runExecute() }
                } onEditDetails: {
                    invalidateReviewState(clearPreview: false)
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("close".localized) { dismiss() }
                        .foregroundStyle(palette.textSecondary)
                }
            }
            .onAppear {
                if !availableExecutionChannels.contains(executionChannel) {
                    executionChannel = availableExecutionChannels.first ?? .direct
                }

                if let defaultAmount {
                    amountText = MoneyCodec.inputString(fromMinorUnits: defaultAmount)
                }

                if let forcedPayCurrency = MoneyCodec.normalizedCurrencyCode(defaultPayCurrencyCode),
                   currencyOptions.contains(forcedPayCurrency) {
                    payCurrencySelection = forcedPayCurrency
                } else {
                    let preferred = MoneyCodec.normalizedCurrencyCode(preferredPayCurrencyCode)
                    if preferredPayCurrencyCode == "DEFAULT" || preferred == nil {
                        payCurrencySelection = "DEFAULT"
                    } else if let preferred {
                        payCurrencySelection = currencyOptions.contains(preferred) ? preferred : "DEFAULT"
                    }
                }

                if let forcedSourceCurrency = MoneyCodec.normalizedCurrencyCode(defaultSourceCurrencyCode),
                   currencyOptions.contains(forcedSourceCurrency) {
                    sourceCurrencySelection = forcedSourceCurrency
                } else {
                    sourceCurrencySelection = "AUTO"
                }

                if fixedTarget != nil {
                    mode = .target
                }
                if allowTargetSelection, fixedTarget == nil {
                    Task {
                        await viewModel.fetchTargetOptions()
                        syncSelectedTargetOption()
                    }
                }
            }
            .onChange(of: targetType) { _ in
                invalidateReviewState()
                syncSelectedTargetOption()
            }
            .onChange(of: mode) { _ in
                invalidateReviewState()
                if mode == .target {
                    if allowTargetSelection, fixedTarget == nil {
                        Task { await viewModel.fetchTargetOptions(forceRefresh: viewModel.targetOptions.isEmpty) }
                    }
                    syncSelectedTargetOption()
                }
            }
            .onChange(of: viewModel.targetOptions) { _ in
                syncSelectedTargetOption()
            }
            .onChange(of: payCurrencySelection) { newValue in
                invalidateReviewState()
                preferredPayCurrencyCode = newValue
            }
            .onChange(of: sourceCurrencySelection) { _ in
                invalidateReviewState()
            }
            .onChange(of: settlementStrategy) { _ in
                invalidateReviewState()
            }
            .onChange(of: executionChannel) { _ in
                invalidateReviewState()
            }
            .onChange(of: isApplePayAvailable) { isAvailable in
                guard !isAvailable, executionChannel == .applePayIntent else { return }
                executionChannel = .direct
            }
            .onChange(of: selectedTargetOptionId) { _ in
                invalidateReviewState()
            }
            .onChange(of: amountText) { _ in
                invalidateReviewState()
            }
            .onChange(of: viewModel.externalIntent?.id) { _ in
                maybeOpenExternalPaymentLink()
                restartExternalIntentStatusPollingIfNeeded()
            }
            .onChange(of: viewModel.externalIntent?.status) { _ in
                restartExternalIntentStatusPollingIfNeeded()
            }
            .onChange(of: viewModel.externalIntent?.nextAction?.resolvedURLString) { _ in
                maybeOpenExternalPaymentLink()
            }
            .onDisappear {
                stopExternalIntentStatusPolling()
            }
        }
    }

    private var filteredTargetOptions: [PayTargetOption] {
        PayFlowTargetSupport.filteredOptions(
            targetOptions: viewModel.targetOptions,
            targetType: targetType
        )
    }

    private var selectedTargetOption: PayTargetOption? {
        guard let selectedTargetOptionId else { return nil }
        return viewModel.targetOptions.first { $0.id == selectedTargetOptionId }
    }

    private var reviewTargetTitle: String? {
        if mode == .all {
            return fixedTarget == nil ? nil : "desc_target_payment".localized
        }
        if let selectedTargetOption {
            return selectedTargetOption.title
        }
        if fixedTarget != nil {
            return "desc_target_payment".localized
        }
        return nil
    }

    private var defaultDisplayCurrencyCode: String {
        selectedPayCurrencyCode
        ?? selectedSourceCurrencyCode
        ?? MoneyCodec.normalizedCurrencyCode(defaultPayCurrencyCode)
        ?? "UZS"
    }

    private func syncSelectedTargetOption() {
        selectedTargetOptionId = PayFlowTargetSupport.syncedSelectedTargetOptionId(
            selectedTargetOptionId: selectedTargetOptionId,
            filteredTargetOptions: filteredTargetOptions
        )
    }

    private func runPreview() async {
        guard !viewModel.isLoading else { return }
        let target = makeTargetIfNeeded()
        let amountResolution = PayFlowAmountSupport.requestAmount(
            mode: mode,
            amountText: amountText,
            target: target,
            requiresAmountForAllMode: executionChannel.requiresAmountForAllMode
        )
        switch amountResolution {
        case .value(let requestAmount):
            let previewSucceeded = await viewModel.previewPay(
                amount: requestAmount,
                mode: mode,
                target: target,
                payCurrencyCode: selectedPayCurrencyCode,
                sourceCurrencyCode: selectedSourceCurrencyCode,
                settlementStrategy: settlementStrategy
            )
            if previewSucceeded {
                stage = .review
            }
        case .invalid(let messageKey):
            viewModel.errorMessage = messageKey.localized
        }
    }

    private func runExecute() async {
        guard !viewModel.isLoading else { return }
        if isNothingToPayState { return }
        let target = makeTargetIfNeeded()

        let amountResolution = PayFlowAmountSupport.requestAmount(
            mode: mode,
            amountText: amountText,
            target: target,
            requiresAmountForAllMode: executionChannel.requiresAmountForAllMode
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
            stage: stage,
            preview: viewModel.preview,
            errorMessage: viewModel.errorMessage
        ) {
            let previewSucceeded = await viewModel.previewPay(
                amount: requestAmount,
                mode: mode,
                target: target,
                payCurrencyCode: selectedPayCurrencyCode,
                sourceCurrencyCode: selectedSourceCurrencyCode,
                settlementStrategy: settlementStrategy
            )
            guard previewSucceeded else { return }
        }

        guard PayFlowFeedbackSupport.hasExecutableAllocations(preview: viewModel.preview) else {
            viewModel.errorMessage = "payment_already_paid_subtitle".localized
            stage = .review
            return
        }

        switch executionChannel {
        case .direct:
            if await viewModel.executePay(
                amount: requestAmount,
                mode: mode,
                target: target,
                payCurrencyCode: selectedPayCurrencyCode,
                sourceCurrencyCode: selectedSourceCurrencyCode,
                settlementStrategy: settlementStrategy,
                paymentChannel: executionChannel.paymentChannel
            ) {
                dismiss()
            }
        case .applePayIntent:
            guard let preview = viewModel.preview else {
                viewModel.errorMessage = "apple_pay_unavailable_error".localized
                return
            }
            guard let requestAmount else {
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
                        try await viewModel.createExternalIntentResult(
                            amount: requestAmount,
                            mode: mode,
                            target: target,
                            payCurrencyCode: selectedPayCurrencyCode,
                            sourceCurrencyCode: selectedSourceCurrencyCode,
                            method: .applePay,
                            settlementStrategy: settlementStrategy
                        )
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
            guard let requestAmount else {
                viewModel.errorMessage = "enter_valid_amount".localized
                return
            }
            _ = await viewModel.createExternalIntent(
                amount: requestAmount,
                mode: mode,
                target: target,
                payCurrencyCode: selectedPayCurrencyCode,
                sourceCurrencyCode: selectedSourceCurrencyCode,
                method: .localRedirect,
                settlementStrategy: settlementStrategy
            )
        case .cashOffline:
            if await viewModel.executePay(
                amount: requestAmount,
                mode: mode,
                target: target,
                payCurrencyCode: selectedPayCurrencyCode,
                sourceCurrencyCode: selectedSourceCurrencyCode,
                settlementStrategy: settlementStrategy,
                paymentChannel: .cashOffline
            ) {
                dismiss()
            }
        }
    }

    private func makeTargetIfNeeded() -> PayTarget? {
        if let fixedTarget {
            return fixedTarget
        }
        guard allowTargetSelection, mode == .target else { return nil }
        guard let selectedTargetOption else { return nil }
        return selectedTargetOption.target
    }

    private func formatCurrency(_ amount: Int, code: String = "UZS") -> String {
        MoneyCodec.currencyString(fromMinorUnits: amount, code: code)
    }

    private func label(for allocation: PayAllocation) -> String {
        PayFlowTargetSupport.targetDescription(for: allocation)
    }

    private var selectedPayCurrencyCode: String? {
        PayFlowCurrencySupport.selectedPayCurrencyCode(from: payCurrencySelection)
    }

    private var selectedSourceCurrencyCode: String? {
        PayFlowCurrencySupport.selectedSourceCurrencyCode(from: sourceCurrencySelection)
    }

    private func restartExternalIntentStatusPollingIfNeeded() {
        intentStatusPollingTask?.cancel()

        guard viewModel.externalIntent != nil,
              !ExternalIntentStatusClassifier.isTerminal(viewModel.externalIntent?.status) else {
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

            let pollDelaysInSeconds: [UInt64] = [1, 2, 3, 5, 8]
            let secondsToNanoseconds: UInt64 = 1_000_000_000

            for delay in pollDelaysInSeconds {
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
        guard let intent = viewModel.externalIntent,
              intent.method == .localRedirect,
              let urlString = intent.nextAction?.resolvedURLString?
                .trimmingCharacters(in: .whitespacesAndNewlines),
              !urlString.isEmpty,
              let url = URL(string: urlString) else {
            return
        }

        let urlKey = "\(intent.id)|\(urlString)"
        guard lastOpenedExternalIntentURLKey != urlKey else { return }

        lastOpenedExternalIntentURLKey = urlKey
        openURL(url)
    }

    private func invalidateReviewState(clearPreview: Bool = true) {
        if clearPreview {
            viewModel.preview = nil
        }
        viewModel.execution = nil
        viewModel.externalIntent = nil
        viewModel.errorMessage = nil
        lastOpenedExternalIntentURLKey = nil
        stage = .details
        stopExternalIntentStatusPolling()
    }
}
