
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

/// The outcome of a device-contacts sync, held as data rather than as a
/// finished sentence. The copy is resolved where it is drawn — mirroring
/// `ActivitySectionTitleSupport` — so switching the app language in Profile
/// cannot leave the confirmation standing in the previous language.
enum ContactsSyncStatus: Equatable {
    case found(Int)
    case upToDate

    var message: String {
        switch self {
        case .found(let count):
            // The plural rule lives in Localizable.stringsdict; injecting a
            // separately-pluralized noun cannot agree in Russian.
            return String(format: "contacts_found_count".localized, count)
        case .upToDate:
            return "sync_status_up_to_date".localized
        }
    }
}

@MainActor
class ContactsViewModel: ObservableObject {
    @Published var contacts: [Contact] = []
    @Published var isLoading = false
    /// A device sync is the only fetch the user explicitly asked for, so it is
    /// the only one that may spin in the Sync row; the initial fetch spins in
    /// the inline loading row instead. Two spinners for one operation read as
    /// two operations.
    @Published var isSyncingContacts = false
    @Published var errorMessage: String?
    @Published var syncStatus: ContactsSyncStatus?
    @Published var inviteLink: String?

    /// Resolved on read, not on fetch, so the sentence always speaks the
    /// language the screen is currently drawn in.
    var syncStatusMessage: String? { syncStatus?.message }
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
        isSyncingContacts = true
        errorMessage = nil
        syncStatus = nil
        let previousCount = contacts.count

        do {
            let phones = try await phoneCollector()
            let body = SyncContactsRequest(phones: phones)
            try await apiClient.requestVoid(.syncContacts, method: "POST", body: body)

            let response: ContactListResponse = try await apiClient.request(.contacts)
            contacts = response.data

            // The confirmation states the user's win, not the sync's
            // bookkeeping. It is stored as data; the sentence is built at
            // render time so a mid-session language switch is not stranded.
            let newContactsCount = max(response.data.count - previousCount, 0)
            syncStatus = newContactsCount > 0 ? .found(newContactsCount) : .upToDate

            isLoading = false
            isSyncingContacts = false
            return true
        } catch {
            errorMessage = readableMessage(for: error)
            isLoading = false
            isSyncingContacts = false
            return false
        }
    }

    func inviteContact(phone: String) async -> Bool {
        isLoading = true
        errorMessage = nil

        do {
            // The field groups digits as they are typed; the wire format stays
            // the same canonical 998XXXXXXXXX the sync payload uses.
            let body = InviteContactRequest(phone: ContactPhoneNormalization.normalize(phone) ?? phone)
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
            return contactError.errorDescription ?? "error_contacts_read_failed".localized
        }
        // Everything else is server or transport diction. The resolver is the one
        // place that turns a bare code or an English backend sentence into copy in
        // the app's own language, so this screen must not answer it on its own.
        return ErrorMessageResolver.readableMessage(for: error)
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
        syncStatus: ContactsSyncStatus? = nil,
        inviteLink: String? = nil
    ) {
        self.contacts = contacts
        self.isLoading = isLoading
        self.errorMessage = errorMessage
        self.syncStatus = syncStatus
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
