import Foundation

struct PayTargetOption: Identifiable, Hashable {
    let sourceType: ObligationSourceType
    let sourceId: Int
    let title: String
    let subtitle: String?
    let remainingAmount: Int
    let createdAt: String?

    var id: String { "\(sourceType.rawValue)-\(sourceId)" }

    var target: PayTarget {
        PayTarget(sourceType: sourceType, sourceId: sourceId)
    }
}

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
        sourceCurrencyCode: String?
    ) async -> Bool {
        guard !isLoading else { return false }
        isLoading = true
        errorMessage = nil
        do {
            let request = UnifiedPayPreviewRequest(
                scopeType: PayScopeType(scope: scope),
                scopeId: scope.id,
                amount: amount,
                mode: mode,
                target: target,
                payCurrencyCode: payCurrencyCode,
                sourceCurrencyCode: sourceCurrencyCode
            )
            let response: APIResponse<PayPreviewResult> = try await apiClient.request(
                .unifiedPayPreview,
                method: "POST",
                body: request
            )
            preview = response.data
            isLoading = false
            Analytics.track(
                "pay_preview_success",
                properties: ["mode": mode.rawValue, "allocations": "\(response.data.allocations.count)"]
            )
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            Analytics.track("pay_preview_failed", properties: ["mode": mode.rawValue])
            return false
        }
    }

    func executePay(
        amount: Int?,
        mode: PayMode,
        target: PayTarget?,
        payCurrencyCode: String?,
        sourceCurrencyCode: String?
    ) async -> Bool {
        guard !isLoading else { return false }
        isLoading = true
        errorMessage = nil
        let requestFingerprint = ExecuteRequestFingerprint(
            scope: scope,
            amount: amount,
            mode: mode,
            target: target,
            payCurrencyCode: payCurrencyCode,
            sourceCurrencyCode: sourceCurrencyCode
        )
        let idempotencyKey = executeIdempotencyStore.resolve(for: requestFingerprint)
        do {
            let request = UnifiedPayExecuteRequest(
                scopeType: PayScopeType(scope: scope),
                scopeId: scope.id,
                amount: amount,
                mode: mode,
                target: target,
                payCurrencyCode: payCurrencyCode,
                sourceCurrencyCode: sourceCurrencyCode,
                idempotencyKey: idempotencyKey
            )
            let response: APIResponse<PayExecutionResult> = try await apiClient.request(
                .unifiedPayExecute,
                method: "POST",
                body: request
            )
            execution = response.data
            executeIdempotencyStore.clear()
            isLoading = false
            Analytics.track("pay_execute_success", properties: ["mode": mode.rawValue])
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            Analytics.track("pay_execute_failed", properties: ["mode": mode.rawValue])
            return false
        }
    }

    func createExternalIntent(
        amount: Int,
        mode: PayMode,
        target: PayTarget?,
        payCurrencyCode: String?,
        sourceCurrencyCode: String?,
        method: ExternalPaymentMethod
    ) async -> Bool {
        guard !isLoading else { return false }
        isLoading = true
        errorMessage = nil

        do {
            let response: APIResponse<ExternalPaymentIntent>
            let request = PaymentIntentRequest(
                method: method,
                scopeType: PayScopeType(scope: scope),
                scopeId: scope.id,
                amount: amount,
                mode: mode,
                target: target,
                payCurrencyCode: payCurrencyCode,
                sourceCurrencyCode: sourceCurrencyCode
            )
            if method == .applePay && APIEndpoints.useLegacyApplePayIntentEndpoint {
                let legacyRequest = ApplePayIntentRequest(
                    scopeType: request.scopeType,
                    scopeId: request.scopeId,
                    amount: request.amount,
                    mode: request.mode,
                    target: request.target,
                    payCurrencyCode: request.payCurrencyCode,
                    sourceCurrencyCode: request.sourceCurrencyCode
                )
                response = try await apiClient.request(.createApplePayIntent, method: "POST", body: legacyRequest)
            } else {
                response = try await apiClient.request(.createPaymentIntent, method: "POST", body: request)
            }

            externalIntent = response.data
            lastExternalIntentMethod = method
            isLoading = false
            Analytics.track("pay_external_intent_created", properties: ["method": method.rawValue])
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            Analytics.track("pay_external_intent_failed", properties: ["method": method.rawValue])
            return false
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
            errorMessage = error.localizedDescription
            Analytics.track("pay_external_intent_status_failed", properties: ["method": methodValue])
            return false
        }
    }

}

#if DEBUG
extension PayViewModel {
    func debugResolveExecuteIdempotencyKey(
        amount: Int?,
        mode: PayMode,
        target: PayTarget?,
        payCurrencyCode: String?,
        sourceCurrencyCode: String?
    ) -> String {
        let fingerprint = ExecuteRequestFingerprint(
            scope: scope,
            amount: amount,
            mode: mode,
            target: target,
            payCurrencyCode: payCurrencyCode,
            sourceCurrencyCode: sourceCurrencyCode
        )
        return executeIdempotencyStore.resolve(for: fingerprint)
    }

    func debugClearExecuteIdempotencyKey() {
        executeIdempotencyStore.clear()
    }
}
#endif
