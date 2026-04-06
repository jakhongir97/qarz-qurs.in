import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("Pay Flow Component Support")
struct PayFlowComponentSupportTests {
    @Test("preview presentation prefers pay currency and includes optional rows")
    func testPreviewPresentationUsesPayCurrencyAndOptionalRows() throws {
        let preview = try decodedPreview(
            totalAllocated: 15_000,
            amountLeft: 500,
            payCurrencyCode: "usd",
            sourceCurrencyCode: "uzs",
            fxRate: "12_500.25"
        )

        let presentation = PayFlowComponentSupport.previewPresentation(preview: preview)

        #expect(presentation.displayCurrencyCode == "USD")
        #expect(presentation.summaryRows.map(\.id) == ["allocated", "left", "source_currency", "pay_currency", "fx_rate"])
        #expect(presentation.summaryRows.first?.value == MoneyCodec.currencyString(fromMinorUnits: 15_000, code: "USD"))
        #expect(presentation.summaryRows[1].value == MoneyCodec.currencyString(fromMinorUnits: 500, code: "USD"))
        #expect(presentation.summaryRows[2].value == "UZS")
        #expect(presentation.summaryRows[3].value == "USD")
        #expect(presentation.summaryRows[4].value == "12_500.25")
    }

    @Test("review summary rows omit nil optional values")
    func testReviewSummaryRowsOmitNilOptionals() {
        let rows = PayFlowComponentSupport.reviewSummaryRows(
            modeTitle: "All",
            targetTitle: nil,
            executionChannelTitle: "Direct",
            settlementStrategyTitle: "Simplified",
            payCurrencyCode: nil,
            sourceCurrencyCode: "uzs"
        )

        #expect(rows.map(\.id) == ["mode", "payment_channel", "settlement_strategy", "source_currency"])
        #expect(rows.last?.value == "UZS")
    }

    @Test("bottom bar uses review action on details stage")
    func testBottomBarPresentationForDetailsStage() {
        let presentation = PayFlowComponentSupport.bottomBarPresentation(
            stage: .details,
            isLoading: true,
            isNothingToPayState: false,
            executionChannel: .direct,
            executeActionTitle: "Pay"
        )

        #expect(!presentation.showsEditDetails)
        #expect(presentation.isLoading)
        #expect(presentation.primaryAction == .review(title: "button_review_payment".localized, isDisabled: true))
    }

    @Test("bottom bar uses Apple Pay action only for active Apple Pay review state")
    func testBottomBarPresentationForApplePay() {
        let presentation = PayFlowComponentSupport.bottomBarPresentation(
            stage: .review,
            isLoading: false,
            isNothingToPayState: false,
            executionChannel: .applePayIntent,
            executeActionTitle: "Pay"
        )

        #expect(presentation.showsEditDetails)
        #expect(presentation.primaryAction == .applePay(isEnabled: true))
    }

    @Test("bottom bar dims settled execute action")
    func testBottomBarPresentationForSettledExecuteAction() {
        let presentation = PayFlowComponentSupport.bottomBarPresentation(
            stage: .review,
            isLoading: false,
            isNothingToPayState: true,
            executionChannel: .direct,
            executeActionTitle: "Pay"
        )

        #expect(
            presentation.primaryAction
                == .execute(
                    title: "all_settled".localized,
                    isDisabled: true,
                    isDimmed: true
                )
        )
    }

    @Test("external intent presentation resolves rows url and autorefresh note")
    func testExternalIntentPresentationResolvesRowsAndURL() throws {
        let intent = try decodedExternalIntent([
            "id": "pi_123",
            "method": "local_redirect",
            "status": "requires_action",
            "next_action": [
                "type": "redirect",
                "payload": [
                    "redirect_url": "https://example.com/pay"
                ]
            ]
        ])

        let presentation = PayFlowComponentSupport.externalIntentPresentation(
            intent: intent,
            isAutoRefreshing: true,
            isLoadingIntentStatus: false
        )

        #expect(presentation.detailRows.map(\.id) == ["id", "method", "status", "next_action"])
        #expect(presentation.actionURLString == "https://example.com/pay")
        #expect(presentation.showsAutoRefreshNotice)
    }

    private func decodedPreview(
        totalAllocated: Int,
        amountLeft: Int,
        payCurrencyCode: String?,
        sourceCurrencyCode: String?,
        fxRate: String?
    ) throws -> PayPreviewResult {
        var payload: [String: Any] = [
            "allocations": [],
            "total_allocated": totalAllocated,
            "amount_left": amountLeft
        ]

        if let payCurrencyCode {
            payload["pay_currency_code"] = payCurrencyCode
        }
        if let sourceCurrencyCode {
            payload["source_currency_code"] = sourceCurrencyCode
        }
        if let fxRate {
            payload["fx_rate"] = fxRate
        }

        let data = try JSONSerialization.data(withJSONObject: payload)
        return try JSONDecoder().decode(PayPreviewResult.self, from: data)
    }

    private func decodedExternalIntent(_ payload: [String: Any]) throws -> ExternalPaymentIntent {
        let data = try JSONSerialization.data(withJSONObject: payload)
        return try JSONDecoder().decode(ExternalPaymentIntent.self, from: data)
    }
}
