import Foundation

enum AppPreferenceKey {
    static let appTheme = "app_theme"
    static let preferredPayCurrencyCode = "preferred_pay_currency_code"
    static let supportedCurrencyCodes = "supported_currency_codes"
    static let faceIDEnabled = "pref_face_id"
    static let appLanguage = "app_language"
}

enum AppPreferenceDefaults {
    static let appTheme = AppTheme.system.rawValue
    static let preferredPayCurrencyCodeSeed = "USD"
    static let preferredPayCurrencyCodeFallback = "DEFAULT"
    static let supportedCurrencyCodes = "UZS,USD"
}

enum AppPreferences {
    static func bootstrap(defaults: UserDefaults = .standard) {
        if defaults.string(forKey: AppPreferenceKey.appTheme) == nil {
            defaults.set(AppPreferenceDefaults.appTheme, forKey: AppPreferenceKey.appTheme)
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
