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
    /// Whether a `/me/balances` fetch has ever finished on this sheet.
    ///
    /// `isLoadingTargets` alone cannot answer "did this fail?": it is still false
    /// on the very first body pass, because `onAppear` starts the fetch only after
    /// that pass. A fixed-target sheet that treats "no option and not loading" as a
    /// failure would therefore flash an error banner for one frame on every open.
    @Published private(set) var didAttemptTargetLoad = false

    let scope: ScopeContext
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

    var reviewedSnapshot: PayReviewedSnapshot? {
        reviewState.reviewedSnapshot
    }

    var preview: PayPreviewResult? {
        reviewedSnapshot?.preview
    }

    init(
        scope: ScopeContext,
        apiClient: APIClient = .shared,
        inboxStore: CashPaymentRequestInboxStore? = nil
    ) {
        self.scope = scope
        self.apiClient = apiClient
        self.inboxStore = inboxStore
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
            let response: APIResponse<MeBalancesData> = try await apiClient.request(.meBalances(type: .pay))
            targetOptions = PayTargetOptionsSupport.build(from: response.data.items, scope: scope)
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
                scope: scope,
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
            let response: APIResponse<PayPreviewResult> = try await apiClient.request(
                .unifiedPayPreview,
                method: "POST",
                body: input.makePreviewRequest()
            )
            isLoading = false
            guard reviewState.accept(response.data, for: requestRevision) != nil else {
                return false
            }
            Analytics.track(
                "pay_preview_success",
                properties: PayAnalyticsSupport.previewSuccessProperties(
                    input: input,
                    preview: response.data
                )
            )
            return true
        } catch {
            isLoading = false
            guard reviewState.isCurrent(requestRevision) else { return false }
            recordFailure(error, fallbackKey: "pay_preview_failed_message")
            Analytics.track(
                "pay_preview_failed",
                properties: PayAnalyticsSupport.previewFailureProperties(input: input)
            )
            return false
        }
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
        let reviewedInput = reviewedSnapshot.input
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
                scope: scope,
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
