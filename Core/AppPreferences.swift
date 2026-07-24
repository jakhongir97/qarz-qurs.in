import Foundation

enum AppPreferenceKey {
    static let appAppearance = "app_appearance"
    static let preferredPayCurrencyCode = "preferred_pay_currency_code"
    static let supportedCurrencyCodes = "supported_currency_codes"
    static let faceIDEnabled = "pref_face_id"
    static let appLanguage = "app_language"
}

enum AppPreferenceDefaults {
    static let appAppearance = AppAppearance.system.rawValue
    /// A new account's first debt or payment must default to the currency the
    /// Home hero already shows. Seeding USD in a soʻm-denominated market invited
    /// wrong-currency entries in real money flows.
    static let preferredPayCurrencyCodeSeed = "UZS"
    static let preferredPayCurrencyCodeFallback = "DEFAULT"
    static let supportedCurrencyCodes = "UZS,USD"
}

enum AppPreferences {
    private static let legacyPendingMyIDAuthSessionKey = "auth.pending_myid_session"

    static func bootstrap(defaults: UserDefaults = .standard) {
        // Pending MyID state contains identity data and SDK credentials. Restart verification after relaunch.
        defaults.removeObject(forKey: legacyPendingMyIDAuthSessionKey)

        if defaults.string(forKey: AppPreferenceKey.appAppearance) == nil {
            defaults.set(AppPreferenceDefaults.appAppearance, forKey: AppPreferenceKey.appAppearance)
        }
        if defaults.string(forKey: AppPreferenceKey.preferredPayCurrencyCode) == nil {
            defaults.set(
                AppPreferenceDefaults.preferredPayCurrencyCodeSeed,
                forKey: AppPreferenceKey.preferredPayCurrencyCode
            )
        }
        if defaults.string(forKey: AppPreferenceKey.supportedCurrencyCodes) == nil {
            defaults.set(
                AppPreferenceDefaults.supportedCurrencyCodes,
                forKey: AppPreferenceKey.supportedCurrencyCodes
            )
        }
    }
}
