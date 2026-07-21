import Foundation

struct ProfileAccountPresentation: Equatable {
    let displayName: String
    let phoneText: String
    let roleText: String
    let statusText: String
    let initials: String

    init(user: User?) {
        let trimmedFirstName = user?.firstName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let trimmedFullName = user?.fullName.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let resolvedName = !trimmedFirstName.isEmpty
            ? trimmedFirstName
            : (trimmedFullName.isEmpty ? "user_default_name".localized : trimmedFullName)

        displayName = resolvedName
        phoneText = user?.phone ?? "no_phone".localized
        roleText = user?.role?.capitalized ?? "role_member".localized
        statusText = user?.status?.title ?? "status_active".localized
        initials = Self.resolveInitials(from: resolvedName)
    }

    private static func resolveInitials(from displayName: String) -> String {
        let words = displayName.split(separator: " ")
        if let first = words.first?.first {
            if words.count > 1, let second = words.last?.first {
                return "\(first)\(second)".uppercased()
            }
            return String(first).uppercased()
        }
        return "?"
    }
}

enum ProfileCurrencySupport {
    static let defaultCurrencyCodes = ["UZS", "USD"]

    static func currencyCodes(from storageValue: String) -> [String] {
        let parsed = storageValue
            .split(separator: ",")
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines).uppercased() }
            .filter { !$0.isEmpty }

        if parsed.isEmpty {
            return defaultCurrencyCodes
        }

        return Array(Set(parsed)).sorted()
    }

    static func validatedPreferredPayCurrencyCode(
        _ preferredPayCurrencyCode: String,
        supportedCodes: [String]
    ) -> String {
        let normalizedPreferred = preferredPayCurrencyCode
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()

        guard normalizedPreferred != "DEFAULT",
              supportedCodes.contains(normalizedPreferred) else {
            return "DEFAULT"
        }

        return normalizedPreferred
    }
}

enum ProfileVersionSupport {
    static func versionString(bundle: Bundle = .main) -> String {
        let shortVersion = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let buildNumber = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""

        if buildNumber.isEmpty {
            return String(format: "app_version_format".localized, shortVersion, "")
                .replacingOccurrences(of: " ()", with: "")
        }

        return String(format: "app_version_format".localized, shortVersion, buildNumber)
    }
}

enum ProfileLegalSupport {
    static let privacyPolicyURL = URL(string: "https://qarz-qurs.uz/privacy")!
}
