
import Foundation

class TokenManager {
    static let shared = TokenManager()
    private let key = "auth_token"
    
    private init() {}
    
    func saveToken(_ token: String) {
        UserDefaults.standard.set(token, forKey: key)
    }
    
    func getToken() -> String? {
        return UserDefaults.standard.string(forKey: key)
    }
    
    func clearToken() {
        UserDefaults.standard.removeObject(forKey: key)
    }
    
    var isLoggedIn: Bool {
        return getToken() != nil
    }
}
