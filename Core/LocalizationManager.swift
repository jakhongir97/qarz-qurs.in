
import Foundation
import SwiftUI

class LocalizationManager: ObservableObject {
    static let shared = LocalizationManager()
    
    @Published var language: Language {
        didSet {
            UserDefaults.standard.set(language.rawValue, forKey: AppPreferenceKey.appLanguage)
        }
    }
    
    init() {
        if let savedLanguage = UserDefaults.standard.string(forKey: AppPreferenceKey.appLanguage),
           let lang = Language(rawValue: savedLanguage) {
            self.language = lang
        } else {
            // Default to English
            self.language = .english
        }
    }
    
    enum Language: String, CaseIterable {
        case english = "en"
        case uzbek = "uz"
        
        var displayName: String {
            switch self {
            case .english: return "English"
            case .uzbek: return "O'zbekcha"
            }
        }
    }
}

// Extension to help with string localization
extension String {
    var localized: String {
        let language = LocalizationManager.shared.language.rawValue

        guard let path = Bundle.main.path(forResource: language, ofType: "lproj"),
              let bundle = Bundle(path: path) else {
            return englishFallback(forKey: self)
        }

        let localizedValue = NSLocalizedString(self, tableName: nil, bundle: bundle, value: self, comment: "")
        if localizedValue != self {
            return localizedValue
        }

        return englishFallback(forKey: self)
    }

    private func englishFallback(forKey key: String) -> String {
        guard let enPath = Bundle.main.path(forResource: "en", ofType: "lproj"),
              let enBundle = Bundle(path: enPath) else {
            return key
        }

        let englishValue = NSLocalizedString(key, tableName: nil, bundle: enBundle, value: key, comment: "")
        return englishValue
    }
}
