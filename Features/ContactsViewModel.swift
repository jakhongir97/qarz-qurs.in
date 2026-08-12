
import Foundation
import SwiftUI
import Contacts

struct Contact: Codable, Identifiable {
    let id: Int
    let firstName: String?
    let lastName: String?
    let displayName: String?
    /// Optional: `users.phone` is `nullable` (wepay `create_users_table:16`) and
    /// `ListContactsController` emits the column verbatim, so a hard decode threw
    /// and cost the whole Friends list one malformed row at a time.
    let phone: String?
    /// Absent means verified; only an explicit `false` gates the row.
    ///
    /// `GET /contacts` does emit this key — handoff §13.1 lists it among the row
    /// fields, and §3 is why it matters: "The counterparty must be verified too…
    /// `GET /contacts` returns `is_verified` per row; badge the unverified ones so
    /// the user does not tap into a dead end." An earlier backend did not send it,
    /// and defaulting the absent key to `false` back then marked every contact
    /// unverified — disabling every Friends row and making a 1:1 money chat
    /// impossible app-wide, while telling the reader their friend had not verified.
    ///
    /// So the default stays `true` rather than becoming `false` now that the key is
    /// real: everyone in this list is already a registered user, the server is free
    /// to refuse the create, and failing open costs one refused tap where failing
    /// closed costs the whole list.
    let isVerified: Bool
    
    enum CodingKeys: String, CodingKey {
        case id
        case firstName = "first_name"
        case lastName = "last_name"
        case displayName = "display_name"
        case phone
        case isVerified = "is_verified"
    }

    init(
        id: Int,
        firstName: String?,
        lastName: String?,
        displayName: String? = nil,
        phone: String?,
        isVerified: Bool = true
    ) {
        self.id = id
        self.firstName = firstName
        self.lastName = lastName
        self.displayName = displayName
        self.phone = phone
        self.isVerified = isVerified
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        firstName = try container.decodeIfPresent(String.self, forKey: .firstName)
        lastName = try container.decodeIfPresent(String.self, forKey: .lastName)
        displayName = try container.decodeIfPresent(String.self, forKey: .displayName)
        phone = try container.decodeIfPresent(String.self, forKey: .phone)
        isVerified = try container.decodeIfPresent(Bool.self, forKey: .isVerified) ?? true
    }

    /// nil rather than a formatted placeholder. A deleted account keeps a
    /// `deleted_<id>_<uuid>` phone (wepay `User::anonymize()`, User.php:157) and
    /// still comes back as a contact, so the formatter would render that string
    /// as if it were the person's number.
    var formattedPhone: String? {
        guard let phone, !phone.hasPrefix("deleted_") else { return nil }
        return ContactPhoneNormalization.formattedForDisplay(phone)
    }
}

struct ContactListResponse: Codable {
    let data: [Contact]
    let total: Int

    enum CodingKeys: String, CodingKey {
        case data, total
    }

    /// A row this build cannot read must cost ONE row, not the screen. The
    /// wrapper's init never throws, which is what keeps the unkeyed container
    /// advancing — decoding `Contact` directly off it leaves `currentIndex` put
    /// on failure and spins forever.
    private struct LossyContact: Decodable {
        let value: Contact?

        init(from decoder: Decoder) throws {
            value = try? Contact(from: decoder)
        }
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let rows = (try container.decodeIfPresent([LossyContact].self, forKey: .data) ?? [])
            .compactMap(\.value)
        data = rows
        total = try container.decodeIfPresent(Int.self, forKey: .total) ?? rows.count
    }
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

/// What `POST /invites/accept` can really answer, kept as distinct states instead
/// of a bare "did it work".
///
/// `.notLinkedYet` exists because the endpoint is still a stub. `AcceptInviteAction`
/// (wepay dev, `app/Domain/Contacts/Actions/AcceptInviteAction.php:14-36`) validates
/// nothing but `strlen(trim($token)) >= 16`, carries the comment block "We do NOT
/// create users / We do NOT mark invites as used / We only acknowledge the invite",
/// and returns `['inviter_id' => null]`. There is nothing on the other side to accept
/// either: `InviteContactAction.php:33-35` throws its generated token away and no
/// `contact_invites` migration exists. The route also sits OUTSIDE `auth:sanctum`
/// (`routes/api.php:114`, while the authenticated group starts at :117), so the server
/// does not even learn who is accepting. A 200 from it therefore proves nothing — and
/// treating it as success is exactly how "Invite accepted successfully." came to be
/// shown for an operation that linked nobody.
enum ContactInviteAcceptance: Equatable {
    /// The server named an inviter, so a real link exists. The context, when the
    /// response carries one, is the chat to open.
    case accepted(ScopeContext?)
    /// A 200 with no `inviter_id`. Nothing was linked, and no retry changes that.
    case notLinkedYet
    /// A refusal, already localized.
    case failed(String)
}

/// The outcome of a device-contacts sync, held as data rather than as a
/// finished sentence. The copy is resolved where it is drawn — mirroring
/// `ActivitySectionTitleSupport` — so switching the app language in Profile
/// cannot leave the confirmation standing in the previous language.
enum ContactsSyncStatus: Equatable {
    case found(Int)
    case upToDate
    /// The phonebook was larger than one payload may carry, so this many unique
    /// numbers were never checked. Saying "your contacts are up to date" over a
    /// truncated sync is the bug this case exists to prevent.
    case partial(Int)
    /// iOS 18+ "Select Contacts…" handed us a hand-picked slice, and this many
    /// numbers were all the app could see. It is never "up to date": everyone
    /// outside the selection is invisible, and `SyncContactsAction` (wepay dev,
    /// `app/Domain/Contacts/Actions/SyncContactsAction.php:29-33`) deletes every
    /// ContactLink missing from the posted batch — so a narrowed selection
    /// silently unlinks friends who were linked by an earlier, wider sync.
    case limitedSelection(Int)

    var message: String {
        switch self {
        case .found(let count):
            // The plural rule lives in Localizable.stringsdict; injecting a
            // separately-pluralized noun cannot agree in Russian.
            return String(
                format: "contacts_found_count".localized,
                locale: LocalizationManager.shared.locale,
                count
            )
        case .upToDate:
            return "sync_status_up_to_date".localized
        case .partial(let droppedCount):
            // The count trails the sentence after a colon precisely so no
            // language has to agree a noun with it — this needs no plural rule
            // of its own in Localizable.stringsdict.
            return String(format: "contacts_sync_partial_count".localized, droppedCount)
        case .limitedSelection(let checkedCount):
            // Same trailing-count shape as `.partial`, for the same reason.
            return String(format: "contacts_sync_limited_count".localized, checkedCount)
        }
    }

    /// Whether the sync covered the whole phonebook. A partial result is not a
    /// success and must not be drawn with the success checkmark.
    var isComplete: Bool {
        switch self {
        case .found, .upToDate:
            return true
        case .partial, .limitedSelection:
            return false
        }
    }
}

enum ContactSyncFailure: LocalizedError, Equatable {
    case accessDenied
    /// `CNAuthorizationStatus.restricted` — the device forbids contacts access
    /// through Screen Time / MDM, and Apple documents that the *user* cannot
    /// change it. Folding this into `.accessDenied` told them to "allow it in
    /// Settings" and handed them an Open Settings button that resolves nothing.
    case accessRestricted
    case noPhoneNumbers
    case limitedAccessHasNoValidPhones

    var errorDescription: String? {
        switch self {
        case .accessDenied:
            return "error_contacts_access".localized
        case .accessRestricted:
            return "error_contacts_restricted".localized
        case .noPhoneNumbers:
            return "error_no_phones".localized
        case .limitedAccessHasNoValidPhones:
            return "error_contacts_limited_no_phones".localized
        }
    }

    var shouldOfferSettings: Bool {
        switch self {
        case .accessDenied, .limitedAccessHasNoValidPhones:
            return true
        // No affordance, because there is no action behind it.
        case .noPhoneNumbers, .accessRestricted:
            return false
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
    /// The typed failure the last invite produced. The sheet needs the machine
    /// `code`, not the sentence: a 409 `contact.user_already_registered` means the
    /// person is already on Qarz-Qurs and can be reached through directory search,
    /// and deciding that by matching the localized prose is exactly the trap the
    /// pay flow was already burned by.
    @Published private(set) var inviteErrorPayload: APIErrorPayload?
    @Published private(set) var shouldOfferContactSettings = false

    /// Resolved on read, not on fetch, so the sentence always speaks the
    /// language the screen is currently drawn in.
    var syncStatusMessage: String? { syncStatus?.message }
    private let apiClient: APIClient
    private let phoneCollector: () async throws -> ContactPhoneNormalization.SyncPhoneBook

    init(
        apiClient: APIClient = .shared,
        phoneCollector: @escaping () async throws -> ContactPhoneNormalization.SyncPhoneBook = {
            try await ContactSyncService.collectNormalizedPhoneNumbers()
        }
    ) {
        self.apiClient = apiClient
        self.phoneCollector = phoneCollector
    }
    
    func fetchContacts() async {
        isLoading = true
        errorMessage = nil
        shouldOfferContactSettings = false
        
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
        shouldOfferContactSettings = false
        let previousCount = contacts.count

        do {
            // One request, whole book. `SyncContactsAction` replaces the link set
            // on every call (it deletes every ContactLink whose match is missing
            // from the posted batch), so splitting the phonebook across several
            // POSTs would leave the user with only the last batch's friends.
            let phoneBook = try await phoneCollector()
            let body = SyncContactsRequest(phones: phoneBook.phones)
            try await apiClient.requestVoid(.syncContacts, method: "POST", body: body)

            let response: ContactListResponse = try await apiClient.request(.contacts)
            contacts = response.data

            // The confirmation states the user's win, not the sync's
            // bookkeeping. It is stored as data; the sentence is built at
            // render time so a mid-session language switch is not stranded.
            let newContactsCount = max(response.data.count - previousCount, 0)
            if phoneBook.droppedCount > 0 {
                // Numbers that were never sent cannot be reported as checked, so
                // this outranks both "found N" and "up to date" — the friends the
                // user is missing are exactly the ones inside the dropped slice.
                syncStatus = .partial(phoneBook.droppedCount)
            } else if ContactSyncService.hasLimitedAccess {
                // A hand-picked slice of the phonebook is not the phonebook, and
                // the server treats the batch as the whole truth (see
                // `.limitedSelection`). Reporting it as a completed sync is what
                // let a 3-of-800 selection read as "your contacts are up to date".
                syncStatus = .limitedSelection(phoneBook.phones.count)
            } else {
                syncStatus = newContactsCount > 0 ? .found(newContactsCount) : .upToDate
            }

            isLoading = false
            isSyncingContacts = false
            return true
        } catch {
            shouldOfferContactSettings = (error as? ContactSyncFailure)?.shouldOfferSettings ?? false
            errorMessage = readableMessage(for: error)
            isLoading = false
            isSyncingContacts = false
            return false
        }
    }

    func inviteContact(phone: String) async -> Bool {
        isLoading = true
        errorMessage = nil
        inviteErrorPayload = nil

        do {
            // The field groups digits as they are typed; the wire format is the
            // same country-code-and-no-plus shape the sync payload uses. Since
            // §0.0.21 that is any E.164 number, not only `998XXXXXXXXX` —
            // invite and sync were widened together, so a foreign contact this
            // book can now sync can also be invited. The `?? phone` keeps the
            // raw value when it does not normalise, so the server's
            // `contact.phone_invalid` says so rather than the button doing
            // nothing.
            let body = InviteContactRequest(phone: ContactPhoneNormalization.normalize(phone) ?? phone)
            let response: InviteResponse = try await apiClient.request(.inviteContact, method: "POST", body: body)
            inviteLink = response.inviteLink
            isLoading = false
            return true
        } catch {
            // The refusals this endpoint really throws are already localized: 409
            // `contact.user_already_registered` and 422 `contact.phone_invalid`, both
            // from `InviteContactAction.php:20-32`. Hardcoding one sentence discarded
            // them and told a person whose friend is ALREADY on Qarz-Qurs to "please
            // try again" — the one thing that can never work. The screen's own line
            // now survives only for codes this build has no copy for.
            errorMessage = ErrorMessageResolver.specificMessage(for: error)
                ?? "error_invite_failed".localized
            inviteErrorPayload = APIErrorPayload.from(error)
            isLoading = false
            return false
        }
    }

    /// Accepts an invite code.
    ///
    /// Deliberately not routed through `AppState`: an honest answer needs the response
    /// body (`inviter_id` — see `ContactInviteAcceptance`) and the typed error payload
    /// (`invites.token_invalid`), and a success-flag-plus-context outcome carries
    /// neither, which is why every 2xx read as "accepted" and every refusal read as
    /// "check the code".
    func acceptInvite(token: String) async -> ContactInviteAcceptance {
        do {
            let body = ["token": token]
            let payload = try await apiClient.requestData(.acceptInvite, method: "POST", body: body)

            // No inviter means no link was made. The server answers 200 either way, so
            // this field is the only thing separating a real acceptance from the stub
            // acknowledging a string.
            guard let inviterId = Self.inviterId(in: payload), inviterId > 0 else {
                return .notLinkedYet
            }

            return .accepted(ScopeContextResolver.resolveContext(from: payload))
        } catch {
            // `invites.token_invalid` (422, `AcceptInviteAction.php:18-24`) is the only
            // code this endpoint throws, and the resolver already localizes it as
            // `error_code_invite_invalid`. The sheet used to overwrite it with its own
            // generic line.
            return .failed(
                ErrorMessageResolver.specificMessage(for: error) ?? "msg_invite_failed".localized
            )
        }
    }

    /// `inviter_id` is the only field in the accept response that claims anything
    /// happened. Read defensively: flat today (`AcceptInviteController` returns
    /// `{status, inviter_id}`), and under a `data` envelope should the endpoint ever be
    /// brought in line with the rest of the API.
    private static func inviterId(in payload: Data) -> Int? {
        guard !payload.isEmpty,
              let root = try? JSONSerialization.jsonObject(with: payload) as? [String: Any] else {
            return nil
        }
        let body = ScopeContextResolver.dictionaryValue(root["data"]) ?? root
        return ScopeContextResolver.intValue(body["inviter_id"])
    }

    private func readableMessage(for error: Error) -> String {
        if let contactError = error as? ContactSyncFailure {
            return contactError.errorDescription ?? "error_contacts_read_failed".localized
        }
        // Everything else is server or transport diction. The resolver is the one
        // place that turns a bare code or an English backend sentence into copy in
        // the app's own language, so this screen must not answer it on its own.
        return ErrorMessageResolver.readableMessage(for: error)
    }

    func clearContactSyncRecovery() {
        errorMessage = nil
        shouldOfferContactSettings = false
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
    /// Whether the last sync could only see the contacts the user hand-picked in
    /// the iOS 18+ limited-access sheet. Read after the fetch, because that is
    /// when the payload the server will act on has been decided.
    static var hasLimitedAccess: Bool {
        guard #available(iOS 18.0, *) else { return false }
        return CNContactStore.authorizationStatus(for: .contacts) == .limited
    }

    static func collectNormalizedPhoneNumbers() async throws -> ContactPhoneNormalization.SyncPhoneBook {
        let store = CNContactStore()
        let authorization = CNContactStore.authorizationStatus(for: .contacts)

        switch authorization {
        case .authorized:
            break
        case .limited:
            break
        case .notDetermined:
            let granted = try await requestAccess(store: store)
            guard granted else { throw ContactSyncFailure.accessDenied }
        case .denied:
            throw ContactSyncFailure.accessDenied
        case .restricted:
            throw ContactSyncFailure.accessRestricted
        @unknown default:
            throw ContactSyncFailure.accessDenied
        }

        let keys: [CNKeyDescriptor] = [CNContactPhoneNumbersKey as CNKeyDescriptor]
        let request = CNContactFetchRequest(keysToFetch: keys)
        var rawPhones: [String] = []

        try store.enumerateContacts(with: request) { contact, _ in
            for phone in contact.phoneNumbers {
                rawPhones.append(phone.value.stringValue)
            }
        }

        let phoneBook = ContactPhoneNormalization.syncPhoneBook(from: rawPhones)

        guard !phoneBook.phones.isEmpty else {
            if #available(iOS 18.0, *),
               CNContactStore.authorizationStatus(for: .contacts) == .limited {
                throw ContactSyncFailure.limitedAccessHasNoValidPhones
            }
            throw ContactSyncFailure.noPhoneNumbers
        }

        return phoneBook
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
