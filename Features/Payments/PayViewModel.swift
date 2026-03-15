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
        sourceCurrencyCode: String?,
        settlementStrategy: SettlementStrategy = .simplified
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
                sourceCurrencyCode: sourceCurrencyCode,
                settlementStrategy: settlementStrategy
            )
            let response: APIResponse<PayPreviewResult> = try await apiClient.request(
                .unifiedPayPreview,
                method: "POST",
                body: request
            )
            preview = response.data
            isLoading = false
            let properties = [
                "mode": mode.rawValue,
                "allocations": "\(response.data.allocations.count)",
                "settlement_strategy": settlementStrategy.rawValue
            ].merging(fxAnalyticsProperties(fxRate: response.data.fxRate), uniquingKeysWith: { _, new in new })
            Analytics.track(
                "pay_preview_success",
                properties: properties
            )
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            let properties = [
                "mode": mode.rawValue,
                "settlement_strategy": settlementStrategy.rawValue
            ].merging(fxAnalyticsProperties(fxRate: nil), uniquingKeysWith: { _, new in new })
            Analytics.track(
                "pay_preview_failed",
                properties: properties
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
        guard !isLoading else { return false }
        isLoading = true
        errorMessage = nil
        let requestFingerprint = ExecuteRequestFingerprint(
            scope: scope,
            amount: amount,
            mode: mode,
            target: target,
            payCurrencyCode: payCurrencyCode,
            sourceCurrencyCode: sourceCurrencyCode,
            settlementStrategy: settlementStrategy,
            paymentChannel: paymentChannel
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
                settlementStrategy: settlementStrategy,
                paymentChannel: paymentChannel,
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
            let properties = [
                "mode": mode.rawValue,
                "settlement_strategy": settlementStrategy.rawValue,
                "payment_channel": paymentChannel.rawValue
            ].merging(fxAnalyticsProperties(fxRate: preview?.fxRate), uniquingKeysWith: { _, new in new })
            Analytics.track(
                "pay_execute_success",
                properties: properties
            )
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            let properties = [
                "mode": mode.rawValue,
                "settlement_strategy": settlementStrategy.rawValue,
                "payment_channel": paymentChannel.rawValue
            ].merging(fxAnalyticsProperties(fxRate: preview?.fxRate), uniquingKeysWith: { _, new in new })
            Analytics.track(
                "pay_execute_failed",
                properties: properties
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
        do {
            _ = try await createExternalIntentResult(
                amount: amount,
                mode: mode,
                target: target,
                payCurrencyCode: payCurrencyCode,
                sourceCurrencyCode: sourceCurrencyCode,
                method: method,
                settlementStrategy: settlementStrategy
            )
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
        guard !isLoading else {
            throw APIError.serverError("request_in_progress_error".localized)
        }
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
                sourceCurrencyCode: sourceCurrencyCode,
                settlementStrategy: settlementStrategy
            )
            if method == .applePay && APIEndpoints.useLegacyApplePayIntentEndpoint {
                let legacyRequest = ApplePayIntentRequest(
                    scopeType: request.scopeType,
                    scopeId: request.scopeId,
                    amount: request.amount,
                    mode: request.mode,
                    target: request.target,
                    payCurrencyCode: request.payCurrencyCode,
                    sourceCurrencyCode: request.sourceCurrencyCode,
                    settlementStrategy: request.settlementStrategy
                )
                response = try await apiClient.request(.createApplePayIntent, method: "POST", body: legacyRequest)
            } else {
                response = try await apiClient.request(.createPaymentIntent, method: "POST", body: request)
            }

            externalIntent = response.data
            lastExternalIntentMethod = method
            isLoading = false
            let properties = [
                "method": method.rawValue,
                "settlement_strategy": settlementStrategy.rawValue
            ].merging(fxAnalyticsProperties(fxRate: preview?.fxRate), uniquingKeysWith: { _, new in new })
            Analytics.track(
                "pay_external_intent_created",
                properties: properties
            )
            return response.data
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            let properties = [
                "method": method.rawValue,
                "settlement_strategy": settlementStrategy.rawValue
            ].merging(fxAnalyticsProperties(fxRate: preview?.fxRate), uniquingKeysWith: { _, new in new })
            Analytics.track(
                "pay_external_intent_failed",
                properties: properties
            )
            throw error
        }
    }

    private func fxAnalyticsProperties(fxRate: String?) -> [String: String] {
        let normalizedRate = fxRate?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .nonEmpty
        var properties: [String: String] = [
            "fx_locked": normalizedRate == nil ? "false" : "true",
            "fx_provider": "unknown"
        ]
        if let normalizedRate {
            properties["fx_rate"] = normalizedRate
        }
        return properties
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

private extension String {
    var nonEmpty: String? {
        isEmpty ? nil : self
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
            scope: scope,
            amount: amount,
            mode: mode,
            target: target,
            payCurrencyCode: payCurrencyCode,
            sourceCurrencyCode: sourceCurrencyCode,
            settlementStrategy: settlementStrategy,
            paymentChannel: paymentChannel
        )
        return executeIdempotencyStore.resolve(for: fingerprint)
    }

    func debugClearExecuteIdempotencyKey() {
        executeIdempotencyStore.clear()
    }
}
#endif
