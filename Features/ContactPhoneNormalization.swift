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
