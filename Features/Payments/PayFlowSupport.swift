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
    var stage: PayFlowStage = .details

    init(defaultMode: PayMode, fixedTarget: PayTarget?) {
        mode = fixedTarget == nil ? defaultMode : .target
        targetType = fixedTarget?.sourceType ?? .expense
    }

    var isAmountRequiredForCurrentSelection: Bool {
        mode == .target
    }

    var amountGuidance: String? {
        guard mode == .all else { return nil }
        return "pay_amount_optional_all_hint".localized
    }

    var selectedPayCurrencyCode: String? {
        PayFlowCurrencySupport.selectedPayCurrencyCode(from: payCurrencySelection)
    }

    var selectedSourceCurrencyCode: String? {
        PayFlowCurrencySupport.selectedSourceCurrencyCode(from: sourceCurrencySelection)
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
        defaultAmount: Int?,
        defaultPayCurrencyCode: String?,
        defaultSourceCurrencyCode: String?,
        preferredPayCurrencyCode: String,
        currencyOptions: [String]
    ) {
        if let defaultAmount {
            amountText = MoneyCodec.inputString(fromMinorUnits: defaultAmount)
        }

        if let forcedPayCurrency = MoneyCodec.normalizedCurrencyCode(defaultPayCurrencyCode) {
            payCurrencySelection = forcedPayCurrency
        } else {
            let preferred = MoneyCodec.normalizedCurrencyCode(preferredPayCurrencyCode)
            if preferredPayCurrencyCode == "DEFAULT" || preferred == nil {
                payCurrencySelection = "DEFAULT"
            } else if let preferred {
                payCurrencySelection = currencyOptions.contains(preferred) ? preferred : "DEFAULT"
            }
        }

        if let forcedSourceCurrency = MoneyCodec.normalizedCurrencyCode(defaultSourceCurrencyCode) {
            sourceCurrencySelection = forcedSourceCurrency
        } else {
            sourceCurrencySelection = "AUTO"
        }
    }

    mutating func invalidateReviewStage() {
        stage = .details
    }

    func resolvedSourceCurrencyCode(
        fixedTarget: PayTarget?,
        defaultSourceCurrencyCode: String?
    ) -> String? {
        guard fixedTarget != nil else { return selectedSourceCurrencyCode }
        return MoneyCodec.normalizedCurrencyCode(defaultSourceCurrencyCode)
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

enum PayFlowCurrencySupport {
    static func currencyOptions(from storage: String, including requiredCodes: [String] = []) -> [String] {
        var parsed = storage
            .split(separator: ",")
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines).uppercased() }
            .filter { !$0.isEmpty }
        if parsed.isEmpty {
            parsed = ["UZS", "USD"]
        }

        parsed.append(contentsOf: requiredCodes.compactMap(MoneyCodec.normalizedCurrencyCode))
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
        if let title = allocation.sourceTitle?.trimmingCharacters(in: .whitespacesAndNewlines),
           !title.isEmpty {
            return title
        }

        return allocation.sourceType.title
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

enum PayFlowAmountFormatting {
    /// Live thousands grouping while typing, using the same space separator
    /// MoneyCodec renders. The parser strips spaces, so grouped text
    /// round-trips losslessly through `minorUnits(fromMajorString:)`.
    static func grouped(_ raw: String) -> String {
        let text = raw.replacingOccurrences(of: " ", with: "")
        guard !text.isEmpty else { return "" }

        var integerPart = text
        var decimalTail = ""
        if let separatorIndex = text.lastIndex(where: { $0 == "." || $0 == "," }) {
            integerPart = String(text[text.startIndex..<separatorIndex])
            decimalTail = String(text[separatorIndex...])
        }

        let digits = integerPart.filter(\.isNumber)
        guard !digits.isEmpty else { return text }

        var groupedReversed: [Character] = []
        for (offset, character) in digits.reversed().enumerated() {
            if offset != 0, offset.isMultiple(of: 3) {
                groupedReversed.append(" ")
            }
            groupedReversed.append(character)
        }
        return String(groupedReversed.reversed()) + decimalTail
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
        target: PayTarget?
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

        return .value(nil)
    }
}
