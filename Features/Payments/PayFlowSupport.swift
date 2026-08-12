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

    /// The currency the amount field is denominated in — the suffix beside the
    /// number, its VoiceOver label, and the code the fraction/ceiling rules are
    /// applied under.
    ///
    /// It must name the **pay** currency and nothing else. The source currency
    /// used to sit on the second rung, and it is a different axis entirely:
    /// `source_currency_code` only *filters which obligations* are payable
    /// (PreparePayAmountAction::resolveOptionalSourceCurrencyFilter, wepay
    /// app/Domain/Payments/Actions/Core/PreparePayAmountAction.php:41-50), while the
    /// typed amount is always interpreted in the pay currency
    /// (same file:78-80, `convertMinor($payAmountMinor, $payCurrency, $sourceCurrency)`).
    /// So "Pay currency: Default, Source currency: USD" labelled the field USD
    /// while the body sent no `pay_currency_code` at all, the server resolved it
    /// to config('currency.default_code') = UZS (same file:52-55) and 100 typed
    /// "dollars" were booked as 100 soʻm.
    ///
    /// The last rung mirrors `PayFlowView.resolvedDefaultPayCurrencyCode`, and
    /// the two must stay identical: that is the whole guarantee that the suffix
    /// and the wire body can never name different currencies.
    func defaultDisplayCurrencyCode(defaultPayCurrencyCode: String?) -> String {
        selectedPayCurrencyCode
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

    /// The calm "already settled" state: a preview that **succeeded** and allocated
    /// nothing. Only this suppresses the error banner, because there is no error to
    /// suppress — the review stage renders `PayFlowNothingToPayCard` instead.
    ///
    /// This used to also cover a preview that FAILED with `payment.nothing_to_pay`,
    /// detected by substring-matching English inside `errorMessage`. But by the time
    /// the message reaches here it has already been localized, so the match fired in
    /// English and never in Russian or Uzbek: the same backend state produced a
    /// silent, dead button for one reader and a red banner for another. And in
    /// English it was the worse of the two — a failed preview never reaches the
    /// review stage, so the card could not render either and the screen did nothing
    /// at all while the payer tapped again and again.
    static func isNothingToPay(preview: PayPreviewResult?) -> Bool {
        if hasExecutableAllocations(preview: preview) {
            return false
        }
        return preview.map { $0.totalAllocated <= 0 } ?? false
    }

    /// Whether the server refused because nothing is open to pay.
    ///
    /// Keyed off the machine `code` — the two spellings the backend actually throws
    /// (`payment.nothing_to_pay` from PreviewGroupPayAction, `payment.no_open_obligations`
    /// from ExecutePayCoreAction) — never off the sentence. This does NOT suppress the
    /// banner: on this path the localized refusal is the only thing the payer can be
    /// told, so it must be shown.
    static func isNothingToPayRefusal(errorCode: String?) -> Bool {
        guard let code = errorCode?.trimmingCharacters(in: .whitespacesAndNewlines) else {
            return false
        }
        return code == "payment.nothing_to_pay" || code == "payment.no_open_obligations"
    }

    /// Whether the server refused because the items being settled are denominated
    /// in more than one currency.
    ///
    /// The only control that resolves it is the source-currency row — the 409 is
    /// decided by the obligations' own currencies and `source_currency_code` is
    /// the one field that filters them. "Pay in" is the prominent picker and
    /// changes nothing here, so the flow has to take the payer to the other row
    /// rather than let them reach for the wrong one.
    static func isMultiCurrencyRefusal(errorCode: String?) -> Bool {
        guard let code = errorCode?.trimmingCharacters(in: .whitespacesAndNewlines) else {
            return false
        }
        return code == "payment.multi_currency_not_supported"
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

        // An unknown source type (handoff §19.1) falls back to neutral copy —
        // never a specific type label the server did not claim.
        return allocation.sourceType?.title ?? "obligation_type_generic".localized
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
    /// Live thousands grouping while typing. One implementation only:
    /// `MoneyInput.grouped` in Core/Extensions.swift, which every other money field
    /// already runs through `MoneyInput.normalizedForDisplay`.
    ///
    /// This used to be a byte-for-byte copy that had drifted in one place — it
    /// dropped a leading minus, so "-1 000" silently became a positive 1 000 in the
    /// create-debt fields while the parser (`^-?\d+…`) still accepted the sign
    /// everywhere else. The forwarder stays only because the remaining call sites
    /// live in files this change does not own.
    static func grouped(_ raw: String) -> String {
        MoneyInput.grouped(raw)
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
        // Parsed, not `minorUnits(fromMajorString:)`: that helper folds "past the
        // domain ceiling" into the same `nil` as "still mid-keystroke". In .all
        // mode `nil` *means* "pay everything outstanding", so an over-ceiling
        // entry the server would answer with 422 amount.exceeds_max was silently
        // executed as the largest possible payment instead of being refused.
        let parsedAmount = MoneyCodec.parse(majorString: amountText)

        if mode == .target {
            guard target != nil else {
                return .invalid(messageKey: "error_select_target")
            }
            switch parsedAmount {
            case .value(let minor) where minor > 0:
                return .value(minor)
            case .exceedsCeiling:
                return .invalid(messageKey: "error_amount_exceeds_max")
            case .value, .unparseable:
                return .invalid(messageKey: "enter_valid_amount")
            }
        }

        switch parsedAmount {
        case .value(let minor):
            guard minor > 0 else {
                return .invalid(messageKey: "error_enter_amount")
            }
            return .value(minor)
        case .exceedsCeiling:
            return .invalid(messageKey: "error_amount_exceeds_max")
        case .unparseable:
            // ONLY an empty field is how "pay all outstanding" is expressed. A
            // non-empty entry the parser refuses ("12.", ".", a pasted "-") has to
            // be refused here exactly as in .target mode: collapsing it to nil tells
            // the server to settle EVERY open obligation (wepay
            // PreparePayAmountAction: "No amount given means settle everything
            // selected"), while the field goes on showing the figure the payer typed.
            guard amountText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return .invalid(messageKey: "enter_valid_amount")
            }
            return .value(nil)
        }
    }
}
