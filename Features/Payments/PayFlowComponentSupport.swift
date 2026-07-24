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

        if let fxRate = normalizedNonEmpty(preview.fxRate) {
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

    static func bottomBarPresentation(
        stage: PayFlowStage,
        isLoading: Bool,
        isNothingToPayState: Bool
    ) -> PayFlowBottomBarPresentation {
        switch stage {
        case .details:
            return PayFlowBottomBarPresentation(
                showsEditDetails: false,
                primaryAction: .review(
                    title: "button_review_payment".localized,
                    isDisabled: isLoading
                ),
                isLoading: isLoading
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
                isLoading: isLoading
            )
        }
    }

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
