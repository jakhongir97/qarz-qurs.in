import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("Payments Flow Requests and Idempotency")
@MainActor
struct PaymentsFlowTests {
    @Test("Unified preview request omits amount for all-mode when nil")
    func testUnifiedPreviewRequestOmitsNilAmount() throws {
        let request = UnifiedPayPreviewRequest(
            scopeType: .group,
            scopeId: 42,
            amount: nil,
            mode: .all,
            target: nil,
            payCurrencyCode: nil,
            sourceCurrencyCode: nil
        )

        let json = try encodedJSONObject(from: request)

        #expect(json["scope_type"] as? String == "group")
        #expect(json["scope_id"] as? Int == 42)
        #expect(json["mode"] as? String == "all")
        #expect(json["amount"] == nil)
    }

    @Test("Unified execute request encodes idempotency key and target")
    func testUnifiedExecuteRequestEncodesIdempotencyKey() throws {
        let request = UnifiedPayExecuteRequest(
            scopeType: .pair,
            scopeId: 7,
            amount: 12_500,
            mode: .target,
            target: PayTarget(sourceType: .expense, sourceId: 99),
            payCurrencyCode: "USD",
            sourceCurrencyCode: "UZS",
            idempotencyKey: "idem-abc-1"
        )

        let json = try encodedJSONObject(from: request)
        let target = try #require(json["target"] as? [String: Any])

        #expect(json["scope_type"] as? String == "pair")
        #expect(json["mode"] as? String == "target")
        #expect((json["amount"] as? String)?.isEmpty == false)
        #expect(json["idempotency_key"] as? String == "idem-abc-1")
        #expect(target["source_type"] as? Int == ObligationSourceType.expense.rawValue)
        #expect(target["source_id"] as? Int == 99)
    }

    @Test("Payment intent request encodes external payment method")
    func testPaymentIntentRequestEncoding() throws {
        let request = PaymentIntentRequest(
            method: .applePay,
            scopeType: .group,
            scopeId: 3,
            amount: 9_900,
            mode: .target,
            target: PayTarget(sourceType: .debt, sourceId: 101),
            payCurrencyCode: "USD",
            sourceCurrencyCode: "UZS"
        )

        let json = try encodedJSONObject(from: request)

        #expect(json["method"] as? String == "apple_pay")
        #expect(json["scope_type"] as? String == "group")
        #expect(json["mode"] as? String == "target")
        #expect((json["amount"] as? String)?.isEmpty == false)
    }

    @Test("Execute idempotency key is reused for same fingerprint and reset after clear")
    func testExecuteIdempotencyKeyReuseAndReset() {
        let viewModel = PayViewModel(scope: .group(77))
        let target = PayTarget(sourceType: .expense, sourceId: 111)

        let first = viewModel.debugResolveExecuteIdempotencyKey(
            amount: 20_000,
            mode: .target,
            target: target,
            payCurrencyCode: "USD",
            sourceCurrencyCode: "UZS"
        )

        let second = viewModel.debugResolveExecuteIdempotencyKey(
            amount: 20_000,
            mode: .target,
            target: target,
            payCurrencyCode: "USD",
            sourceCurrencyCode: "UZS"
        )

        let changedFingerprint = viewModel.debugResolveExecuteIdempotencyKey(
            amount: 21_000,
            mode: .target,
            target: target,
            payCurrencyCode: "USD",
            sourceCurrencyCode: "UZS"
        )

        viewModel.debugClearExecuteIdempotencyKey()

        let afterClear = viewModel.debugResolveExecuteIdempotencyKey(
            amount: 20_000,
            mode: .target,
            target: target,
            payCurrencyCode: "USD",
            sourceCurrencyCode: "UZS"
        )

        #expect(first == second)
        #expect(changedFingerprint != first)
        #expect(afterClear != first)
    }

    @Test("External intent terminal status classifier recognizes final states")
    func testExternalIntentTerminalStatusClassifier() {
        #expect(ExternalIntentStatusClassifier.isTerminal("succeeded"))
        #expect(ExternalIntentStatusClassifier.isTerminal(" Success "))
        #expect(ExternalIntentStatusClassifier.isTerminal("cancelled"))
        #expect(ExternalIntentStatusClassifier.isTerminal("expired"))

        #expect(!ExternalIntentStatusClassifier.isTerminal("pending"))
        #expect(!ExternalIntentStatusClassifier.isTerminal("processing"))
        #expect(!ExternalIntentStatusClassifier.isTerminal(""))
        #expect(!ExternalIntentStatusClassifier.isTerminal(nil))
    }

    @Test("External intent endpoint support always uses canonical payment intent route")
    func testExternalIntentEndpointSupportCanonicalRoute() {
        let applePayEndpoint = ExternalIntentEndpointSupport.statusEndpoint(
            paymentId: "pi_apple",
            method: .applePay
        )
        let localRedirectEndpoint = ExternalIntentEndpointSupport.statusEndpoint(
            paymentId: "pi_local",
            method: .localRedirect
        )
        let unknownMethodEndpoint = ExternalIntentEndpointSupport.statusEndpoint(
            paymentId: "pi_unknown",
            method: nil
        )

        #expect(applePayEndpoint.string == "/payments/intents/pi_apple")
        #expect(localRedirectEndpoint.string == "/payments/intents/pi_local")
        #expect(unknownMethodEndpoint.string == "/payments/intents/pi_unknown")
    }

    @Test("Pay flow amount support validates target mode and optional all mode")
    func testPayFlowAmountSupportValidation() {
        let missingTarget = PayFlowAmountSupport.requestAmount(
            mode: .target,
            amountText: "10",
            target: nil,
            requiresAmountForAllMode: false
        )
        #expect(missingTarget == .invalid(messageKey: "error_select_target"))

        let invalidTargetAmount = PayFlowAmountSupport.requestAmount(
            mode: .target,
            amountText: "0",
            target: PayTarget(sourceType: .debt, sourceId: 1),
            requiresAmountForAllMode: false
        )
        #expect(invalidTargetAmount == .invalid(messageKey: "enter_valid_amount"))

        let optionalAll = PayFlowAmountSupport.requestAmount(
            mode: .all,
            amountText: "",
            target: nil,
            requiresAmountForAllMode: false
        )
        #expect(optionalAll == .value(nil))

        let requiredAll = PayFlowAmountSupport.requestAmount(
            mode: .all,
            amountText: "",
            target: nil,
            requiresAmountForAllMode: true
        )
        #expect(requiredAll == .invalid(messageKey: "error_enter_amount"))
    }

    @Test("Pay flow target support syncs selected option with filtered list")
    func testPayFlowTargetSupportSyncSelection() {
        let options: [PayTargetOption] = [
            .init(
                sourceType: .expense,
                sourceId: 10,
                title: "Expense #10",
                subtitle: nil,
                remainingAmount: 1_000,
                createdAt: nil
            ),
            .init(
                sourceType: .debt,
                sourceId: 20,
                title: "Debt #20",
                subtitle: nil,
                remainingAmount: 2_000,
                createdAt: nil
            )
        ]

        let filtered = PayFlowTargetSupport.filteredOptions(
            targetOptions: options,
            targetType: .expense
        )
        #expect(filtered.count == 1)
        #expect(filtered.first?.sourceId == 10)

        let kept = PayFlowTargetSupport.syncedSelectedTargetOptionId(
            selectedTargetOptionId: filtered.first?.id,
            filteredTargetOptions: filtered
        )
        #expect(kept == filtered.first?.id)

        let fallback = PayFlowTargetSupport.syncedSelectedTargetOptionId(
            selectedTargetOptionId: "missing-id",
            filteredTargetOptions: filtered
        )
        #expect(fallback == filtered.first?.id)

        let cleared = PayFlowTargetSupport.syncedSelectedTargetOptionId(
            selectedTargetOptionId: filtered.first?.id,
            filteredTargetOptions: []
        )
        #expect(cleared == nil)
    }

    @Test("Pay flow feedback support recognizes nothing-to-pay and hides redundant error")
    func testPayFlowFeedbackSupportNothingToPay() throws {
        let preview = try decodedPreview(totalAllocated: 0, amountLeft: 0)
        #expect(
            PayFlowFeedbackSupport.isNothingToPay(
                preview: preview,
                errorMessage: "server says nothing_to_pay"
            )
        )

        let hiddenError = PayFlowFeedbackSupport.visibleErrorMessage(
            errorMessage: "payment.nothing_to_pay",
            isNothingToPayState: true
        )
        #expect(hiddenError == nil)

        let visibleError = PayFlowFeedbackSupport.visibleErrorMessage(
            errorMessage: "validation_failed",
            isNothingToPayState: false
        )
        #expect(visibleError == "validation_failed")
    }

    @Test("Pay flow currency support parses and normalizes supported codes")
    func testPayFlowCurrencySupportParsingAndSelection() {
        let parsed = PayFlowCurrencySupport.currencyOptions(from: " usd , UZS,usd,, EUR ")
        #expect(parsed == ["EUR", "USD", "UZS"])

        let defaultFallback = PayFlowCurrencySupport.currencyOptions(from: " , ")
        #expect(defaultFallback == ["UZS", "USD"])

        #expect(PayFlowCurrencySupport.selectedPayCurrencyCode(from: "DEFAULT") == nil)
        #expect(PayFlowCurrencySupport.selectedPayCurrencyCode(from: "usd") == "USD")
        #expect(PayFlowCurrencySupport.selectedSourceCurrencyCode(from: "AUTO") == nil)
        #expect(PayFlowCurrencySupport.selectedSourceCurrencyCode(from: "uzs") == "UZS")
    }

    private func encodedJSONObject<T: Encodable>(from value: T) throws -> [String: Any] {
        let data = try JSONEncoder().encode(value)
        return try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    private func decodedPreview(totalAllocated: Int, amountLeft: Int) throws -> PayPreviewResult {
        let payload: [String: Any] = [
            "allocations": [],
            "total_allocated": totalAllocated,
            "amount_left": amountLeft
        ]
        let data = try JSONSerialization.data(withJSONObject: payload)
        return try JSONDecoder().decode(PayPreviewResult.self, from: data)
    }
}
