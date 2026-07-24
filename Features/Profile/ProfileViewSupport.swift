import Foundation

struct ProfileAccountPresentation: Equatable {
    let displayName: String
    let phoneText: String
    /// Account metadata worth a pill on the hero. An ordinary active member has
    /// nothing to report, so the hero stays name + phone; only a role or a
    /// status that actually differs earns the badge.
    let metadataText: String?
    let initials: String

    init(user: User?) {
        let trimmedFirstName = user?.firstName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let trimmedFullName = user?.fullName.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let resolvedName = !trimmedFirstName.isEmpty
            ? trimmedFirstName
            : (trimmedFullName.isEmpty ? "user_default_name".localized : trimmedFullName)

        displayName = resolvedName
        phoneText = user?.phone ?? "no_phone".localized
        metadataText = Self.metadataText(role: user?.role, status: user?.status)
        // The hero keeps its brand-inverse tile, but the initials rule itself
        // lives in one place: AppAvatar.
        initials = AppAvatar.initials(from: resolvedName)
    }

    /// The backend role arrives as a raw English string ("MEMBER"), which would
    /// stay English inside Russian or Uzbek copy; map it through the same
    /// localized keys the group role enum already uses.
    private static func localizedRole(_ rawRole: String?) -> String? {
        guard let key = rawRole?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
              !key.isEmpty else {
            return nil
        }

        switch key {
        case "OWNER": return "role_owner".localized
        case "ADMIN": return "role_admin".localized
        case "MEMBER", "USER": return nil
        default: return nil
        }
    }

    private static func metadataText(role: String?, status: UserStatus?) -> String? {
        let roleText = localizedRole(role)
        let statusText = (status == nil || status == .active) ? nil : status?.title

        switch (roleText, statusText) {
        case let (role?, status?): return "\(role) • \(status)"
        case let (role?, nil): return role
        case let (nil, status?): return status
        default: return nil
        }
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
