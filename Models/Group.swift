
import Foundation

// MARK: - Group

struct AppGroup: Codable, Identifiable, Hashable {
    let id: Int
    let title: String
    let description: String?
    /// Optional (handoff §19.1): a group status this build does not know must
    /// cost the archived badge, not the group row — and must not read as
    /// "active" or "archived". Absent still defaults to `.active`.
    let status: GroupStatus?
    let ownerId: Int
    let currentUserOwesSum: Int?
    let currentUserTakesSum: Int?
    /// The currency `current_user_owes_sum` / `current_user_takes_sum` are stated
    /// in — NOT the currency of any individual obligation.
    ///
    /// `ShowGroupAction.php:31,35` resolves `config('currency.default_code')` as
    /// `$balancesCurrency` and its `sumRemainingForActor` converts every open
    /// obligation into it before adding, so both scalars are FX-converted totals.
    ///
    /// The wire key differs from the pair's: `ShowGroupController.php:22,34-36`
    /// consumes the action's `balances_currency_code` and re-emits it as
    /// `data.current_user_obligations.currency_code`, so on GET /groups/{id} there
    /// is no top-level `balances_currency_code` at all. Both spellings are read —
    /// the top-level one first, for any envelope that forwards the action array
    /// verbatim — and the nested one is what actually resolves today.
    let balancesCurrencyCode: String?
    let currentUserOwesByCurrency: [String: Int]?
    let currentUserTakesByCurrency: [String: Int]?
    let currentUserObligations: GroupCurrentUserObligations?
    let createdAt: String?
    let members: [GroupMember]? // Optional summary
    /// `content_hidden` (handoff §13.8), decoded ahead of the server.
    ///
    /// No group endpoint stamps it today — `ShowGroupController.php:26-47` and
    /// the list action build their payloads without going through
    /// `BlockedContentPresenter::maskPayload` at all, unlike every debt, expense
    /// and bundle action. So a group's `title`/`description` reach the client
    /// verbatim and the mask below is entirely the client's own. The key is read
    /// anyway because rule 13 says render the flag wherever it appears, and this
    /// is the model that would otherwise ignore it when the gap closes.
    let contentHidden: Bool

    enum CodingKeys: String, CodingKey {
        case id, title, description, status, members
        case contentHidden = "content_hidden"
        case ownerId = "owner_id"
        case balancesCurrencyCode = "balances_currency_code"
        case currentUserOwesSum = "current_user_owes_sum"
        case currentUserTakesSum = "current_user_takes_sum"
        case currentUserOwesByCurrency = "current_user_owes_by_currency"
        case currentUserTakesByCurrency = "current_user_takes_by_currency"
        case currentUserObligations = "current_user_obligations"
        case createdAt = "created_at"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        // Lenient (handoff §19.1): unknown costs the field, absent keeps the
        // historical `.active` default, neither kills the group row.
        status = container.decodeLenientEnum(GroupStatus.self, forKey: .status, absentDefault: .active)
        let decodedOwnerId = try container.decodeIfPresent(Int.self, forKey: .ownerId) ?? 0
        ownerId = decodedOwnerId
        contentHidden = (try? container.decode(Bool.self, forKey: .contentHidden)) ?? false
        // A group's name and blurb are typed by whoever created it, so `owner_id`
        // is the author id both are masked against. Membership is deliberately
        // not consulted: blocking one MEMBER must not blank a group the two of
        // you share with eight other people — only blocking the owner reaches
        // either field. The owner is unambiguously the author: `routes/api.php`
        // (origin/dev) exposes create, archive, leave and members and NO group
        // update route at all, so the title one person typed at creation is the
        // title everybody reads forever.
        let author = decodedOwnerId > 0 ? decodedOwnerId : nil
        let rawTitle = try container.decodeIfPresent(String.self, forKey: .title) ?? ""
        // The TITLE is masked to a numbered placeholder, not to the generic
        // "content hidden" one. Three reasons, in order of weight:
        //
        // 1. It is the handle the viewer navigates by, and a block does not
        //    touch the money behind it (`effects.changes_balances: false`,
        //    handoff §13.8). Blanking it leaves the Groups tab, the pay-all
        //    scope dialog and the Activity rows naming N different groups with
        //    one identical string, on the screens the viewer uses to settle.
        // 2. Blanking it here does not even hide the string. `/me/balances`
        //    carries no `group.owner_id`, so `MeBalanceItem.scopeTitle` masks a
        //    GROUP scope with `authorId: nil` — the pay-all confirmation, the
        //    Activity detail line and the CSV export print the real title
        //    whatever this initialiser decides. A redaction with three holes in
        //    it that also breaks navigation is the worst of both.
        // 3. The server does not consider this masked. §13.8's table enumerates
        //    every surface it masks and no group endpoint is on it; §13.8.1's
        //    leak list does not name the group title either. `ShowGroupAction`
        //    and `ListUserGroupsAction` (origin/dev) never touch
        //    `BlockedContentPresenter`.
        //
        // The mask itself stays, because the owner CAN put a slur in front of
        // you unilaterally: `AddGroupMemberAction` creates memberships ACTIVE
        // with no invite and no consent ("MVP: no invites"). The remedy for the
        // title beyond hiding it is Report (`ReportableType.group`) and Leave.
        let titleHidden = !rawTitle.isEmpty
            && (
                BlockedContentMasking.isAuthorBlocked(author)
                    || contentHidden
                    || BlockedContentMasking.isSentinel(rawTitle)
            )
        title = titleHidden ? BlockedContentMasking.blockedGroupTitle(id: id) : rawTitle
        // The DESCRIPTION keeps the generic placeholder: it is prose with no
        // navigational job, it renders only on the group detail screen, and
        // hiding it costs the viewer nothing they need in order to pay.
        description = BlockedContentMasking.maskAuthored(
            try container.decodeIfPresent(String.self, forKey: .description),
            authorId: author,
            serverFlagged: contentHidden
        )
        currentUserObligations = try container.decodeIfPresent(GroupCurrentUserObligations.self, forKey: .currentUserObligations)
        currentUserOwesSum = try container.decodeMinorUnitsIfPresent(forKey: .currentUserOwesSum)
            ?? currentUserObligations?.owes
        currentUserTakesSum = try container.decodeMinorUnitsIfPresent(forKey: .currentUserTakesSum)
            ?? currentUserObligations?.takes
        balancesCurrencyCode = MoneyCodec.normalizedCurrencyCode(
            try container.decodeIfPresent(String.self, forKey: .balancesCurrencyCode)
        ) ?? currentUserObligations?.currencyCode
        let topLevelOwesByCurrency = CurrencyMinorUnitsSupport.decodeIfPresent(
            from: container,
            forKey: .currentUserOwesByCurrency
        )
        let topLevelTakesByCurrency = CurrencyMinorUnitsSupport.decodeIfPresent(
            from: container,
            forKey: .currentUserTakesByCurrency
        )
        currentUserOwesByCurrency = topLevelOwesByCurrency ?? currentUserObligations?.owesByCurrency
        currentUserTakesByCurrency = topLevelTakesByCurrency ?? currentUserObligations?.takesByCurrency
        createdAt = try container.decodeIfPresent(String.self, forKey: .createdAt)
        members = try container.decodeIfPresent([GroupMember].self, forKey: .members)
    }
}

struct GroupCurrentUserObligations: Codable, Hashable {
    let takes: Int?
    let owes: Int?
    let currencyCode: String?
    let takesByCurrency: [String: Int]?
    let owesByCurrency: [String: Int]?

    private enum CodingKeys: String, CodingKey {
        case takes, owes
        case currencyCode = "currency_code"
        case takesByCurrency = "takes_by_currency"
        case owesByCurrency = "owes_by_currency"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        takes = try container.decodeMinorUnitsIfPresent(forKey: .takes)
        owes = try container.decodeMinorUnitsIfPresent(forKey: .owes)
        currencyCode = MoneyCodec.normalizedCurrencyCode(
            try container.decodeIfPresent(String.self, forKey: .currencyCode)
        )
        takesByCurrency = CurrencyMinorUnitsSupport.decodeIfPresent(
            from: container,
            forKey: .takesByCurrency
        )
        owesByCurrency = CurrencyMinorUnitsSupport.decodeIfPresent(
            from: container,
            forKey: .owesByCurrency
        )
    }
}

/// `GET /groups` answers through `PaginatorResponse::format`
/// (wepay dev, app/Domain/Shared/Support/PaginatorResponse.php:29-40), which puts
/// `current_page` / `total` / `has_more_pages` INSIDE a `pagination` object — they
/// are never top-level keys. Reading them at the top level decoded `nil` on every
/// page, so `has_more_pages` was never consulted at all and the pager fell back to
/// guessing from the page size: a group list whose final page happened to be full
/// kept asking for pages that do not exist, and a `total` the server did send was
/// thrown away.
///
/// `FlexibleListPayload` already knows both shapes (nested `pagination` first, the
/// flattened legacy keys second), so it is reused here rather than re-spelled.
struct GroupListResponse: Decodable {
    let data: [AppGroup]
    let pagination: APIPagination?

    /// Kept as the reading the call sites already ask for; both now resolve out of
    /// the nested object instead of off the envelope's top level.
    var currentPage: Int? { pagination?.currentPage }
    var total: Int? { pagination?.total }

    init(from decoder: Decoder) throws {
        let payload = try FlexibleListPayload<AppGroup>(from: decoder)
        data = payload.items
        pagination = payload.pagination
    }
}

struct GroupResponse: Codable {
    let data: AppGroup
}

// MARK: - Group Member

struct GroupMember: Codable, Identifiable, Hashable {
    let userId: Int
    let fullName: String?
    let firstName: String?
    let lastName: String?
    let role: GroupRole
    /// Optional (handoff §19.1): a member status this build does not know must
    /// cost the status caption — and must never read as "active", which is what
    /// admits a member to expense/debt participant pickers. Absent still
    /// defaults to `.active`.
    let status: MemberStatus?
    let joinedAt: String?
    
    // Since API returns flat structure for member lists mostly
    // We might need to map user info if included, but per spec "members" list returns:
    // { user_id, role, status, joined_at }
    
    var id: Int { userId } // Identifiable conformation
    
    enum CodingKeys: String, CodingKey {
        case role, status
        case userId = "user_id"
        case fullName = "full_name"
        case firstName = "first_name"
        case lastName = "last_name"
        case joinedAt = "joined_at"
        case user
    }

    enum UserKeys: String, CodingKey {
        case id
        case fullName = "full_name"
        case firstName = "first_name"
        case lastName = "last_name"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let userContainer = try? container.nestedContainer(keyedBy: UserKeys.self, forKey: .user)

        let directUserId = Self.decodeIntIfPresent(from: container, forKey: .userId)
        let nestedUserId = userContainer.flatMap { Self.decodeIntIfPresent(from: $0, forKey: .id) }
        userId = directUserId ?? nestedUserId ?? 0

        let directFullName = try container.decodeIfPresent(String.self, forKey: .fullName)
        let nestedFullName = try userContainer?.decodeIfPresent(String.self, forKey: .fullName)

        let directFirstName = try container.decodeIfPresent(String.self, forKey: .firstName)
        let directLastName = try container.decodeIfPresent(String.self, forKey: .lastName)
        let nestedFirstName = try userContainer?.decodeIfPresent(String.self, forKey: .firstName)
        let nestedLastName = try userContainer?.decodeIfPresent(String.self, forKey: .lastName)

        // A member's name is masked against that member's own id (handoff §13.8);
        // no group endpoint masks it server-side — `ShowGroupController.php:41-47`
        // emits `$m->user?->full_name` raw — so the local blocked-id set is the
        // whole defence for the member list, the avatar initials, the group chat
        // bubbles and the lender picker.
        //
        // The two NAME PARTS have to go with it. `resolvedFullName` recomposes
        // from `firstName`/`lastName` and prefers the composition whenever it has
        // more words than `fullName` (`composeFullName`, `preferredWordCount`) —
        // so masking `full_name` alone would produce a one-word placeholder that
        // loses to a two-word real name and hands the blocked person's name
        // straight back to the screen.
        let hidden = BlockedContentMasking.isAuthorBlocked(userId > 0 ? userId : nil)
            || BlockedContentMasking.isSentinel(directFullName ?? nestedFullName)

        let cleanedFirstName = Self.cleanNamePart(directFirstName) ?? Self.cleanNamePart(nestedFirstName)
        let cleanedLastName = Self.cleanNamePart(directLastName) ?? Self.cleanNamePart(nestedLastName)
        firstName = hidden ? nil : cleanedFirstName
        lastName = hidden ? nil : cleanedLastName
        fullName = BlockedContentMasking.maskName(
            Self.composeFullName(
                preferredFullName: directFullName ?? nestedFullName,
                firstName: cleanedFirstName,
                lastName: cleanedLastName
            ),
            isAuthorBlocked: hidden
        )

        // `role` keeps its `.member` floor: least privilege is the neutral
        // answer for a role this build does not know. `status` may not take the
        // same shortcut — an unknown status rendered as "active" would admit
        // the member to money flows the server may be excluding them from — so
        // unknown answers nil and only an ABSENT key keeps the old `.active`.
        role = (try? container.decode(GroupRole.self, forKey: .role)) ?? .member
        status = container.decodeLenientEnum(MemberStatus.self, forKey: .status, absentDefault: .active)
        joinedAt = try container.decodeIfPresent(String.self, forKey: .joinedAt)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(userId, forKey: .userId)
        try container.encodeIfPresent(fullName, forKey: .fullName)
        try container.encodeIfPresent(firstName, forKey: .firstName)
        try container.encodeIfPresent(lastName, forKey: .lastName)
        try container.encode(role, forKey: .role)
        // Never invent a status the wire did not state.
        try container.encodeIfPresent(status, forKey: .status)
        try container.encodeIfPresent(joinedAt, forKey: .joinedAt)
    }

    var resolvedFullName: String? {
        Self.composeFullName(
            preferredFullName: fullName,
            firstName: firstName,
            lastName: lastName
        )
    }

    private static func cleanNamePart(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private static func composeFullName(
        preferredFullName: String?,
        firstName: String?,
        lastName: String?
    ) -> String? {
        let preferred = cleanNamePart(preferredFullName)
        let parts = [firstName, lastName].compactMap { cleanNamePart($0) }
        let combined = parts.isEmpty ? nil : parts.joined(separator: " ")

        if let preferred, let combined {
            // Some payloads provide a one-word full_name (often surname only)
            // while first_name/last_name are both available.
            if preferredWordCount(preferred) < preferredWordCount(combined) {
                return combined
            }
            return preferred
        }

        return preferred ?? combined
    }

    private static func preferredWordCount(_ value: String) -> Int {
        value.split(whereSeparator: \.isWhitespace).count
    }

    private static func decodeIntIfPresent<K: CodingKey>(
        from container: KeyedDecodingContainer<K>,
        forKey key: K
    ) -> Int? {
        if let value = try? container.decodeIfPresent(Int.self, forKey: key) {
            return value
        }
        if let stringValue = try? container.decodeIfPresent(String.self, forKey: key) {
            return Int(stringValue.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        if let doubleValue = try? container.decodeIfPresent(Double.self, forKey: key) {
            return Int(doubleValue)
        }
        return nil
    }
}

struct GroupMemberListResponse: Codable {
    let data: [GroupMember]
}

/// `POST /groups/{group}/members` answers **200** even when it added nobody: the
/// per-row refusals live in `data.failed[]` (wepay dev,
/// app/Domain/Groups/Actions/AddGroupMemberAction.php:78-95 — `group.user_not_found`
/// and `group.member_already_exists` are *reported* there, never thrown), while
/// `data.added[]` lists only the memberships that were really created. A caller that
/// reads the HTTP status alone therefore reports total success for a batch the
/// server rejected row by row.
struct AddedMembersResponse: Decodable {
    let data: AddedMembersData
}

struct AddedMembersData: Decodable {
    let added: [GroupMember]
    let failed: [FailedMember]

    private enum CodingKeys: String, CodingKey {
        case added, failed
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        // Either arm is omitted when it is empty on some deployments; a missing
        // key must read as "nothing in this arm", not as a decode failure that
        // would turn a perfectly good 200 into "something went wrong".
        added = (try? container.decodeIfPresent([GroupMember].self, forKey: .added)).flatMap { $0 } ?? []
        failed = (try? container.decodeIfPresent([FailedMember].self, forKey: .failed)).flatMap { $0 } ?? []
    }
}

/// One refused row of an add-members batch. `code` is the machine key — contract §1
/// localizes off it and never off `message`, which is the server's English prose.
struct FailedMember: Codable, Hashable, Identifiable {
    let userId: Int
    let message: String
    let code: String

    var id: Int { userId }

    enum CodingKeys: String, CodingKey {
        case userId = "user_id"
        case message, code
    }
}
