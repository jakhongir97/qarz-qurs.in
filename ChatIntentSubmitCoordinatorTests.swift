import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("Chat Intent Submit Coordinator")
struct ChatIntentSubmitCoordinatorTests {
    @Test("group debt path returns validation error when borrower or lenders are unresolved")
    func testGroupDebtValidationFailure() async throws {
        var intent = ChatIntent.empty
        intent.type = .debt
        intent.isBorrowerCurrentUser = true
        intent.participantIds = []

        let result = await ChatIntentSubmitCoordinator.submitGroup(
            intent: intent,
            members: try [member(id: 2, name: "Ali")],
            currentUserId: nil,
            missingLenderMessage: "missing-lender",
            missingParticipantsMessage: "missing-participants",
            defaultFailureMessage: "default-failure",
            createDebt: { _, _ in
                Issue.record("Debt creator should not be invoked on validation failure.")
                return ChatIntentSubmitExecutionResult(success: true, errorMessage: nil)
            },
            createExpense: { _, _ in
                Issue.record("Expense creator should not be invoked on debt validation failure.")
                return ChatIntentSubmitExecutionResult(success: true, errorMessage: nil)
            }
        )

        #expect(result == .failure("missing-lender"))
    }

    @Test("group expense path maps successful submission to success outcome")
    func testGroupExpenseSuccess() async throws {
        var intent = ChatIntent.empty
        intent.type = .expense
        intent.title = "Lunch"
        intent.amount = 45_000
        intent.currency = "USD"
        intent.participantIds = [2]

        let result = await ChatIntentSubmitCoordinator.submitGroup(
            intent: intent,
            members: try [member(id: 1, name: "You"), member(id: 2, name: "Ali")],
            currentUserId: 1,
            missingLenderMessage: "missing-lender",
            missingParticipantsMessage: "missing-participants",
            defaultFailureMessage: "default-failure",
            createDebt: { _, _ in
                Issue.record("Debt creator should not be invoked for expense intent.")
                return ChatIntentSubmitExecutionResult(success: false, errorMessage: nil)
            },
            createExpense: { submittedIntent, submission in
                #expect(submittedIntent.title == "Lunch")
                #expect(submission.participants == [1, 2])
                return ChatIntentSubmitExecutionResult(success: true, errorMessage: nil)
            }
        )

        #expect(result == .success)
    }

    @Test("group debt path propagates execution error when create call fails")
    func testGroupDebtExecutionFailure() async throws {
        var intent = ChatIntent.empty
        intent.type = .debt
        intent.title = "Loan"
        intent.amount = 100_000
        intent.currency = "UZS"
        intent.isBorrowerCurrentUser = true
        intent.participantIds = [2]

        let result = await ChatIntentSubmitCoordinator.submitGroup(
            intent: intent,
            members: try [member(id: 1, name: "You"), member(id: 2, name: "Ali")],
            currentUserId: 1,
            missingLenderMessage: "missing-lender",
            missingParticipantsMessage: "missing-participants",
            defaultFailureMessage: "default-failure",
            createDebt: { _, _ in
                ChatIntentSubmitExecutionResult(success: false, errorMessage: "debt-create-failed")
            },
            createExpense: { _, _ in
                Issue.record("Expense creator should not be invoked for debt intent.")
                return ChatIntentSubmitExecutionResult(success: false, errorMessage: nil)
            }
        )

        #expect(result == .failure("debt-create-failed"))
    }

    @Test("pair submit maps resolver output and falls back to default failure message")
    func testPairSubmitDefaultFailureFallback() async {
        var intent = ChatIntent.empty
        intent.type = .expense
        intent.title = "Taxi"
        intent.amount = 12_000
        intent.currency = "USD"

        let result = await ChatIntentSubmitCoordinator.submitPair(
            intent: intent,
            defaultFailureMessage: "default-failure",
            createDebt: { _ in
                Issue.record("Debt creator should not be invoked for expense intent.")
                return ChatIntentSubmitExecutionResult(success: false, errorMessage: nil)
            },
            createExpense: { submission in
                #expect(submission.title == "Taxi")
                #expect(submission.splitType == .equal)
                return ChatIntentSubmitExecutionResult(success: false, errorMessage: nil)
            }
        )

        #expect(result == .failure("default-failure"))
    }

    private func member(id: Int, name: String) throws -> GroupMember {
        let payload: [String: Any] = [
            "user_id": id,
            "full_name": name,
            "role": "member",
            "status": "active"
        ]
        let data = try JSONSerialization.data(withJSONObject: payload)
        return try JSONDecoder().decode(GroupMember.self, from: data)
    }
}
