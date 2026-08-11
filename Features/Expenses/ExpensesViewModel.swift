import Foundation
import Swift

@MainActor
class ExpensesViewModel: ObservableObject {
    @Published var expenses: [Expense] = []
    @Published var selectedExpense: Expense?
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    /// Wire field names the server's content filter refused on the last write.
    ///
    /// `moderation.objectionable_content` never arrives as a top-level `code` —
    /// it is only ever `errors.<field>[0]` (handoff §0.3 S5) — so the flat banner
    /// collapses it to "check the details" and the composer needs the field map
    /// to say whether it was the title, the period or the note. Settable, like
    /// `errorMessage`, because the sheet clears it as soon as the draft changes.
    @Published var objectionableFields: Set<String> = []
    /// The last failure, whole. `errorMessage` is the sentence to show; this is
    /// the status and machine `code` behind it, which is what the review flow
    /// (§0.0.2b) has to branch on — an expired token is re-minted silently, a
    /// closed bundle is re-reviewed without it, and a route that is not deployed
    /// falls back to the plain create.
    @Published private(set) var errorPayload: APIErrorPayload?
    @Published private(set) var participantOverridesByExpenseId: [Int: [Int]] = [:]
    /// True once a detail payload for this screen has actually been decoded.
    /// A pushed detail screen can be SEEDED with a list row that carries no
    /// `obligations` key at all, so "the expense has no open obligations" is a
    /// money fact the client cannot state until the detail call has come back.
    /// Failures deliberately leave this false — an errored fetch knows no more
    /// than the seed did.
    @Published private(set) var hasLoadedExpenseDetails: Bool = false

    let scope: ScopeContext
    private let apiClient: APIClient
    private let pageSize = 40
    private let maxPages = 20

    init(scope: ScopeContext, apiClient: APIClient = .shared) {
        self.scope = scope
        self.apiClient = apiClient
    }

    func fetchExpenses() async {
        isLoading = true
        errorMessage = nil

        do {
            self.expenses = try await fetchAllExpenses()
            pruneParticipantOverrides()
            isLoading = false
        } catch {
            isLoading = false
            // `localizedDescription` is developer diction localized to the DEVICE,
            // not to the app — a bare CancellationError prints its raw domain and a
            // URLError prints Foundation's English sentence inside a uz/ru UI. The
            // resolver is the one sanctioned way to turn an error into user copy.
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
        }
    }

    private func fetchAllExpenses() async throws -> [Expense] {
        try await PaginationSupport.collectAllPages(pageSize: pageSize, maxPages: maxPages) { page, perPage in
            let response: ExpenseListResponse = try await apiClient.request(
                listEndpoint(page: page, perPage: perPage)
            )
            return PaginationSupport.Page(
                items: response.data,
                pagination: response.pagination
            )
        }
    }

    func fetchExpenseDetails(expenseId: Int) async {
        isLoading = true
        // A fresh attempt must not display last attempt's failure over
        // successfully loaded content.
        errorMessage = nil

        do {
            let response: ExpensePayloadResponse = try await apiClient.request(detailEndpoint(expenseId: expenseId))
            self.selectedExpense = response.data
            hasLoadedExpenseDetails = true
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
        }
    }

    func finalizeExpense(expenseId: Int, refreshAfterSuccess: Bool = true) async -> Bool {
        isLoading = true
        errorMessage = nil

        do {
            let response: ExpensePayloadResponse = try await apiClient.request(
                finalizeEndpoint(expenseId: expenseId),
                method: "POST"
            )
            let finalizedParticipantIds = Array(
                Set(response.data.participants?.map(\.userId) ?? [])
            ).sorted()
            if !finalizedParticipantIds.isEmpty {
                participantOverridesByExpenseId[expenseId] = finalizedParticipantIds
            }
            if refreshAfterSuccess {
                await fetchExpenseDetails(expenseId: expenseId)
                await fetchExpenses()
            }
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            return false
        }
    }

    /// - Parameter documentLocale: the acceptance document's `display_locale` —
    ///   see `DebtsViewModel.decideDebtParticipant` for why the POST must name the
    ///   same language the GET rendered.
    func decideExpenseParticipant(
        expenseId: Int,
        request: ParticipantDecisionRequest,
        documentLocale: String? = nil
    ) async -> Bool {
        // Matches the debt twin. §0.0.4 puts a second Accept in front of somebody
        // who has already tapped Reject on this very screen, so the double-tap
        // window is real: two POSTs against the same hash, the second answered
        // `409 obligation_acceptance.document_already_accepted`.
        guard !isLoading else { return false }
        isLoading = true
        errorMessage = nil

        do {
            let response: APIResponse<ExpenseParticipantDecisionResult> = try await apiClient.request(
                participantDecisionEndpoint(expenseId: expenseId),
                method: "POST",
                body: request,
                headers: documentLocale.map { [APIClientHeaders.locale: $0] } ?? [:]
            )
            guard response.data.expenseId == expenseId else {
                throw APIError.decodingError
            }

            let detailResponse: ExpensePayloadResponse = try await apiClient.request(
                detailEndpoint(expenseId: expenseId)
            )
            let refreshedExpenses = try await fetchAllExpenses()
            selectedExpense = detailResponse.data
            hasLoadedExpenseDetails = true
            expenses = refreshedExpenses
            pruneParticipantOverrides()
            isLoading = false
            if request.decision == .accept {
                // The same POST also carries reject; only a signed agreement is
                // a completed loop.
                ReviewPromptCoordinator.shared.noteCompletedLoop(.agreementSigned)
            }
            return true
        } catch {
            isLoading = false
            // A refused accept/reject now also buzzes an error haptic, so the
            // sentence that explains it must be the resolved, localized one —
            // `localizedDescription` here is device-language Foundation prose.
            let message = ErrorMessageResolver.visibleMessage(for: error)
            if ObligationAcceptanceStaleness.requiresDocumentRefetch(APIErrorPayload.from(error)) {
                // The hash this screen signed with is the one the server just
                // refused. Re-reading the detail is the only thing that replaces
                // it; without this every subsequent tap resends the same stale
                // value and only pull-to-refresh breaks the loop. §0.0.14 removed
                // the midnight rotation that used to trigger this, not the code —
                // see the twin in `DebtsViewModel`.
                await fetchExpenseDetails(expenseId: expenseId)
            }
            // The fetch clears `errorMessage` on entry, so the sentence that
            // explains the tap is restored after it rather than being swallowed by
            // the repair.
            errorMessage = message
            return false
        }
    }

    func closeExpense(expenseId: Int) async -> Bool {
        isLoading = true
        errorMessage = nil

        do {
            try await apiClient.requestVoid(closeEndpoint(expenseId: expenseId), method: "POST")
            await fetchExpenseDetails(expenseId: expenseId)
            await fetchExpenses()
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            return false
        }
    }

    func deleteDraftExpense(expenseId: Int) async -> Bool {
        guard !isLoading else { return false }
        isLoading = true
        errorMessage = nil

        do {
            try await apiClient.requestVoid(detailEndpoint(expenseId: expenseId), method: "DELETE")
            expenses.removeAll { $0.id == expenseId }
            participantOverridesByExpenseId.removeValue(forKey: expenseId)
            if selectedExpense?.id == expenseId {
                selectedExpense = nil
            }
            isLoading = false
            Analytics.track(
                "expense_draft_deleted",
                properties: ["scope_type": scope.scopeType == .group ? "group" : "pair"]
            )
            return true
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            Analytics.track(
                "expense_draft_delete_failed",
                properties: ["scope_type": scope.scopeType == .group ? "group" : "pair"]
            )
            return false
        }
    }

    /// Writes off what is LEFT of one obligation (handoff §0.0.6).
    ///
    /// The exact twin of `DebtsViewModel.forgiveObligation`, and the reason it
    /// has to exist on this side too: until this endpoint, an accepted
    /// obligation had exactly one exit — payment — so an expense whose
    /// participant never paid could be neither closed (close needs SETTLED) nor
    /// deleted (an obligation exists). It sat in the timeline for ever.
    ///
    /// Creditor only; `403 obligation.only_creditor_allowed` for anyone else.
    /// The response's `forgiven_amount` is the REMAINING amount — existing
    /// allocations are untouched — and the obligation moves to CLOSED rather
    /// than being deleted, so the waived figure survives as evidence.
    ///
    /// A block never reaches this: forgiving is settlement, and a block never
    /// stops settlement.
    func forgiveObligation(obligationId: Int, expenseId: Int) async -> Bool {
        isLoading = true
        errorMessage = nil
        errorPayload = nil

        do {
            try await apiClient.requestVoid(.forgiveObligation(obligationId: obligationId), method: "POST")
            // Refetched rather than patched locally: forgiving may settle the
            // parent expense outright, which changes the status pill, the
            // remaining figure and whether Close is offered at all.
            await fetchExpenseDetails(expenseId: expenseId)
            await fetchExpenses()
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

    /// Drops the last failure without touching anything else.
    ///
    /// The §0.0.2b flow recovers from three refusals silently — a dead token, a
    /// bundle that closed, a route that is not deployed — and in each case
    /// nothing was written and the user has nothing to fix, so the banner the
    /// failed call raised has to come down before the retry goes out.
    func clearReviewError() {
        errorMessage = nil
        errorPayload = nil
        objectionableFields = []
    }

    /// A refusal this client raised rather than the server: the review came back
    /// without a document, so there is nothing signable to show.
    func setReviewError(_ message: String) {
        errorMessage = message
        errorPayload = nil
    }

    /// Puts the terms in front of the creator before anything is written
    /// (handoff §0.0.2b).
    ///
    /// The body is the create body for this scope — same fields, same
    /// validation — so the split the document describes is the split the create
    /// will send. Nothing is persisted but a 15-minute token; the endpoint is
    /// throttled at **20/minute per user**, which is why this belongs on the
    /// Create tap and never on a keystroke.
    ///
    /// - Returns: nil on any failure, with `errorMessage` and
    ///   `objectionableFields` already set — the review runs the same content
    ///   filter the create does, so this is where a refused title surfaces now.
    func reviewExpense(
        title: String,
        amount: String,
        splitType: SplitType,
        participants: [Int],
        customSharesByUserId: [Int: String] = [:],
        bundleId: Int? = nil,
        currencyCode: String = "UZS",
        period: String? = nil,
        dueDate: String? = nil,
        note: String? = nil,
        paidByUserId: Int? = nil
    ) async -> ExpenseReviewResponse? {
        objectionableFields = []

        let input: ExpenseCreateInput
        switch ExpenseCreationSupport.validateInput(
            scope: scope,
            title: title,
            amount: amount,
            splitType: splitType,
            participants: participants,
            customSharesByUserId: customSharesByUserId,
            bundleId: bundleId,
            currencyCode: currencyCode,
            period: period,
            dueDate: dueDate,
            note: note,
            paidByUserId: paidByUserId
        ) {
        case .success(let resolvedInput):
            input = resolvedInput
        case .failure(let error):
            errorMessage = error.message
            errorPayload = nil
            return nil
        }

        isLoading = true
        errorMessage = nil
        errorPayload = nil

        do {
            let endpoint: APIEndpoints.Path
            let request: any Encodable
            switch scope {
            case .group(let groupId):
                endpoint = .expenseReview(groupId: groupId)
                request = ExpenseCreationSupport.buildGroupRequest(from: input)
            case .pair(let pairId):
                endpoint = .pairExpenseReview(pairId: pairId)
                let pairUsers = input.splitType == .custom ? try await fetchPairUsers(pairId: pairId) : []
                request = try ExpenseCreationSupport.buildPairRequest(from: input, pairUsers: pairUsers)
            }

            let response: ExpenseReviewResponse = try await apiClient.request(
                endpoint,
                method: "POST",
                body: request
            )
            isLoading = false
            return response
        } catch {
            isLoading = false
            errorMessage = (error as? DomainMessageError)?.message
                ?? ErrorMessageResolver.visibleMessage(for: error)
            errorPayload = APIErrorPayload.from(error)
            objectionableFields = Set(ErrorMessageResolver.objectionableFields(in: error))
            return nil
        }
    }

    /// - Parameter review: the signed review, when the expense is being created
    ///   through the §0.0.2b pre-contract flow. Present or absent, the body must
    ///   still be a valid create body — but when it is present the server builds
    ///   the expense from the *reviewed* terms and ignores the body's own. That
    ///   is precisely what makes the signature worth something: otherwise a
    ///   client could show one split, sign it, and post another.
    func createExpense(
        title: String,
        amount: String,
        splitType: SplitType,
        participants: [Int],
        customSharesByUserId: [Int: String] = [:],
        bundleId: Int? = nil,
        currencyCode: String = "UZS",
        period: String? = nil,
        dueDate: String? = nil,
        note: String? = nil,
        paidByUserId: Int? = nil,
        review: ExpenseReviewCommitment? = nil
    ) async -> Bool {
        // Cleared before the local validator runs, not just before the request:
        // a client-side refusal must not leave the previous server verdict
        // painting a field it says nothing about.
        objectionableFields = []

        let input: ExpenseCreateInput
        switch ExpenseCreationSupport.validateInput(
            scope: scope,
            title: title,
            amount: amount,
            splitType: splitType,
            participants: participants,
            customSharesByUserId: customSharesByUserId,
            bundleId: bundleId,
            currencyCode: currencyCode,
            period: period,
            dueDate: dueDate,
            note: note,
            paidByUserId: paidByUserId
        ) {
        case .success(let resolvedInput):
            input = resolvedInput
        case .failure(let error):
            errorMessage = error.message
            errorPayload = nil
            return false
        }

        isLoading = true
        errorMessage = nil
        errorPayload = nil

        do {
            var createdExpense: Expense?
            switch scope {
            case .group(let groupId):
                let request = ExpenseCreationSupport.buildGroupRequest(from: input)
                let response: ExpensePayloadResponse = try await apiClient.request(
                    .createExpense(groupId: groupId),
                    method: "POST",
                    body: review.map { ExpenseCreationSupport.reviewed(request, with: $0) } ?? request
                )
                createdExpense = response.data
            case .pair(let pairId):
                let pairUsers = input.splitType == .custom ? try await fetchPairUsers(pairId: pairId) : []
                let request = try ExpenseCreationSupport.buildPairRequest(from: input, pairUsers: pairUsers)
                // The pair endpoint returns the created DRAFT in the same `data`
                // envelope the group endpoint does. Discarding it left
                // `createdExpense` nil for pairs only, so the new row never
                // appeared until the next full refetch.
                let response: ExpensePayloadResponse = try await apiClient.request(
                    .createPairExpense(pairId: pairId),
                    method: "POST",
                    body: review.map { ExpenseCreationSupport.reviewed(request, with: $0) } ?? request
                )
                createdExpense = response.data
            }

            if let createdExpense {
                // A pair create carries no participant list of its own, so an empty
                // override would pin the row to "nobody is in this" until the server
                // list catches up; only record one when the client picked people.
                if !input.participants.isEmpty {
                    participantOverridesByExpenseId[createdExpense.id] = input.participants
                }
                expenses.removeAll { $0.id == createdExpense.id }
                expenses.insert(createdExpense, at: 0)
            }
            isLoading = false
            return true
        } catch {
            isLoading = false
            // A `DomainMessageError` here is this app's own already-localized
            // sentence (the pair custom-split guards in ExpenseCreationSupport),
            // so it is shown verbatim — the resolver would replace it with the
            // generic line, because by design it only trusts errors it can type.
            errorMessage = (error as? DomainMessageError)?.message
                ?? ErrorMessageResolver.visibleMessage(for: error)
            errorPayload = APIErrorPayload.from(error)
            objectionableFields = Set(ErrorMessageResolver.objectionableFields(in: error))
            return false
        }
    }

    private func listEndpoint(page: Int? = nil, perPage: Int? = nil) -> APIEndpoints.Path {
        switch scope {
        case .group(let groupId):
            return .listExpenses(groupId: groupId, page: page, perPage: perPage)
        case .pair(let pairId):
            return .listPairExpenses(pairId: pairId, page: page, perPage: perPage)
        }
    }

    private func detailEndpoint(expenseId: Int) -> APIEndpoints.Path {
        switch scope {
        case .group(let groupId):
            return .expense(groupId: groupId, expenseId: expenseId)
        case .pair(let pairId):
            return .pairExpense(pairId: pairId, expenseId: expenseId)
        }
    }

    private func finalizeEndpoint(expenseId: Int) -> APIEndpoints.Path {
        switch scope {
        case .group(let groupId):
            return .finalizeExpense(groupId: groupId, expenseId: expenseId)
        case .pair(let pairId):
            return .finalizePairExpense(pairId: pairId, expenseId: expenseId)
        }
    }

    private func participantDecisionEndpoint(expenseId: Int) -> APIEndpoints.Path {
        switch scope {
        case .group(let groupId):
            return .expenseParticipantDecision(groupId: groupId, expenseId: expenseId)
        case .pair(let pairId):
            return .pairExpenseParticipantDecision(pairId: pairId, expenseId: expenseId)
        }
    }

    private func closeEndpoint(expenseId: Int) -> APIEndpoints.Path {
        switch scope {
        case .group(let groupId):
            return .closeExpense(groupId: groupId, expenseId: expenseId)
        case .pair(let pairId):
            return .closePairExpense(pairId: pairId, expenseId: expenseId)
        }
    }

    private func pruneParticipantOverrides() {
        participantOverridesByExpenseId = ExpenseCreationSupport.prunedParticipantOverrides(
            overrides: participantOverridesByExpenseId,
            expenses: expenses
        )
    }

    func fetchGroupMembers() async throws -> [GroupMember] {
        guard case .group(let groupId) = scope else { return [] }
        let response: GroupMemberListResponse = try await apiClient.request(.groupMembers(groupId: groupId))
        return response.data
    }

    func fetchPairParticipants() async -> [PairUser] {
        guard case .pair(let pairId) = scope else { return [] }
        do {
            return try await fetchPairUsers(pairId: pairId)
        } catch {
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            return []
        }
    }

    private func fetchPairUsers(pairId: Int) async throws -> [PairUser] {
        let pairResponse: PairEnvelope = try await apiClient.request(.pair(id: pairId))
        return pairResponse.pair.users ?? []
    }

}

#if DEBUG
extension ExpensesViewModel {
    func applyDebugSnapshot(
        expenses: [Expense],
        selectedExpense: Expense? = nil,
        isLoading: Bool = false,
        errorMessage: String? = nil
    ) {
        self.expenses = expenses
        self.selectedExpense = selectedExpense
        // A seeded detail stands in for a completed detail fetch, otherwise the
        // catalog's expense-detail states would render as if nothing had loaded.
        self.hasLoadedExpenseDetails = selectedExpense != nil
        self.isLoading = isLoading
        self.errorMessage = errorMessage
    }
}
#endif
