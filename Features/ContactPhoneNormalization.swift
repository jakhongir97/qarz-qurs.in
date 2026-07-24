import Foundation

enum ContactPhoneNormalization {
    static let maximumSyncPhoneCount = 500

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
        var normalizedPhones: [String] = []
        var seen = Set<String>()

        for rawPhone in rawPhones {
            guard let normalized = normalize(rawPhone) else { continue }
            if seen.insert(normalized).inserted {
                normalizedPhones.append(normalized)
                // ponytail: The API accepts one 500-number snapshot; raise both limits together if needed.
                if normalizedPhones.count == maximumSyncPhoneCount { break }
            }
        }

        return normalizedPhones
    }
}
