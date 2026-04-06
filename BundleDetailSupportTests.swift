import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("Bundle Detail Support")
struct BundleDetailSupportTests {
    @Test("draft snapshot offers add-expenses action for bundle creator with no items")
    func testDraftBundleAddExpensesNextStep() {
        let bundle = ExpenseBundle(
            id: 44,
            groupId: 7,
            creatorId: 12,
            title: "Trip budget",
            note: "  ",
            status: .draft,
            finalizedAt: nil,
            settledAt: nil,
            createdAt: "2026-01-01T00:00:00Z",
            expenses: nil,
            summary: nil
        )

        let snapshot = BundleDetailSnapshot.make(bundle: bundle, obligations: [], currentUserId: 12)

        #expect(snapshot.note == nil)
        #expect(snapshot.expenseCount == 0)
        #expect(snapshot.nextStep?.action == .addExpenses)
        #expect(snapshot.nextStep?.buttonTitle == "add_expenses".localized)
        #expect(snapshot.statusFootnote == nil)
        #expect(snapshot.statusSteps.count == 3)
        #expect(snapshot.statusSteps[0].isCurrent == true)
        #expect(snapshot.statusSteps[1].isDone == false)
    }

    @Test("draft snapshot offers finalize action when all bundle expenses are finalized")
    func testDraftBundleFinalizeNextStep() throws {
        let bundle = ExpenseBundle(
            id: 55,
            groupId: 7,
            creatorId: 12,
            title: "Utilities",
            note: nil,
            status: .draft,
            finalizedAt: nil,
            settledAt: nil,
            createdAt: "2026-01-03T00:00:00Z",
            expenses: [
                try decodedExpense([
                    "id": 1,
                    "scope_id": 7,
                    "title": "Gas",
                    "status": ExpenseStatus.finalized.rawValue
                ])
            ],
            summary: nil
        )

        let snapshot = BundleDetailSnapshot.make(bundle: bundle, obligations: [], currentUserId: 12)

        #expect(snapshot.expenseCount == 1)
        #expect(snapshot.nextStep?.action == .finalize)
        #expect(snapshot.nextStep?.buttonTitle == "finalize_bundle".localized)
        #expect(snapshot.statusFootnote == nil)
    }

    @Test("finalized snapshot suggests targeted payment from outstanding obligations")
    func testFinalizedBundlePayNextStep() throws {
        let bundle = ExpenseBundle(
            id: 77,
            groupId: 9,
            creatorId: 14,
            title: "Weekend",
            note: nil,
            status: .finalized,
            finalizedAt: "2026-02-01T00:00:00Z",
            settledAt: nil,
            createdAt: "2026-01-31T00:00:00Z",
            expenses: [],
            summary: try decodedSummary([
                "expenses_count": 3,
                "total_planned_amount": 8_000,
                "total_paid": 6_500,
                "currency_code": "usd"
            ])
        )

        let obligations = try [
            decodedObligation([
                "id": 1,
                "from_user_id": 21,
                "to_user_id": 99,
                "remaining_amount": 1_200,
                "amount": 1_200
            ]),
            decodedObligation([
                "id": 2,
                "debtor_id": 21,
                "amount": 3_000,
                "amount_paid": 500
            ]),
            decodedObligation([
                "id": 3,
                "from_user_id": 30,
                "to_user_id": 99,
                "remaining_amount": 9_999,
                "amount": 9_999
            ])
        ]

        let snapshot = BundleDetailSnapshot.make(bundle: bundle, obligations: obligations, currentUserId: 21)

        #expect(snapshot.expenseCount == 3)
        #expect(snapshot.plannedAmountText == MoneyCodec.currencyString(fromMinorUnits: 8_000))
        #expect(snapshot.paidAmountText == MoneyCodec.currencyString(fromMinorUnits: 6_500))
        #expect(snapshot.suggestedPayAmount == 3_700)
        #expect(snapshot.nextStep?.action == .pay)
        #expect(snapshot.nextStep?.buttonTitle == "pay_bundle".localized)
        #expect(snapshot.statusFootnote == nil)
    }

    @Test("non-actionable bundle states fall back to explanatory footnotes")
    func testBundleStatusFootnotes() throws {
        let creatorPendingBundle = ExpenseBundle(
            id: 10,
            groupId: 2,
            creatorId: 7,
            title: "Open draft",
            note: nil,
            status: .draft,
            finalizedAt: nil,
            settledAt: nil,
            createdAt: "2026-03-01T00:00:00Z",
            expenses: [
                try decodedExpense([
                    "id": 91,
                    "scope_id": 2,
                    "title": "Taxi",
                    "status": ExpenseStatus.draft.rawValue
                ])
            ],
            summary: nil
        )

        let otherUserDraftBundle = ExpenseBundle(
            id: 11,
            groupId: 2,
            creatorId: 8,
            title: "Shared draft",
            note: nil,
            status: .draft,
            finalizedAt: nil,
            settledAt: nil,
            createdAt: "2026-03-02T00:00:00Z",
            expenses: nil,
            summary: nil
        )

        let settledBundle = ExpenseBundle(
            id: 12,
            groupId: 2,
            creatorId: 8,
            title: "Closed bundle",
            note: nil,
            status: .settled,
            finalizedAt: "2026-03-03T00:00:00Z",
            settledAt: "2026-03-04T00:00:00Z",
            createdAt: "2026-03-01T00:00:00Z",
            expenses: [],
            summary: nil
        )

        let pendingSnapshot = BundleDetailSnapshot.make(bundle: creatorPendingBundle, obligations: [], currentUserId: 7)
        let otherUserSnapshot = BundleDetailSnapshot.make(bundle: otherUserDraftBundle, obligations: [], currentUserId: 7)
        let settledSnapshot = BundleDetailSnapshot.make(bundle: settledBundle, obligations: [], currentUserId: 7)

        #expect(pendingSnapshot.nextStep == nil)
        #expect(pendingSnapshot.statusFootnote == "finalize_expenses_first".localized)
        #expect(otherUserSnapshot.nextStep == nil)
        #expect(otherUserSnapshot.statusFootnote == "bundle_creator_only_finalize".localized)
        #expect(settledSnapshot.nextStep == nil)
        #expect(settledSnapshot.statusFootnote == "bundle_settled".localized)
        #expect(settledSnapshot.statusSteps.allSatisfy { $0.isDone })
    }

    private func decodedExpense(_ payload: [String: Any]) throws -> Expense {
        let merged = [
            "creator_id": 7,
            "split_type": SplitType.equal.rawValue,
            "planned_amount": 0,
            "total_paid": 0
        ].merging(payload, uniquingKeysWith: { _, new in new })
        let data = try JSONSerialization.data(withJSONObject: merged)
        return try JSONDecoder().decode(Expense.self, from: data)
    }

    private func decodedSummary(_ payload: [String: Any]) throws -> BundleSummary {
        let data = try JSONSerialization.data(withJSONObject: payload)
        return try JSONDecoder().decode(BundleSummary.self, from: data)
    }

    private func decodedObligation(_ payload: [String: Any]) throws -> ObligationSnapshot {
        let merged = [
            "status": ObligationStatus.open.rawValue
        ].merging(payload, uniquingKeysWith: { _, new in new })
        let data = try JSONSerialization.data(withJSONObject: merged)
        return try JSONDecoder().decode(ObligationSnapshot.self, from: data)
    }
}
