import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("Chat Intent Submission Resolver")
struct ChatIntentSubmissionResolverTests {
    @Test("Text parse to debt submission resolves fallback lender from counterparty")
    func testParseToDebtSubmissionFallbackLender() throws {
        let members = try [
            member(id: 1, name: "Jakhongir"),
            member(id: 2, name: "Ali"),
            member(id: 3, name: "Madina")
        ]

        var intent = try requireSuccess(
            ChatIntentParser.parse(
                "Ali menga 120 ming qarz berdi",
                defaultCounterpartyName: nil,
                members: members,
                currentUserName: "Jakhongir"
            )
        )

        // Simulate user clearing lenders; resolver should restore counterparty fallback.
        intent.participantIds = []

        let result = ChatIntentSubmissionResolver.resolveGroupDebt(
            intent: intent,
            members: members,
            currentUserId: 1
        )

        let submission = try requireSuccess(result)
        #expect(submission.borrowerId == 1)
        #expect(submission.lenderIds == [2])
        #expect(submission.customAmountsByLenderId.isEmpty)
    }

    @Test("Text parse to custom expense submission resolves participants and custom shares")
    func testParseToCustomExpenseSubmission() throws {
        let members = try [
            member(id: 1, name: "Jakhongir"),
            member(id: 2, name: "Ali"),
            member(id: 3, name: "Madina")
        ]

        var intent = try requireSuccess(
            ChatIntentParser.parse(
                "Ali bilan 90 ming xarajat qildim",
                defaultCounterpartyName: nil,
                members: members,
                currentUserName: "Jakhongir"
            )
        )

        intent.debtSplitType = .custom
        intent.participantIds = [2, 3]
        intent.debtCustomAmounts = [
            1: 20_000,
            2: 40_000,
            3: 30_000,
            999: 10_000
        ]

        let result = ChatIntentSubmissionResolver.resolveGroupExpense(
            intent: intent,
            members: members,
            currentUserId: 1
        )

        let submission = try requireSuccess(result)
        #expect(submission.participants == [1, 2, 3])
        #expect(submission.customSharesByUserId[1] == "20000")
        #expect(submission.customSharesByUserId[2] == "40000")
        #expect(submission.customSharesByUserId[3] == "30000")
        #expect(submission.customSharesByUserId[999] == nil)
    }

    @Test("Debt submission fails when borrower cannot be resolved")
    func testDebtSubmissionFailsWhenBorrowerMissing() throws {
        var intent = ChatIntent.empty
        intent.type = .debt
        intent.isBorrowerCurrentUser = true
        intent.participantIds = [2]

        let result = ChatIntentSubmissionResolver.resolveGroupDebt(
            intent: intent,
            members: try [member(id: 2, name: "Ali")],
            currentUserId: nil
        )

        switch result {
        case .failure(let error):
            #expect(error == .missingBorrower)
        case .success:
            Issue.record("Expected missingBorrower failure.")
        }
    }

    @Test("Expense submission fails when only current user is included")
    func testExpenseSubmissionFailsWhenOnlyCurrentUser() throws {
        var intent = ChatIntent.empty
        intent.type = .expense
        intent.participantIds = []

        let result = ChatIntentSubmissionResolver.resolveGroupExpense(
            intent: intent,
            members: try [
                member(id: 1, name: "Jakhongir"),
                member(id: 2, name: "Ali")
            ],
            currentUserId: 1
        )

        switch result {
        case .failure(let error):
            #expect(error == .missingParticipants)
        case .success:
            Issue.record("Expected missingParticipants failure.")
        }
    }

    @Test("Pair resolver maps debt intent into pair debt submission")
    func testPairResolverDebtSubmission() {
        var intent = ChatIntent.empty
        intent.type = .debt
        intent.title = "Loan from Ali"
        intent.amount = 150_000
        intent.debtMode = .repayExact
        intent.rawText = "Ali gave me 150k"
        intent.currency = "USD"

        let submission = ChatIntentSubmissionResolver.resolvePair(intent: intent)

        switch submission {
        case .debt(let debt):
            #expect(debt.title == "Loan from Ali")
            #expect(debt.amount == "150000")
            #expect(debt.mode == .repayExact)
            #expect(debt.note == "Ali gave me 150k")
            #expect(debt.currencyCode == "USD")
        case .expense:
            Issue.record("Expected pair debt submission.")
        }
    }

    @Test("Pair resolver maps expense intent into equal split pair expense submission")
    func testPairResolverExpenseSubmission() {
        var intent = ChatIntent.empty
        intent.type = .expense
        intent.title = "Taxi"
        intent.amount = 42_500
        intent.currency = "UZS"

        let submission = ChatIntentSubmissionResolver.resolvePair(intent: intent)

        switch submission {
        case .expense(let expense):
            #expect(expense.title == "Taxi")
            #expect(expense.amount == "42500")
            #expect(expense.splitType == .equal)
            #expect(expense.participants.isEmpty)
            #expect(expense.currencyCode == "UZS")
        case .debt:
            Issue.record("Expected pair expense submission.")
        }
    }

    private func requireSuccess(
        _ result: Result<ChatIntent, ChatIntentError>
    ) throws -> ChatIntent {
        switch result {
        case .success(let intent):
            return intent
        case .failure(let error):
            throw NSError(
                domain: "ChatIntentSubmissionResolverTests",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Unexpected parse failure: \(error)"]
            )
        }
    }

    private func requireSuccess(
        _ result: Result<GroupDebtSubmission, GroupDebtSubmissionError>
    ) throws -> GroupDebtSubmission {
        switch result {
        case .success(let submission):
            return submission
        case .failure(let error):
            throw NSError(
                domain: "ChatIntentSubmissionResolverTests",
                code: 2,
                userInfo: [NSLocalizedDescriptionKey: "Unexpected debt resolution failure: \(error)"]
            )
        }
    }

    private func requireSuccess(
        _ result: Result<GroupExpenseSubmission, GroupExpenseSubmissionError>
    ) throws -> GroupExpenseSubmission {
        switch result {
        case .success(let submission):
            return submission
        case .failure(let error):
            throw NSError(
                domain: "ChatIntentSubmissionResolverTests",
                code: 3,
                userInfo: [NSLocalizedDescriptionKey: "Unexpected expense resolution failure: \(error)"]
            )
        }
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
