import Foundation

enum ContactPhoneNormalization {
    /// A payload ceiling, not an API contract. `SyncContactsController` validates
    /// only `phones => array` and `phones.* => string|max:20`; there is no server
    /// limit and no pagination. The ceiling that used to sit here (500) was a
    /// client invention that silently cut a normal Uzbek phonebook in half, and it
    /// cannot be worked around by chunking: `SyncContactsAction` deletes every
    /// `ContactLink` whose match is absent from the posted batch, so a second
    /// request would erase the first request's friends. The whole book therefore
    /// goes in one request, and this number exists purely so a pathological
    /// address book cannot build an unbounded body (5000 numbers ≈ 80 KB of JSON).
    /// Anything dropped by it is reported to the user — see `ContactsSyncStatus.partial`.
    static let maximumSyncPhoneCount = 5000

    /// The numbers to post, plus how many unique numbers the ceiling above left
    /// out. The count matters because a truncated sync is otherwise
    /// indistinguishable from a complete one: the confirmation is computed from
    /// the returned list size, so a cut book still reported "up to date".
    struct SyncPhoneBook: Equatable {
        let phones: [String]
        let droppedCount: Int
    }

    static func normalize(_ rawPhone: String) -> String? {
        guard !rawPhone.isEmpty else { return nil }

        var digitsOnly = ""
        for scalar in rawPhone.unicodeScalars where (48...57).contains(scalar.value) {
            digitsOnly.append(Character(String(scalar)))
        }
        guard !digitsOnly.isEmpty else { return nil }

        let withoutInternationalPrefix: String
        if digitsOnly.hasPrefix("00") {
            guard digitsOnly.hasPrefix("00998"), digitsOnly.count == 14 else { return nil }
            withoutInternationalPrefix = String(digitsOnly.dropFirst(2))
        } else {
            withoutInternationalPrefix = digitsOnly
        }

        if withoutInternationalPrefix.hasPrefix("998"), withoutInternationalPrefix.count == 12 {
            return withoutInternationalPrefix
        }

        if withoutInternationalPrefix.count == 9 {
            return "998" + withoutInternationalPrefix
        }

        if withoutInternationalPrefix.count == 10, withoutInternationalPrefix.hasPrefix("0") {
            return "998" + String(withoutInternationalPrefix.dropFirst())
        }

        return nil
    }

    static func formattedForDisplay(_ rawPhone: String) -> String {
        guard let normalized = normalize(rawPhone), normalized.count == 12 else {
            return rawPhone
        }

        let digits = Array(normalized)
        return "+\(String(digits[0...2])) \(String(digits[3...4])) \(String(digits[5...7])) \(String(digits[8...9])) \(String(digits[10...11]))"
    }

    /// Groups a number while it is being typed (+998 90 123 45 67) so an entry
    /// field reads exactly like the contact rows it produces. Digits are only
    /// spaced — never added or dropped — so typing stays predictable.
    static func formattedWhileTyping(_ rawInput: String) -> String {
        var digits = ""
        for scalar in rawInput.unicodeScalars where (48...57).contains(scalar.value) {
            digits.append(Character(String(scalar)))
        }
        guard !digits.isEmpty else { return "" }

        // "998" only reads as the country code once the number is longer than a
        // local 9-digit one; before that it is an operator code (99 8xx xx xx).
        if digits.hasPrefix("998"), digits.count > 9 {
            return "+" + grouped(digits, lengths: [3, 2, 3, 2, 2])
        }
        return grouped(digits, lengths: [2, 3, 2, 2])
    }

    private static func grouped(_ digits: String, lengths: [Int]) -> String {
        var remaining = digits[...]
        var groups: [String] = []

        for length in lengths {
            guard !remaining.isEmpty else { break }
            groups.append(String(remaining.prefix(length)))
            remaining = remaining.dropFirst(length)
        }
        if !remaining.isEmpty {
            groups.append(String(remaining))
        }

        return groups.joined(separator: " ")
    }

    static func uniqueNormalizedPhones<S: Sequence>(from rawPhones: S) -> [String] where S.Element == String {
        syncPhoneBook(from: rawPhones).phones
    }

    static func syncPhoneBook<S: Sequence>(from rawPhones: S) -> SyncPhoneBook where S.Element == String {
        var normalizedPhones: [String] = []
        var droppedCount = 0
        var seen = Set<String>()

        for rawPhone in rawPhones {
            guard let normalized = normalize(rawPhone) else { continue }
            guard seen.insert(normalized).inserted else { continue }

            // Past the ceiling we keep walking rather than breaking, because the
            // user is owed the size of what was left out; only the dedupe set
            // grows, so the extra work is a hash insert per number.
            if normalizedPhones.count < maximumSyncPhoneCount {
                normalizedPhones.append(normalized)
            } else {
                droppedCount += 1
            }
        }

        return SyncPhoneBook(phones: normalizedPhones, droppedCount: droppedCount)
    }
}
