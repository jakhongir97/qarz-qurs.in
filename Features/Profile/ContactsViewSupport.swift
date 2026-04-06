import Foundation

struct ContactPresentation {
    let displayName: String
    let initials: String

    init(contact: Contact, fallbackName: String = "contact_default_name".localized) {
        let nameParts = [contact.firstName, contact.lastName]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let resolvedName = nameParts.joined(separator: " ")

        displayName = resolvedName.isEmpty ? fallbackName : resolvedName

        let words = displayName.split(whereSeparator: \.isWhitespace)
        if let first = words.first?.first {
            if words.count > 1, let second = words.last?.first {
                initials = "\(first)\(second)".uppercased()
            } else {
                initials = String(first).uppercased()
            }
        } else {
            initials = "?"
        }
    }
}
