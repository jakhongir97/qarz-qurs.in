
import Foundation
import SwiftUI

class LocalizationManager: ObservableObject {
    static let shared = LocalizationManager()
    private let defaults: UserDefaults
    private let bundle: Bundle

    @Published var language: Language {
        didSet {
            defaults.set(language.rawValue, forKey: AppPreferenceKey.appLanguage)
            // iOS shows a per-app "Preferred Language" row because we bundle
            // en/ru/uz. Mirroring the in-app choice into AppleLanguages keeps
            // that row honest and makes system-supplied text (permission
            // alerts from InfoPlist.strings) follow the same language from the
            // next launch on.
            // `lprojName`, not `rawValue`: the bundle has no `uz-Cyrl.lproj`, so
            // naming it here would send iOS looking for a catalogue that is not
            // there and drop system-supplied text (the InfoPlist permission
            // alerts) to English. Cyrillic readers keep Uzbek Latin there, which
            // is what the rest of the chrome already shows them.
            defaults.set([language.lprojName], forKey: Self.systemLanguagesKey)
        }
    }

    /// UserDefaults key iOS reads for the per-app language selection.
    private static let systemLanguagesKey = "AppleLanguages"

    /// The selected language, readable off the main actor. `language` is a
    /// `@Published` the UI mutates, so the API transport — which tags every request
    /// with it from whatever task issued the request — must not read it directly.
    /// `language`'s `didSet` persists the same value and `UserDefaults` is thread-safe.
    static var storedLanguage: Language {
        UserDefaults.standard.string(forKey: AppPreferenceKey.appLanguage)
            .flatMap(Language.init(rawValue:))
            ?? deviceDefaultLanguage()
    }

    init(
        defaults: UserDefaults = .standard,
        bundle: Bundle = .main
    ) {
        self.defaults = defaults
        self.bundle = bundle

        if let savedLanguage = defaults.string(forKey: AppPreferenceKey.appLanguage),
           let lang = Language(rawValue: savedLanguage) {
            self.language = lang
        } else {
            self.language = Self.deviceDefaultLanguage()
        }
    }

    static func deviceDefaultLanguage(
        preferredLanguages: [String] = Locale.preferredLanguages
    ) -> Language {
        for identifier in preferredLanguages {
            let resolved = Locale(identifier: identifier).language
            let code = resolved.languageCode?.identifier
                ?? String(identifier.prefix(2)).lowercased()
            // A phone set to Uzbek can be set to either script, and the two are
            // not interchangeable to the person reading them. `languageCode` is
            // `uz` for both, so the script has to be asked for separately —
            // `uz-Cyrl`, `uz_Cyrl` and `uz-Cyrl-UZ` all resolve here.
            if code == Language.uzbek.rawValue,
               resolved.script?.identifier == "Cyrl"
                || identifier.range(of: "cyrl", options: .caseInsensitive) != nil {
                return .uzbekCyrillic
            }
            if let match = Language(rawValue: code) {
                return match
            }
        }
        return .english
    }

    /// Locale matching the in-app language, for date and number formatting.
    var locale: Locale {
        switch language {
        case .english: return Locale(identifier: "en_US")
        case .uzbek: return Locale(identifier: "uz_Latn_UZ")
        case .uzbekCyrillic: return Locale(identifier: "uz_Cyrl_UZ")
        case .russian: return Locale(identifier: "ru_RU")
        }
    }

    enum Language: String, CaseIterable {
        case english = "en"
        case uzbek = "uz"
        case uzbekCyrillic = "uz-Cyrl"
        case russian = "ru"

        var displayName: String {
            switch self {
            case .english: return "English"
            // Standard Uzbek Latin orthography uses the okina (U+02BB), not a
            // typewriter apostrophe.
            case .uzbek: return "Oʻzbekcha"
            case .uzbekCyrillic: return "Ўзбекча"
            case .russian: return "Русский"
            }
        }

        /// Which `.lproj` renders the app chrome.
        ///
        /// There is no `uz-Cyrl.lproj`: the backend's Cyrillic reaches only the
        /// **push bodies** and the **support page** (handoff §0.0.21, §13.6), so
        /// shipping a fourth catalogue would put a Cyrillic shell around terms,
        /// privacy and acceptance documents that come back in Latin — and
        /// `display_locale` would say `uz` while the screen said otherwise.
        /// Cyrillic is a *content* choice here: it travels on `X-Locale` and
        /// changes what the server writes, not what this bundle draws.
        var lprojName: String {
            switch self {
            case .uzbekCyrillic: return Language.uzbek.rawValue
            case .english, .uzbek, .russian: return rawValue
            }
        }
    }

    func localized(_ key: String) -> String {
        localized(key: key, language: language.lprojName)
    }

    private func localized(key: String, language: String) -> String {
        guard let path = bundle.path(forResource: language, ofType: "lproj"),
              let languageBundle = Bundle(path: path) else {
            return englishFallback(forKey: key)
        }

        let localizedValue = NSLocalizedString(
            key,
            tableName: nil,
            bundle: languageBundle,
            value: key,
            comment: ""
        )
        if localizedValue != key {
            return localizedValue
        }

        return englishFallback(forKey: key)
    }

    private func englishFallback(forKey key: String) -> String {
        guard let enPath = bundle.path(forResource: Language.english.rawValue, ofType: "lproj"),
              let enBundle = Bundle(path: enPath) else {
            return key
        }

        return NSLocalizedString(key, tableName: nil, bundle: enBundle, value: key, comment: "")
    }
}

// Extension to help with string localization
extension String {
    var localized: String {
        LocalizationManager.shared.localized(self)
    }
}
