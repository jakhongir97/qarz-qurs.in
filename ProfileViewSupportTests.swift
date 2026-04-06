import Testing
@testable import Qarz_Qurs

@Suite("Profile View Support")
struct ProfileViewSupportTests {
    @Test("account presentation prefers trimmed first name and derives initials")
    func testAccountPresentationPrefersFirstName() {
        let user = User(
            id: 1,
            phone: "+998901234567",
            firstName: "  Ali  ",
            lastName: "Valiyev",
            role: "admin",
            status: .active
        )

        let presentation = ProfileAccountPresentation(user: user)

        #expect(presentation.displayName == "Ali")
        #expect(presentation.phoneText == "+998901234567")
        #expect(presentation.roleText == "Admin")
        #expect(presentation.statusText == UserStatus.active.title)
        #expect(presentation.initials == "A")
    }

    @Test("account presentation falls back to full name and two-letter initials")
    func testAccountPresentationFallsBackToFullName() {
        let user = User(
            id: 2,
            phone: nil,
            firstName: " ",
            lastName: "Karimov",
            role: nil,
            status: nil
        )

        let presentation = ProfileAccountPresentation(user: user)

        #expect(presentation.displayName == "Karimov")
        #expect(presentation.initials == "K")
    }

    @Test("currency codes are trimmed deduplicated uppercased and sorted")
    func testCurrencyCodesNormalizeAndSort() {
        let codes = ProfileCurrencySupport.currencyCodes(from: " usd, uzs,USD, eur ,, ")

        #expect(codes == ["EUR", "USD", "UZS"])
    }

    @Test("currency code parsing falls back to defaults when storage is empty")
    func testCurrencyCodesFallbackToDefaults() {
        let codes = ProfileCurrencySupport.currencyCodes(from: " , , ")

        #expect(codes == ProfileCurrencySupport.defaultCurrencyCodes)
    }

    @Test("preferred pay currency resets to default when unsupported")
    func testValidatedPreferredPayCurrencyCode() {
        #expect(
            ProfileCurrencySupport.validatedPreferredPayCurrencyCode(
                "usd",
                supportedCodes: ["USD", "UZS"]
            ) == "USD"
        )
        #expect(
            ProfileCurrencySupport.validatedPreferredPayCurrencyCode(
                "eur",
                supportedCodes: ["USD", "UZS"]
            ) == "DEFAULT"
        )
        #expect(
            ProfileCurrencySupport.validatedPreferredPayCurrencyCode(
                "DEFAULT",
                supportedCodes: ["USD", "UZS"]
            ) == "DEFAULT"
        )
    }
}
