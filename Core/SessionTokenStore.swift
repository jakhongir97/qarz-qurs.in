import Foundation

protocol SessionTokenStore: AnyObject {
    var isLoggedIn: Bool { get }
    func saveToken(_ token: String)
    func getToken() -> String?
    func clearToken()
}

extension TokenManager: SessionTokenStore {}
