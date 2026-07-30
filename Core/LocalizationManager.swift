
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
            defaults.set([language.rawValue], forKey: Self.systemLanguagesKey)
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
            let code = Locale(identifier: identifier).language.languageCode?.identifier
                ?? String(identifier.prefix(2)).lowercased()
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
        case .russian: return Locale(identifier: "ru_RU")
        }
    }

    enum Language: String, CaseIterable {
        case english = "en"
        case uzbek = "uz"
        case russian = "ru"

        var displayName: String {
            switch self {
            case .english: return "English"
            // Standard Uzbek Latin orthography uses the okina (U+02BB), not a
            // typewriter apostrophe.
            case .uzbek: return "Oʻzbekcha"
            case .russian: return "Русский"
            }
        }
    }

    func localized(_ key: String) -> String {
        localized(key: key, language: language.rawValue)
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
