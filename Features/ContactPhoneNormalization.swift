import Foundation

enum ContactPhoneNormalization {
    static func normalize(_ rawPhone: String) -> String? {
        guard !rawPhone.isEmpty else { return nil }

        let digitsOnly = rawPhone.filter(\.isNumber)
        guard !digitsOnly.isEmpty else { return nil }

        let withoutInternationalPrefix: String
        if digitsOnly.hasPrefix("00") {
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

        if (10...15).contains(withoutInternationalPrefix.count) {
            return withoutInternationalPrefix
        }

        return nil
    }

    static func uniqueNormalizedPhones<S: Sequence>(from rawPhones: S) -> [String] where S.Element == String {
        var normalizedPhones: [String] = []
        var seen = Set<String>()

        for rawPhone in rawPhones {
            guard let normalized = normalize(rawPhone) else { continue }
            if seen.insert(normalized).inserted {
                normalizedPhones.append(normalized)
            }
        }

        return normalizedPhones
    }
}
