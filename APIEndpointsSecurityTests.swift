import Testing
@testable import Qarz_Qurs

@Suite("APIEndpoints Security Guards")
struct APIEndpointsSecurityTests {
    @Test("Release mode rejects insecure API base URLs")
    func testRejectsInsecureBaseURLInReleaseMode() {
        #expect(APIEndpoints.validatedBaseURL("http://localhost:8000/api", allowInsecureNetworking: false) == nil)
        #expect(APIEndpoints.validatedBaseURL("http://127.0.0.1:8000/api", allowInsecureNetworking: false) == nil)
        #expect(APIEndpoints.validatedBaseURL("https://localhost/api", allowInsecureNetworking: false) == nil)
        #expect(APIEndpoints.validatedBaseURL("https://dev.local/api", allowInsecureNetworking: false) == nil)
    }

    @Test("Release mode accepts HTTPS remote base URL")
    func testAcceptsSecureBaseURLInReleaseMode() {
        #expect(
            APIEndpoints.validatedBaseURL(
                " https://example.com/api/ ",
                allowInsecureNetworking: false
            ) == "https://example.com/api"
        )
    }

    @Test("Debug mode allows localhost HTTP base URL")
    func testAllowsInsecureBaseURLInDebugMode() {
        #expect(
            APIEndpoints.validatedBaseURL(
                "http://localhost:8000/api",
                allowInsecureNetworking: true
            ) == "http://localhost:8000/api"
        )
    }

    @Test("Production host hardening helper catches local hosts")
    func testInsecureHostDetection() {
        #expect(APIEndpoints.isInsecureHostForProduction("localhost"))
        #expect(APIEndpoints.isInsecureHostForProduction("127.0.0.1"))
        #expect(APIEndpoints.isInsecureHostForProduction("dev.local"))
        #expect(!APIEndpoints.isInsecureHostForProduction("qarz-qurs.uz"))
    }
}
