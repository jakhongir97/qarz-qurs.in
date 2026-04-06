import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("Balance List Support")
struct BalanceListSupportTests {
    @Test("summary uses non-zero totals by currency with USD first")
    func testSummaryUsesTotalsByCurrency() throws {
        let totals = MeBalanceTotals(
            pay: 2_300_00,
            receive: 0,
            payByCurrency: ["eur": 1_200_00, "usd": 1_100_00],
            selectedCurrencyCode: "uzs"
        )

        let result = BalanceListSupport.summaryAmountText(
            type: .pay,
            totals: totals,
            items: []
        )

        let expected = [
            MoneyCodec.currencyString(fromMinorUnits: 1_100_00, code: "USD"),
            MoneyCodec.currencyString(fromMinorUnits: 1_200_00, code: "EUR")
        ].joined(separator: " + ")

        #expect(result == expected)
    }

    @Test("summary falls back to item currencies when totals currency map is empty")
    func testSummaryFallsBackToItems() throws {
        let items = try [
            makeBalanceItem(
                obligationId: 1,
                type: .receive,
                scopeType: .pair,
                scopeId: 11,
                scopeTitle: "Ali",
                sourceType: .debt,
                sourceId: 101,
                amount: 150_00,
                remainingAmount: 150_00,
                currencyCode: "usd"
            ),
            makeBalanceItem(
                obligationId: 2,
                type: .receive,
                scopeType: .group,
                scopeId: 22,
                scopeTitle: "Trip",
                sourceType: .expense,
                sourceId: 202,
                amount: 900_00,
                remainingAmount: 900_00,
                currencyCode: "uzs"
            )
        ]

        let result = BalanceListSupport.summaryAmountText(
            type: .receive,
            totals: MeBalanceTotals(pay: 0, receive: 0, selectedCurrencyCode: "eur"),
            items: items
        )

        let expected = [
            MoneyCodec.currencyString(fromMinorUnits: 150_00, code: "USD"),
            MoneyCodec.currencyString(fromMinorUnits: 900_00, code: "UZS")
        ].joined(separator: " + ")

        #expect(result == expected)
    }

    @Test("pay all scope options dedupe, trim titles, and sort case-insensitively")
    func testPayAllScopeOptionsDedupeAndSort() throws {
        let items = try [
            makeBalanceItem(
                obligationId: 1,
                type: .pay,
                scopeType: .group,
                scopeId: 44,
                scopeTitle: " beta ",
                sourceType: .expense,
                sourceId: 501,
                amount: 200_00,
                remainingAmount: 120_00,
                currencyCode: "USD"
            ),
            makeBalanceItem(
                obligationId: 2,
                type: .pay,
                scopeType: .pair,
                scopeId: 12,
                scopeTitle: "Alpha",
                sourceType: .debt,
                sourceId: 502,
                amount: 300_00,
                remainingAmount: 300_00,
                currencyCode: "USD"
            ),
            makeBalanceItem(
                obligationId: 3,
                type: .pay,
                scopeType: .group,
                scopeId: 44,
                scopeTitle: "beta",
                sourceType: .expense,
                sourceId: 503,
                amount: 100_00,
                remainingAmount: 80_00,
                currencyCode: "USD"
            ),
            makeBalanceItem(
                obligationId: 4,
                type: .pay,
                scopeType: .group,
                scopeId: 77,
                scopeTitle: "Ignored",
                sourceType: .expense,
                sourceId: 504,
                amount: 100_00,
                remainingAmount: 0,
                currencyCode: "USD"
            )
        ]

        let options = BalanceListSupport.payAllScopeOptions(for: .pay, items: items)

        #expect(options.map(\.title) == ["Alpha", "beta"])
        #expect(options.map(\.scope) == [.pair(12), .group(44)])
        #expect(BalanceListSupport.payAllScopeOptions(for: .receive, items: items).isEmpty)
    }

    @Test("quick pay request uses target mode for active items and rejects settled items")
    func testQuickPayRequestBuildsExpectedPayload() throws {
        let active = try makeBalanceItem(
            obligationId: 5,
            type: .pay,
            scopeType: .group,
            scopeId: 88,
            scopeTitle: "Trip",
            sourceType: .expense,
            sourceId: 707,
            amount: 450_00,
            remainingAmount: 320_00,
            currencyCode: "usd"
        )
        let settled = try makeBalanceItem(
            obligationId: 6,
            type: .pay,
            scopeType: .pair,
            scopeId: 13,
            scopeTitle: "Ali",
            sourceType: .debt,
            sourceId: 708,
            amount: 200_00,
            remainingAmount: 200_00,
            currencyCode: "usd",
            status: .settled
        )

        let request = try #require(BalanceListSupport.quickPayRequest(for: active))

        #expect(request.scope == .group(88))
        #expect(request.target == PayTarget(sourceType: .expense, sourceId: 707))
        #expect(request.allowTargetSelection == false)
        #expect(request.defaultAmount == 320_00)
        #expect(request.defaultMode == .target)
        #expect(request.defaultPayCurrencyCode == "USD")
        #expect(request.defaultSourceCurrencyCode == "USD")
        #expect(BalanceListSupport.quickPayRequest(for: settled) == nil)
    }

    @Test("pay all request keeps scope and opens all-mode flow")
    func testPayAllRequestBuildsAllModeFlow() {
        let request = BalanceQuickPayRequest.payAll(scope: .pair(33))

        #expect(request.scope == .pair(33))
        #expect(request.target == nil)
        #expect(request.allowTargetSelection == false)
        #expect(request.defaultAmount == nil)
        #expect(request.defaultMode == .all)
        #expect(request.defaultPayCurrencyCode == nil)
        #expect(request.defaultSourceCurrencyCode == nil)
    }

    private func makeBalanceItem(
        obligationId: Int,
        type: BalanceType,
        scopeType: ScopeType?,
        scopeId: Int?,
        scopeTitle: String?,
        sourceType: ObligationSourceType?,
        sourceId: Int?,
        amount: Int,
        remainingAmount: Int,
        currencyCode: String,
        status: ObligationStatus? = nil
    ) throws -> MeBalanceItem {
        var payload: [String: Any] = [
            "obligation_id": obligationId,
            "type": type.rawValue,
            "amount": amount,
            "remaining_amount": remainingAmount,
            "currency_code": currencyCode,
            "created_at": "2026-04-06T10:00:00Z"
        ]

        if let sourceType {
            payload["source_type"] = sourceType.rawValue
        }
        if let sourceId {
            payload["source_id"] = sourceId
        }
        if let status {
            payload["status"] = status.rawValue
        }
        if let scopeType, let scopeId {
            payload["scope"] = [
                "type": scopeType == .group ? "group" : "pair",
                "id": scopeId,
                "title": scopeTitle as Any
            ]
        }

        let data = try JSONSerialization.data(withJSONObject: payload)
        return try JSONDecoder().decode(MeBalanceItem.self, from: data)
    }
}
