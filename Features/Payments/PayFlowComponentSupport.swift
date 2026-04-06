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
    case applePay(isEnabled: Bool)
    case execute(title: String, isDisabled: Bool, isDimmed: Bool)
}

struct PayFlowBottomBarPresentation: Equatable {
    let showsEditDetails: Bool
    let primaryAction: PayFlowBottomPrimaryAction
    let isLoading: Bool
}

struct PayFlowExternalIntentPresentation: Equatable {
    let detailRows: [PayFlowLabelValueRow]
    let actionURLString: String?
    let showsAutoRefreshNotice: Bool
}

enum PayFlowComponentSupport {
    static func previewPresentation(preview: PayPreviewResult) -> PayFlowPreviewPresentation {
        let displayCurrencyCode = MoneyCodec.normalizedCurrencyCode(preview.payCurrencyCode)
            ?? MoneyCodec.normalizedCurrencyCode(preview.sourceCurrencyCode)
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
        executionChannelTitle: String,
        settlementStrategyTitle: String,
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
                value: executionChannelTitle
            )
        )

        rows.append(
            PayFlowLabelValueRow(
                id: "settlement_strategy",
                title: "label_settlement_strategy".localized,
                value: settlementStrategyTitle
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
        isNothingToPayState: Bool,
        executionChannel: PayExecutionChannel,
        executeActionTitle: String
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
            let primaryAction: PayFlowBottomPrimaryAction
            if executionChannel == .applePayIntent && !isNothingToPayState {
                primaryAction = .applePay(isEnabled: !isLoading)
            } else {
                primaryAction = .execute(
                    title: isNothingToPayState ? "all_settled".localized : executeActionTitle,
                    isDisabled: isLoading || isNothingToPayState,
                    isDimmed: isNothingToPayState
                )
            }

            return PayFlowBottomBarPresentation(
                showsEditDetails: true,
                primaryAction: primaryAction,
                isLoading: isLoading
            )
        }
    }

    static func externalIntentPresentation(
        intent: ExternalPaymentIntent,
        isAutoRefreshing: Bool,
        isLoadingIntentStatus: Bool
    ) -> PayFlowExternalIntentPresentation {
        var detailRows = [
            PayFlowLabelValueRow(
                id: "id",
                title: "label_id".localized,
                value: intent.id
            )
        ]

        if let method = intent.method?.title {
            detailRows.append(
                PayFlowLabelValueRow(
                    id: "method",
                    title: "label_method".localized,
                    value: method
                )
            )
        }

        if let status = nonEmpty(intent.status) {
            detailRows.append(
                PayFlowLabelValueRow(
                    id: "status",
                    title: "label_status".localized,
                    value: status.uppercased()
                )
            )
        }

        if let actionType = nonEmpty(intent.nextAction?.type) {
            detailRows.append(
                PayFlowLabelValueRow(
                    id: "next_action",
                    title: "label_next_action".localized,
                    value: actionType
                )
            )
        }

        let actionURLString = nonEmpty(intent.nextAction?.resolvedURLString)
            .flatMap { URL(string: $0) == nil ? nil : $0 }

        return PayFlowExternalIntentPresentation(
            detailRows: detailRows,
            actionURLString: actionURLString,
            showsAutoRefreshNotice: isAutoRefreshing && !isLoadingIntentStatus
        )
    }

    private static func normalizedNonEmpty(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return MoneyCodec.normalizedCurrencyCode(trimmed) ?? trimmed
    }

    private static func nonEmpty(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
