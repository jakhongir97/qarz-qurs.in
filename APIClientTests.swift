import Foundation
import Testing
@testable import WePay

private final class NotEncodableObject {}

@Suite("APIClient Error Mapping and JSON Body Encoding")
struct APIClientTests {
    @Test("APIError errorDescription matches cases")
    func testAPIErrorDescriptions() {
        #expect(APIError.invalidURL.errorDescription == "invalid_url".localized)
        #expect(APIError.noData.errorDescription == "no_data".localized)
        #expect(APIError.decodingError.errorDescription == "decoding_error".localized)
        #expect(APIError.unauthorized.errorDescription == "session_expired".localized)
        #expect(APIError.serverError("foo").errorDescription == "foo")
    }

    @Test("AnyEncodable recursively encodes nested dictionaries, arrays, and null")
    func testAnyEncodableNestedEncoding() throws {
        let payload: [String: Any] = [
            "title": "Lunch",
            "amount": 12.5,
            "meta": [
                "flags": [true, false],
                "participants": [
                    ["id": 1, "share": 60],
                    ["id": 2, "share": 40]
                ],
                "note": NSNull()
            ]
        ]

        let data = try JSONEncoder().encode(AnyEncodable(payload))
        let root = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let meta = try #require(root["meta"] as? [String: Any])
        let flags = try #require(meta["flags"] as? [Bool])
        let participants = try #require(meta["participants"] as? [[String: Any]])
        let secondParticipant = try #require(participants.dropFirst().first)

        #expect(root["title"] as? String == "Lunch")
        #expect(root["amount"] as? Double == 12.5)
        #expect(flags == [true, false])
        #expect(participants.count == 2)
        #expect(secondParticipant["share"] as? Int == 40)
        #expect(meta["note"] is NSNull)
    }

    @Test("AnyEncodable fails fast for unsupported values")
    func testAnyEncodableUnsupportedValue() {
        let payload: [String: Any] = [
            "unsupported": NotEncodableObject()
        ]

        do {
            _ = try JSONEncoder().encode(AnyEncodable(payload))
            Issue.record("Expected AnyEncodable to throw for unsupported payload values.")
        } catch {}
    }
}
