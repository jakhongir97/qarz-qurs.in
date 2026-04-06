import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("Contact Phone Normalization Behavior")
struct ContactPhoneNormalizationTests {
    @Test("normalizes Uzbekistan numbers across common local formats")
    func testNormalizesUzbekistanPhoneFormats() {
        #expect(ContactPhoneNormalization.normalize("+998 (90) 123-45-67") == "998901234567")
        #expect(ContactPhoneNormalization.normalize("90 123 45 67") == "998901234567")
        #expect(ContactPhoneNormalization.normalize("0901234567") == "998901234567")
        #expect(ContactPhoneNormalization.normalize("00998901234567") == "998901234567")
    }

    @Test("accepts generic international numbers after stripping punctuation")
    func testAcceptsGenericInternationalPhoneNumbers() {
        #expect(ContactPhoneNormalization.normalize("+44 20 7946 0958") == "442079460958")
        #expect(ContactPhoneNormalization.normalize("+1 (415) 555-2671") == "14155552671")
    }

    @Test("rejects empty or structurally invalid phone values")
    func testRejectsInvalidPhoneNumbers() {
        #expect(ContactPhoneNormalization.normalize("") == nil)
        #expect(ContactPhoneNormalization.normalize("abc") == nil)
        #expect(ContactPhoneNormalization.normalize("12345678") == nil)
        #expect(ContactPhoneNormalization.normalize("1234567890123456") == nil)
    }

    @Test("deduplicates by normalized value and keeps first-seen order")
    func testUniqueNormalizedPhonesDeduplicatesAndPreservesOrder() {
        let result = ContactPhoneNormalization.uniqueNormalizedPhones(
            from: [
                "+998 (90) 123-45-67",
                "90 123 45 67",
                "00998991234567",
                "+44 20 7946 0958",
                "0991234567",
                "+44 20 7946 0958",
                "abc"
            ]
        )

        #expect(result == [
            "998901234567",
            "998991234567",
            "442079460958"
        ])
    }
}
