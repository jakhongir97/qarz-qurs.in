
import Foundation
import SwiftUI
import Contacts
import ContactsUI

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

    var formattedPhone: String {
        ContactPhoneNormalization.formattedForDisplay(phone)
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
    @Published var syncStatusMessage: String?
    @Published var inviteLink: String?
    private let apiClient: APIClient
    private let phoneCollector: () async throws -> [String]

    var hasLimitedContactAccess: Bool {
        guard #available(iOS 18.0, *) else { return false }
        return CNContactStore.authorizationStatus(for: .contacts) == .limited
    }

    init(
        apiClient: APIClient = .shared,
        phoneCollector: @escaping () async throws -> [String] = {
            try await ContactSyncService.collectNormalizedPhoneNumbers()
        }
    ) {
        self.apiClient = apiClient
        self.phoneCollector = phoneCollector
    }
    
    func fetchContacts() async {
        isLoading = true
        errorMessage = nil
        
        do {
            let response: ContactListResponse = try await apiClient.request(.contacts)
            contacts = response.data
            isLoading = false
        } catch {
            errorMessage = readableMessage(for: error)
            isLoading = false
        }
    }

    func syncDeviceContacts() async -> Bool {
        guard !isLoading else { return false }

        isLoading = true
        errorMessage = nil
        syncStatusMessage = nil
        let previousCount = contacts.count

        do {
            let phones = try await phoneCollector()
            let body = SyncContactsRequest(phones: phones)
            try await apiClient.requestVoid(.syncContacts, method: "POST", body: body)

            let response: ContactListResponse = try await apiClient.request(.contacts)
            contacts = response.data

            let newContactsCount = max(response.data.count - previousCount, 0)
            let contactWord = newContactsCount == 1 ? "contact_singular".localized : "contact_plural".localized
            if newContactsCount > 0 {
                syncStatusMessage = String(format: "sync_status_found".localized, phones.count, newContactsCount, contactWord)
            } else {
                syncStatusMessage = String(format: "sync_status_no_new".localized, phones.count)
            }

            isLoading = false
            return true
        } catch {
            errorMessage = readableMessage(for: error)
            isLoading = false
            return false
        }
    }
    
    func inviteContact(phone: String) async -> Bool {
        isLoading = true
        errorMessage = nil
        
        do {
            let body = InviteContactRequest(phone: phone)
            let response: InviteResponse = try await apiClient.request(.inviteContact, method: "POST", body: body)
            inviteLink = response.inviteLink
            isLoading = false
            return true
        } catch {
            errorMessage = "error_invite_failed".localized
            isLoading = false
            return false
        }
    }

    private func readableMessage(for error: Error) -> String {
        if let contactError = error as? ContactSyncService.SyncError {
            return contactError.errorDescription ?? "Failed to read contacts."
        }
        if let apiError = error as? APIError, let message = apiError.errorDescription {
            return message
        }
        return error.localizedDescription
    }
}

extension View {
    @ViewBuilder
    func limitedContactAccessPicker(
        isPresented: Binding<Bool>,
        onDismiss: @escaping () -> Void
    ) -> some View {
        if #available(iOS 18.0, *) {
            contactAccessPicker(isPresented: isPresented) { _ in onDismiss() }
        } else {
            self
        }
    }
}

#if DEBUG
extension ContactsViewModel {
    func applyDebugSnapshot(
        contacts: [Contact],
        isLoading: Bool = false,
        errorMessage: String? = nil,
        syncStatusMessage: String? = nil,
        inviteLink: String? = nil
    ) {
        self.contacts = contacts
        self.isLoading = isLoading
        self.errorMessage = errorMessage
        self.syncStatusMessage = syncStatusMessage
        self.inviteLink = inviteLink
    }
}
#endif

private enum ContactSyncService {
    enum SyncError: LocalizedError {
        case accessDenied
        case noPhoneNumbers

        var errorDescription: String? {
            switch self {
            case .accessDenied:
                return "error_contacts_access".localized
            case .noPhoneNumbers:
                return "error_no_phones".localized
            }
        }
    }

    static func collectNormalizedPhoneNumbers() async throws -> [String] {
        let store = CNContactStore()
        let authorization = CNContactStore.authorizationStatus(for: .contacts)

        switch authorization {
        case .authorized:
            break
        case .limited:
            break
        case .notDetermined:
            let granted = try await requestAccess(store: store)
            guard granted else { throw SyncError.accessDenied }
        case .denied, .restricted:
            throw SyncError.accessDenied
        @unknown default:
            throw SyncError.accessDenied
        }

        let keys: [CNKeyDescriptor] = [CNContactPhoneNumbersKey as CNKeyDescriptor]
        let request = CNContactFetchRequest(keysToFetch: keys)
        var rawPhones: [String] = []

        try store.enumerateContacts(with: request) { contact, _ in
            for phone in contact.phoneNumbers {
                rawPhones.append(phone.value.stringValue)
            }
        }

        let normalizedPhones = ContactPhoneNormalization.uniqueNormalizedPhones(from: rawPhones)

        guard !normalizedPhones.isEmpty else {
            throw SyncError.noPhoneNumbers
        }

        return normalizedPhones
    }

    private static func requestAccess(store: CNContactStore) async throws -> Bool {
        try await withCheckedThrowingContinuation { continuation in
            store.requestAccess(for: .contacts) { granted, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                continuation.resume(returning: granted)
            }
        }
    }
}
