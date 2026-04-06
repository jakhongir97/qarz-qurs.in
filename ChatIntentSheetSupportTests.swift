import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("Chat Intent Sheet Support")
struct ChatIntentSheetSupportTests {
    @Test("expense defaults select all non-current members")
    func testExpenseDefaultsSelectAllOthers() throws {
        var intent = ChatIntent.empty
        intent.type = .expense

        ChatIntentSheetSupport.ensureDefaultsForCurrentType(
            intent: &intent,
            members: try members([1: "Me", 2: "Ali", 3: "Vali"]),
            currentUserId: 1
        )

        #expect(intent.participantIds == Set([2, 3]))
    }

    @Test("debt defaults choose first counterparty and seed lenders")
    func testDebtDefaultsChooseCounterpartyAndLender() throws {
        var intent = ChatIntent.empty
        intent.type = .debt
        intent.isBorrowerCurrentUser = true

        ChatIntentSheetSupport.ensureDefaultsForCurrentType(
            intent: &intent,
            members: try members([2: "Ali", 3: "Vali"]),
            currentUserId: 1
        )

        #expect(intent.counterpartyId == 2)
        #expect(intent.counterpartyName == "Ali")
        #expect(intent.participantIds == Set([2]))
    }

    @Test("debt defaults use current user as lender when borrower is the counterparty")
    func testDebtDefaultsUseCurrentUserAsLender() throws {
        var intent = ChatIntent.empty
        intent.type = .debt
        intent.isBorrowerCurrentUser = false
        intent.counterpartyId = 2
        intent.counterpartyName = "Ali"

        ChatIntentSheetSupport.ensureDefaultsForCurrentType(
            intent: &intent,
            members: try members([1: "Me", 2: "Ali", 3: "Vali"]),
            currentUserId: 1
        )

        #expect(intent.participantIds == Set([1]))
    }

    @Test("expense custom amounts include current user and distribute remainder")
    func testExpenseCustomAmountsDistributeAcrossParticipants() throws {
        var intent = ChatIntent.empty
        intent.type = .expense
        intent.amount = 100
        intent.debtSplitType = .custom
        intent.participantIds = Set([2, 3])

        ChatIntentSheetSupport.ensureCustomAmounts(
            intent: &intent,
            members: try members([1: "Me", 2: "Ali", 3: "Vali"]),
            currentUserId: 1
        )

        #expect(intent.debtCustomAmounts == [1: 34, 2: 33, 3: 33])
    }

    @Test("debt custom amounts distribute only across selected lenders")
    func testDebtCustomAmountsDistributeAcrossSelectedLenders() throws {
        var intent = ChatIntent.empty
        intent.type = .debt
        intent.amount = 5
        intent.debtSplitType = .custom
        intent.counterpartyId = 4
        intent.counterpartyName = "Nodira"
        intent.participantIds = Set([2, 3])

        ChatIntentSheetSupport.ensureCustomAmounts(
            intent: &intent,
            members: try members([2: "Ali", 3: "Vali", 4: "Nodira"]),
            currentUserId: 1
        )

        #expect(intent.debtCustomAmounts == [2: 3, 3: 2])
    }

    @Test("expense custom submission requires positive shares and exact total")
    func testExpenseCustomSubmissionValidation() throws {
        var intent = ChatIntent.empty
        intent.type = .expense
        intent.amount = 90
        intent.debtSplitType = .custom
        intent.participantIds = Set([2])
        intent.debtCustomAmounts = [1: 40, 2: 40]

        let members = try members([1: "Me", 2: "Ali"])

        #expect(
            ChatIntentSheetSupport.canSubmit(
                intent: intent,
                members: members,
                currentUserId: 1
            ) == false
        )

        intent.debtCustomAmounts = [1: 45, 2: 45]

        #expect(
            ChatIntentSheetSupport.canSubmit(
                intent: intent,
                members: members,
                currentUserId: 1
            ) == true
        )
    }

    @Test("currency selection falls back to supported preferred or first option")
    func testEnsureCurrencySelectionFallsBackSafely() {
        var intent = ChatIntent.empty
        intent.currency = "JPY"

        ChatIntentSheetSupport.ensureCurrencySelection(
            intent: &intent,
            preferredPayCurrencyCode: "USD",
            supportedCurrencyCodesStorage: "uzs,usd"
        )

        #expect(intent.currency == "USD")

        intent.currency = "JPY"

        ChatIntentSheetSupport.ensureCurrencySelection(
            intent: &intent,
            preferredPayCurrencyCode: "EUR",
            supportedCurrencyCodesStorage: "uzs,usd"
        )

        #expect(intent.currency == "USD")
    }

    private func members(_ namesById: [Int: String]) throws -> [GroupMember] {
        try namesById
            .keys
            .sorted()
            .map { userId in
                let payload: [String: Any] = [
                    "user_id": userId,
                    "full_name": namesById[userId] ?? "User \(userId)",
                    "role": "member",
                    "status": "active"
                ]
                let data = try JSONSerialization.data(withJSONObject: payload)
                return try JSONDecoder().decode(GroupMember.self, from: data)
            }
    }
}
