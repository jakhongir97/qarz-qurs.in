
import Foundation
import SwiftUI
import Contacts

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
    @Published var syncStatusMessage: String?
    @Published var inviteLink: String?
    
    func fetchContacts() async {
        isLoading = true
        errorMessage = nil
        
        do {
            let response: ContactListResponse = try await APIClient.shared.request(.contacts)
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
            let phones = try await ContactSyncService.collectNormalizedPhoneNumbers()
            let body = SyncContactsRequest(phones: phones)
            try await APIClient.shared.requestVoid(.syncContacts, method: "POST", body: body)

            let response: ContactListResponse = try await APIClient.shared.request(.contacts)
            contacts = response.data

            let newContactsCount = max(response.data.count - previousCount, 0)
            let contactWord = newContactsCount == 1 ? "contact" : "contacts"
            if newContactsCount > 0 {
                syncStatusMessage = "Synced \(phones.count) numbers. Found \(newContactsCount) new \(contactWord)."
            } else {
                syncStatusMessage = "Synced \(phones.count) numbers. No new contacts found."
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

private enum ContactSyncService {
    enum SyncError: LocalizedError {
        case accessDenied
        case noPhoneNumbers

        var errorDescription: String? {
            switch self {
            case .accessDenied:
                return "Contacts access is denied. Allow it in iOS Settings to sync contacts."
            case .noPhoneNumbers:
                return "No valid phone numbers were found in your contacts."
            }
        }
    }

    static func collectNormalizedPhoneNumbers() async throws -> [String] {
        let store = CNContactStore()
        let authorization = CNContactStore.authorizationStatus(for: .contacts)

        switch authorization {
        case .authorized:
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

        var normalizedPhones: [String] = []
        var seen = Set<String>()

        try store.enumerateContacts(with: request) { contact, _ in
            for phone in contact.phoneNumbers {
                guard let normalized = normalize(phone.value.stringValue) else { continue }
                if seen.insert(normalized).inserted {
                    normalizedPhones.append(normalized)
                }
            }
        }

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

    private static func normalize(_ rawPhone: String) -> String? {
        guard !rawPhone.isEmpty else { return nil }

        let digitsOnly = rawPhone.filter(\.isNumber)
        guard !digitsOnly.isEmpty else { return nil }

        let withoutInternationalPrefix: String
        if digitsOnly.hasPrefix("00") {
            withoutInternationalPrefix = String(digitsOnly.dropFirst(2))
        } else {
            withoutInternationalPrefix = digitsOnly
        }

        if withoutInternationalPrefix.hasPrefix("998"), withoutInternationalPrefix.count == 12 {
            return withoutInternationalPrefix
        }

        // Uzbekistan local format without country code.
        if withoutInternationalPrefix.count == 9 {
            return "998" + withoutInternationalPrefix
        }

        // Uzbekistan local format with leading zero.
        if withoutInternationalPrefix.count == 10, withoutInternationalPrefix.hasPrefix("0") {
            return "998" + String(withoutInternationalPrefix.dropFirst())
        }

        // Generic international number fallback.
        if (10...15).contains(withoutInternationalPrefix.count) {
            return withoutInternationalPrefix
        }

        return nil
    }
}
