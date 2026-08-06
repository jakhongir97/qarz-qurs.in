
import Foundation

enum BalanceType: String, Codable, Hashable, CaseIterable {
    case pay
    case receive
}

struct APIEndpoints {
    private static let productionBaseURL = "https://qarz-qurs.uz/api"

    /// The hard ceiling `/me/balances` enforces on its own `limit`
    /// (`min((int) ($filters['limit'] ?? 100), 200)`). Screens need this value
    /// because it is also the point at which the list silently stops: a response
    /// holding exactly this many rows may or may not be the whole ledger, and the
    /// endpoint offers nothing that says which.
    static let meBalancesMaxLimit = 200

    static var allowsInsecureNetworking: Bool {
#if DEBUG
        true
#else
        false
#endif
    }

    static var allowsLoopbackNetworking: Bool {
#if targetEnvironment(simulator)
        true
#else
        false
#endif
    }

    static var baseURL: String {
        if let configured = Bundle.main.object(forInfoDictionaryKey: "API_BASE_URL") as? String,
           let normalized = validatedBaseURL(
               configured,
               allowInsecureNetworking: allowsInsecureNetworking
           ) {
            return normalized
        }
        return productionBaseURL
    }

    static var isProduction: Bool {
        guard let host = URL(string: baseURL)?.host?.lowercased() else { return false }
        return host == "qarz-qurs.uz"
    }

    static func validatedBaseURL(
        _ value: String,
        allowInsecureNetworking: Bool,
        allowLoopbackNetworking: Bool = allowsLoopbackNetworking
    ) -> String? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let normalized = trimmed.hasSuffix("/") ? String(trimmed.dropLast()) : trimmed

        guard let url = URL(string: normalized),
              let scheme = url.scheme?.lowercased(),
              (scheme == "http" || scheme == "https"),
              let host = url.host?.lowercased() else {
            return nil
        }

        if isLoopbackOnlyHost(host) && !allowLoopbackNetworking {
            return nil
        }

        if !allowInsecureNetworking {
            guard scheme == "https" else { return nil }
            guard !isInsecureHostForProduction(host) else { return nil }
        }

        return normalized
    }

    static func isInsecureHostForProduction(_ rawHost: String) -> Bool {
        let host = rawHost
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        guard !host.isEmpty else { return true }

        if isLoopbackOnlyHost(host) || host.hasSuffix(".local") {
            return true
        }

        return false
    }

    static func isLoopbackOnlyHost(_ rawHost: String) -> Bool {
        let host = rawHost
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        guard !host.isEmpty else { return true }

        if host == "localhost" || host == "::1" || host == "0.0.0.0" {
            return true
        }

        return host.hasPrefix("127.")
    }

    /// Turns an `available_actions[].href` into a path this client can request.
    ///
    /// The server builds those hrefs with the `/api` prefix already on them
    /// (`'/api/cash-handovers/'.$id.'/confirm-receipt'`), while `baseURL` ends in
    /// `/api` — concatenating the two would produce `/api/api/…`. Exactly one
    /// prefix is stripped.
    ///
    /// Anything that is not a plain absolute path on this host is refused rather
    /// than sanitized. An href is data from the network, and the one thing this
    /// function must never do is let that data redirect a *money command* at
    /// another origin, so a scheme, an authority or a `..` segment returns nil
    /// and the caller falls back to a path it constructed itself.
    static func relativeAPIPath(fromServerHref href: String) -> String? {
        let trimmed = href.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              trimmed.hasPrefix("/"),
              !trimmed.hasPrefix("//"),
              !trimmed.contains("://") else {
            return nil
        }

        // Split the query off before inspecting segments, then reattach it.
        let parts = trimmed.split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false)
        let rawPath = String(parts[0])
        let query = parts.count > 1 ? "?" + String(parts[1]) : ""

        let segments = rawPath.split(separator: "/", omittingEmptySubsequences: true)
        guard !segments.isEmpty, !segments.contains("."), !segments.contains("..") else {
            return nil
        }

        var remaining = segments
        if remaining.first == "api" {
            remaining.removeFirst()
        }
        guard !remaining.isEmpty else { return nil }

        return "/" + remaining.joined(separator: "/") + query
    }

    private static func normalizedEndpointPath(_ value: String) -> String? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        var normalized = trimmed
        if !normalized.hasPrefix("/") {
            normalized = "/" + normalized
        }
        if normalized.count > 1, normalized.hasSuffix("/") {
            normalized.removeLast()
        }
        return normalized
    }
    
    enum Path {
        case requestOTP
        case verifyOTP
        case legalRequired(context: String = "auth")
        case legalAcceptances
        case myIDSession
        case myIDComplete(verificationId: String)
        case enums
        case logout
        case me
        /// `/me/balances` is a single-shot list, not a paginated one. Its controller
        /// reads only `limit` (`max(1, min((int) ($filters['limit'] ?? 100), 200))`)
        /// and ignores `page`/`per_page` entirely, so the client used to send two
        /// query parameters that did nothing and quietly received the server's
        /// default of 100 rows. `limit` is therefore the only knob, and omitting it
        /// is never what a caller means — see `queryItems`, which substitutes the
        /// contract maximum rather than letting rows disappear.
        case meBalances(
            type: BalanceType,
            sourceType: ObligationSourceType? = nil,
            sourceId: Int? = nil,
            limit: Int? = nil
        )
        /// Pending cash handovers where the caller is payer or receiver. The
        /// backend caps `per_page` at 100 and returns standard pagination.
        case meCashPaymentRequests(page: Int? = nil, perPage: Int? = nil)
        case updateName
        case deleteAccount
        // GET /users is a *search* route, never a directory dump. Its controller
        // validates `search` as ['required','string','min:3','max:64'] before it
        // touches the query (wepay dev@7d7e9f7
        // app/Http/Controllers/Api/User/UsersListController.php:28-32), so a term-less
        // call is a guaranteed 422 — which is exactly what this case used to send,
        // having had no associated values at all. `search` is deliberately
        // non-optional so the type system, not the server, is what refuses the
        // impossible call.
        case users(search: String, page: Int? = nil, perPage: Int? = nil)
        case contacts
        case syncContacts
        case inviteContact
        case registerDevice
        case unregisterDevice
        case acceptInvite

        // MARK: Moderation (App Store Review 1.2)
        //
        // Build 47 was rejected under guideline 1.2 for shipping none of the five
        // precautions Apple requires of an app carrying user-authored text. These
        // five routes are three of them: flag content, block an author, and see
        // who you have blocked so you can undo it.

        /// The reason picker, the reportable-type list, which reasons demand
        /// free-text details, and the review SLA — all four in one payload, all
        /// four server-owned. Handoff §13.7: populate from this, never hardcode.
        case reportReasons
        case reports
        case blocks
        /// `POST /me/blocks` is idempotent: blocking twice returns 201 and leaves
        /// one row, so the tap needs no local guard against a double press.
        case createBlock
        /// Unblocking someone never blocked is `404 moderation.block_not_found`,
        /// not a silent success — the list is the source of truth for what is
        /// removable.
        case deleteBlock(userId: Int)
        case groups(page: Int? = nil, perPage: Int? = nil)
        case group(id: Int)
        case groupMembers(groupId: Int)
        case addGroupMembers(groupId: Int)
        case leaveGroup(groupId: Int)
        case archiveGroup(groupId: Int)
        case listExpenses(groupId: Int, page: Int? = nil, perPage: Int? = nil)
        case createExpense(groupId: Int)
        case expense(groupId: Int, expenseId: Int)
        case groupExpensePayments(groupId: Int, expenseId: Int)
        case finalizeExpense(groupId: Int, expenseId: Int)
        case expenseParticipantDecision(groupId: Int, expenseId: Int)
        case closeExpense(groupId: Int, expenseId: Int)
        case listDebts(groupId: Int, page: Int? = nil, perPage: Int? = nil)
        case createDebt(groupId: Int)
        case debtDetails(groupId: Int, debtId: Int)
        case finalizeDebt(groupId: Int, debtId: Int)
        case debtParticipantDecision(groupId: Int, debtId: Int)
        case cancelDebt(groupId: Int, debtId: Int)
        case listBundles(groupId: Int, page: Int? = nil, perPage: Int? = nil)
        case createBundle(groupId: Int)
        case bundle(groupId: Int, bundleId: Int)
        case finalizeBundle(groupId: Int, bundleId: Int)
        case bundleItems(groupId: Int, bundleId: Int)
        case bundleObligations(groupId: Int, bundleId: Int)
        // The scoped pay routes require `amount` even for mode=all. Keep the current
        // amount-less flow on the unified cases below; these cases retain full route
        // parity for callers that do have an explicit amount.
        case groupPayPreview(groupId: Int)
        case groupPayExecute(groupId: Int)
        case pairs(page: Int? = nil, perPage: Int? = nil)
        case pair(id: Int)
        case pairWith(userId: Int)
        case pairDue(pairId: Int)
        case pairHistory(pairId: Int, cursor: String? = nil, limit: Int? = nil)
        case listPairExpenses(pairId: Int, page: Int? = nil, perPage: Int? = nil)
        case createPairExpense(pairId: Int)
        case pairExpense(pairId: Int, expenseId: Int)
        case pairExpensePayments(pairId: Int, expenseId: Int)
        case finalizePairExpense(pairId: Int, expenseId: Int)
        case pairExpenseParticipantDecision(pairId: Int, expenseId: Int)
        case closePairExpense(pairId: Int, expenseId: Int)
        case listPairDebts(pairId: Int, page: Int? = nil, perPage: Int? = nil)
        case createPairDebt(pairId: Int)
        case pairDebt(pairId: Int, debtId: Int)
        case finalizePairDebt(pairId: Int, debtId: Int)
        case pairDebtParticipantDecision(pairId: Int, debtId: Int)
        case cancelPairDebt(pairId: Int, debtId: Int)
        case listBorrowRequests(pairId: Int, page: Int? = nil, perPage: Int? = nil)
        case createBorrowRequest(pairId: Int)
        case borrowRequest(pairId: Int, borrowRequestId: Int)

        // MARK: Cash loans
        //
        // Only creation and reading are pair-scoped. Every command lives at the
        // top level and is addressed by the entity it acts on, which for the
        // three handover commands is the `cash_handover` id — NOT the borrow
        // request's (`routes/api.php:334-345`). The previous surface
        // (`.../decision`, `.../disbursements`, `.../cash/*`) was deleted
        // server-side and every one of those paths is now a 404.

        /// Lender pre-contract. The only cash-loan write that takes no
        /// `Idempotency-Key` — it mints a 15-minute review token and nothing durable.
        case cashLoanReview(pairId: Int)
        /// Lender commits the reviewed terms into a real record.
        case cashLoanRecord(pairId: Int)
        /// Lender accepts the borrower's terms and declares the cash handed over,
        /// atomically.
        case loanHandover(borrowRequestId: Int)
        case loanDecline(borrowRequestId: Int)
        case loanCancel(borrowRequestId: Int)
        /// Signed bilateral evidence. Behind the narrower `identity.session` gate,
        /// so a suspended or re-KYC'd participant can still read what they signed.
        case loanAgreements(borrowRequestId: Int)
        /// Borrower confirms receipt. The single event that creates the obligation.
        case cashHandoverConfirmReceipt(cashHandoverId: Int)
        case cashHandoverDispute(cashHandoverId: Int)
        case cashHandoverWithdraw(cashHandoverId: Int)

        /// A path the server itself advertised in `available_actions[].href`.
        /// Preferred over rebuilding a URL: the server already decided which
        /// commands this viewer may issue against this record, and on which id.
        case serverAdvertised(path: String)
        case pairConsolidationPreview(pairId: Int)
        case pairConsolidations(pairId: Int)
        case pairConsolidation(pairId: Int, proposalId: Int)
        case pairConsolidationDecision(pairId: Int, proposalId: Int)
        case pairPayPreview(pairId: Int)
        case pairPayExecute(pairId: Int)
        case unifiedPayPreview
        case unifiedPayExecute
        case confirmCashPaymentRequest(id: Int)
        case cancelCashPaymentRequest(id: Int)
        case disputeCashPaymentRequest(id: Int)

        /// Transitional source-compatibility shim for the call sites that still hand
        /// `/me/balances` a page cursor (`Features/Activity/ActivityViewModel.swift`).
        /// The route has no pages, so `page`/`perPage` are dropped here rather than
        /// put back on the wire: requesting "page 2" returned the identical first page
        /// and only looked harmless because the caller's de-duplicating append found
        /// nothing new. Delete this once those callers ask for `limit` directly.
        static func meBalances(type: BalanceType, page: Int, perPage: Int) -> Path {
            .meBalances(type: type, limit: APIEndpoints.meBalancesMaxLimit)
        }

        var string: String {
            switch self {
            case .requestOTP: return "/auth/request-otp"
            case .verifyOTP: return "/auth/verify-otp"
            case .legalRequired: return "/legal/required"
            case .legalAcceptances: return "/legal/acceptances"
            case .myIDSession: return "/auth/myid/session"
            case .myIDComplete(let verificationId): return "/auth/myid/verifications/\(verificationId)/complete"
            case .enums: return "/enums"
            case .logout: return "/logout"
            case .me: return "/me"
            case .meBalances: return "/me/balances"
            case .meCashPaymentRequests: return "/me/cash-payment-requests"
            case .updateName: return "/me/name"
            case .deleteAccount: return "/me"
            case .users(_, _, _): return "/users"
            case .contacts: return "/contacts"
            case .syncContacts: return "/contacts/sync"
            case .inviteContact: return "/contacts/invite"
            case .registerDevice: return "/me/devices/register"
            case .unregisterDevice: return "/me/devices/unregister"
            case .acceptInvite: return "/invites/accept"
            case .reportReasons: return "/reports/reasons"
            case .reports: return "/reports"
            case .blocks, .createBlock: return "/me/blocks"
            case .deleteBlock(let userId): return "/me/blocks/\(userId)"
            case .groups(_, _): return "/groups"
            case .group(let id): return "/groups/\(id)"
            case .groupMembers(let groupId): return "/groups/\(groupId)/members"
            case .addGroupMembers(let groupId): return "/groups/\(groupId)/members"
            case .leaveGroup(let groupId): return "/groups/\(groupId)/leave"
            case .archiveGroup(let groupId): return "/groups/\(groupId)/archive"
            case .listExpenses(let groupId, _, _): return "/groups/\(groupId)/expenses"
            case .createExpense(let groupId): return "/groups/\(groupId)/expenses"
            case .expense(let groupId, let expenseId): return "/groups/\(groupId)/expenses/\(expenseId)"
            case .groupExpensePayments(let groupId, let expenseId): return "/groups/\(groupId)/expenses/\(expenseId)/payments"
            case .finalizeExpense(let groupId, let expenseId): return "/groups/\(groupId)/expenses/\(expenseId)/finalize"
            case .expenseParticipantDecision(let groupId, let expenseId): return "/groups/\(groupId)/expenses/\(expenseId)/participant-decision"
            case .closeExpense(let groupId, let expenseId): return "/groups/\(groupId)/expenses/\(expenseId)/close"
            case .listDebts(let groupId, _, _): return "/groups/\(groupId)/debts"
            case .createDebt(let groupId): return "/groups/\(groupId)/debts"
            case .debtDetails(let groupId, let debtId): return "/groups/\(groupId)/debts/\(debtId)"
            case .finalizeDebt(let groupId, let debtId): return "/groups/\(groupId)/debts/\(debtId)/finalize"
            case .debtParticipantDecision(let groupId, let debtId): return "/groups/\(groupId)/debts/\(debtId)/participant-decision"
            case .cancelDebt(let groupId, let debtId): return "/groups/\(groupId)/debts/\(debtId)"
            case .listBundles(let groupId, _, _): return "/groups/\(groupId)/expense-bundles"
            case .createBundle(let groupId): return "/groups/\(groupId)/expense-bundles"
            case .bundle(let groupId, let bundleId): return "/groups/\(groupId)/expense-bundles/\(bundleId)"
            case .finalizeBundle(let groupId, let bundleId): return "/groups/\(groupId)/expense-bundles/\(bundleId)/finalize"
            case .bundleItems(let groupId, let bundleId): return "/groups/\(groupId)/expense-bundles/\(bundleId)/items"
            case .bundleObligations(let groupId, let bundleId): return "/groups/\(groupId)/expense-bundles/\(bundleId)/obligations"
            case .groupPayPreview(let groupId): return "/groups/\(groupId)/pay/preview"
            case .groupPayExecute(let groupId): return "/groups/\(groupId)/pay"
            case .pairs(_, _): return "/pairs"
            case .pair(let id): return "/pairs/\(id)"
            case .pairWith(let userId): return "/pairs/with/\(userId)"
            case .pairDue(let pairId): return "/pairs/\(pairId)/due"
            case .pairHistory(let pairId, _, _): return "/pairs/\(pairId)/history"
            case .listPairExpenses(let pairId, _, _): return "/pairs/\(pairId)/expenses"
            case .createPairExpense(let pairId): return "/pairs/\(pairId)/expenses"
            case .pairExpense(let pairId, let expenseId): return "/pairs/\(pairId)/expenses/\(expenseId)"
            case .pairExpensePayments(let pairId, let expenseId): return "/pairs/\(pairId)/expenses/\(expenseId)/payments"
            case .finalizePairExpense(let pairId, let expenseId): return "/pairs/\(pairId)/expenses/\(expenseId)/finalize"
            case .pairExpenseParticipantDecision(let pairId, let expenseId): return "/pairs/\(pairId)/expenses/\(expenseId)/participant-decision"
            case .closePairExpense(let pairId, let expenseId): return "/pairs/\(pairId)/expenses/\(expenseId)/close"
            case .listPairDebts(let pairId, _, _): return "/pairs/\(pairId)/debts"
            case .createPairDebt(let pairId): return "/pairs/\(pairId)/debts"
            case .pairDebt(let pairId, let debtId): return "/pairs/\(pairId)/debts/\(debtId)"
            case .finalizePairDebt(let pairId, let debtId): return "/pairs/\(pairId)/debts/\(debtId)/finalize"
            case .pairDebtParticipantDecision(let pairId, let debtId): return "/pairs/\(pairId)/debts/\(debtId)/participant-decision"
            case .cancelPairDebt(let pairId, let debtId): return "/pairs/\(pairId)/debts/\(debtId)"
            case .listBorrowRequests(let pairId, _, _): return "/pairs/\(pairId)/borrow-requests"
            case .createBorrowRequest(let pairId): return "/pairs/\(pairId)/borrow-requests"
            case .borrowRequest(let pairId, let borrowRequestId): return "/pairs/\(pairId)/borrow-requests/\(borrowRequestId)"
            case .cashLoanReview(let pairId): return "/pairs/\(pairId)/cash-loan-records/review"
            case .cashLoanRecord(let pairId): return "/pairs/\(pairId)/cash-loan-records"
            case .loanHandover(let borrowRequestId): return "/loan-requests/\(borrowRequestId)/handover"
            case .loanDecline(let borrowRequestId): return "/loan-requests/\(borrowRequestId)/decline"
            case .loanCancel(let borrowRequestId): return "/loan-requests/\(borrowRequestId)/cancel"
            case .loanAgreements(let borrowRequestId): return "/loan-requests/\(borrowRequestId)/agreements"
            case .cashHandoverConfirmReceipt(let cashHandoverId): return "/cash-handovers/\(cashHandoverId)/confirm-receipt"
            case .cashHandoverDispute(let cashHandoverId): return "/cash-handovers/\(cashHandoverId)/dispute"
            case .cashHandoverWithdraw(let cashHandoverId): return "/cash-handovers/\(cashHandoverId)/withdraw"
            case .serverAdvertised(let path): return path
            case .pairConsolidationPreview(let pairId): return "/pairs/\(pairId)/obligation-consolidations/preview"
            case .pairConsolidations(let pairId): return "/pairs/\(pairId)/obligation-consolidations"
            case .pairConsolidation(let pairId, let proposalId): return "/pairs/\(pairId)/obligation-consolidations/\(proposalId)"
            case .pairConsolidationDecision(let pairId, let proposalId): return "/pairs/\(pairId)/obligation-consolidations/\(proposalId)/decision"
            case .pairPayPreview(let pairId): return "/pairs/\(pairId)/pay/preview"
            case .pairPayExecute(let pairId): return "/pairs/\(pairId)/pay"
            case .unifiedPayPreview: return "/pay/preview"
            case .unifiedPayExecute: return "/pay"
            case .confirmCashPaymentRequest(let id): return "/cash-payment-requests/\(id)/confirm"
            case .cancelCashPaymentRequest(let id): return "/cash-payment-requests/\(id)/cancel"
            case .disputeCashPaymentRequest(let id): return "/cash-payment-requests/\(id)/dispute"
            }
        }

        private var queryItems: [URLQueryItem] {
            func paginationQueryItems(page: Int?, perPage: Int?) -> [URLQueryItem] {
                var items: [URLQueryItem] = []
                if let page, page > 0 {
                    items.append(URLQueryItem(name: "page", value: "\(page)"))
                }
                if let perPage, perPage > 0 {
                    items.append(URLQueryItem(name: "per_page", value: "\(perPage)"))
                }
                return items
            }

            switch self {
            case .legalRequired(let context):
                let normalized = context.trimmingCharacters(in: .whitespacesAndNewlines)
                return [URLQueryItem(name: "context", value: normalized.isEmpty ? "auth" : normalized)]
            case .meBalances(let type, let sourceType, let sourceId, let limit):
                var items = [URLQueryItem(name: "type", value: type.rawValue)]
                if let sourceType {
                    items.append(URLQueryItem(name: "source_type", value: "\(sourceType.rawValue)"))
                }
                if let sourceId {
                    items.append(URLQueryItem(name: "source_id", value: "\(sourceId)"))
                }
                // A caller that omits `limit` gets the server's default of 100 and no
                // way to learn rows were dropped (the response's `items_count` is the
                // size of that capped page, not a total). Since the route has no second
                // page, the only honest client default is the contract maximum.
                let resolvedLimit = min(max(limit ?? APIEndpoints.meBalancesMaxLimit, 1), APIEndpoints.meBalancesMaxLimit)
                items.append(URLQueryItem(name: "limit", value: "\(resolvedLimit)"))
                return items
            case .meCashPaymentRequests(let page, let perPage):
                return paginationQueryItems(
                    page: page,
                    perPage: perPage.map { min($0, 100) }
                )
            case .users(let search, let page, let perPage):
                // `search` goes on the wire verbatim apart from the trim the
                // controller itself performs (UsersListController.php:34). We do not
                // drop a shorter-than-3 term locally: the server's 422 is a message the
                // caller can show, whereas suppressing the request would look like
                // "no such user" and hide a real typo.
                var items = [
                    URLQueryItem(
                        name: "search",
                        value: search.trimmingCharacters(in: .whitespacesAndNewlines)
                    )
                ]
                if let page, page > 0 {
                    items.append(URLQueryItem(name: "page", value: "\(page)"))
                }
                if let perPage, perPage > 0 {
                    // MAX_PER_PAGE = 50 (UsersListController.php:24) and `per_page` is
                    // validated 'max:50', so an over-optimistic page size must be clamped
                    // here — sending 100 fails the whole search with a 422 rather than
                    // degrading to 50.
                    items.append(URLQueryItem(name: "per_page", value: "\(min(perPage, 50))"))
                }
                return items
            case .groups(let page, let perPage):
                return paginationQueryItems(page: page, perPage: perPage)
            case .listExpenses(_, let page, let perPage):
                return paginationQueryItems(page: page, perPage: perPage)
            case .listDebts(_, let page, let perPage):
                return paginationQueryItems(page: page, perPage: perPage)
            case .listBundles(_, let page, let perPage):
                return paginationQueryItems(page: page, perPage: perPage)
            case .pairs(let page, let perPage):
                return paginationQueryItems(page: page, perPage: perPage)
            case .pairHistory(_, let cursor, let limit):
                var items: [URLQueryItem] = []
                if let cursor,
                   !cursor.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    items.append(URLQueryItem(name: "cursor", value: cursor))
                }
                if let limit, (1...100).contains(limit) {
                    items.append(URLQueryItem(name: "limit", value: "\(limit)"))
                }
                return items
            case .listPairExpenses(_, let page, let perPage):
                return paginationQueryItems(page: page, perPage: perPage)
            case .listPairDebts(_, let page, let perPage):
                return paginationQueryItems(page: page, perPage: perPage)
            case .listBorrowRequests(_, let page, let perPage):
                return paginationQueryItems(page: page, perPage: perPage)
            default:
                return []
            }
        }
        
        var url: URL? {
            guard var components = URLComponents(string: APIEndpoints.baseURL + self.string) else {
                return nil
            }
            if !queryItems.isEmpty {
                components.queryItems = queryItems
            }
            return components.url
        }
    }
}
