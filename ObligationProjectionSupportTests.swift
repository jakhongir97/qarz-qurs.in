import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("Me Balance Obligation Projection")
struct ObligationProjectionSupportTests {
    @Test("orders obligations by most recent created_at and keeps item lookup")
    func testProjectionOrderAndLookup() throws {
        let olderPay = try makeBalanceItem(
            obligationId: 10,
            sourceType: .debt,
            sourceId: 101,
            amount: 1_000,
            createdAt: "2024-01-01T10:00:00Z"
        )
        let newerReceive = try makeBalanceItem(
            obligationId: 20,
            sourceType: .expense,
            sourceId: 202,
            amount: 2_500,
            createdAt: "2024-02-10T10:00:00Z"
        )

        let result = ObligationProjectionSupport.makeObligations(
            payItems: [olderPay],
            receiveItems: [newerReceive]
        )

        #expect(result.obligations.count == 2)
        let firstId = try #require(result.obligations.first?.id)
        #expect(result.itemLookup[firstId]?.obligationId == 20)
    }

    @Test("deduplicates repeated pay obligation IDs by newest created_at")
    func testProjectionDeduplicatesByObligationID() throws {
        let oldVersion = try makeBalanceItem(
            obligationId: 30,
            sourceType: .debt,
            sourceId: 301,
            amount: 1_000,
            createdAt: "2024-03-01T00:00:00Z"
        )
        let newVersion = try makeBalanceItem(
            obligationId: 30,
            sourceType: .debt,
            sourceId: 301,
            amount: 2_000,
            createdAt: "2024-03-20T00:00:00Z"
        )

        let result = ObligationProjectionSupport.makeObligations(
            payItems: [oldVersion, newVersion],
            receiveItems: []
        )

        #expect(result.obligations.count == 1)
        #expect(result.itemLookup[30]?.createdAt == "2024-03-20T00:00:00Z")
    }

    @Test("creates deterministic fallback IDs when backend obligation_id is missing")
    func testProjectionFallbackIDs() throws {
        let payWithoutObligationId = try makeBalanceItem(
            obligationId: nil,
            sourceType: .expense,
            sourceId: 401,
            amount: 700,
            createdAt: nil
        )
        let receiveWithoutObligationId = try makeBalanceItem(
            obligationId: nil,
            sourceType: .expense,
            sourceId: 402,
            amount: 900,
            createdAt: nil
        )

        let result = ObligationProjectionSupport.makeObligations(
            payItems: [payWithoutObligationId],
            receiveItems: [receiveWithoutObligationId],
            fallbackDate: Date(timeIntervalSince1970: 1_700_000_000)
        )

        #expect(result.obligations.count == 2)
        #expect(Set(result.obligations.map(\.id)).count == 2)
        #expect(result.itemLookup.count == 2)
    }
}

private func makeBalanceItem(
    obligationId: Int?,
    sourceType: ObligationSourceType,
    sourceId: Int,
    amount: Int,
    createdAt: String?
) throws -> MeBalanceItem {
    var payload: [String: Any] = [
        "source_type": sourceType.rawValue,
        "source_id": sourceId,
        "amount": amount,
        "currency_code": "USD"
    ]
    if let obligationId {
        payload["obligation_id"] = obligationId
    }
    if let createdAt {
        payload["created_at"] = createdAt
    }

    let data = try JSONSerialization.data(withJSONObject: payload)
    return try JSONDecoder().decode(MeBalanceItem.self, from: data)
}
