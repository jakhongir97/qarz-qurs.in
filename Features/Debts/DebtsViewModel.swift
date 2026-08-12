import CryptoKit
import Foundation
import Swift

@MainActor
class DebtsViewModel: ObservableObject {
    @Published var debts: [Debt] = []
    @Published var selectedDebt: Debt?
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    /// The typed failure behind `errorMessage`, always set from the SAME error the
    /// sentence came from. Contract §1 keys the recovery affordance off the HTTP
    /// status: a 404 on a debt the counterparty just deleted must not offer a
    /// Retry that can only 404 again, and a 429 must count its own window down.
    /// Every assignment to `errorMessage` pairs with one here — a locally-produced
    /// sentence (a validation refusal, a wrong-scope guard) has no status, so it
    /// clears the payload and keeps the plain Retry.
    @Published private(set) var errorPayload: APIErrorPayload?
    /// Wire field names the server's content filter refused on the last write.
    ///
    /// The refusal has no top-level `code`: it is only ever
    /// `errors.<field>[0] == "moderation.objectionable_content"` (handoff §0.3
    /// S5), so the flat banner can say nothing more useful than "check the
    /// details" and the form has to be handed the field map to put the sentence
    /// under the control that earned it. Settable, like `errorMessage`, because
    /// the composer clears it the moment the draft changes.
    @Published var objectionableFields: Set<String> = []
    @Published private var draftAmountFallbackByDebtId: [Int: Int] = [:]

    let scope: ScopeContext
    private let apiClient: APIClient
    /// The same persisted key-per-intent store the cash-loan commands, the
    /// notebook and the receipts use. §0.0.18 made `Idempotency-Key` optional on
    /// the four create routes with exactly the ledger's rules, so this is the
    /// same mechanism, not a second one.
    private let idempotencyStore: CashLoanIdempotencyStore
    private let pageSize = 40
    private let maxPages = 20

    /// Names the create the user is *making*, as opposed to the HTTP attempt
    /// that carries it. Minted on the first attempt and released only once the
    /// create has definitively resolved, so every retry of one debt replays a
    /// single write while a deliberately identical second debt — the same
    /// person, the same amount, twice, which is a real thing — becomes its own
    /// intent and is recorded twice.
    ///
    /// The window this closes is not theoretical: §0.0.2 creates with
    /// `finalize: true`, so a create that landed just before the socket died is
    /// already a signed obligation, and the composer leaves Create live.
    private var pendingCreateToken: String?

    init(
        scope: ScopeContext,
        apiClient: APIClient = .shared,
        idempotencyStore: CashLoanIdempotencyStore = .shared
    ) {
        self.scope = scope
        self.apiClient = apiClient
        self.idempotencyStore = idempotencyStore
    }

    /// Drops the current failure once a screen has taken ownership of it — the
    /// action alert consumes the sentence, so leaving it here would also draw the
    /// in-place refresh banner for the same failure.
    func clearError() {
        errorMessage = nil
        errorPayload = nil
        objectionableFields = []
    }

    func fetchDebts() async {
        isLoading = true
        errorMessage = nil
        errorPayload = nil
        do {
            let fetchedDebts = try await fetchAllDebts()
            self.debts = fetchedDebts
            let debtIds = Set(fetchedDebts.map(\.id))
            draftAmountFallbackByDebtId = draftAmountFallbackByDebtId.filter { debtIds.contains($0.key) }
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            errorPayload = APIErrorPayload.from(error)
        }
    }

    private func fetchAllDebts() async throws -> [Debt] {
        try await PaginationSupport.collectAllPages(pageSize: pageSize, maxPages: maxPages) { page, perPage in
            let response: DebtListResponse = try await apiClient.request(
                listEndpoint(page: page, perPage: perPage)
            )
            return PaginationSupport.Page(
                items: response.data,
                pagination: response.pagination
            )
        }
    }

    func fetchDebtDetails(debtId: Int) async {
        isLoading = true
        // Cleared on entry, as `fetchDebts` already does: without it a refresh
        // that succeeds still leaves the previous failure standing, and the
        // sentence a later screen reads can be minutes old and about a different
        // request entirely.
        errorMessage = nil
        errorPayload = nil
        do {
            let response: APIResponse<Debt> = try await apiClient.request(detailEndpoint(debtId: debtId))
            self.selectedDebt = response.data
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            errorPayload = APIErrorPayload.from(error)
        }
    }

    /// `mode` and `splitType` are deliberately NOT defaulted. They used to default
    /// to REPAY_EXACT/CUSTOM — the exact opposite of the shipped form defaults
    /// (`CreateGroupDebtDraft.mode`/`.splitType`, CreateDebtSupport.swift:10-11) —
    /// so a call site that omitted them silently recorded the reversing mode. Both
    /// live call sites already state the values; the type system now requires it.
    ///
    /// - Parameter formToken: identifies the composer instance the debt was
    ///   typed into, the way `LedgerEntryFormView.formToken` does, so two
    ///   deliberately identical debts typed in two sheets are two intents. When
    ///   the composer does not supply one this view model's own token stands in,
    ///   which covers every retry — the sheet stays up until the create resolves
    ///   — but not a sheet dismissed mid-failure and re-typed from scratch.
    func createDebt(
        title: String,
        amount: String,
        creditorId: Int,
        lenderIds: [Int],
        mode: DebtMode,
        splitType: SplitType,
        customAmountsByLenderId: [Int: String] = [:],
        note: String? = nil,
        currencyCode: String = "UZS",
        period: String? = nil,
        dueDate: String? = nil,
        /// §0.0.21, max 2. Inside the HASHED content, so they can only be named
        /// at create: a debt with witnesses hashes differently from the same
        /// debt without, and nothing after the signature can add them.
        witnesses: [DebtWitness] = [],
        formToken: String? = nil
    ) async -> Bool {
        // Cleared before the local guards, not just before the request: a local
        // refusal ("this scope has no group") must not leave the previous
        // server verdict painting a field it says nothing about.
        objectionableFields = []

        guard case .group(let groupId) = scope else {
            errorMessage = "group_debt_only_in_groups".localized
            errorPayload = nil
            return false
        }

        let input: DebtGroupCreateInput
        switch DebtCreationSupport.validateGroupInput(
            title: title,
            amount: amount,
            creditorId: creditorId,
            lenderIds: lenderIds,
            mode: mode,
            splitType: splitType,
            customAmountsByLenderId: customAmountsByLenderId,
            currencyCode: currencyCode,
            period: period,
            dueDate: dueDate,
            witnesses: witnesses
        ) {
        case .success(let resolvedInput):
            input = resolvedInput
        case .failure(let error):
            errorMessage = error.message
            errorPayload = nil
            return false
        }

        isLoading = true
        let request = DebtCreationSupport.buildGroupRequest(from: input, note: note)
        let intent = createIntent(route: "group|\(groupId)", body: request, formToken: formToken)
        do {
            let response: APIResponse<Debt> = try await apiClient.request(
                .createDebt(groupId: groupId),
                method: "POST",
                body: request,
                headers: [APIClientHeaders.idempotencyKey: idempotencyStore.key(for: intent)]
            )
            resolveCreateIntent(intent)
            draftAmountFallbackByDebtId[response.data.id] = input.amountMinor
            debts.removeAll { $0.id == response.data.id }
            debts.insert(response.data, at: 0)
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            let payload = APIErrorPayload.from(error)
            errorPayload = payload
            objectionableFields = Set(ErrorMessageResolver.objectionableFields(in: error))
            if Self.isTerminalRefusal(payload) { resolveCreateIntent(intent) }
            return false
        }
    }

    func createPairDebt(
        title: String,
        amount: String,
        // The direction matches the server's own default for an omitted field.
        // `mode` carries no default for the same reason as `createDebt` above:
        // REPAY_EXACT's reverse leg must be chosen, never inherited.
        direction: DebtDirection = .theyOweMe,
        mode: DebtMode,
        note: String? = nil,
        currencyCode: String = "UZS",
        period: String? = nil,
        dueDate: String? = nil,
        /// §0.0.21, max 2 — see `createDebt`. Pair and group take the same array.
        witnesses: [DebtWitness] = [],
        // See `createDebt`: the composer's own token when it has one, this view
        // model's otherwise.
        formToken: String? = nil
    ) async -> Bool {
        objectionableFields = []

        guard case .pair(let pairId) = scope else {
            errorMessage = "pair_debt_only_in_pairs".localized
            errorPayload = nil
            return false
        }

        let input: DebtPairCreateInput
        switch DebtCreationSupport.validatePairInput(
            title: title,
            amount: amount,
            direction: direction,
            mode: mode,
            currencyCode: currencyCode,
            period: period,
            dueDate: dueDate,
            witnesses: witnesses
        ) {
        case .success(let resolvedInput):
            input = resolvedInput
        case .failure(let error):
            errorMessage = error.message
            errorPayload = nil
            return false
        }

        isLoading = true

        let request = DebtCreationSupport.buildPairRequest(from: input, note: note)
        let intent = createIntent(route: "pair|\(pairId)", body: request, formToken: formToken)
        do {
            let response: APIResponse<Debt> = try await apiClient.request(
                .createPairDebt(pairId: pairId),
                method: "POST",
                body: request,
                headers: [APIClientHeaders.idempotencyKey: idempotencyStore.key(for: intent)]
            )
            resolveCreateIntent(intent)
            draftAmountFallbackByDebtId[response.data.id] = input.amountMinor
            debts.removeAll { $0.id == response.data.id }
            debts.insert(response.data, at: 0)
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            let payload = APIErrorPayload.from(error)
            errorPayload = payload
            objectionableFields = Set(ErrorMessageResolver.objectionableFields(in: error))
            if Self.isTerminalRefusal(payload) { resolveCreateIntent(intent) }
            return false
        }
    }

    // MARK: - Create idempotency (§0.0.18)

    /// The intent string the `Idempotency-Key` is minted against.
    ///
    /// Two halves, and both are load-bearing. The form token says *which create*
    /// this is, so a second identical debt is not swallowed as a replay of the
    /// first. The body fingerprint says *what was asked for*: §0.0.18 replays a
    /// key only against the same body and answers `409
    /// debt.idempotency_key_reused` otherwise, so an edited draft has to arrive
    /// under a different key or the edit could never be sent at all. The scope
    /// is in the string because the key is per-user GLOBAL — the group id lives
    /// in the path, not in the body, so without it the same title and amount in
    /// two groups would fingerprint identically.
    private func createIntent(route: String, body: Encodable, formToken: String?) -> String {
        let token: String
        if let formToken {
            token = formToken
        } else if let pendingCreateToken {
            token = pendingCreateToken
        } else {
            token = UUID().uuidString
            pendingCreateToken = token
        }
        return ["debt-create", "v1", route, token, Self.bodyFingerprint(body)].joined(separator: "|")
    }

    /// Spends the key and the form token together: the create has resolved, so
    /// the next one — even for the same person and the same amount — must be a
    /// new intent rather than a replay of this one.
    private func resolveCreateIntent(_ intent: String) {
        idempotencyStore.clear(for: intent)
        pendingCreateToken = nil
    }

    /// A refusal that retrying cannot fix spends the key; a timeout, a 429 or a
    /// 5xx keeps it, so the next tap replays a write that may already have
    /// landed instead of signing a second obligation. Same rule as
    /// `LedgerStore.isTerminalRefusal` — 409 covers
    /// `debt.idempotency_key_reused`, which must release the key or the client
    /// would refuse itself forever.
    private static func isTerminalRefusal(_ payload: APIErrorPayload?) -> Bool {
        guard let payload else { return false }
        switch payload.status {
        case 403, 404, 409, 422:
            return true
        default:
            return false
        }
    }

    /// Hashed rather than stored whole: the intent is persisted in UserDefaults,
    /// and a debt body carries the title and the note the user typed. Eight
    /// bytes of SHA-256, the same digest length `AttachmentsSection` keys a
    /// photo upload on.
    private static func bodyFingerprint(_ body: Encodable) -> String {
        let encoder = JSONEncoder()
        // Dictionary order is not stable between encodes, and an unstable
        // fingerprint would mint a fresh key on every retry — the exact failure
        // this whole mechanism exists to prevent.
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(body) else {
            // Unencodable bodies never reach the wire either, so this value is
            // only ever a placeholder in an intent that is about to fail.
            return "unencodable"
        }
        return SHA256.hash(data: data).prefix(8).map { String(format: "%02x", $0) }.joined()
    }

    func fallbackAmount(for debtId: Int) -> Int? {
        draftAmountFallbackByDebtId[debtId]
    }

    func finalizeDebt(debtId: Int, refreshAfterSuccess: Bool = true) async -> Bool {
        guard !isLoading else { return false }
        isLoading = true
        errorMessage = nil
        errorPayload = nil
        do {
            try await apiClient.requestVoid(finalizeEndpoint(debtId: debtId), method: "POST")
            if refreshAfterSuccess {
                await fetchDebtDetails(debtId: debtId)
                await fetchDebts()
            }
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            errorPayload = APIErrorPayload.from(error)
            return false
        }
    }

    /// - Parameter documentLocale: the acceptance document's `display_locale`.
    ///   Since §0.0.7 the obligation document exists in uz/ru/en and is collapsed
    ///   onto ONE of them before it is hashed, so the POST has to name the same
    ///   language the GET rendered or the server answers
    ///   `409 obligation_acceptance.document_hash_mismatch`. Pinning it here is
    ///   what makes switching app language between opening the debt and tapping
    ///   Accept harmless; the standing header alone is read fresh at send time and
    ///   would describe the language the user just switched TO.
    /// Mirror of `ExpensesViewModel.fetchGroupMembers` — the §3 Duplicate sheet
    /// launched from a debt detail has no member roster in hand and the group
    /// create form requires one.
    func fetchGroupMembers() async throws -> [GroupMember] {
        guard case .group(let groupId) = scope else { return [] }
        let response: GroupMemberListResponse = try await apiClient.request(.groupMembers(groupId: groupId))
        return response.data
    }

    func decideDebtParticipant(
        debtId: Int,
        request: ParticipantDecisionRequest,
        documentLocale: String? = nil
    ) async -> Bool {
        guard !isLoading else { return false }
        isLoading = true
        errorMessage = nil
        errorPayload = nil
        do {
            let response: APIResponse<DebtParticipantDecisionResult> = try await apiClient.request(
                participantDecisionEndpoint(debtId: debtId),
                method: "POST",
                body: request,
                headers: documentLocale.map { [APIClientHeaders.locale: $0] } ?? [:]
            )
            guard response.data.debtId == debtId else {
                throw APIError.decodingError
            }

            let detailResponse: APIResponse<Debt> = try await apiClient.request(
                detailEndpoint(debtId: debtId)
            )
            let refreshedDebts = try await fetchAllDebts()
            selectedDebt = detailResponse.data
            debts = refreshedDebts
            let debtIds = Set(refreshedDebts.map(\.id))
            draftAmountFallbackByDebtId = draftAmountFallbackByDebtId.filter { debtIds.contains($0.key) }
            isLoading = false
            if request.decision == .accept {
                // The same POST also carries reject; only a signed agreement is
                // a completed loop.
                ReviewPromptCoordinator.shared.noteCompletedLoop(.agreementSigned)
            }
            return true
        } catch {
            isLoading = false
            let message = ErrorMessageResolver.visibleMessage(for: error)
            let payload = APIErrorPayload.from(error)
            if ObligationAcceptanceStaleness.requiresDocumentRefetch(payload) {
                // The refused hash is the one this screen is still holding.
                // Re-reading the detail is the only thing that replaces it;
                // without this the next tap resends the value that just 409'd, and
                // the sole escape was pull-to-refresh. §0.0.14 removed the reason
                // this used to fire on a timer — `overdue` left the hashed
                // document — but not the code itself: §7.3 still names refetch as
                // the recovery, and every hash changed with that deploy.
                await fetchDebtDetails(debtId: debtId)
            }
            // `fetchDebtDetails` clears the failure on entry, so the sentence that
            // explains the tap is restored after it — the refetch is repair work,
            // not a second thing for the reader to read. If the refetch failed too,
            // the decision's own refusal is still the truer answer to what was
            // tapped, and the next tap re-runs both.
            errorMessage = message
            errorPayload = payload
            return false
        }
    }

    func deleteDraftDebt(debtId: Int) async -> Bool {
        guard !isLoading else { return false }
        isLoading = true
        // Without this entry clear a refresh failure from minutes ago is read
        // back verbatim as the reason a delete failed.
        errorMessage = nil
        errorPayload = nil
        do {
            try await apiClient.requestVoid(cancelEndpoint(debtId: debtId), method: "DELETE")
            debts.removeAll { $0.id == debtId }
            selectedDebt = nil
            isLoading = false
            Analytics.track(
                "debt_draft_deleted",
                properties: ["scope_type": scopePayType().rawValue]
            )
            return true
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            errorPayload = APIErrorPayload.from(error)
            Analytics.track(
                "debt_draft_delete_failed",
                properties: ["scope_type": scopePayType().rawValue]
            )
            return false
        }
    }

    private func listEndpoint(page: Int? = nil, perPage: Int? = nil) -> APIEndpoints.Path {
        switch scope {
        case .group(let groupId):
            return .listDebts(groupId: groupId, page: page, perPage: perPage)
        case .pair(let pairId):
            return .listPairDebts(pairId: pairId, page: page, perPage: perPage)
        }
    }

    private func detailEndpoint(debtId: Int) -> APIEndpoints.Path {
        switch scope {
        case .group(let groupId):
            return .debtDetails(groupId: groupId, debtId: debtId)
        case .pair(let pairId):
            return .pairDebt(pairId: pairId, debtId: debtId)
        }
    }

    private func finalizeEndpoint(debtId: Int) -> APIEndpoints.Path {
        switch scope {
        case .group(let groupId):
            return .finalizeDebt(groupId: groupId, debtId: debtId)
        case .pair(let pairId):
            return .finalizePairDebt(pairId: pairId, debtId: debtId)
        }
    }

    private func participantDecisionEndpoint(debtId: Int) -> APIEndpoints.Path {
        switch scope {
        case .group(let groupId):
            return .debtParticipantDecision(groupId: groupId, debtId: debtId)
        case .pair(let pairId):
            return .pairDebtParticipantDecision(pairId: pairId, debtId: debtId)
        }
    }

    /// Files a SETTLED debt away (handoff §0.0.12). Creator only, and refused on
    /// a live debt with `409 debt.not_settled` — it is filing, not a cancel, and
    /// there is still no cancel of an active debt anywhere in the API. Calling it
    /// on an already-closed debt answers 200, so a double tap is harmless.
    func closeDebt(debtId: Int) async -> Bool {
        guard !isLoading else { return false }
        isLoading = true
        errorMessage = nil
        errorPayload = nil

        do {
            try await apiClient.requestVoid(closeEndpoint(debtId: debtId), method: "POST")
            await fetchDebtDetails(debtId: debtId)
            debts = (try? await fetchAllDebts()) ?? debts
            isLoading = false
            Analytics.track("debt_closed")
            return true
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            errorPayload = APIErrorPayload.from(error)
            Analytics.track("debt_close_failed")
            return false
        }
    }

    /// Writes off what is LEFT of one obligation (handoff §0.0.6).
    ///
    /// Creditor only — the debtor gets `403 obligation.only_creditor_allowed`,
    /// because writing off someone else's money is not theirs to do. A part-paid
    /// obligation forgives only its remainder and existing allocations are
    /// untouched; the obligation moves to CLOSED and `settled_at` stays null,
    /// because no money moved. Its parent debt then settles if nothing else about
    /// it is open, which is what finally lets the creator close it.
    ///
    /// Not offered on a cash loan: `422 obligation.forgive_not_supported`, since
    /// those have their own signed lifecycle.
    func forgiveObligation(obligationId: Int, debtId: Int) async -> Bool {
        guard !isLoading else { return false }
        isLoading = true
        errorMessage = nil
        errorPayload = nil

        do {
            try await apiClient.requestVoid(.forgiveObligation(obligationId: obligationId), method: "POST")
            await fetchDebtDetails(debtId: debtId)
            debts = (try? await fetchAllDebts()) ?? debts
            isLoading = false
            Analytics.track("obligation_forgiven")
            return true
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            errorPayload = APIErrorPayload.from(error)
            Analytics.track("obligation_forgive_failed")
            return false
        }
    }

    private func closeEndpoint(debtId: Int) -> APIEndpoints.Path {
        switch scope {
        case .group(let groupId):
            return .closeDebt(groupId: groupId, debtId: debtId)
        case .pair(let pairId):
            return .closePairDebt(pairId: pairId, debtId: debtId)
        }
    }

    private func cancelEndpoint(debtId: Int) -> APIEndpoints.Path {
        switch scope {
        case .group(let groupId):
            return .cancelDebt(groupId: groupId, debtId: debtId)
        case .pair(let pairId):
            return .cancelPairDebt(pairId: pairId, debtId: debtId)
        }
    }

    private func scopePayType() -> PayScopeType {
        switch scope {
        case .group:
            return .group
        case .pair:
            return .pair
        }
    }

}
