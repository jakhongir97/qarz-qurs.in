import Foundation

protocol SessionTokenStore: AnyObject {
    var isLoggedIn: Bool { get }
    @discardableResult func saveToken(_ token: String) -> Bool
    func getToken() -> String?
    func clearToken()
    @discardableResult func clearToken(ifMatches expectedToken: String?) -> Bool
}

extension TokenManager: SessionTokenStore {}

extension SessionTokenStore {
    @discardableResult
    func clearToken(ifMatches expectedToken: String?) -> Bool {
        guard SessionIdentitySnapshot(token: getToken()).token == SessionIdentitySnapshot(token: expectedToken).token else {
            return false
        }
        clearToken()
        return true
    }

    func captureSessionIdentity() -> SessionIdentitySnapshot {
        SessionIdentitySnapshot(token: getToken())
    }

    func isCurrentSession(_ identity: SessionIdentitySnapshot) -> Bool {
        captureSessionIdentity() == identity
    }
}

struct SessionIdentitySnapshot: Equatable {
    let token: String?

    fileprivate init(token: String?) {
        let normalized = token?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.token = normalized?.isEmpty == false ? normalized : nil
    }

    var isAuthenticated: Bool {
        token != nil
    }
}
