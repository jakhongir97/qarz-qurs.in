import Foundation

enum AppPreferenceKey {
    static let appTheme = "app_theme"
    static let appAppearance = "app_appearance"
    static let preferredPayCurrencyCode = "preferred_pay_currency_code"
    static let supportedCurrencyCodes = "supported_currency_codes"
    static let faceIDEnabled = "pref_face_id"
    static let appLanguage = "app_language"
}

enum AppPreferenceDefaults {
    static let appTheme = AppTheme.classic.rawValue
    static let appAppearance = AppAppearance.system.rawValue
    static let preferredPayCurrencyCodeSeed = "USD"
    static let preferredPayCurrencyCodeFallback = "DEFAULT"
    static let supportedCurrencyCodes = "UZS,USD"
}

enum AppPreferences {
    static func bootstrap(defaults: UserDefaults = .standard) {
        migrateLegacyAppearancePreference(defaults: defaults)

        if defaults.string(forKey: AppPreferenceKey.appTheme) == nil {
            defaults.set(AppPreferenceDefaults.appTheme, forKey: AppPreferenceKey.appTheme)
        }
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

    private static func migrateLegacyAppearancePreference(defaults: UserDefaults) {
        guard let rawTheme = defaults.string(forKey: AppPreferenceKey.appTheme) else { return }
        guard AppTheme(rawValue: rawTheme) == nil else { return }
        guard let legacyAppearance = AppAppearance(rawValue: rawTheme) else { return }

        if defaults.string(forKey: AppPreferenceKey.appAppearance) == nil {
            defaults.set(legacyAppearance.rawValue, forKey: AppPreferenceKey.appAppearance)
        }
        defaults.set(AppPreferenceDefaults.appTheme, forKey: AppPreferenceKey.appTheme)
    }
}
