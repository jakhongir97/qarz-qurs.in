import Foundation

@MainActor
class PayViewModel: ObservableObject {
    @Published var preview: PayPreviewResult?
    @Published var execution: PayExecutionResult?
    @Published var isLoading = false
    @Published var errorMessage: String?

    let scope: ScopeContext

    init(scope: ScopeContext) {
        self.scope = scope
    }

    func previewPay(amount: Int?, mode: PayMode, target: PayTarget?) async -> Bool {
        isLoading = true
        errorMessage = nil
        do {
            let request = UnifiedPayPreviewRequest(
                scopeType: PayScopeType(scope: scope),
                scopeId: scope.id,
                amount: amount,
                mode: mode,
                target: target
            )
            let response: APIResponse<PayPreviewResult> = try await APIClient.shared.request(previewEndpoint(), method: "POST", body: request)
            preview = response.data
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            return false
        }
    }

    func executePay(amount: Int?, mode: PayMode, target: PayTarget?) async -> Bool {
        isLoading = true
        errorMessage = nil
        do {
            let request = UnifiedPayExecuteRequest(
                scopeType: PayScopeType(scope: scope),
                scopeId: scope.id,
                amount: amount,
                mode: mode,
                target: target,
                idempotencyKey: nil
            )
            let response: APIResponse<PayExecutionResult> = try await APIClient.shared.request(executeEndpoint(), method: "POST", body: request)
            execution = response.data
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            return false
        }
    }

    private func previewEndpoint() -> APIEndpoints.Path {
        .unifiedPayPreview
    }

    private func executeEndpoint() -> APIEndpoints.Path {
        .unifiedPayExecute
    }
}
