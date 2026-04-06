import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("Expense Domain Support")
struct ExpenseDomainSupportTests {
    @Test("override matching prefers newest matching expense with incomplete participants")
    func resolveParticipantOverridePrefersNewestMatch() throws {
        let older = try decodeExpense(
            id: 11,
            title: "Dinner",
            splitType: .equal,
            plannedAmount: "12.50",
            currencyCode: "USD",
            participantIds: [5],
            createdAt: "2026-04-06T08:00:00Z"
        )
        let newer = try decodeExpense(
            id: 12,
            title: "Dinner",
            splitType: .equal,
            plannedAmount: "12.50",
            currencyCode: "USD",
            participantIds: [5],
            createdAt: "2026-04-06T09:00:00Z"
        )

        let match = ExpenseCreationSupport.resolveParticipantOverride(
            expenses: [older, newer],
            requestedParticipants: [8, 5],
            title: " Dinner ",
            plannedAmount: 1_250,
            splitType: .equal,
            currencyCode: "usd",
            iso8601Formatter: ISO8601DateFormatter()
        )

        #expect(match?.expenseId == 12)
        #expect(match?.participantIds == [5, 8])
    }

    @Test("pruned overrides drop decoded supersets and stale expense ids")
    func prunedOverridesKeepOnlyUndecodedParticipants() throws {
        let fullyDecoded = try decodeExpense(
            id: 21,
            title: "Lunch",
            splitType: .equal,
            plannedAmount: "10",
            currencyCode: "USD",
            participantIds: [1, 2]
        )
        let undecoded = try decodeExpense(
            id: 22,
            title: "Taxi",
            splitType: .custom,
            plannedAmount: "14",
            currencyCode: "USD",
            participantIds: []
        )

        let pruned = ExpenseCreationSupport.prunedParticipantOverrides(
            overrides: [
                21: [1, 2],
                22: [3, 4],
                23: [9]
            ],
            expenses: [fullyDecoded, undecoded]
        )

        #expect(pruned == [22: [3, 4]])
    }

    @Test("pair custom request requires both pair participants")
    func pairCustomRequestRequiresBothParticipants() throws {
        let input: ExpenseCreateInput
        switch ExpenseCreationSupport.validateInput(
            scope: .pair(1),
            title: "Taxi",
            amount: "10",
            splitType: .custom,
            participants: [1],
            customSharesByUserId: [1: "10"],
            bundleId: nil,
            currencyCode: "usd"
        ) {
        case .success(let resolvedInput):
            input = resolvedInput
        case .failure(let error):
            Issue.record("Expected validated pair expense input, got \(error.message).")
            return
        }

        do {
            _ = try ExpenseCreationSupport.buildPairRequest(
                from: input,
                pairUsers: [
                    PairUser(id: 1, fullName: "A"),
                    PairUser(id: 2, fullName: "B")
                ]
            )
            Issue.record("Expected buildPairRequest to reject a missing second participant share.")
        } catch {
            #expect(error.localizedDescription == "pair_split_inclusive".localized)
        }
    }

    private func decodeExpense(
        id: Int,
        title: String,
        splitType: SplitType,
        plannedAmount: String,
        currencyCode: String,
        participantIds: [Int],
        createdAt: String? = nil
    ) throws -> Expense {
        var payload: [String: Any] = [
            "id": id,
            "title": title,
            "split_type": splitType.rawValue,
            "planned_amount": plannedAmount,
            "currency_code": currencyCode,
            "participants": participantIds.map { ["user_id": $0] }
        ]
        if let createdAt {
            payload["created_at"] = createdAt
        }

        let data = try JSONSerialization.data(withJSONObject: payload)
        return try JSONDecoder().decode(Expense.self, from: data)
    }
}
