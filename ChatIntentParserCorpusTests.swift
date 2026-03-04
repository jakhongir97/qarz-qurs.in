import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("Chat Intent Parser Regression Corpus")
struct ChatIntentParserCorpusTests {
    @Test("Parses mixed-language, slang, and typo corpus without drift")
    func testMixedLanguageCorpus() throws {
        let fixture = try ChatIntentParserFixtureHarness.loadCorpusFixture()
        let members = try ChatIntentParserFixtureHarness.makeMembers(from: fixture.members)

        for item in fixture.positive {
            let expectedType = try #require(item.expected.intentType)
            let result = ChatIntentParser.parse(
                item.text,
                defaultCounterpartyName: nil,
                members: members,
                currentUserName: fixture.currentUserName
            )

            let intent = try requireSuccess(result, input: item.text)
            #expect(intent.type == expectedType, "type mismatch for: \(item.text)")
            #expect(intent.amount == item.expected.amount, "amount mismatch for: \(item.text)")
            #expect(intent.currency == item.expected.currency, "currency mismatch for: \(item.text)")
            #expect(
                intent.isBorrowerCurrentUser == item.expected.borrowerIsCurrentUser,
                "direction mismatch for: \(item.text)"
            )
            #expect(intent.counterpartyId == item.expected.counterpartyId, "counterparty mismatch for: \(item.text)")
        }
    }

    @Test("Regression failures stay stable for empty and ambiguous inputs")
    func testFailureCorpus() throws {
        let fixture = try ChatIntentParserFixtureHarness.loadCorpusFixture()

        for item in fixture.negative {
            let expectedError = try #require(item.parserError)
            let result = ChatIntentParser.parse(
                item.text,
                defaultCounterpartyName: nil,
                members: nil,
                currentUserName: fixture.currentUserName
            )

            switch result {
            case .failure(let error):
                assert(error: error, equals: expectedError, input: item.text)
            case .success:
                Issue.record("Expected failure for input: \(item.text)")
            }
        }
    }

    private func requireSuccess(
        _ result: Result<ChatIntent, ChatIntentError>,
        input: String
    ) throws -> ChatIntent {
        switch result {
        case .success(let intent):
            return intent
        case .failure(let error):
            throw NSError(
                domain: "ChatIntentParserCorpusTests",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Unexpected failure for '\(input)': \(error)"]
            )
        }
    }

    private func assert(error: ChatIntentError, equals expected: ChatIntentError, input: String) {
        switch (error, expected) {
        case (.empty, .empty), (.missingAmount, .missingAmount), (.unknownType, .unknownType):
            return
        default:
            Issue.record("Unexpected error for input '\(input)': got \(error), expected \(expected)")
        }
    }
}
