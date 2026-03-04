import Foundation
@testable import Qarz_Qurs

enum ChatIntentParserFixtureHarness {
    static func loadCorpusFixture() throws -> ChatIntentParserCorpusFixture {
        let data = try TestFixtureLoader.data(
            named: "chat_intent_parser_corpus",
            subdirectory: "TestsFixtures"
        )
        return try JSONDecoder().decode(ChatIntentParserCorpusFixture.self, from: data)
    }

    static func makeMembers(from fixtures: [ChatIntentParserCorpusFixture.Member]) throws -> [GroupMember] {
        try fixtures.map { fixture in
            let payload: [String: Any] = [
                "user_id": fixture.id,
                "full_name": fixture.name,
                "role": "member",
                "status": "active"
            ]
            let data = try JSONSerialization.data(withJSONObject: payload)
            return try JSONDecoder().decode(GroupMember.self, from: data)
        }
    }
}

private enum TestFixtureLoader {
    static func data(named name: String, ext: String = "json", subdirectory: String? = nil) throws -> Data {
        let bundles = Bundle.allBundles + Bundle.allFrameworks
        for bundle in bundles {
            if let url = bundle.url(forResource: name, withExtension: ext, subdirectory: subdirectory) {
                return try Data(contentsOf: url)
            }
            if let url = bundle.url(forResource: name, withExtension: ext) {
                return try Data(contentsOf: url)
            }
        }

        let fallback = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent(subdirectory ?? "", isDirectory: true)
            .appendingPathComponent("\(name).\(ext)")
        if FileManager.default.fileExists(atPath: fallback.path) {
            return try Data(contentsOf: fallback)
        }

        throw NSError(
            domain: "TestFixtureLoader",
            code: 404,
            userInfo: [NSLocalizedDescriptionKey: "Fixture not found: \(name).\(ext)"]
        )
    }
}

struct ChatIntentParserCorpusFixture: Decodable {
    let currentUserName: String
    let members: [Member]
    let positive: [PositiveCase]
    let negative: [NegativeCase]

    enum CodingKeys: String, CodingKey {
        case currentUserName = "current_user_name"
        case members, positive, negative
    }

    struct Member: Decodable {
        let id: Int
        let name: String
    }

    struct PositiveCase: Decodable {
        let text: String
        let expected: Expected
    }

    struct Expected: Decodable {
        let type: String
        let amount: Int
        let currency: String
        let borrowerIsCurrentUser: Bool
        let counterpartyId: Int?

        enum CodingKeys: String, CodingKey {
            case type, amount, currency
            case borrowerIsCurrentUser = "borrower_is_current_user"
            case counterpartyId = "counterparty_id"
        }

        var intentType: ChatIntentType? {
            switch type.lowercased() {
            case "debt":
                return .debt
            case "expense":
                return .expense
            default:
                return nil
            }
        }
    }

    struct NegativeCase: Decodable {
        let text: String
        let expectedError: String

        enum CodingKeys: String, CodingKey {
            case text
            case expectedError = "expected_error"
        }

        var parserError: ChatIntentError? {
            switch expectedError.lowercased() {
            case "empty":
                return .empty
            case "missing_amount":
                return .missingAmount
            case "unknown_type":
                return .unknownType
            default:
                return nil
            }
        }
    }
}
