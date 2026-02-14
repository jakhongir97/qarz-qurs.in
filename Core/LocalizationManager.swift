
import Foundation
import SwiftUI

class LocalizationManager: ObservableObject {
    static let shared = LocalizationManager()
    
    @Published var language: Language {
        didSet {
            UserDefaults.standard.set(language.rawValue, forKey: "app_language")
        }
    }
    
    init() {
        if let savedLanguage = UserDefaults.standard.string(forKey: "app_language"),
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
            // Fallback to Base or English if specific language bundle is not found
            if let path = Bundle.main.path(forResource: "Base", ofType: "lproj"),
               let bundle = Bundle(path: path) {
                return NSLocalizedString(self, tableName: nil, bundle: bundle, value: "", comment: "")
            }
             // Last resort fallback
            return self
        }
        
        return NSLocalizedString(self, tableName: nil, bundle: bundle, value: "", comment: "")
    }
}
