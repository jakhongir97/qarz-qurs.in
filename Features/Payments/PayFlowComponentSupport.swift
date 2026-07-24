import Foundation

struct PayFlowLabelValueRow: Identifiable, Equatable {
    let id: String
    let title: String
    let value: String
}

struct PayFlowPreviewPresentation: Equatable {
    let displayCurrencyCode: String
    let summaryRows: [PayFlowLabelValueRow]
}

enum PayFlowBottomPrimaryAction: Equatable {
    case review(title: String, isDisabled: Bool)
    case execute(title: String, isDisabled: Bool, isDimmed: Bool)
}

struct PayFlowBottomBarPresentation: Equatable {
    let showsEditDetails: Bool
    let primaryAction: PayFlowBottomPrimaryAction
    let isLoading: Bool
    /// Why the primary action is grey, in one line, so the payer never has to
    /// guess. `nil` whenever the button is live, whenever a spinner already
    /// explains the wait, or whenever the reason is already stated on screen.
    let disabledReason: String?
}

enum CashPaymentRequestUserAction: String, Identifiable, Equatable {
    case confirm
    case dispute
    case cancel

    var id: String { rawValue }

    var title: String {
        switch self {
        case .confirm: return "button_confirm".localized
        case .dispute: return "button_dispute".localized
        // Never plain "Cancel": the confirmation dialog's dismiss button is
        // already "Cancel", and two identical verbs with opposite meanings
        // is how live requests get killed by accident.
        case .cancel: return "cash_request_cancel_action".localized
        }
    }

    var confirmationTitle: String {
        switch self {
        case .confirm: return "cash_request_confirm_title".localized
        case .dispute: return "cash_request_dispute_title".localized
        case .cancel: return "cash_request_cancel_title".localized
        }
    }

    var confirmationMessage: String {
        switch self {
        case .confirm: return "cash_request_confirm_message".localized
        case .dispute: return "cash_request_dispute_message".localized
        case .cancel: return "cash_request_cancel_message".localized
        }
    }

    /// Trust-critical dialogs should restate the money at stake, not ask a
    /// generic question. Falls back to the plain message when no amount is
    /// resolvable.
    func confirmationMessage(amountText: String?) -> String {
        guard let amountText else { return confirmationMessage }
        switch self {
        case .confirm:
            return String(format: "cash_request_confirm_message_amount".localized, amountText)
        case .dispute:
            return String(format: "cash_request_dispute_message_amount".localized, amountText)
        case .cancel:
            return String(format: "cash_request_cancel_message_amount".localized, amountText)
        }
    }
}

enum CashPaymentRequestActionSupport {
    static func availableActions(
        for request: CashPaymentRequest,
        currentUserId: Int?
    ) -> [CashPaymentRequestUserAction] {
        guard let currentUserId else { return [] }
        let normalizedStatus = request.status?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        guard normalizedStatus == "pending" || normalizedStatus == "1" else {
            return []
        }

        var actions: [CashPaymentRequestUserAction] = []
        if request.receiverId == currentUserId {
            actions.append(contentsOf: [.confirm, .dispute])
        }
        if request.payerId == currentUserId {
            actions.append(.cancel)
        }
        return actions
    }
}

enum PayFlowComponentSupport {
    static func cashRequestAmountText(
        _ request: CashPaymentRequest,
        fallbackCurrencyCode: String
    ) -> String? {
        guard let amount = request.tenderAmount ?? request.amount else { return nil }
        let currencyCode = MoneyCodec.normalizedCurrencyCode(request.tenderCurrencyCode)
            ?? MoneyCodec.normalizedCurrencyCode(request.currencyCode)
            ?? MoneyCodec.normalizedCurrencyCode(fallbackCurrencyCode)
            ?? "UZS"
        return MoneyCodec.currencyString(fromMinorUnits: amount, code: currencyCode)
    }

    /// The backend speaks its own status vocabulary (and sometimes a bare
    /// numeric code). A money status is only worth showing when it can be
    /// stated in the payer's language, so anything unmapped renders no pill at
    /// all rather than an English word or a "1".
    static func cashRequestStatusLabel(_ status: String?) -> String? {
        guard let normalized = status?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased(),
              !normalized.isEmpty else {
            return nil
        }

        switch normalized {
        // "1" is the pending alias the action logic already trusts.
        case "pending", "1":
            return "cash_status_pending".localized
        case "confirmed", "accepted":
            return "cash_status_confirmed".localized
        case "disputed", "rejected":
            return "cash_status_disputed".localized
        case "cancelled", "canceled":
            return "cash_status_cancelled".localized
        default:
            return nil
        }
    }

    static func previewPresentation(preview: PayPreviewResult) -> PayFlowPreviewPresentation {
        let displayCurrencyCode = MoneyCodec.normalizedCurrencyCode(preview.sourceCurrencyCode)
            ?? MoneyCodec.normalizedCurrencyCode(preview.payCurrencyCode)
            ?? "UZS"

        var summaryRows = [
            PayFlowLabelValueRow(
                id: "allocated",
                title: "label_allocated".localized,
                value: MoneyCodec.currencyString(fromMinorUnits: preview.totalAllocated, code: displayCurrencyCode)
            ),
            PayFlowLabelValueRow(
                id: "left",
                title: "label_left".localized,
                value: MoneyCodec.currencyString(fromMinorUnits: preview.amountLeft, code: displayCurrencyCode)
            )
        ]

        if let source = normalizedNonEmpty(preview.sourceCurrencyCode) {
            summaryRows.append(
                PayFlowLabelValueRow(
                    id: "source_currency",
                    title: "label_source_currency".localized,
                    value: source
                )
            )
        }

        if let pay = normalizedNonEmpty(preview.payCurrencyCode) {
            summaryRows.append(
                PayFlowLabelValueRow(
                    id: "pay_currency",
                    title: "label_pay_currency".localized,
                    value: pay
                )
            )
        }

        if let source = MoneyCodec.normalizedCurrencyCode(preview.sourceCurrencyCode),
           let pay = MoneyCodec.normalizedCurrencyCode(preview.payCurrencyCode),
           source != pay,
           let payAmount = preview.totalAllocatedPayAmount {
            summaryRows.append(
                PayFlowLabelValueRow(
                    id: "pay_equivalent",
                    title: "label_pay_equivalent".localized,
                    value: MoneyCodec.currencyString(fromMinorUnits: payAmount, code: pay)
                )
            )
        }

        if let fxRate = fxRateDisplayValue(
            rate: preview.fxRate,
            sourceCurrencyCode: preview.sourceCurrencyCode,
            payCurrencyCode: preview.payCurrencyCode
        ) {
            summaryRows.append(
                PayFlowLabelValueRow(
                    id: "fx_rate",
                    title: "label_fx_rate".localized,
                    value: fxRate
                )
            )
        }

        return PayFlowPreviewPresentation(
            displayCurrencyCode: displayCurrencyCode,
            summaryRows: summaryRows
        )
    }

    static func reviewSummaryRows(
        modeTitle: String,
        targetTitle: String?,
        payCurrencyCode: String?,
        sourceCurrencyCode: String?
    ) -> [PayFlowLabelValueRow] {
        var rows = [
            PayFlowLabelValueRow(
                id: "mode",
                title: "label_mode".localized,
                value: modeTitle
            )
        ]

        if let targetTitle = nonEmpty(targetTitle) {
            rows.append(
                PayFlowLabelValueRow(
                    id: "target",
                    title: "label_target".localized,
                    value: targetTitle
                )
            )
        }

        rows.append(
            PayFlowLabelValueRow(
                id: "payment_channel",
                title: "payment_channel".localized,
                value: "pay_channel_cash_offline".localized
            )
        )

        if let payCurrencyCode = normalizedNonEmpty(payCurrencyCode) {
            rows.append(
                PayFlowLabelValueRow(
                    id: "pay_currency",
                    title: "label_pay_currency".localized,
                    value: payCurrencyCode
                )
            )
        }

        if let sourceCurrencyCode = normalizedNonEmpty(sourceCurrencyCode) {
            rows.append(
                PayFlowLabelValueRow(
                    id: "source_currency",
                    title: "label_source_currency".localized,
                    value: sourceCurrencyCode
                )
            )
        }

        return rows
    }

    /// `incompleteReason` is the form's own answer to "why can't I continue?".
    /// Holding the button live and failing on tap trades a visible answer for
    /// an error the payer has to scroll to, so the details stage greys out and
    /// says the reason instead.
    static func bottomBarPresentation(
        stage: PayFlowStage,
        isLoading: Bool,
        isNothingToPayState: Bool,
        incompleteReason: String? = nil
    ) -> PayFlowBottomBarPresentation {
        switch stage {
        case .details:
            return PayFlowBottomBarPresentation(
                showsEditDetails: false,
                primaryAction: .review(
                    title: "button_review_payment".localized,
                    isDisabled: isLoading || incompleteReason != nil
                ),
                isLoading: isLoading,
                disabledReason: isLoading ? nil : incompleteReason
            )
        case .review:
            return PayFlowBottomBarPresentation(
                showsEditDetails: true,
                primaryAction: .execute(
                    title: isNothingToPayState
                        ? "all_settled".localized
                        : "pay_action_record_cash_payment".localized,
                    isDisabled: isLoading || isNothingToPayState,
                    isDimmed: isNothingToPayState
                ),
                isLoading: isLoading,
                // The settled case already carries its own explanatory card
                // directly above the bar; repeating the sentence here would
                // just say it twice.
                disabledReason: nil
            )
        }
    }

    /// The details stage's answer to "why is the button grey?", derived from
    /// the very rule the tap would have failed on so the two can never
    /// disagree. Phrased as a precondition ("… to continue") rather than as
    /// the tap-time error copy, matching every other create form in the app.
    static func detailsIncompleteReason(
        mode: PayMode,
        amountText: String,
        target: PayTarget?
    ) -> String? {
        switch PayFlowAmountSupport.requestAmount(
            mode: mode,
            amountText: amountText,
            target: target
        ) {
        case .value:
            return nil
        case .invalid(let messageKey):
            switch messageKey {
            case "error_select_target":
                return "form_reason_select_target".localized
            default:
                return "form_reason_enter_amount".localized
            }
        }
    }

    /// The reference figures behind the total. They live outside the hero card
    /// so the review sheet has a step between the card and the pinned action
    /// instead of a half-screen of empty background.
    static func reviewDetailRows(preview: PayPreviewResult) -> [PayFlowLabelValueRow] {
        previewPresentation(preview: preview).summaryRows.filter { row in
            switch row.id {
            case "left":
                return preview.amountLeft != 0
            case "fx_rate":
                return true
            default:
                return false
            }
        }
    }

    /// A rate is a relationship between two currencies, so it renders as the
    /// pair it is — "1 USD = 12 850 UZS" — never as the bare server decimal
    /// ("12850.000000000000"), which reads like an amount and says nothing
    /// about which way the conversion points. Grouping and the decimal mark
    /// follow the same money grammar as every other figure on the screen.
    static func fxRateDisplayValue(
        rate: String?,
        sourceCurrencyCode: String?,
        payCurrencyCode: String?
    ) -> String? {
        // Without both currencies the number is unreadable, and a
        // same-currency rate of 1 is pure noise.
        guard let rawRate = nonEmpty(rate),
              let source = MoneyCodec.normalizedCurrencyCode(sourceCurrencyCode),
              let pay = MoneyCodec.normalizedCurrencyCode(payCurrencyCode),
              source != pay else {
            return nil
        }

        guard let decimal = Decimal(string: rawRate, locale: wireLocale) else {
            return "1 \(source) = \(rawRate) \(pay)"
        }

        let rateText = fxRateFormatter.string(from: decimal as NSDecimalNumber) ?? rawRate
        return "1 \(source) = \(rateText) \(pay)"
    }

    private static let wireLocale = Locale(identifier: "en_US_POSIX")

    /// Space grouping like `MoneyCodec.currencyString`, and at most the six
    /// decimals the backend itself keeps — enough for an inverse quote
    /// ("1 UZS = 0,000078 USD") without inventing precision.
    private static let fxRateFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = true
        formatter.groupingSeparator = " "
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 6
        return formatter
    }()

    private static func normalizedNonEmpty(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return MoneyCodec.normalizedCurrencyCode(trimmed) ?? trimmed
    }

    private static func nonEmpty(_ value: String?) -> String? {
        let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed?.isEmpty == false ? trimmed : nil
    }
}
