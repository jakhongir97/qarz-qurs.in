import Foundation

@MainActor
class PayViewModel: ObservableObject {
    @Published var preview: PayPreviewResult?
    @Published var execution: PayExecutionResult?
    @Published var externalIntent: ExternalPaymentIntent?
    @Published var isLoading = false
    @Published var isLoadingIntentStatus = false
    @Published var errorMessage: String?
    @Published var targetOptions: [PayTargetOption] = []
    @Published var isLoadingTargets = false
    @Published var targetLoadError: String?

    let scope: ScopeContext
    private let apiClient: APIClient
    private var lastExternalIntentMethod: ExternalPaymentMethod?
    private var executeIdempotencyStore = ExecuteIdempotencyStore()

    init(scope: ScopeContext, apiClient: APIClient = .shared) {
        self.scope = scope
        self.apiClient = apiClient
    }

    func resetTransientState(clearPreview: Bool = true) {
        if clearPreview {
            preview = nil
        }
        execution = nil
        externalIntent = nil
        errorMessage = nil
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
            Analytics.track("pay_targets_loaded", properties: ["count": "\(targetOptions.count)"])
        } catch {
            isLoadingTargets = false
            targetLoadError = ErrorMessageResolver.readableMessage(for: error)
            Analytics.track("pay_targets_load_failed")
        }
    }

    func previewPay(
        amount: Int?,
        mode: PayMode,
        target: PayTarget?,
        payCurrencyCode: String?,
        sourceCurrencyCode: String?,
        settlementStrategy: SettlementStrategy = .simplified
    ) async -> Bool {
        await previewPay(
            input: PayOperationInput(
                scope: scope,
                amount: amount,
                mode: mode,
                target: target,
                payCurrencyCode: payCurrencyCode,
                sourceCurrencyCode: sourceCurrencyCode,
                settlementStrategy: settlementStrategy
            )
        )
    }

    func previewPay(input: PayOperationInput) async -> Bool {
        guard !isLoading else { return false }
        isLoading = true
        errorMessage = nil
        do {
            let response: APIResponse<PayPreviewResult> = try await apiClient.request(
                .unifiedPayPreview,
                method: "POST",
                body: input.makePreviewRequest()
            )
            preview = response.data
            isLoading = false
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
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
            Analytics.track(
                "pay_preview_failed",
                properties: PayAnalyticsSupport.previewFailureProperties(input: input)
            )
            return false
        }
    }

    func executePay(
        amount: Int?,
        mode: PayMode,
        target: PayTarget?,
        payCurrencyCode: String?,
        sourceCurrencyCode: String?,
        settlementStrategy: SettlementStrategy = .simplified,
        paymentChannel: PaymentChannel = .direct
    ) async -> Bool {
        await executePay(
            input: PayOperationInput(
                scope: scope,
                amount: amount,
                mode: mode,
                target: target,
                payCurrencyCode: payCurrencyCode,
                sourceCurrencyCode: sourceCurrencyCode,
                settlementStrategy: settlementStrategy
            ),
            paymentChannel: paymentChannel
        )
    }

    func executePay(
        input: PayOperationInput,
        paymentChannel: PaymentChannel = .direct
    ) async -> Bool {
        guard !isLoading else { return false }
        isLoading = true
        errorMessage = nil
        let requestFingerprint = ExecuteRequestFingerprint(input: input, paymentChannel: paymentChannel)
        let idempotencyKey = executeIdempotencyStore.resolve(for: requestFingerprint)
        do {
            let response: APIResponse<PayExecutionResult> = try await apiClient.request(
                .unifiedPayExecute,
                method: "POST",
                body: input.makeExecuteRequest(
                    paymentChannel: paymentChannel,
                    idempotencyKey: idempotencyKey
                )
            )
            execution = response.data
            executeIdempotencyStore.clear()
            isLoading = false
            Analytics.track(
                "pay_execute_success",
                properties: PayAnalyticsSupport.executionProperties(
                    input: input,
                    paymentChannel: paymentChannel,
                    fxRate: preview?.fxRate
                )
            )
            return true
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
            Analytics.track(
                "pay_execute_failed",
                properties: PayAnalyticsSupport.executionProperties(
                    input: input,
                    paymentChannel: paymentChannel,
                    fxRate: preview?.fxRate
                )
            )
            return false
        }
    }

    func createExternalIntent(
        amount: Int,
        mode: PayMode,
        target: PayTarget?,
        payCurrencyCode: String?,
        sourceCurrencyCode: String?,
        method: ExternalPaymentMethod,
        settlementStrategy: SettlementStrategy = .simplified
    ) async -> Bool {
        await createExternalIntent(
            input: PayOperationInput(
                scope: scope,
                amount: amount,
                mode: mode,
                target: target,
                payCurrencyCode: payCurrencyCode,
                sourceCurrencyCode: sourceCurrencyCode,
                settlementStrategy: settlementStrategy
            ),
            method: method
        )
    }

    func createExternalIntent(
        input: PayOperationInput,
        method: ExternalPaymentMethod
    ) async -> Bool {
        do {
            _ = try await createExternalIntentResult(input: input, method: method)
            return true
        } catch {
            return false
        }
    }

    func createExternalIntentResult(
        amount: Int,
        mode: PayMode,
        target: PayTarget?,
        payCurrencyCode: String?,
        sourceCurrencyCode: String?,
        method: ExternalPaymentMethod,
        settlementStrategy: SettlementStrategy = .simplified
    ) async throws -> ExternalPaymentIntent {
        try await createExternalIntentResult(
            input: PayOperationInput(
                scope: scope,
                amount: amount,
                mode: mode,
                target: target,
                payCurrencyCode: payCurrencyCode,
                sourceCurrencyCode: sourceCurrencyCode,
                settlementStrategy: settlementStrategy
            ),
            method: method
        )
    }

    func createExternalIntentResult(
        input: PayOperationInput,
        method: ExternalPaymentMethod
    ) async throws -> ExternalPaymentIntent {
        guard !isLoading else {
            throw APIError.serverError("request_in_progress_error".localized)
        }
        isLoading = true
        errorMessage = nil

        do {
            let response: APIResponse<ExternalPaymentIntent>
            if method == .applePay && APIEndpoints.useLegacyApplePayIntentEndpoint {
                guard let legacyRequest = input.makeLegacyApplePayIntentRequest() else {
                    throw APIError.serverError("enter_valid_amount".localized)
                }
                response = try await apiClient.request(.createApplePayIntent, method: "POST", body: legacyRequest)
            } else {
                guard let request = input.makePaymentIntentRequest(method: method) else {
                    throw APIError.serverError("enter_valid_amount".localized)
                }
                response = try await apiClient.request(.createPaymentIntent, method: "POST", body: request)
            }

            externalIntent = response.data
            lastExternalIntentMethod = method
            isLoading = false
            Analytics.track(
                "pay_external_intent_created",
                properties: PayAnalyticsSupport.externalIntentProperties(
                    method: method,
                    settlementStrategy: input.settlementStrategy,
                    fxRate: preview?.fxRate
                )
            )
            return response.data
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
            Analytics.track(
                "pay_external_intent_failed",
                properties: PayAnalyticsSupport.externalIntentProperties(
                    method: method,
                    settlementStrategy: input.settlementStrategy,
                    fxRate: preview?.fxRate
                )
            )
            throw error
        }
    }

    func refreshExternalIntentStatus() async -> Bool {
        guard !isLoadingIntentStatus else { return false }
        guard let intent = externalIntent else { return false }

        let method = intent.method ?? lastExternalIntentMethod
        let methodValue = method?.rawValue ?? "unknown"

        isLoadingIntentStatus = true
        do {
            let endpoint = ExternalIntentEndpointSupport.statusEndpoint(paymentId: intent.id, method: method)
            let response: APIResponse<ExternalPaymentIntent> = try await apiClient.request(endpoint)
            externalIntent = response.data
            if let resolvedMethod = response.data.method {
                lastExternalIntentMethod = resolvedMethod
            }
            isLoadingIntentStatus = false
            let resolvedMethodValue = response.data.method?.rawValue ?? methodValue
            Analytics.track("pay_external_intent_status_success", properties: ["method": resolvedMethodValue])
            return true
        } catch {
            isLoadingIntentStatus = false
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
            Analytics.track("pay_external_intent_status_failed", properties: ["method": methodValue])
            return false
        }
    }

    func confirmCashPaymentRequest(id: Int) async -> Bool {
        await mutateCashPaymentRequest(endpoint: .confirmCashPaymentRequest(id: id))
    }

    func cancelCashPaymentRequest(id: Int) async -> Bool {
        await mutateCashPaymentRequest(endpoint: .cancelCashPaymentRequest(id: id))
    }

    func disputeCashPaymentRequest(id: Int) async -> Bool {
        await mutateCashPaymentRequest(endpoint: .disputeCashPaymentRequest(id: id))
    }

    private func mutateCashPaymentRequest(endpoint: APIEndpoints.Path) async -> Bool {
        guard !isLoading else { return false }
        isLoading = true
        errorMessage = nil

        do {
            let response: CashPaymentRequestResponse = try await apiClient.request(endpoint, method: "POST")
            upsertCashPaymentRequest(response.data)
            isLoading = false
            Analytics.track("cash_payment_request_updated")
            return true
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
            Analytics.track("cash_payment_request_update_failed")
            return false
        }
    }

    private func upsertCashPaymentRequest(_ request: CashPaymentRequest) {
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
        settlementStrategy: SettlementStrategy = .simplified,
        paymentChannel: PaymentChannel = .direct
    ) -> String {
        let fingerprint = ExecuteRequestFingerprint(
            input: PayOperationInput(
                scope: scope,
                amount: amount,
                mode: mode,
                target: target,
                payCurrencyCode: payCurrencyCode,
                sourceCurrencyCode: sourceCurrencyCode,
                settlementStrategy: settlementStrategy
            ),
            paymentChannel: paymentChannel
        )
        return executeIdempotencyStore.resolve(for: fingerprint)
    }

    func debugClearExecuteIdempotencyKey() {
        executeIdempotencyStore.clear()
    }
}
#endif
