import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("Debt Detail Support")
struct DebtDetailSupportTests {
    @Test("draft debt snapshot offers finalize to creator")
    func testDraftCreatorNextStep() throws {
        let debt = try decodedDebt([
            "id": 41,
            "scope_id": 7,
            "creator_id": 12,
            "borrower_id": 22,
            "title": "Trip loan",
            "status": DebtStatus.draft.rawValue,
            "target_amount": "120.00"
        ])

        let snapshot = DebtDetailSnapshot.make(debt: debt, currentUserId: 12)

        #expect(snapshot.amountText == MoneyCodec.currencyString(fromMinorUnits: 12_000))
        #expect(snapshot.nextStep?.action == .finalize)
        #expect(snapshot.nextStep?.buttonTitle == "finalize_debt".localized)
        #expect(snapshot.canCancel == false)
        #expect(snapshot.informationalMessage == nil)
        #expect(snapshot.statusSteps.count == 3)
        #expect(snapshot.statusSteps[0].isCurrent == true)
    }

    @Test("active debt snapshot suggests pay amount and allows cancellation for creator")
    func testActiveDebtPayAndCancelRules() throws {
        let debt = try decodedDebt([
            "id": 42,
            "scope_id": 7,
            "creator_id": 12,
            "borrower_id": 22,
            "title": "Rent",
            "status": DebtStatus.active.rawValue,
            "finalized_amount": "90.00",
            "obligations": [
                [
                    "id": 1,
                    "debtor_id": 12,
                    "amount": 5_000,
                    "remaining_amount": 3_500,
                    "amount_paid": 1_500,
                    "status": ObligationStatus.open.rawValue
                ],
                [
                    "id": 2,
                    "from_user_id": 12,
                    "amount": 2_000,
                    "status": ObligationStatus.open.rawValue
                ],
                [
                    "id": 3,
                    "debtor_id": 44,
                    "amount": 9_999,
                    "remaining_amount": 9_999,
                    "status": ObligationStatus.open.rawValue
                ]
            ]
        ])

        let snapshot = DebtDetailSnapshot.make(debt: debt, currentUserId: 12)

        #expect(snapshot.suggestedPayAmount == 5_500)
        #expect(snapshot.nextStep?.action == .pay)
        #expect(snapshot.nextStep?.buttonTitle == "record_repayment".localized)
        #expect(snapshot.canCancel == true)
        #expect(snapshot.informationalMessage == nil)
        #expect(snapshot.progress?.paidMinorUnits == 1_500)
        #expect(snapshot.progress?.totalMinorUnits == 16_999)
    }

    @Test("active debt without open payable obligations falls back to informational copy")
    func testActiveDebtInformationalFallback() throws {
        let debt = try decodedDebt([
            "id": 43,
            "scope_id": 7,
            "creator_id": 12,
            "borrower_id": 22,
            "title": "Food",
            "status": DebtStatus.active.rawValue,
            "obligations": [
                [
                    "id": 1,
                    "debtor_id": 44,
                    "amount": 1_000,
                    "remaining_amount": 1_000,
                    "status": ObligationStatus.open.rawValue
                ]
            ],
            "participants": [
                [
                    "user_id": 22,
                    "planned_amount": "25.50",
                    "status": ParticipantStatus.pending.rawValue
                ]
            ]
        ])

        let snapshot = DebtDetailSnapshot.make(debt: debt, currentUserId: 12)

        #expect(snapshot.suggestedPayAmount == nil)
        #expect(snapshot.nextStep == nil)
        #expect(snapshot.canCancel == true)
        #expect(snapshot.informationalMessage == "no_open_obligations_debt".localized)
        #expect(snapshot.participants.count == 1)
        #expect(snapshot.participants[0].displayName == String(format: "user_id_format".localized, 22))
        #expect(snapshot.participants[0].plannedAmountText == MoneyCodec.currencyString(fromMinorUnits: 2_550))
    }

    @Test("settled and cancelled debts are marked inactive and timeline is completed")
    func testInactiveDebtStates() throws {
        let settled = try decodedDebt([
            "id": 44,
            "scope_id": 7,
            "creator_id": 12,
            "borrower_id": 22,
            "title": "Closed",
            "status": DebtStatus.settled.rawValue
        ])
        let cancelled = try decodedDebt([
            "id": 45,
            "scope_id": 7,
            "creator_id": 12,
            "borrower_id": 22,
            "title": "Cancelled",
            "status": DebtStatus.cancelled.rawValue,
            "target_amount": "manual"
        ])

        let settledSnapshot = DebtDetailSnapshot.make(debt: settled, currentUserId: 12)
        let cancelledSnapshot = DebtDetailSnapshot.make(debt: cancelled, currentUserId: 12)

        #expect(settledSnapshot.informationalMessage == "debt_inactive".localized)
        #expect(cancelledSnapshot.informationalMessage == "debt_inactive".localized)
        #expect(settledSnapshot.statusSteps.allSatisfy { $0.isDone })
        #expect(cancelledSnapshot.statusSteps.allSatisfy { $0.isDone })
        #expect(cancelledSnapshot.amountText == "manual UZS")
    }

    @Test("cancel reason titles stay mapped to localized copy")
    func testCancelReasonTitles() {
        #expect(DebtCancelReasonCode.userRequest.title == "debt_cancel_reason_user_request".localized)
        #expect(DebtCancelReasonCode.duplicate.title == "debt_cancel_reason_duplicate".localized)
        #expect(DebtCancelReasonCode.enteredByMistake.title == "debt_cancel_reason_entered_by_mistake".localized)
        #expect(DebtCancelReasonCode.ownerDecision.title == "debt_cancel_reason_owner_decision".localized)
    }

    private func decodedDebt(_ payload: [String: Any]) throws -> Debt {
        let merged = [
            "mode": DebtMode.repayExact.rawValue
        ].merging(payload, uniquingKeysWith: { _, new in new })
        let data = try JSONSerialization.data(withJSONObject: merged)
        return try JSONDecoder().decode(Debt.self, from: data)
    }
}
