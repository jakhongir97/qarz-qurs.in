import XCTest
@testable import Qarz_Qurs

/// Regression coverage for the 2026-07-23 audit remediation.
final class AuditFixesTests: XCTestCase {

    // MARK: - H2: bundle summary with null totals must not fail the whole decode

    func testBundleSummaryDecodesNullTotalsAsZero() throws {
        let json = Data(#"""
        {"expenses_count": 0, "total_planned_amount": null, "total_paid": null, "currency_code": null}
        """#.utf8)

        let summary = try JSONDecoder().decode(BundleSummary.self, from: json)

        XCTAssertEqual(summary.expensesCount, 0)
        XCTAssertEqual(summary.totalPlannedAmount, 0)
        XCTAssertEqual(summary.totalPaid, 0)
        XCTAssertNil(summary.currencyCode)
    }

    func testBundleSummaryStillDecodesRealTotals() throws {
        let json = Data(#"""
        {"expenses_count": 2, "total_planned_amount": "150.00", "total_paid": "40.00", "currency_code": "UZS"}
        """#.utf8)

        let summary = try JSONDecoder().decode(BundleSummary.self, from: json)

        XCTAssertEqual(summary.expensesCount, 2)
        XCTAssertEqual(summary.totalPlannedAmount, 15000)
        XCTAssertEqual(summary.totalPaid, 4000)
        XCTAssertEqual(summary.currencyCode, "UZS")
    }

    func testExpenseBundleWithNullSummaryTotalsDecodes() throws {
        let json = Data(#"""
        {
          "id": 7, "group_id": 3, "creator_id": 1, "title": "Trip", "note": null,
          "status": 1, "finalized_at": null, "settled_at": null, "created_at": "2026-07-23T00:00:00+00:00",
          "expenses": [],
          "summary": {"expenses_count": 0, "total_planned_amount": null, "total_paid": null, "currency_code": null}
        }
        """#.utf8)

        let bundle = try JSONDecoder().decode(ExpenseBundle.self, from: json)

        XCTAssertEqual(bundle.id, 7)
        XCTAssertEqual(bundle.summary?.totalPlannedAmount, 0)
        XCTAssertEqual(bundle.summary?.totalPaid, 0)
    }

    // MARK: - L11: expense participant acceptance status

    func testExpenseParticipantDecodesStatus() throws {
        let json = Data(#"""
        {"user_id": 5, "full_name": "A", "share_amount": "10.00", "status": 3}
        """#.utf8)

        let participant = try JSONDecoder().decode(ExpenseParticipant.self, from: json)

        XCTAssertEqual(participant.userId, 5)
        XCTAssertEqual(participant.shareAmount, 1000)
        XCTAssertEqual(participant.status, .rejected)
    }

    func testExpenseParticipantStatusAbsentIsNil() throws {
        let json = Data(#"{"user_id": 5}"#.utf8)
        let participant = try JSONDecoder().decode(ExpenseParticipant.self, from: json)
        XCTAssertNil(participant.status)
    }

    func testExpenseParticipantUnknownStatusDegradesToNil() throws {
        // Forward-compat: an unrecognized status value must not fail the participant decode.
        let json = Data(#"{"user_id": 5, "status": 99}"#.utf8)
        let participant = try JSONDecoder().decode(ExpenseParticipant.self, from: json)
        XCTAssertNil(participant.status)
    }

    func testExpenseParticipantStatusEnumIsDistinctFromDebt() {
        // Guards against reusing the debt ParticipantStatus (whose raw values differ).
        XCTAssertEqual(ExpenseParticipantStatus.pending.rawValue, 1)
        XCTAssertEqual(ExpenseParticipantStatus.accepted.rawValue, 2)
        XCTAssertEqual(ExpenseParticipantStatus.rejected.rawValue, 3)
    }

    // MARK: - M7: chat card must not fabricate an even split for custom splits

    private func makeExpense(splitType: Int, participants: [(Int, String?)]?, plannedMajor: String = "1000.00") throws -> Expense {
        var dict: [String: Any] = [
            "id": 1,
            "scope_type": 1,
            "scope_id": 2,
            "creator_id": 10,
            "title": "Dinner",
            "status": 3,
            "split_type": splitType,
            "planned_amount": plannedMajor
        ]
        if let participants {
            dict["participants"] = participants.map { pair -> [String: Any] in
                var p: [String: Any] = ["user_id": pair.0]
                if let name = pair.1 { p["full_name"] = name }
                return p
            }
        }
        let data = try JSONSerialization.data(withJSONObject: dict)
        return try JSONDecoder().decode(Expense.self, from: data)
    }

    func testEqualSplitDerivesEvenShareWhenSharesUnknown() throws {
        let expense = try makeExpense(splitType: 1, participants: [(10, "Me"), (20, "You")])
        let share = MoneyChatPaymentSupport.pairExpenseShareAmount(
            expense: expense, userId: 20, displayAmount: 100000
        )
        XCTAssertEqual(share, 50000, "Equal split with 2 participants should derive an even half.")
    }

    func testCustomSplitDoesNotFabricateEvenShare() throws {
        let expense = try makeExpense(splitType: 2, participants: [(10, "Me"), (20, "You")])
        let share = MoneyChatPaymentSupport.pairExpenseShareAmount(
            expense: expense, userId: 20, displayAmount: 100000
        )
        XCTAssertNil(share, "Custom split without authoritative shares must not show an even division.")
    }

    func testCustomSplitUsesExplicitShareWhenPresent() throws {
        // If the payload does include per-user share_amount, it is authoritative even for custom splits.
        let dict: [String: Any] = [
            "id": 1, "scope_type": 1, "scope_id": 2, "creator_id": 10, "title": "Dinner",
            "status": 3, "split_type": 2, "planned_amount": "1000.00",
            "participants": [
                ["user_id": 10, "share_amount": "100.00"],
                ["user_id": 20, "share_amount": "900.00"]
            ]
        ]
        let data = try JSONSerialization.data(withJSONObject: dict)
        let expense = try JSONDecoder().decode(Expense.self, from: data)
        let share = MoneyChatPaymentSupport.pairExpenseShareAmount(
            expense: expense, userId: 20, displayAmount: 100000
        )
        XCTAssertEqual(share, 90000, "Explicit per-user share must win over any derived split.")
    }

    func testCustomGroupSplitDoesNotFabricateEvenShare() throws {
        let expense = try makeExpense(splitType: 2, participants: [(10, "Me"), (20, "You"), (30, "Third")])
        let share = MoneyChatPaymentSupport.groupExpenseShareAmount(
            expense: expense, userId: 20, displayAmount: 90000, participantUserIds: [10, 20, 30]
        )
        XCTAssertNil(share, "Custom group split without authoritative shares must not show an even division.")
    }

    // MARK: - I2: MyID completion flat identification_status is reconstructed

    func testUserDecodesFlatIdentificationStatus() throws {
        let json = Data(#"""
        {"id": 1, "phone": "998", "identification_status": 2, "requires_identification": false}
        """#.utf8)

        let user = try JSONDecoder().decode(User.self, from: json)

        XCTAssertEqual(user.identification?.status, 2)
        XCTAssertEqual(user.identification?.requiresIdentification, false)
    }

    func testUserPrefersNestedIdentificationObject() throws {
        let json = Data(#"""
        {"id": 1, "identification": {"status": 3, "provider": "myid"}, "identification_status": 1}
        """#.utf8)

        let user = try JSONDecoder().decode(User.self, from: json)

        XCTAssertEqual(user.identification?.status, 3, "Nested identification object must take precedence.")
        XCTAssertEqual(user.identification?.provider, "myid")
    }
}
