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

    /// E.164 allows 15 digits including the country code, and the shortest
    /// national numbering plans in service reach 8 with it. Anything outside
    /// that is not a phone number — a house extension, an account reference, a
    /// contact card storing a fax code — and posting it would only spend one of
    /// the sync slots.
    private static let minimumE164Digits = 8
    private static let maximumE164Digits = 15

    /// The digits to send for one address-book entry, country code included and
    /// no `+` — the shape `POST /contacts/sync` and `POST /contacts/invite`
    /// normalise to anyway.
    ///
    /// **Any valid E.164 number is accepted, not only Uzbek ones.** This used to
    /// return nil for everything that was not +998, which is the exact bug the
    /// backend fixed in handoff §0.0.21: sync "silently dropped every non-+998
    /// number. Not rejected — dropped." Because the client dropped them too, the
    /// server-side fix changed nothing on screen. The instruction there is
    /// literal — "Send what the picker gives you, in any format; the server
    /// normalises" — so the only job left here is to strip the punctuation, keep
    /// the two Uzbek conveniences below, and refuse what cannot be a number.
    ///
    /// This is NOT the auth normalizer. Sign-in stays +998-only (§0.0.21: Eskiz
    /// is a UZ gateway and the OTP has to actually arrive), and that rule lives
    /// in `AuthViewModel` — nothing here is reachable from it.
    static func normalize(_ rawPhone: String) -> String? {
        guard !rawPhone.isEmpty else { return nil }

        // A leading `+` or `00` says the country code is already written out, so
        // the local shorthands below must not fire: `00123456789` is somebody
        // else's country, not a 9-digit Uzbek subscriber number.
        let trimmed = rawPhone.trimmingCharacters(in: .whitespacesAndNewlines)
        var digitsOnly = ""
        for scalar in rawPhone.unicodeScalars where (48...57).contains(scalar.value) {
            digitsOnly.append(Character(String(scalar)))
        }
        guard !digitsOnly.isEmpty else { return nil }

        var carriesCountryCode = trimmed.hasPrefix("+")
        if digitsOnly.hasPrefix("00") {
            carriesCountryCode = true
            digitsOnly = String(digitsOnly.dropFirst(2))
        }

        if !carriesCountryCode {
            // The two shapes an Uzbek phonebook actually stores: a bare
            // subscriber number, and the same with the domestic trunk `0`.
            if digitsOnly.count == 9 {
                return "998" + digitsOnly
            }
            if digitsOnly.count == 10, digitsOnly.hasPrefix("0") {
                return "998" + String(digitsOnly.dropFirst())
            }
        }

        guard (minimumE164Digits...maximumE164Digits).contains(digitsOnly.count) else { return nil }
        return digitsOnly
    }

    /// Only ever handed an account phone, which is +998 by construction because
    /// auth is +998-only — so the grouping below is the Uzbek one and a number
    /// from anywhere else falls through to its raw form rather than being
    /// regrouped into a shape its own country would not recognise.
    static func formattedForDisplay(_ rawPhone: String) -> String {
        guard let normalized = normalize(rawPhone),
              normalized.count == 12,
              normalized.hasPrefix("998") else {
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
