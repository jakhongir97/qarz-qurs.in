import SwiftUI

enum PayExecutionChannel: String, CaseIterable, Identifiable {
    case direct
    case applePayIntent
    case localRedirectIntent

    var id: String { rawValue }

    var title: String {
        switch self {
        case .direct:
            return "Direct"
        case .applePayIntent:
            return "Apple Pay intent"
        case .localRedirectIntent:
            return "Local redirect intent"
        }
    }

    var actionTitle: String {
        switch self {
        case .direct:
            return "button_pay_now".localized
        case .applePayIntent:
            return "Create Apple Pay intent"
        case .localRedirectIntent:
            return "Create redirect intent"
        }
    }

    var requiresAmountForAllMode: Bool {
        switch self {
        case .direct:
            return false
        case .applePayIntent, .localRedirectIntent:
            return true
        }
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

    @StateObject private var viewModel: PayViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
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
    @State private var executionChannel: PayExecutionChannel = .direct
    @State private var intentStatusPollingTask: Task<Void, Never>?
    @State private var isIntentStatusAutoRefreshing = false

    private var isAmountRequiredForCurrentSelection: Bool {
        mode == .target || executionChannel.requiresAmountForAllMode
    }

    private var amountGuidance: String? {
        guard mode == .all else { return nil }
        if executionChannel.requiresAmountForAllMode {
            return "pay_amount_required_external_hint".localized
        }
        return "pay_amount_optional_all_hint".localized
    }

    private var isNothingToPayState: Bool {
        if let preview = viewModel.preview, preview.amountLeft <= 0 {
            return true
        }
        if let preview = viewModel.preview, preview.totalAllocated <= 0 {
            return true
        }

        guard let error = viewModel.errorMessage?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased() else {
            return false
        }

        return error.contains("nothing to pay")
            || error.contains("nothing left to pay")
            || error.contains("nothing_to_pay")
            || error.contains("payment.nothing_to_pay")
    }

    private var visibleErrorMessage: String? {
        if isNothingToPayState {
            return nil
        }
        guard let error = viewModel.errorMessage?
            .trimmingCharacters(in: .whitespacesAndNewlines),
            !error.isEmpty else {
            return nil
        }
        return error
    }

    private var currencyOptions: [String] {
        let parsed = supportedCurrencyCodesStorage
            .split(separator: ",")
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines).uppercased() }
            .filter { !$0.isEmpty }
        if parsed.isEmpty {
            return ["UZS", "USD"]
        }
        return Array(Set(parsed)).sorted()
    }

    init(
        scope: ScopeContext,
        allowTargetSelection: Bool = true,
        defaultAmount: Int? = nil,
        defaultMode: PayMode = .all,
        fixedTarget: PayTarget? = nil,
        defaultPayCurrencyCode: String? = nil,
        defaultSourceCurrencyCode: String? = nil
    ) {
        self.scope = scope
        self.allowTargetSelection = allowTargetSelection
        self.defaultAmount = defaultAmount
        self.defaultMode = defaultMode
        self.fixedTarget = fixedTarget
        self.defaultPayCurrencyCode = defaultPayCurrencyCode
        self.defaultSourceCurrencyCode = defaultSourceCurrencyCode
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

                        PayFlowAmountCard(
                            colorScheme: colorScheme,
                            amountText: $amountText,
                            isAmountRequired: isAmountRequiredForCurrentSelection,
                            guidance: amountGuidance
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
                            payCurrencySelection: $payCurrencySelection,
                            sourceCurrencySelection: $sourceCurrencySelection,
                            currencyOptions: currencyOptions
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

                        if let preview = viewModel.preview {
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
                                .foregroundStyle(.red)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(24)
                    .padding(.bottom, 110)
                }
            }
            .navigationTitle("title_send_payment".localized)
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                PayFlowBottomActionBar(
                    colorScheme: colorScheme,
                    isLoading: viewModel.isLoading,
                    isNothingToPayState: isNothingToPayState,
                    executeActionTitle: executionChannel.actionTitle
                ) {
                    Task { await runPreview() }
                } onExecute: {
                    Task { await runExecute() }
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("close".localized) { dismiss() }
                        .foregroundStyle(palette.textSecondary)
                }
            }
            .onAppear {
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
                syncSelectedTargetOption()
            }
            .onChange(of: mode) { _ in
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
                preferredPayCurrencyCode = newValue
            }
            .onChange(of: viewModel.externalIntent?.id) { _ in
                restartExternalIntentStatusPollingIfNeeded()
            }
            .onChange(of: viewModel.externalIntent?.status) { _ in
                restartExternalIntentStatusPollingIfNeeded()
            }
            .onDisappear {
                stopExternalIntentStatusPolling()
            }
        }
    }

    private func targetDescription(for allocation: PayAllocation) -> String {
        switch allocation.sourceType {
        case .debt: return String(format: "format_debt_id".localized, allocation.sourceId)
        case .expense: return String(format: "format_expense_id".localized, allocation.sourceId)
        case .expenseBundle: return String(format: "format_bundle_id".localized, allocation.sourceId)
        }
    }

    private var filteredTargetOptions: [PayTargetOption] {
        viewModel.targetOptions.filter { $0.sourceType == targetType }
    }

    private var selectedTargetOption: PayTargetOption? {
        guard let selectedTargetOptionId else { return nil }
        return viewModel.targetOptions.first { $0.id == selectedTargetOptionId }
    }

    private func syncSelectedTargetOption() {
        let options = filteredTargetOptions
        guard !options.isEmpty else {
            selectedTargetOptionId = nil
            return
        }

        if let selectedTargetOptionId,
           options.contains(where: { $0.id == selectedTargetOptionId }) {
            return
        }

        selectedTargetOptionId = options.first?.id
    }



    private func runPreview() async {
        guard !viewModel.isLoading else { return }
        let target = makeTargetIfNeeded()
        let amountResolution = requestAmountForCurrentMode(
            target: target,
            requiresAmountForAllMode: executionChannel.requiresAmountForAllMode
        )
        guard case let .value(requestAmount) = amountResolution else { return }

        _ = await viewModel.previewPay(
            amount: requestAmount,
            mode: mode,
            target: target,
            payCurrencyCode: selectedPayCurrencyCode,
            sourceCurrencyCode: selectedSourceCurrencyCode
        )
    }

    private func runExecute() async {
        guard !viewModel.isLoading else { return }
        if isNothingToPayState { return }
        let target = makeTargetIfNeeded()

        if mode == .target,
           let selectedTargetOption,
           selectedTargetOption.remainingAmount <= 0 {
            viewModel.errorMessage = "payment_already_paid_subtitle".localized
            return
        }

        let amountResolution = requestAmountForCurrentMode(
            target: target,
            requiresAmountForAllMode: executionChannel.requiresAmountForAllMode
        )
        guard case let .value(requestAmount) = amountResolution else { return }

        let previewSucceeded = await viewModel.previewPay(
            amount: requestAmount,
            mode: mode,
            target: target,
            payCurrencyCode: selectedPayCurrencyCode,
            sourceCurrencyCode: selectedSourceCurrencyCode
        )
        guard previewSucceeded else { return }
        if let preview = viewModel.preview, preview.totalAllocated <= 0 {
            viewModel.errorMessage = "payment_already_paid_subtitle".localized
            return
        }

        switch executionChannel {
        case .direct:
            if await viewModel.executePay(
                amount: requestAmount,
                mode: mode,
                target: target,
                payCurrencyCode: selectedPayCurrencyCode,
                sourceCurrencyCode: selectedSourceCurrencyCode
            ) {
                dismiss()
            }
        case .applePayIntent:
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
                method: .applePay
            )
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
                method: .localRedirect
            )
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

    private enum RequestAmountResolution {
        case value(Int?)
        case invalid
    }

    private func requestAmountForCurrentMode(target: PayTarget?, requiresAmountForAllMode: Bool) -> RequestAmountResolution {
        let parsedAmount = MoneyCodec.minorUnits(fromMajorString: amountText)

        if mode == .target {
            guard target != nil else {
                viewModel.errorMessage = "error_select_target".localized
                return .invalid
            }
            guard let parsedAmount, parsedAmount > 0 else {
                viewModel.errorMessage = "enter_valid_amount".localized
                return .invalid
            }
            return .value(parsedAmount)
        }

        if let parsedAmount {
            guard parsedAmount > 0 else {
                viewModel.errorMessage = "error_enter_amount".localized
                return .invalid
            }
            return .value(parsedAmount)
        }

        if requiresAmountForAllMode {
            viewModel.errorMessage = "error_enter_amount".localized
            return .invalid
        }

        // Unified /api/pay supports mode=all without amount.
        return .value(nil)
    }

    private func formatCurrency(_ amount: Int, code: String = "UZS") -> String {
        MoneyCodec.currencyString(fromMinorUnits: amount, code: code)
    }

    private func label(for allocation: PayAllocation) -> String {
        targetDescription(for: allocation)
    }

    private var selectedPayCurrencyCode: String? {
        payCurrencySelection == "DEFAULT" ? nil : MoneyCodec.normalizedCurrencyCode(payCurrencySelection)
    }

    private var selectedSourceCurrencyCode: String? {
        sourceCurrencySelection == "AUTO" ? nil : MoneyCodec.normalizedCurrencyCode(sourceCurrencySelection)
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
}
