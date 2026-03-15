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

    @Test("Physical-device debug rejects loopback base URL override")
    func testRejectsLoopbackBaseURLOnPhysicalDeviceDebug() {
        #expect(
            APIEndpoints.validatedBaseURL(
                "http://localhost:8000/api",
                allowInsecureNetworking: true,
                allowLoopbackNetworking: false
            ) == nil
        )
    }

    @Test("Production host hardening helper catches local hosts")
    func testInsecureHostDetection() {
        #expect(APIEndpoints.isInsecureHostForProduction("localhost"))
        #expect(APIEndpoints.isInsecureHostForProduction("127.0.0.1"))
        #expect(APIEndpoints.isInsecureHostForProduction("dev.local"))
        #expect(!APIEndpoints.isInsecureHostForProduction("qarz-qurs.uz"))
    }

    @Test("Push device endpoints match latest backend contract")
    func testPushDeviceEndpoints() {
        #expect(APIEndpoints.Path.registerDevice.string == "/me/devices/register")
        #expect(APIEndpoints.Path.unregisterDevice.string == "/me/devices/unregister")
    }

    @Test("Debt cancellation routes use latest delete endpoints")
    func testDebtCancelEndpoints() {
        #expect(APIEndpoints.Path.cancelDebt(groupId: 7, debtId: 11).string == "/groups/7/debts/11")
        #expect(APIEndpoints.Path.cancelPairDebt(pairId: 3, debtId: 5).string == "/pairs/3/debts/5")
    }
}
