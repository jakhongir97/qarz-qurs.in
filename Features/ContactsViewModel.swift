
import Foundation
import SwiftUI

struct Contact: Codable, Identifiable {
    let id: Int
    let firstName: String?
    let lastName: String?
    let phone: String
    
    enum CodingKeys: String, CodingKey {
        case id
        case firstName = "first_name"
        case lastName = "last_name"
        case phone
    }
}

struct ContactListResponse: Codable {
    let data: [Contact]
    let total: Int
}

struct SyncContactsRequest: Codable {
    let phones: [String]
}

struct InviteContactRequest: Codable {
    let phone: String
}

struct InviteResponse: Codable {
    let inviteLink: String
    
    enum CodingKeys: String, CodingKey {
        case inviteLink = "invite_link"
    }
}

@MainActor
class ContactsViewModel: ObservableObject {
    @Published var contacts: [Contact] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var inviteLink: String?
    
    func fetchContacts() async {
        isLoading = true
        errorMessage = nil
        
        do {
            let response: ContactListResponse = try await APIClient.shared.request(.contacts)
            contacts = response.data
            isLoading = false
        } catch {
            errorMessage = "Failed to load contacts"
            isLoading = false
        }
    }
    
    func syncContacts(phones: [String]) async -> Bool {
        isLoading = true
        errorMessage = nil
        
        do {
            let body = SyncContactsRequest(phones: phones)
            try await APIClient.shared.requestVoid(.syncContacts, method: "POST", body: body)
            await fetchContacts()
            isLoading = false
            return true
        } catch {
            errorMessage = "Failed to sync contacts"
            isLoading = false
            return false
        }
    }
    
    func inviteContact(phone: String) async -> Bool {
        isLoading = true
        errorMessage = nil
        
        do {
            let body = InviteContactRequest(phone: phone)
            let response: InviteResponse = try await APIClient.shared.request(.inviteContact, method: "POST", body: body)
            inviteLink = response.inviteLink
            isLoading = false
            return true
        } catch {
            errorMessage = "Failed to send invite"
            isLoading = false
            return false
        }
    }
}
