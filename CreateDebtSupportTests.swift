import Testing
@testable import Qarz_Qurs

@Suite("Create Debt Draft Support")
struct CreateDebtSupportTests {
    @Test("group debt equal split computes total and normalized submission")
    func groupDebtEqualSplitSubmission() throws {
        let draft = CreateGroupDebtDraft(
            title: "  Rent  ",
            mode: .repayExact,
            splitType: .equal,
            currencyCode: "usd",
            perMemberAmount: "12.50",
            selectedMemberIds: [9, 3]
        )

        #expect(draft.isFormValid)
        #expect(draft.totalAmountForRequestMinor == 2_500)

        let submission = try #require(draft.submission(borrowerId: 1))
        #expect(submission.title == "Rent")
        #expect(submission.amount == MoneyCodec.decimalString(fromMinorUnits: 2_500))
        #expect(submission.borrowerId == 1)
        #expect(submission.lenderIds == [3, 9])
        #expect(submission.mode == .repayExact)
        #expect(submission.splitType == .equal)
        #expect(submission.customAmountsByLenderId.isEmpty)
        #expect(submission.currencyCode == "USD")
    }

    @Test("group debt custom split filters deselected lenders from payload")
    func groupDebtCustomSplitFiltersPayload() throws {
        let draft = CreateGroupDebtDraft(
            title: "Trip",
            mode: .collectOnly,
            splitType: .custom,
            currencyCode: "uzs",
            selectedMemberIds: [2, 4],
            customAmountInputs: [
                2: "10",
                4: "5.50",
                8: "999"
            ]
        )

        #expect(draft.isFormValid)
        #expect(draft.totalAmountForRequestMinor == 1_550)

        let submission = try #require(draft.submission(borrowerId: 7))
        #expect(submission.lenderIds == [2, 4])
        #expect(submission.customAmountsByLenderId == [2: "10", 4: "5.50"])
        #expect(submission.amount == MoneyCodec.decimalString(fromMinorUnits: 1_550))
    }

    @Test("group debt toggle clears lender custom amount")
    func groupDebtToggleClearsCustomAmount() {
        var draft = CreateGroupDebtDraft(
            splitType: .custom,
            selectedMemberIds: [11],
            customAmountInputs: [11: "25"]
        )

        draft.toggleLender(11)

        #expect(draft.selectedMemberIds.isEmpty)
        #expect(draft.customAmountInputs[11] == nil)
    }

    @Test("pair debt validates amount and normalizes currency")
    func pairDebtSubmission() throws {
        let draft = CreatePairDebtDraft(
            title: " Lunch ",
            amount: "120.50",
            currencyCode: "usd",
            mode: .collectOnly
        )

        #expect(draft.isFormValid)
        #expect(draft.hasUnsavedChanges)

        let submission = try #require(draft.submission())
        #expect(submission.title == "Lunch")
        #expect(submission.amount == MoneyCodec.decimalString(fromMinorUnits: 12_050))
        #expect(submission.mode == .collectOnly)
        #expect(submission.currencyCode == "USD")
    }

    @Test("currency selection falls back to preferred supported code")
    func currencySelectionFallback() {
        let resolved = CurrencySelectionSupport.validatedSelection(
            current: "eur",
            preferredRaw: "usd",
            supportedRaw: "UZS,USD"
        )

        #expect(resolved == "USD")
    }
}
