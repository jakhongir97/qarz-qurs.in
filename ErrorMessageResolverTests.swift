import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("Error Message Resolver")
struct ErrorMessageResolverTests {
    @Test("returns APIError localized description when available")
    func testReadableMessageForAPIError() {
        let error = APIError.decodingError
        #expect(
            ErrorMessageResolver.readableMessage(for: error)
            == (error.errorDescription ?? "")
        )
    }

    @Test("falls back to generic localizedDescription for non API errors")
    func testReadableMessageForGenericError() {
        let error = NSError(
            domain: "ErrorMessageResolverTests",
            code: 77,
            userInfo: [NSLocalizedDescriptionKey: "custom-generic-error"]
        )
        #expect(ErrorMessageResolver.readableMessage(for: error) == "custom-generic-error")
    }
}
