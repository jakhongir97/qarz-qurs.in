
import Foundation
import SwiftUI

class LocalizationManager: ObservableObject {
    static let shared = LocalizationManager()
    private let defaults: UserDefaults
    private let bundle: Bundle

    @Published var language: Language {
        didSet {
            defaults.set(language.rawValue, forKey: AppPreferenceKey.appLanguage)
        }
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
            self.language = .english
        }
    }

    enum Language: String, CaseIterable {
        case english = "en"
        case uzbek = "uz"
        case russian = "ru"

        var displayName: String {
            switch self {
            case .english: return "English"
            case .uzbek: return "O'zbekcha"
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
