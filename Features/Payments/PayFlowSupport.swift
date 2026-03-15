import Foundation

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
