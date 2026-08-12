import Foundation

struct ProfileAccountPresentation: Equatable {
    let displayName: String
    let phoneText: String
    /// Whether `phoneText` is a number at all. When the account carries none it is
    /// the localized "No phone" placeholder, which the hero's copy action must not
    /// put on the clipboard.
    let hasPhone: Bool
    /// Account metadata worth a pill on the hero. An ordinary active member has
    /// nothing to report, so the hero stays name + phone; only a role or a
    /// status that actually differs earns the badge.
    let metadataText: String?
    let initials: String

    init(user: User?) {
        // §3: the chosen `display_name` when there is one, else the MyID legal name.
        // Hero label and monogram both read this single string — deriving the initials
        // from a different name than the one printed under them is how a "JT" ended up
        // over "Jasur Tursunov"'s chosen handle.
        let resolvedName = user?.resolvedDisplayName ?? ""
        let displayedName = resolvedName.isEmpty ? "user_default_name".localized : resolvedName

        displayName = displayedName
        // `/me` returns the normalized wire number ("998901234567"), which printed
        // under the hero name as an unbroken 12-digit run while every contact row
        // one screen away showed the same shape grouped. One formatter, one
        // reading. It returns its input unchanged when it cannot normalize, so a
        // number in any other shape is passed through rather than mangled.
        let rawPhone = user?.phone?.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedPhone = (rawPhone?.isEmpty == false) ? rawPhone : nil
        hasPhone = resolvedPhone != nil
        phoneText = resolvedPhone.map(ContactPhoneNormalization.formattedForDisplay) ?? "no_phone".localized
        metadataText = Self.metadataText(role: user?.role, status: user?.status)
        // The hero keeps its brand-inverse tile, but the initials rule itself
        // lives in one place: AppAvatar.
        initials = AppAvatar.initials(from: displayedName)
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
    /// The pre-network list, shared with every other bootstrap site.
    static let defaultCurrencyCodes = AppPreferenceDefaults.supportedCurrencyCodeSeed

    /// Profile used to run its own parse: `Array(Set(...)).sorted()`, i.e. plain
    /// alphabetical. At two codes that read as "USD, UZS" — merely inconsistent
    /// with the forms. At the backend's 76 it opens the payment-currency menu on
    /// AED/AFN/AMD and buries soʻm 71 rows down, disagreeing with every other
    /// currency surface in the app. There is one parser now, and it ranks the home
    /// currency first.
    static func currencyCodes(from storageValue: String) -> [String] {
        CurrencyPreferences.parseSupportedCodes(storageValue)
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
    private static let baseURLString = "https://qarz-qurs.uz"

    /// The two page paths, named because the Cyrillic branch in `pageURL` has to
    /// tell them apart: only one of them actually has a Cyrillic translation.
    static let privacyPath = "privacy"
    static let supportPath = "support"

    /// Computed on every read, never a `static let`: a `let` is resolved once per
    /// process, and the language switcher in Profile is two rows above these
    /// links — a reader who switches to Russian and taps Privacy in the same
    /// visit would still open the English page.
    static var privacyPolicyURL: URL {
        pageURL(path: privacyPath)
    }

    /// The one support destination in the app. Several dead ends already tell the
    /// user to "contact support" — the §2.5 MyID wall most bluntly, since Back is
    /// disabled there and the only remaining instruction is to reach a human — and
    /// until now the product shipped no email, phone number, Telegram handle or
    /// in-app entry to act on it. This is the address declared to App Review
    /// (`AppStore/Submission.md`), so it is the one that has to work.
    static var supportURL: URL {
        pageURL(path: supportPath)
    }

    /// `routes/web.php:15-18` serves both pages as `/{page}/{locale?}`, and both
    /// controllers `abort_unless(in_array($locale, ['en','ru','uz']))` — anything
    /// else is a 404, so the segment is only ever appended for a language the
    /// server actually renders. English is left as the bare path, which is what
    /// the route already defaults to.
    ///
    /// Takes the language explicitly so all three can be asserted without moving
    /// the host's own locale.
    static func pageURL(
        path: String,
        language: LocalizationManager.Language = LocalizationManager.storedLanguage
    ) -> URL {
        let base = "\(baseURLString)/\(path)"
        switch language {
        case .english:
            return URL(string: base)!
        case .russian, .uzbek:
            return URL(string: "\(base)/\(language.rawValue)")!
        case .uzbekCyrillic:
            // Only `/support` is genuinely Cyrillic. Probed 2026-08-13:
            // `/support/uz-Cyrl` answers Cyrillic ("Қўллаб-қувватлаш"), while
            // `/privacy/uz-Cyrl` answers 200 reporting `locale: "uz-Cyrl"` and
            // serves LATIN ("Maxfiylik siyosati"). That is the one place the
            // server folds silently and then misreports the fold, so asking for
            // Cyrillic privacy would render Latin under a Cyrillic promise —
            // ask for `uz` there and the page and its label agree.
            let localeSegment = path == Self.supportPath
                ? LocalizationManager.Language.uzbekCyrillic.rawValue
                : LocalizationManager.Language.uzbek.rawValue
            return URL(string: "\(base)/\(localeSegment)")!
        }
    }

    static func documents(from payload: LegalRequiredPayload) -> [LegalDocument] {
        payload.currentRequiredDocuments ?? payload.requiredDocuments
    }
}
