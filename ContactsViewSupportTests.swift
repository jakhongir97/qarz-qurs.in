import Testing
@testable import Qarz_Qurs

@Suite("Contacts View Support")
struct ContactsViewSupportTests {
    @Test("contact presentation combines first and last name into initials")
    func testContactPresentationFullName() {
        let contact = Contact(id: 1, firstName: "Ali", lastName: "Valiyev", phone: "+998901234567")
        let presentation = ContactPresentation(contact: contact, fallbackName: "Contact")

        #expect(presentation.displayName == "Ali Valiyev")
        #expect(presentation.initials == "AV")
    }

    @Test("contact presentation uses the available single name")
    func testContactPresentationSingleName() {
        let contact = Contact(id: 2, firstName: nil, lastName: "Karimova", phone: "+998901234568")
        let presentation = ContactPresentation(contact: contact, fallbackName: "Contact")

        #expect(presentation.displayName == "Karimova")
        #expect(presentation.initials == "K")
    }

    @Test("contact presentation falls back when names are missing")
    func testContactPresentationFallbackName() {
        let contact = Contact(id: 3, firstName: nil, lastName: nil, phone: "+998901234569")
        let presentation = ContactPresentation(contact: contact, fallbackName: "Contact")

        #expect(presentation.displayName == "Contact")
        #expect(presentation.initials == "C")
    }
}
