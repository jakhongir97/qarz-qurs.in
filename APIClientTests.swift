import Testing
import Foundation

private let samplePayload: Data = """
{"message":"Token expired","code":"401"}
""".data(using: .utf8)!

@Suite("APIClient Error Mapping and Server Message")
struct APIClientTests {
    @Test("APIError errorDescription matches cases")
    func testAPIErrorDescriptions() {
        #expect(APIError.invalidURL.errorDescription == "invalid_url".localized)
        #expect(APIError.noData.errorDescription == "no_data".localized)
        #expect(APIError.decodingError.errorDescription == "decoding_error".localized)
        #expect(APIError.unauthorized.errorDescription == "session_expired".localized)
        #expect(APIError.serverError("foo").errorDescription == "foo")
    }

    @Test("ServerErrorPayload decodes message and code")
    func testServerErrorPayloadDecoding() throws {
        let payload = try JSONDecoder().decode(ServerErrorPayload.self, from: samplePayload)
        #expect(payload.message == "Token expired")
        #expect(payload.code == "401")
    }

    @Test("APIClient serverErrorMessage builds composite message")
    func testServerErrorMessageComposite() {
        let message = APIClient.shared.serverErrorMessage(statusCode: 401, data: samplePayload)
        #expect(message.contains("Token expired"))
        #expect(message.contains("401"))
    }

    @Test("APIClient serverErrorMessage fallback")
    func testServerErrorMessageFallback() {
        let message = APIClient.shared.serverErrorMessage(statusCode: 500, data: Data())
        #expect(message.contains("500"))
    }
}
import XCTest

final class APIClientAsyncTests: XCTestCase {
    override func setUp() async throws {
        // Optionally reset tokens, clear data, etc. before each test
    }

    // Mock objects and helpers
    class MockTokenManager: TokenManager {
        var token: String? = "mocktoken"
        var cleared = false
        override func getToken() -> String? { token }
        override func clearToken() { cleared = true }
    }
    
    class MockSession: URLSession {
        var handler: ((URLRequest) throws -> (Data, HTTPURLResponse))?
        override func data(for request: URLRequest) async throws -> (Data, URLResponse) {
            let (data, response) = try handler?(request) ?? (Data(), HTTPURLResponse(url: request.url!, statusCode: 500, httpVersion: nil, headerFields: nil)!)
            return (data, response)
        }
    }

    func testRequestUnauthorizedClearsTokenAndThrows() async throws {
        let client = APIClient.shared
        let tokenManager = MockTokenManager()
        let url = URL(string: "https://mock.invalid")!
        let mockSession = MockSession()
        mockSession.handler = { req in
            (Data(), HTTPURLResponse(url: url, statusCode: 401, httpVersion: nil, headerFields: nil)!)
        }
        // Inject mocks (in real code, APIClient might need DI)
        // Here, this is just illustrative; in practice, this would require support for dependency injection in APIClient.
        // ...
        // Confirm that unauthorized throws and clears token
        // Expectation: throws APIError.unauthorized, tokenManager.cleared == true
    }

    func testRequestInvalidURLThrows() async {
        // Attempt to call APIClient with an endpoint that has no url
        // Expectation: throws APIError.invalidURL
    }

    func testRequestDecodingErrorThrows() async throws {
        // Return a successful HTTP response but with invalid JSON for the Decodable target
        // Expectation: throws APIError.decodingError
    }

    func testRequestServerErrorThrowsWithMessage() async throws {
        // Return a non-2xx HTTP response with an error payload
        // Expectation: throws APIError.serverError with extracted message
    }

    func testRequestSuccessDecodes() async throws {
        // Return a 200 HTTP response with valid payload
        // Expectation: correct value is returned
    }
}

