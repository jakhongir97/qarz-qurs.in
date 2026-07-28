import Foundation

/// Initials are intentionally absent: every circle renders through `AppAvatar`,
/// which derives them from `displayName` so the rule lives in one place.
struct ContactPresentation {
    let displayName: String

    init(contact: Contact, fallbackName: String = "contact_default_name".localized) {
        let chosenName = contact.displayName?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let nameParts = [contact.firstName, contact.lastName]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let resolvedName = nameParts.joined(separator: " ")

        if !chosenName.isEmpty {
            displayName = chosenName
        } else {
            displayName = resolvedName.isEmpty ? fallbackName : resolvedName
        }
    }
}
