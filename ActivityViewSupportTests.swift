import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("Activity View Support")
struct ActivityViewSupportTests {
    @Test("quick pay support builds request for open payable balance items")
    func testQuickPaySupportBuildsRequest() throws {
        let obligation = try decodedObligation(
            id: 81,
            sourceType: .expense,
            sourceId: 501,
            amount: "-15.00",
            currencyCode: "usd",
            status: .open
        )
        let item = try decodedBalanceItem(
            [
                "obligation_id": 81,
                "type": "pay",
                "scope_type": "group",
                "scope_id": 42,
                "source_type": ObligationSourceType.expense.rawValue,
                "source_id": 501,
                "remaining_amount": 1500,
                "currency_code": "usd"
            ]
        )

        let request = try #require(
            ActivityQuickPaySupport.makeRequest(
                obligation: obligation,
                item: item
            )
        )

        #expect(request.scope == .group(42))
        #expect(request.target == PayTarget(sourceType: .expense, sourceId: 501))
        #expect(request.defaultAmount == 1500)
        #expect(request.defaultPayCurrencyCode == "USD")
        #expect(request.defaultSourceCurrencyCode == "USD")
    }

    @Test("quick pay support falls back to obligation amount and sign when balance metadata is missing")
    func testQuickPaySupportFallsBackToObligationAmount() throws {
        let obligation = try decodedObligation(
            id: 82,
            sourceType: .debt,
            sourceId: 601,
            amount: "-10.00",
            currencyCode: "uzs",
            status: .open
        )
        let item = try decodedBalanceItem(
            [
                "obligation_id": 82,
                "scope_type": "pair",
                "scope_id": 9,
                "source_id": 601,
                "title": "Loan",
                "currency_code": "uzs"
            ]
        )

        let request = try #require(
            ActivityQuickPaySupport.makeRequest(
                obligation: obligation,
                item: item
            )
        )

        #expect(request.scope == .pair(9))
        #expect(request.target == PayTarget(sourceType: .debt, sourceId: 601))
        #expect(request.defaultAmount == 1000)
        #expect(request.defaultPayCurrencyCode == "UZS")
        #expect(request.defaultSourceCurrencyCode == "UZS")
    }

    @Test("quick pay support rejects non-payable, settled, and receive-direction items")
    func testQuickPaySupportRejectsInvalidRequests() throws {
        let settledObligation = try decodedObligation(
            id: 83,
            sourceType: .expense,
            sourceId: 701,
            amount: "-12.00",
            currencyCode: "USD",
            status: .settled
        )
        let payableItem = try decodedBalanceItem(
            [
                "obligation_id": 83,
                "type": "pay",
                "scope_type": "group",
                "scope_id": 7,
                "source_type": ObligationSourceType.expense.rawValue,
                "source_id": 701,
                "remaining_amount": 1200
            ]
        )
        #expect(
            ActivityQuickPaySupport.makeRequest(
                obligation: settledObligation,
                item: payableItem
            ) == nil
        )

        let openObligation = try decodedObligation(
            id: 84,
            sourceType: .expense,
            sourceId: 702,
            amount: "12.00",
            currencyCode: "USD",
            status: .open
        )
        let receiveItem = try decodedBalanceItem(
            [
                "obligation_id": 84,
                "type": "receive",
                "scope_type": "group",
                "scope_id": 7,
                "source_type": ObligationSourceType.expense.rawValue,
                "source_id": 702,
                "remaining_amount": 1200
            ]
        )
        #expect(
            ActivityQuickPaySupport.makeRequest(
                obligation: openObligation,
                item: receiveItem
            ) == nil
        )

        let bundleObligation = try decodedObligation(
            id: 85,
            sourceType: .expenseBundle,
            sourceId: 703,
            amount: "-12.00",
            currencyCode: "USD",
            status: .open
        )
        let bundleItem = try decodedBalanceItem(
            [
                "obligation_id": 85,
                "type": "pay",
                "scope_type": "group",
                "scope_id": 7,
                "source_type": ObligationSourceType.expenseBundle.rawValue,
                "source_id": 703,
                "remaining_amount": 1200
            ]
        )
        #expect(
            ActivityQuickPaySupport.makeRequest(
                obligation: bundleObligation,
                item: bundleItem
            ) == nil
        )
    }

    @Test("activity summary counts split open and settled obligations")
    func testActivitySummaryCounts() throws {
        let obligations = try [
            decodedObligation(
                id: 91,
                sourceType: .expense,
                sourceId: 801,
                amount: "-5.00",
                currencyCode: "USD",
                status: .open
            ),
            decodedObligation(
                id: 92,
                sourceType: .debt,
                sourceId: 802,
                amount: "9.00",
                currencyCode: "USD",
                status: .settled
            ),
            decodedObligation(
                id: 93,
                sourceType: .debt,
                sourceId: 803,
                amount: "11.00",
                currencyCode: "USD",
                status: .closed
            )
        ]

        let counts = ActivitySummaryCounts.make(from: obligations)

        #expect(counts.total == 3)
        #expect(counts.open == 1)
        #expect(counts.settled == 2)
    }

    private func decodedObligation(
        id: Int,
        sourceType: ObligationSourceType,
        sourceId: Int,
        amount: String,
        currencyCode: String,
        status: ObligationStatus
    ) throws -> Obligation {
        let payload: [String: Any] = [
            "id": id,
            "source_type": sourceType.rawValue,
            "source_id": sourceId,
            "amount": amount,
            "currency_code": currencyCode,
            "status": status.rawValue,
            "created_at": "2026-03-01T10:00:00Z"
        ]

        let data = try JSONSerialization.data(withJSONObject: payload)
        return try JSONDecoder().decode(Obligation.self, from: data)
    }

    private func decodedBalanceItem(_ payload: [String: Any]) throws -> MeBalanceItem {
        let data = try JSONSerialization.data(withJSONObject: payload)
        return try JSONDecoder().decode(MeBalanceItem.self, from: data)
    }
}
