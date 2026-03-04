import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("Chat Intent Parser - Multilingual and Participant Resolution")
struct ChatIntentParserTests {
    @Test("Parses Uzbek expense text with scaled amount and resolves member counterparty")
    func testParsesUzbekExpenseWithCounterparty() throws {
        let members = try [
            member(id: 1, name: "Jakhongir"),
            member(id: 2, name: "Ali Valiyev"),
            member(id: 3, name: "Madina")
        ]

        let result = ChatIntentParser.parse(
            "Ali bilan 120 ming xarajat qildim",
            defaultCounterpartyName: nil,
            members: members,
            currentUserName: "Jakhongir"
        )

        let intent = try requireSuccess(result)

        #expect(intent.type == .expense)
        #expect(intent.amount == 120_000)
        #expect(intent.currency == "UZS")
        #expect(intent.counterpartyId == 2)
        #expect(intent.counterpartyName == "Ali Valiyev")
        #expect(intent.participantIds == Set([1, 2, 3]))
    }

    @Test("Parses lender direction and USD currency in English debt phrase")
    func testParsesLenderDirectionAndCurrency() {
        let result = ChatIntentParser.parse(
            "I lent Ali 50 USD",
            defaultCounterpartyName: nil,
            members: nil,
            currentUserName: "Jakhongir"
        )

        let intent = try? requireSuccess(result)
        #expect(intent?.type == .debt)
        #expect(intent?.amount == 50)
        #expect(intent?.currency == "USD")
        #expect(intent?.isBorrowerCurrentUser == false)
    }

    @Test("Returns unknown type for amount-only ambiguous text")
    func testUnknownTypeForAmbiguousText() {
        let result = ChatIntentParser.parse(
            "Ali 1000",
            defaultCounterpartyName: nil,
            members: nil,
            currentUserName: "Jakhongir"
        )

        switch result {
        case .failure(let error):
            #expect(error == .unknownType)
        case .success:
            Issue.record("Expected parser to fail with unknownType for ambiguous input.")
        }
    }

    @Test("Returns missing amount when type is clear but amount absent")
    func testMissingAmountWhenKeywordPresent() {
        let result = ChatIntentParser.parse(
            "menga qarz ber",
            defaultCounterpartyName: nil,
            members: nil,
            currentUserName: "Jakhongir"
        )

        switch result {
        case .failure(let error):
            #expect(error == .missingAmount)
        case .success:
            Issue.record("Expected parser to fail with missingAmount.")
        }
    }

    @Test("Skips current user when resolving counterparty from members")
    func testSkipsCurrentUserInCounterpartyDetection() throws {
        let members = try [
            member(id: 1, name: "Jakhongir"),
            member(id: 2, name: "Aziza")
        ]

        let result = ChatIntentParser.parse(
            "Jakhongirga 30 qarz berdim",
            defaultCounterpartyName: "Fallback",
            members: members,
            currentUserName: "Jakhongir"
        )

        let intent = try requireSuccess(result)

        // Parser should not map current user as counterparty and should fall back.
        #expect(intent.counterpartyId == nil)
        #expect(intent.counterpartyName == "Fallback")
    }

    @Test("Parses transliterated debt keyword alias karz")
    func testParsesKarzAlias() throws {
        let members = try [
            member(id: 1, name: "Jakhongir"),
            member(id: 2, name: "Ali Valiyev")
        ]

        let result = ChatIntentParser.parse(
            "Ali menga 50 ming karz berdi",
            defaultCounterpartyName: nil,
            members: members,
            currentUserName: "Jakhongir"
        )

        let intent = try requireSuccess(result)

        #expect(intent.type == .debt)
        #expect(intent.amount == 50_000)
        #expect(intent.isBorrowerCurrentUser)
        #expect(intent.counterpartyId == 2)
    }

    @Test("Parses apostrophe transliteration and word amount bitta mln")
    func testParsesBittaMlnTolov() throws {
        let members = try [
            member(id: 1, name: "Jakhongir"),
            member(id: 2, name: "Aziza")
        ]

        let result = ChatIntentParser.parse(
            "Aziza bilan bitta mln to'lov qildim",
            defaultCounterpartyName: nil,
            members: members,
            currentUserName: "Jakhongir"
        )

        let intent = try requireSuccess(result)

        #expect(intent.type == .expense)
        #expect(intent.amount == 1_000_000)
        #expect(intent.counterpartyId == 2)
    }

    private func requireSuccess(
        _ result: Result<ChatIntent, ChatIntentError>
    ) throws -> ChatIntent {
        switch result {
        case .success(let intent):
            return intent
        case .failure(let error):
            throw NSError(domain: "ChatIntentParserTests", code: 1, userInfo: [NSLocalizedDescriptionKey: "Unexpected failure: \(error)"])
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
