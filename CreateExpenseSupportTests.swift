import Testing
@testable import Qarz_Qurs

@Suite("Create Expense Draft Support")
struct CreateExpenseSupportTests {
    @Test("group expense includes current user in participants and custom split submission")
    func groupExpenseCustomSubmission() throws {
        let draft = CreateGroupExpenseDraft(
            title: " Dinner ",
            amount: "12.50",
            currencyCode: "usd",
            splitType: .custom,
            selectedMemberIds: [8],
            customShareInputs: [
                5: "5.00",
                8: "7.50"
            ]
        )

        #expect(draft.participantIds(currentUserId: 5) == [5, 8])
        #expect(draft.customShareTotalsMatch(currentUserId: 5))
        #expect(draft.isFormValid(currentUserId: 5))

        let submission = try #require(draft.submission(currentUserId: 5))
        #expect(submission.title == "Dinner")
        #expect(submission.amount == MoneyCodec.decimalString(fromMinorUnits: 1_250))
        #expect(submission.participants == [5, 8])
        #expect(submission.customSharesByUserId == [5: "5.00", 8: "7.50"])
        #expect(submission.currencyCode == "USD")
    }

    @Test("group expense toggle clears participant custom share")
    func groupExpenseToggleClearsCustomShare() {
        var draft = CreateGroupExpenseDraft(
            selectedMemberIds: [42],
            customShareInputs: [42: "9"]
        )

        draft.toggleParticipant(42)

        #expect(draft.selectedMemberIds.isEmpty)
        #expect(draft.customShareInputs[42] == nil)
    }

    @Test("pair expense custom split requires both participants and exact total")
    func pairExpenseCustomValidation() throws {
        let draft = CreatePairExpenseDraft(
            title: "Taxi",
            amount: "10",
            currencyCode: "usd",
            splitType: .custom,
            customShareInputs: [
                1: "6",
                2: "4"
            ]
        )

        #expect(draft.customSharesMatchAmount(participantIds: [2, 1]))
        #expect(draft.isFormValid(participantIds: [1, 2]))

        let submission = try #require(draft.submission(participantIds: [1, 2]))
        #expect(submission.participants == [1, 2])
        #expect(submission.customSharesByUserId == [1: "6", 2: "4"])
        #expect(submission.amount == MoneyCodec.decimalString(fromMinorUnits: 1_000))
    }

    @Test("pair expense custom split rejects mismatched total")
    func pairExpenseRejectsMismatch() {
        let draft = CreatePairExpenseDraft(
            title: "Taxi",
            amount: "10",
            splitType: .custom,
            customShareInputs: [
                1: "7",
                2: "2"
            ]
        )

        #expect(!draft.customSharesMatchAmount(participantIds: [1, 2]))
        #expect(!draft.isFormValid(participantIds: [1, 2]))
        #expect(draft.submission(participantIds: [1, 2]) == nil)
    }
}
