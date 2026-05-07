import Foundation

enum PayFlowStage {
    case details
    case review
}

struct PayFlowFormState: Equatable {
    var amountText: String = ""
    var mode: PayMode
    var targetType: ObligationSourceType
    var selectedTargetOptionId: String?
    var payCurrencySelection: String = "DEFAULT"
    var sourceCurrencySelection: String = "AUTO"
    var settlementStrategy: SettlementStrategy = .simplified
    var executionChannel: PayExecutionChannel = .direct
    var stage: PayFlowStage = .details

    init(defaultMode: PayMode, fixedTarget: PayTarget?) {
        mode = fixedTarget == nil ? defaultMode : .target
        targetType = fixedTarget?.sourceType ?? .expense
    }

    var isAmountRequiredForCurrentSelection: Bool {
        mode == .target || executionChannel.requiresAmountForAllMode
    }

    var amountGuidance: String? {
        guard mode == .all else { return nil }
        if executionChannel.requiresAmountForAllMode {
            return "pay_amount_required_external_hint".localized
        }
        return "pay_amount_optional_all_hint".localized
    }

    var selectedPayCurrencyCode: String? {
        PayFlowCurrencySupport.selectedPayCurrencyCode(from: payCurrencySelection)
    }

    var selectedSourceCurrencyCode: String? {
        PayFlowCurrencySupport.selectedSourceCurrencyCode(from: sourceCurrencySelection)
    }

    func reviewTargetTitle(
        selectedTargetOption: PayTargetOption?,
        fixedTarget: PayTarget?
    ) -> String? {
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

    func defaultDisplayCurrencyCode(defaultPayCurrencyCode: String?) -> String {
        selectedPayCurrencyCode
            ?? selectedSourceCurrencyCode
            ?? MoneyCodec.normalizedCurrencyCode(defaultPayCurrencyCode)
            ?? "UZS"
    }

    func resolvedTarget(
        allowTargetSelection: Bool,
        fixedTarget: PayTarget?,
        selectedTargetOption: PayTargetOption?
    ) -> PayTarget? {
        if let fixedTarget {
            return fixedTarget
        }
        guard allowTargetSelection, mode == .target else { return nil }
        return selectedTargetOption?.target
    }

    mutating func syncSelectedTargetOption(filteredTargetOptions: [PayTargetOption]) {
        selectedTargetOptionId = PayFlowTargetSupport.syncedSelectedTargetOptionId(
            selectedTargetOptionId: selectedTargetOptionId,
            filteredTargetOptions: filteredTargetOptions
        )
    }

    mutating func applyInitialSelections(
        availableExecutionChannels: [PayExecutionChannel],
        defaultAmount: Int?,
        defaultPayCurrencyCode: String?,
        defaultSourceCurrencyCode: String?,
        preferredPayCurrencyCode: String,
        currencyOptions: [String]
    ) {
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
    }

    mutating func invalidateReviewStage() {
        stage = .details
    }
}

enum PayFlowFeedbackSupport {
    static func hasExecutableAllocations(preview: PayPreviewResult?) -> Bool {
        guard let preview else { return false }
        if preview.totalAllocated > 0 {
            return true
        }
        return preview.allocations.contains { $0.allocateAmount > 0 }
    }

    static func isNothingToPay(preview: PayPreviewResult?, errorMessage: String?) -> Bool {
        if hasExecutableAllocations(preview: preview) {
            return false
        }

        if let preview, preview.totalAllocated <= 0 {
            return true
        }

        guard let error = errorMessage?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased() else {
            return false
        }

        return error.contains("nothing to pay")
            || error.contains("nothing left to pay")
            || error.contains("nothing_to_pay")
            || error.contains("payment.nothing_to_pay")
    }

    static func visibleErrorMessage(errorMessage: String?, isNothingToPayState: Bool) -> String? {
        if isNothingToPayState {
            return nil
        }
        guard let error = errorMessage?.trimmingCharacters(in: .whitespacesAndNewlines),
              !error.isEmpty else {
            return nil
        }
        return error
    }
}

enum PayFlowExecutionSupport {
    static func requiresFreshPreview(
        stage: PayFlowStage,
        preview: PayPreviewResult?,
        errorMessage: String?
    ) -> Bool {
        guard stage == .review else { return true }
        guard PayFlowFeedbackSupport.hasExecutableAllocations(preview: preview) else {
            return true
        }
        return PayFlowFeedbackSupport.isNothingToPay(preview: preview, errorMessage: errorMessage)
    }
}

enum PayFlowCurrencySupport {
    static func currencyOptions(from storage: String) -> [String] {
        let parsed = storage
            .split(separator: ",")
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines).uppercased() }
            .filter { !$0.isEmpty }
        if parsed.isEmpty {
            return ["UZS", "USD"]
        }
        return Array(Set(parsed)).sorted()
    }

    static func selectedPayCurrencyCode(from selection: String) -> String? {
        selection == "DEFAULT" ? nil : MoneyCodec.normalizedCurrencyCode(selection)
    }

    static func selectedSourceCurrencyCode(from selection: String) -> String? {
        selection == "AUTO" ? nil : MoneyCodec.normalizedCurrencyCode(selection)
    }
}

enum PayFlowTargetSupport {
    static func targetDescription(for allocation: PayAllocation) -> String {
        switch allocation.sourceType {
        case .debt: return String(format: "format_debt_id".localized, allocation.sourceId)
        case .expense: return String(format: "format_expense_id".localized, allocation.sourceId)
        case .expenseBundle: return String(format: "format_bundle_id".localized, allocation.sourceId)
        case .consolidation: return "Consolidation #\(allocation.sourceId)"
        }
    }

    static func filteredOptions(
        targetOptions: [PayTargetOption],
        targetType: ObligationSourceType
    ) -> [PayTargetOption] {
        targetOptions.filter { $0.sourceType == targetType }
    }

    static func syncedSelectedTargetOptionId(
        selectedTargetOptionId: String?,
        filteredTargetOptions: [PayTargetOption]
    ) -> String? {
        guard !filteredTargetOptions.isEmpty else {
            return nil
        }

        if let selectedTargetOptionId,
           filteredTargetOptions.contains(where: { $0.id == selectedTargetOptionId }) {
            return selectedTargetOptionId
        }

        return filteredTargetOptions.first?.id
    }
}

enum PayFlowAmountResolution: Equatable {
    case value(Int?)
    case invalid(messageKey: String)
}

enum PayFlowAmountSupport {
    static func requestAmount(
        mode: PayMode,
        amountText: String,
        target: PayTarget?,
        requiresAmountForAllMode: Bool
    ) -> PayFlowAmountResolution {
        let parsedAmount = MoneyCodec.minorUnits(fromMajorString: amountText)

        if mode == .target {
            guard target != nil else {
                return .invalid(messageKey: "error_select_target")
            }
            guard let parsedAmount, parsedAmount > 0 else {
                return .invalid(messageKey: "enter_valid_amount")
            }
            return .value(parsedAmount)
        }

        if let parsedAmount {
            guard parsedAmount > 0 else {
                return .invalid(messageKey: "error_enter_amount")
            }
            return .value(parsedAmount)
        }

        if requiresAmountForAllMode {
            return .invalid(messageKey: "error_enter_amount")
        }

        return .value(nil)
    }
}

struct PayFlowExternalIntentOpenRequest: Equatable {
    let url: URL
    let urlKey: String
}

enum PayFlowExternalIntentSupport {
    static let autoRefreshDelaysInSeconds: [UInt64] = [1, 2, 3, 5, 8]

    static func shouldAutoRefresh(intent: ExternalPaymentIntent?) -> Bool {
        guard let intent else { return false }
        return !ExternalIntentStatusClassifier.isTerminal(intent.status)
    }

    static func openRequest(
        intent: ExternalPaymentIntent?,
        lastOpenedURLKey: String?
    ) -> PayFlowExternalIntentOpenRequest? {
        guard let intent,
              intent.method == .localRedirect,
              let urlString = intent.nextAction?.resolvedURLString?
                .trimmingCharacters(in: .whitespacesAndNewlines),
              !urlString.isEmpty,
              let url = URL(string: urlString) else {
            return nil
        }

        let urlKey = "\(intent.id)|\(urlString)"
        guard lastOpenedURLKey != urlKey else { return nil }
        return PayFlowExternalIntentOpenRequest(url: url, urlKey: urlKey)
    }
}
