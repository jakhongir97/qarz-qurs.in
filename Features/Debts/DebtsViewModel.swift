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
    private let pageSize = 40
    private let maxPages = 20

    init(scope: ScopeContext, apiClient: APIClient = .shared) {
        self.scope = scope
        self.apiClient = apiClient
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
        dueDate: String? = nil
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
            dueDate: dueDate
        ) {
        case .success(let resolvedInput):
            input = resolvedInput
        case .failure(let error):
            errorMessage = error.message
            errorPayload = nil
            return false
        }

        isLoading = true
        do {
            let request = DebtCreationSupport.buildGroupRequest(from: input, note: note)

            let response: APIResponse<Debt> = try await apiClient.request(
                .createDebt(groupId: groupId),
                method: "POST",
                body: request
            )
            draftAmountFallbackByDebtId[response.data.id] = input.amountMinor
            debts.removeAll { $0.id == response.data.id }
            debts.insert(response.data, at: 0)
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            errorPayload = APIErrorPayload.from(error)
            objectionableFields = Set(ErrorMessageResolver.objectionableFields(in: error))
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
        dueDate: String? = nil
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
            dueDate: dueDate
        ) {
        case .success(let resolvedInput):
            input = resolvedInput
        case .failure(let error):
            errorMessage = error.message
            errorPayload = nil
            return false
        }

        isLoading = true

        do {
            let request = DebtCreationSupport.buildPairRequest(from: input, note: note)
            let response: APIResponse<Debt> = try await apiClient.request(
                .createPairDebt(pairId: pairId),
                method: "POST",
                body: request
            )
            draftAmountFallbackByDebtId[response.data.id] = input.amountMinor
            debts.removeAll { $0.id == response.data.id }
            debts.insert(response.data, at: 0)
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            errorPayload = APIErrorPayload.from(error)
            objectionableFields = Set(ErrorMessageResolver.objectionableFields(in: error))
            return false
        }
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
