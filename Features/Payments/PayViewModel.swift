import Foundation

extension Notification.Name {
    /// Pending cash requests just created by `POST /pay`. The receiver-facing inbox
    /// listens for this because the backend exposes no endpoint to read them back.
    static let cashPaymentRequestsCreated = Notification.Name("PayViewModel.cashPaymentRequestsCreated")
}

enum CashPaymentRequestsCreatedKey {
    static let requests = "requests"
}

@MainActor
class PayViewModel: ObservableObject {
    @Published private(set) var reviewState = PayReviewState()
    @Published var execution: PayExecutionResult?
    @Published var isLoading = false
    @Published var errorMessage: String?
    /// The machine `code` behind `errorMessage`, kept because the sentence beside it
    /// is already localized and so cannot be reasoned about. The pay flow needs to
    /// recognise one specific refusal ("nothing open to pay") and used to do it by
    /// substring-matching English inside that sentence — which worked in English and
    /// silently never matched in Russian or Uzbek, giving one backend state two
    /// completely different screens.
    @Published private(set) var errorCode: String?
    @Published var targetOptions: [PayTargetOption] = []
    @Published var isLoadingTargets = false
    @Published var targetLoadError: String?
    /// The distinct people this selection's balances say the payer owes. Built
    /// on every `/me/balances` answer but read on exactly one path: the §0.0.10
    /// re-aim below, which needs a counterparty to narrow by once the scope can
    /// no longer be asserted.
    @Published private(set) var selectionCreditors: [PayScopeCreditor] = []
    /// Non-empty while the sheet is asking WHICH of them the payer means,
    /// because a scoped settle-up was refused and more than one creditor was
    /// found in it. The answer can never be "all of them": there is no filter
    /// that says "this group" once you have left it.
    @Published var scopeCreditorPrompt: [PayScopeCreditor] = []
    /// Whether a `/me/balances` fetch has ever finished on this sheet.
    ///
    /// `isLoadingTargets` alone cannot answer "did this fail?": it is still false
    /// on the very first body pass, because `onAppear` starts the fetch only after
    /// that pass. A fixed-target sheet that treats "no option and not loading" as a
    /// failure would therefore flash an error banner for one frame on every open.
    @Published private(set) var didAttemptTargetLoad = false

    /// What this sheet is settling: one scope, one counterparty across every
    /// scope, or everything the payer owes (§5.7). It used to be a non-optional
    /// `ScopeContext`, which made two of the four §5.7 screens unreachable.
    let selection: PaySelection
    /// The scope this sheet is bound to, when it is bound to one. Nil for the
    /// two scopeless selections — and nil is meaningful there, not missing.
    var scope: ScopeContext? { selection.scope }
    private let apiClient: APIClient
    /// Shared and persisted, NOT per-view-model: this object is recreated on every
    /// `.sheet` presentation, and an idempotency key that dies with the sheet cannot
    /// do the one job it exists for. See `ExecuteIdempotencyStore`.
    private let executeIdempotencyStore = ExecuteIdempotencyStore.shared
    /// The app-wide owner of the adopted set (`AppState`). Weak: the store outlives
    /// every view model, never the other way round.
    ///
    /// `POST /pay` reserves the obligation the moment it answers, and until this
    /// existed the only route from that answer into `AppState` was the
    /// `.cashPaymentRequestsCreated` broadcast — whose one non-test subscriber is
    /// `ActivityView`, bound in its own `.onAppear`. So a payer who paid from a
    /// group chat and never opened the Activity tab got no group pending-handover
    /// card and no Home notice for money they had already committed. Writing
    /// through here makes the payer's own device the first writer and leaves the
    /// notification as a refresh hint.
    private weak var inboxStore: CashPaymentRequestInboxStore?
    /// The creditor this sheet has been re-aimed at after a scope refusal
    /// (§0.0.10), once — either because the scope held exactly one, or because
    /// the payer picked. Latched for the life of the sheet: the membership that
    /// was refused is not coming back, so every later preview and the execute go
    /// out already re-aimed instead of failing the same 403 first.
    private var reaimedCounterpartyUserId: Int?

    /// Thrown in place of a scope refusal that has already been turned into the
    /// prompt above. The banner would otherwise state the dead end §0.0.10 tells
    /// us not to show, right beside the question that replaces it.
    private struct ScopeReaimPrompted: Error {}

    var reviewedSnapshot: PayReviewedSnapshot? {
        reviewState.reviewedSnapshot
    }

    var preview: PayPreviewResult? {
        reviewedSnapshot?.preview
    }

    init(
        selection: PaySelection,
        apiClient: APIClient = .shared,
        inboxStore: CashPaymentRequestInboxStore? = nil
    ) {
        self.selection = selection
        self.apiClient = apiClient
        self.inboxStore = inboxStore
    }

    convenience init(
        scope: ScopeContext,
        apiClient: APIClient = .shared,
        inboxStore: CashPaymentRequestInboxStore? = nil
    ) {
        self.init(selection: .scope(scope), apiClient: apiClient, inboxStore: inboxStore)
    }

    /// Binds this sheet to the app-wide adopted set. The presenting view calls it
    /// with the live `AppState`, which is only reachable from the view body — the
    /// sheet's own `@StateObject` is built in `init`, before the environment
    /// exists. Idempotent, so re-appearing simply re-binds.
    func attachInboxStore(_ store: CashPaymentRequestInboxStore?) {
        inboxStore = store
    }

    func invalidateReview() {
        reviewState.invalidate()
        execution = nil
        errorMessage = nil
        errorCode = nil
    }

    func canExecuteReviewed(input: PayOperationInput) -> Bool {
        reviewState.executableSnapshot(matching: input) != nil
    }

    /// Records a failure as BOTH the localized sentence the reader sees and the
    /// machine code the flow reasons about. Keeping only the sentence is what forced
    /// the old prose matching; keeping only the code would leave nothing to display.
    ///
    /// `fallbackKey` is this screen's own line for a refusal the resolver can only
    /// answer generically. The resolver still leads — a mapped `code` names the real
    /// reason, and its HTTP-status sentences (403/422/429/5xx) are truer than
    /// anything this screen could add — so the screen's copy is substituted only
    /// where the resolver would otherwise say `unknown_error_message`. That is the
    /// uncoded 400/404/409 population, and on a pay screen "something went wrong"
    /// leaves the payer with no idea whether their money was recorded.
    private func recordFailure(_ error: Error, fallbackKey: String? = nil) {
        let resolved = ErrorMessageResolver.visibleMessage(for: error)
        if let fallbackKey, resolved == ErrorMessageResolver.fallbackMessage {
            errorMessage = fallbackKey.localized
        } else {
            errorMessage = resolved
        }
        if case .serverError(let payload)? = error as? APIError {
            errorCode = payload.code
        } else {
            errorCode = nil
        }
    }

    func fetchTargetOptions(forceRefresh: Bool = false) async {
        guard !isLoadingTargets else { return }
        if !forceRefresh, !targetOptions.isEmpty { return }

        isLoadingTargets = true
        targetLoadError = nil

        do {
            // Narrowed SERVER-side by whatever the selection names, not just
            // filtered on arrival. `/me/balances` stops at 200 rows and has no
            // second page, so an unfiltered fetch hands the client a list the
            // server may already have truncated — and "Settle up with Bekzod"
            // would then list fewer debts than `POST /pay
            // {counterparty_user_id: …}` is about to settle, which is exactly
            // the agreement between query and body that §0.0.10 gives these
            // five filters their shared names for.
            let response: APIResponse<MeBalancesData> = try await apiClient.request(
                .meBalances(
                    type: .pay,
                    scopeType: selection.scope?.scopeType,
                    scopeId: selection.scope?.id,
                    counterpartyUserId: selection.counterpartyUserId
                )
            )
            // Still filtered again here. The server filter is authoritative, but
            // this one is free and keeps the picker honest against a backend
            // that ignores a parameter it does not know.
            targetOptions = PayTargetOptionsSupport.build(from: response.data.items, selection: selection)
            selectionCreditors = PayTargetOptionsSupport.creditors(
                from: response.data.items,
                selection: selection
            )
            isLoadingTargets = false
            didAttemptTargetLoad = true
            Analytics.track("pay_targets_loaded", properties: ["count": "\(targetOptions.count)"])
        } catch {
            isLoadingTargets = false
            didAttemptTargetLoad = true
            targetLoadError = ErrorMessageResolver.visibleMessage(for: error)
            Analytics.track("pay_targets_load_failed")
        }
    }

    func previewPay(
        amount: Int?,
        mode: PayMode,
        target: PayTarget?,
        payCurrencyCode: String?,
        sourceCurrencyCode: String?
    ) async -> Bool {
        await previewPay(
            input: PayOperationInput(
                selection: selection,
                amount: amount,
                mode: mode,
                target: target,
                payCurrencyCode: payCurrencyCode,
                sourceCurrencyCode: sourceCurrencyCode
            )
        )
    }

    func previewPay(input: PayOperationInput) async -> Bool {
        guard !isLoading else { return false }
        let requestRevision = reviewState.beginPreview(for: input)
        isLoading = true
        errorMessage = nil
        errorCode = nil
        do {
            let (preview, effectiveInput) = try await requestPreview(input)
            isLoading = false
            guard reviewState.accept(
                preview,
                for: requestRevision,
                effectiveInput: effectiveInput
            ) != nil else {
                return false
            }
            verifySelection(preview.selection, against: effectiveInput, stage: "preview")
            Analytics.track(
                "pay_preview_success",
                properties: PayAnalyticsSupport.previewSuccessProperties(
                    input: effectiveInput,
                    preview: preview
                )
            )
            return true
        } catch {
            isLoading = false
            guard reviewState.isCurrent(requestRevision) else { return false }
            // The refusal has already been turned into a question the payer can
            // answer (`reaimAtScopeCreditor`); a banner beside it would only
            // restate the dead end.
            if error is ScopeReaimPrompted { return false }
            recordFailure(error, fallbackKey: "pay_preview_failed_message")
            Analytics.track(
                "pay_preview_failed",
                properties: PayAnalyticsSupport.previewFailureProperties(input: input)
            )
            return false
        }
    }

    /// The payer's answer to the re-aim prompt. From here on this sheet pays by
    /// counterparty instead of by the scope it can no longer name — the caller
    /// re-runs the preview, which now goes out already re-aimed.
    func chooseScopeCreditor(_ creditor: PayScopeCreditor) {
        reaimedCounterpartyUserId = creditor.userId
        scopeCreditorPrompt = []
        errorMessage = nil
        errorCode = nil
        Analytics.track("pay_preview_scope_reaim_chosen")
    }

    /// Previews `input`, and re-asks without the scope if the server says the
    /// payer is not in it.
    ///
    /// Naming a scope is an assertion that you are in it, and since §0.0.10 the
    /// group policy requires ACTIVE membership — so a member who has left or been
    /// removed is refused for a group whose debts they still owe. Omitting the
    /// scope asserts nothing and the selection still cannot reach past their own
    /// debts, so the unscoped call settles it.
    ///
    /// The retry only happens when `droppingScope` supplies one, which is only
    /// when a source target still names what to pay — see that property for why an
    /// unnarrowed retry would be an overpayment rather than a fallback. When it
    /// supplies nothing, the refusal is re-aimed at a counterparty instead of
    /// surfaced: `reaimAtScopeCreditor` below.
    private func requestPreview(
        _ input: PayOperationInput
    ) async throws -> (PayPreviewResult, PayOperationInput) {
        // A scope that has refused this payer once refuses them for the rest of
        // the sheet, so once a creditor has been named every later call goes out
        // re-aimed rather than spending a round trip re-earning the same 403.
        let attempted = reaimedCounterpartyUserId.map(input.reaimed(atCounterparty:)) ?? input
        do {
            let response: APIResponse<PayPreviewResult> = try await apiClient.request(
                .unifiedPayPreview,
                method: "POST",
                body: attempted.makePreviewRequest()
            )
            return (response.data, attempted)
        } catch {
            guard Self.isScopeMembershipRefusal(error) else { throw error }
            guard let unscoped = attempted.droppingScope else {
                return try await reaimAtScopeCreditor(attempted, refusal: error)
            }
            Analytics.track("pay_preview_scope_dropped")
            let response: APIResponse<PayPreviewResult> = try await apiClient.request(
                .unifiedPayPreview,
                method: "POST",
                body: unscoped.makePreviewRequest()
            )
            return (response.data, unscoped)
        }
    }

    /// "Settle up here" on a group the payer has left — the one refusal
    /// `droppingScope` deliberately will not take, because a scope-only
    /// selection has no second filter and re-asking without the scope would
    /// settle everything the payer owes anybody.
    ///
    /// §0.0.10 says not to leave that as a dead end, and the screen has what it
    /// needs to re-aim: `GET /me/balances` is not membership-gated (it only ever
    /// filters the caller's own obligations), so the rows for the group still
    /// read back and each one names its creditor. One creditor is unambiguous
    /// and re-asks immediately; several are a question only the payer can
    /// answer. Zero — a refusal we cannot explain — is rethrown as itself.
    ///
    /// Nothing here ever substitutes *no filter* for the dropped scope.
    private func reaimAtScopeCreditor(
        _ input: PayOperationInput,
        refusal: Error
    ) async throws -> (PayPreviewResult, PayOperationInput) {
        guard input.selection.scope != nil else { throw refusal }

        let creditors = await loadSelectionCreditors()
        guard creditors.count == 1, let only = creditors.first else {
            guard !creditors.isEmpty else { throw refusal }
            scopeCreditorPrompt = creditors
            Analytics.track(
                "pay_preview_scope_reaim_prompted",
                properties: ["creditors": "\(creditors.count)"]
            )
            throw ScopeReaimPrompted()
        }

        Analytics.track("pay_preview_scope_reaimed")
        let reaimed = input.reaimed(atCounterparty: only.userId)
        let response: APIResponse<PayPreviewResult> = try await apiClient.request(
            .unifiedPayPreview,
            method: "POST",
            body: reaimed.makePreviewRequest()
        )
        // Latched only now the server has agreed to it, so a re-aim that was
        // itself refused does not silently redirect the payer's next attempt.
        reaimedCounterpartyUserId = only.userId
        return (response.data, reaimed)
    }

    /// The creditors inside this selection, fetching them if nothing has yet.
    ///
    /// A scope-level settle-up sheet never loads balances on its own — its
    /// target picker is hidden (`BalanceListSupport.payAll(scope:)` passes
    /// `allowTargetSelection: false`), so `onAppear` starts no fetch and this
    /// refusal is the first thing that needs the rows.
    private func loadSelectionCreditors() async -> [PayScopeCreditor] {
        if !selectionCreditors.isEmpty { return selectionCreditors }
        await fetchTargetOptions(forceRefresh: true)
        return selectionCreditors
    }

    /// A 403 that means "you are not in that scope", as opposed to any other
    /// refusal. Matched on the machine `code`, never the sentence beside it.
    private static func isScopeMembershipRefusal(_ error: Error) -> Bool {
        guard case .serverError(let payload)? = error as? APIError,
              payload.status == 403,
              let code = payload.code else {
            return false
        }
        // `group.not_member` is what the group policy answers for a payer who has
        // LEFT or been REMOVED — the case §0.0.10 describes, since that policy
        // requires ACTIVE membership. Deliberately NOT `group.member_not_active`:
        // that is a 409 from `POST /groups/{group}/leave` ("only active members
        // can leave"), not a scope refusal, and it could never reach a predicate
        // that has already required a 403.
        return code == "pair.not_member"
            || code == "group.not_member"
            || code == "pair.access_denied"
    }

    /// Checks `data.selection` — the filters the server actually applied — against
    /// the ones this call sent (handoff §0.0.10).
    ///
    /// Recorded, not enforced. A disagreement is not by itself a money error:
    /// `POST /pay` writes no ledger entry, and refusing to show the payer a
    /// preview because an echo looked unfamiliar would break the screen on the
    /// next field the server adds. But the payer is the only person who can see
    /// both the figure and the request behind it, so a mismatch is worth a
    /// breadcrumb in the logs that named the correlation id.
    private func verifySelection(
        _ selection: PaySelectionEcho?,
        against input: PayOperationInput,
        stage: String
    ) {
        guard let selection, !selection.matches(input.filters) else { return }
        Analytics.track("pay_selection_mismatch", properties: ["stage": stage])
    }

    func executeReviewedPay(
        matching input: PayOperationInput,
        paymentChannel: PaymentChannel
    ) async -> Bool {
        guard !isLoading else { return false }
        guard execution == nil else { return false }
        guard let reviewedSnapshot = reviewState.executableSnapshot(matching: input) else {
            errorMessage = "error_try_again".localized
            return false
        }
        // The call that produced the figures on screen, not the one the screen
        // asked for: when the scoped preview was refused and the unscoped retry
        // answered, executing the scoped form again would fail the same 403 —
        // after the payer had already been shown a plan.
        let reviewedInput = reviewedSnapshot.effectiveInput
        isLoading = true
        errorMessage = nil
        errorCode = nil
        let requestFingerprint = ExecuteRequestFingerprint(input: reviewedInput, paymentChannel: paymentChannel)
        let idempotencyKey = executeIdempotencyStore.resolve(for: requestFingerprint)
        do {
            let response: APIResponse<PayExecutionResult> = try await apiClient.request(
                .unifiedPayExecute,
                method: "POST",
                body: reviewedInput.makeExecuteRequest(
                    paymentChannel: paymentChannel,
                    idempotencyKey: idempotencyKey
                )
            )
            execution = response.data
            isLoading = false
            verifySelection(response.data.selection, against: reviewedInput, stage: "execute")
            // Terminal answer: this request will never be replayed again, so the
            // next payment of the same shape must mint its own key rather than
            // resolve to this settled one.
            executeIdempotencyStore.clear(for: requestFingerprint)
            // Straight into the app-wide set first. `GET /me/cash-payment-requests`
            // does exist now, but only the Activity tab reads it, and the payer's
            // group card and Home notice must not wait on a tab the payer may
            // never open for an obligation that is already reserved. The
            // notification stays as a refresh hint for whoever is listening.
            if let created = response.data.cashPaymentRequests, !created.isEmpty {
                inboxStore?.adoptCashPaymentRequests(created)
                NotificationCenter.default.post(
                    name: .cashPaymentRequestsCreated,
                    object: nil,
                    userInfo: [CashPaymentRequestsCreatedKey.requests: created]
                )
            }
            Analytics.track(
                "pay_execute_success",
                properties: PayAnalyticsSupport.executionProperties(
                    input: reviewedInput,
                    paymentChannel: paymentChannel,
                    // The rate the ledger actually booked, not the one the payer
                    // was quoted a moment earlier: POST /pay re-derives its own
                    // `fx_rate` (wepay app/Domain/Payments/Actions/ExecutePayAction.php:129)
                    // and that is the figure a money analytic has to carry. The
                    // preview rate stays the fallback for the replay case, where
                    // the response quotes no rate at all.
                    fxRate: response.data.fxRate ?? reviewedSnapshot.preview.fxRate
                )
            )
            return true
        } catch {
            isLoading = false
            recordFailure(error, fallbackKey: "pay_execute_failed_message")
            Analytics.track(
                "pay_execute_failed",
                properties: PayAnalyticsSupport.executionProperties(
                    input: reviewedInput,
                    paymentChannel: paymentChannel,
                    fxRate: reviewedSnapshot.preview.fxRate
                )
            )
            return false
        }
    }

    func confirmCashPaymentRequest(id: Int) async -> Bool {
        await mutateCashPaymentRequest(endpoint: .confirmCashPaymentRequest(id: id))
    }

    /// `reason` is the payer's own words for withdrawing the handover.
    /// `CancelCashPaymentRequestController.php:21-24` validates it as
    /// `nullable|string|max:255` and `CancelCashPaymentRequestAction.php:48`
    /// stores it as the row's `failure_reason` — which is the only thing the
    /// counterparty is ever told, since the app has no message routes. Sending no
    /// body at all left a receiver who had been told to expect cash looking at a
    /// cancelled handover with a blank reason.
    func cancelCashPaymentRequest(id: Int, reason: String? = nil) async -> Bool {
        await mutateCashPaymentRequest(
            endpoint: .cancelCashPaymentRequest(id: id),
            body: CashPaymentRequestDisputeBody(reason: reason)
        )
    }

    /// `reason` is the receiver's own words. The endpoint validates it as
    /// `nullable|string|max:255` (wepay
    /// app/Http/Controllers/Api/Payments/CashPaymentRequests/DisputeCashPaymentRequestController.php:21-24)
    /// and the action prefers it over the canned "Receiver disputed cash
    /// payment." (DisputeCashPaymentRequestAction.php:47). Posting no body at all
    /// meant the payer only ever read the server's own sentence.
    func disputeCashPaymentRequest(id: Int, reason: String? = nil) async -> Bool {
        await mutateCashPaymentRequest(
            endpoint: .disputeCashPaymentRequest(id: id),
            body: CashPaymentRequestDisputeBody(reason: reason)
        )
    }

    private func mutateCashPaymentRequest(
        endpoint: APIEndpoints.Path,
        body: Encodable? = nil
    ) async -> Bool {
        guard !isLoading else { return false }
        isLoading = true
        errorMessage = nil
        errorCode = nil

        do {
            let response: CashPaymentRequestResponse = try await apiClient.request(
                endpoint,
                method: "POST",
                body: body
            )
            upsertCashPaymentRequest(response.data)
            isLoading = false
            Analytics.track("cash_payment_request_updated")
            return true
        } catch {
            isLoading = false
            recordFailure(error, fallbackKey: "pay_cash_request_action_failed_message")
            Analytics.track("cash_payment_request_update_failed")
            return false
        }
    }

    private func upsertCashPaymentRequest(_ request: CashPaymentRequest) {
        // The row keeps its place in the store carrying the terminal status the
        // server just returned; that is what drops it out of the tab badge and out
        // of the group and Home notices, which this sheet has just written into.
        inboxStore?.adoptCashPaymentRequests([request])
        guard let execution else { return }
        var requests = execution.cashPaymentRequests ?? []
        if let index = requests.firstIndex(where: { $0.id == request.id }) {
            requests[index] = request
        } else {
            requests.append(request)
        }
        self.execution = execution.replacingCashPaymentRequests(requests)
    }
}

#if DEBUG
extension PayViewModel {
    func debugResolveExecuteIdempotencyKey(
        amount: Int?,
        mode: PayMode,
        target: PayTarget?,
        payCurrencyCode: String?,
        sourceCurrencyCode: String?,
        paymentChannel: PaymentChannel
    ) -> String {
        let fingerprint = ExecuteRequestFingerprint(
            input: PayOperationInput(
                selection: selection,
                amount: amount,
                mode: mode,
                target: target,
                payCurrencyCode: payCurrencyCode,
                sourceCurrencyCode: sourceCurrencyCode
            ),
            paymentChannel: paymentChannel
        )
        return executeIdempotencyStore.resolve(for: fingerprint)
    }

    func debugClearExecuteIdempotencyKey() {
        executeIdempotencyStore.clearAll()
    }
}
#endif
