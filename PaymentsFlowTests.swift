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
            sourceCurrencyCode: nil,
            settlementStrategy: .simplified
        )

        let json = try encodedJSONObject(from: request)

        #expect(json["scope_type"] as? String == "group")
        #expect(json["scope_id"] as? Int == 42)
        #expect(json["mode"] as? String == "all")
        #expect(json["amount"] == nil)
        #expect(json["strategy"] as? String == "simplified")
    }

    @Test("Pay operation input builds canonical payment requests")
    func testPayOperationInputBuildsCanonicalRequests() throws {
        let input = PayOperationInput(
            scope: .group(42),
            amount: 12_500,
            mode: .target,
            target: PayTarget(sourceType: .expense, sourceId: 99),
            payCurrencyCode: "USD",
            sourceCurrencyCode: "UZS",
            settlementStrategy: .pairwise
        )

        let previewJSON = try encodedJSONObject(from: input.makePreviewRequest())
        #expect(previewJSON["scope_type"] as? String == "group")
        #expect(previewJSON["scope_id"] as? Int == 42)
        #expect(previewJSON["mode"] as? String == "target")
        #expect(previewJSON["strategy"] as? String == "pairwise")

        let executeJSON = try encodedJSONObject(
            from: input.makeExecuteRequest(
                paymentChannel: .cashOffline,
                idempotencyKey: "idem-42"
            )
        )
        #expect(executeJSON["payment_channel"] as? String == "cash_offline")
        #expect(executeJSON["idempotency_key"] as? String == "idem-42")

        let paymentIntentJSON = try encodedJSONObject(from: try #require(input.makePaymentIntentRequest(method: .applePay)))
        #expect(paymentIntentJSON["method"] as? String == "apple_pay")
        #expect(paymentIntentJSON["currency_code"] as? String == "USD")

        let legacyApplePayJSON = try encodedJSONObject(from: try #require(input.makeLegacyApplePayIntentRequest()))
        #expect(legacyApplePayJSON["scope_type"] as? String == "group")
        #expect(legacyApplePayJSON["currency_code"] as? String == "USD")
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
        #expect(json["currency_code"] as? String == "USD")
        #expect(json["pay_currency_code"] as? String == "USD")
    }

    @Test("External intent decodes backend currency_code fallback")
    func testExternalIntentDecodesCurrencyCodeFallback() throws {
        let payload: [String: Any] = [
            "id": "pi_987",
            "method": "local_redirect",
            "status": "requires_action",
            "currency_code": "USD",
            "source_currency_code": "UZS"
        ]

        let data = try JSONSerialization.data(withJSONObject: payload)
        let intent = try JSONDecoder().decode(ExternalPaymentIntent.self, from: data)

        #expect(intent.id == "pi_987")
        #expect(intent.payCurrencyCode == "USD")
        #expect(intent.sourceCurrencyCode == "UZS")
    }

    @Test("External intent decodes Apple Pay Stripe fields")
    func testExternalIntentDecodesApplePayStripeFields() throws {
        let payload: [String: Any] = [
            "id": "pi_apple_1",
            "method": "apple_pay",
            "status": "requires_confirmation",
            "currency_code": "USD",
            "provider_intent_id": "pi_stripe_123",
            "client_secret": "pi_stripe_123_secret_456",
            "publishable_key": "pk_test_123",
            "merchant_label": "Qarz Qurs",
            "country_code": "UZ"
        ]

        let data = try JSONSerialization.data(withJSONObject: payload)
        let intent = try JSONDecoder().decode(ExternalPaymentIntent.self, from: data)

        #expect(intent.providerIntentId == "pi_stripe_123")
        #expect(intent.clientSecret == "pi_stripe_123_secret_456")
        #expect(intent.publishableKey == "pk_test_123")
        #expect(intent.merchantLabel == "Qarz Qurs")
        #expect(intent.countryCode == "UZ")
    }

    @Test("Payment channel support includes Apple Pay only when available")
    func testPayExecutionChannelSupportedCases() {
        #expect(
            PayExecutionChannel.supportedCases(applePayAvailable: false)
                == [.direct, .localRedirectIntent, .cashOffline]
        )
        #expect(
            PayExecutionChannel.supportedCases(applePayAvailable: true)
                == [.direct, .applePayIntent, .localRedirectIntent, .cashOffline]
        )
    }

    @Test("Preview decodes pay-currency totals used by Apple Pay")
    func testPreviewDecodesPayCurrencyTotals() throws {
        let preview = try decodedPreview(
            totalAllocated: 15_000,
            amountLeft: 0,
            extraFields: [
                "requested_pay_amount": "150.00",
                "total_allocated_pay_amount": "150.00",
                "amount_left_pay_amount": "0.00",
                "pay_currency_code": "USD",
                "source_currency_code": "UZS"
            ]
        )

        #expect(preview.requestedPayAmount == 15_000)
        #expect(preview.totalAllocatedPayAmount == 15_000)
        #expect(preview.amountLeftPayAmount == 0)
        #expect(preview.payCurrencyCode == "USD")
        #expect(preview.sourceCurrencyCode == "UZS")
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
        #expect(ExternalIntentStatusClassifier.isSucceeded("succeeded"))
        #expect(ExternalIntentStatusClassifier.isSucceeded(" settled "))
        #expect(!ExternalIntentStatusClassifier.isSucceeded("failed"))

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

    @Test("Pay flow feedback support keeps payable previews actionable when amount left is zero")
    func testPayFlowFeedbackSupportDoesNotTreatFullyAllocatedPreviewAsAlreadyPaid() throws {
        let preview = try decodedPreview(totalAllocated: 15_000, amountLeft: 0)

        #expect(
            !PayFlowFeedbackSupport.isNothingToPay(
                preview: preview,
                errorMessage: nil
            )
        )
    }

    @Test("Pay flow feedback support prefers real allocations over zeroed total_allocated")
    func testPayFlowFeedbackSupportPrefersAllocationsWhenBackendSummaryIsZero() throws {
        let preview = try decodedPreview(
            totalAllocated: 0,
            amountLeft: 0,
            allocations: [
                [
                    "obligation_id": 28,
                    "source_type": "debt",
                    "source_id": 28,
                    "creditor_id": 5,
                    "remaining_before": "150.00",
                    "allocate_amount": "150.00",
                    "remaining_after": "0.00"
                ]
            ]
        )

        #expect(PayFlowFeedbackSupport.hasExecutableAllocations(preview: preview))
        #expect(
            !PayFlowFeedbackSupport.isNothingToPay(
                preview: preview,
                errorMessage: nil
            )
        )
    }

    @Test("Pay flow execution support reuses actionable review previews")
    func testPayFlowExecutionSupportReusesReviewedPreview() throws {
        let preview = try decodedPreview(totalAllocated: 15_000, amountLeft: 0)

        #expect(
            !PayFlowExecutionSupport.requiresFreshPreview(
                stage: .review,
                preview: preview,
                errorMessage: nil
            )
        )
        #expect(
            PayFlowExecutionSupport.requiresFreshPreview(
                stage: .details,
                preview: preview,
                errorMessage: nil
            )
        )
    }

    @Test("Pay flow external intent support deduplicates local redirect URLs")
    func testPayFlowExternalIntentSupportDeduplicatesLocalRedirectURLs() throws {
        let intent = try decodedExternalIntent(
            id: "pi_local",
            method: "local_redirect",
            status: "requires_action",
            nextAction: ["url": "https://pay.example.test/checkout/pi_local"]
        )

        let first = PayFlowExternalIntentSupport.openRequest(
            intent: intent,
            lastOpenedURLKey: nil
        )
        #expect(first?.url.absoluteString == "https://pay.example.test/checkout/pi_local")
        #expect(first?.urlKey == "pi_local|https://pay.example.test/checkout/pi_local")

        let duplicate = PayFlowExternalIntentSupport.openRequest(
            intent: intent,
            lastOpenedURLKey: first?.urlKey
        )
        #expect(duplicate == nil)
    }

    @Test("Pay flow external intent support auto refreshes only active intents")
    func testPayFlowExternalIntentSupportAutoRefreshesOnlyActiveIntents() throws {
        let pendingIntent = try decodedExternalIntent(
            id: "pi_pending",
            method: "local_redirect",
            status: "requires_action",
            nextAction: ["url": "https://pay.example.test/checkout/pi_pending"]
        )
        let terminalIntent = try decodedExternalIntent(
            id: "pi_done",
            method: "local_redirect",
            status: "succeeded"
        )
        let applePayIntent = try decodedExternalIntent(
            id: "pi_apple",
            method: "apple_pay",
            status: "requires_confirmation",
            nextAction: ["url": "https://pay.example.test/checkout/pi_apple"]
        )

        #expect(PayFlowExternalIntentSupport.shouldAutoRefresh(intent: pendingIntent))
        #expect(!PayFlowExternalIntentSupport.shouldAutoRefresh(intent: terminalIntent))
        #expect(!PayFlowExternalIntentSupport.shouldAutoRefresh(intent: nil))
        #expect(
            PayFlowExternalIntentSupport.openRequest(
                intent: applePayIntent,
                lastOpenedURLKey: nil
            ) == nil
        )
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

    @Test("Pay flow form state consolidates defaults and resolved target selection")
    func testPayFlowFormStateConsolidatesDefaultsAndResolvedTargetSelection() {
        var state = PayFlowFormState(
            defaultMode: .all,
            fixedTarget: PayTarget(sourceType: .debt, sourceId: 30)
        )

        #expect(state.mode == .target)
        #expect(state.targetType == .debt)

        state.applyInitialSelections(
            availableExecutionChannels: [.direct, .localRedirectIntent],
            defaultAmount: 12_500,
            defaultPayCurrencyCode: "usd",
            defaultSourceCurrencyCode: "uzs",
            preferredPayCurrencyCode: "DEFAULT",
            currencyOptions: ["USD", "UZS"]
        )

        #expect(state.amountText == MoneyCodec.inputString(fromMinorUnits: 12_500))
        #expect(state.selectedPayCurrencyCode == "USD")
        #expect(state.selectedSourceCurrencyCode == "UZS")
        #expect(
            state.resolvedTarget(
                allowTargetSelection: true,
                fixedTarget: PayTarget(sourceType: .debt, sourceId: 30),
                selectedTargetOption: nil
            ) == PayTarget(sourceType: .debt, sourceId: 30)
        )

        let selectedOption = PayTargetOption(
            sourceType: .expense,
            sourceId: 88,
            title: "Expense #88",
            subtitle: nil,
            remainingAmount: 9_000,
            createdAt: nil
        )
        state.mode = .target
        #expect(
            state.resolvedTarget(
                allowTargetSelection: true,
                fixedTarget: nil,
                selectedTargetOption: selectedOption
            ) == selectedOption.target
        )

        state.stage = .review
        state.invalidateReviewStage()
        #expect(state.stage == .details)
    }

    @Test("Pay analytics support appends FX metadata consistently")
    func testPayAnalyticsSupportAppendsFXMetadata() throws {
        let input = PayOperationInput(
            scope: .pair(7),
            amount: nil,
            mode: .all,
            target: nil,
            payCurrencyCode: nil,
            sourceCurrencyCode: nil,
            settlementStrategy: .simplified
        )
        let preview = try decodedPreview(
            totalAllocated: 15_000,
            amountLeft: 0,
            extraFields: ["fx_rate": "11234.56"]
        )

        let successProperties = PayAnalyticsSupport.previewSuccessProperties(
            input: input,
            preview: preview
        )
        #expect(successProperties["mode"] == "all")
        #expect(successProperties["allocations"] == "0")
        #expect(successProperties["fx_locked"] == "true")
        #expect(successProperties["fx_rate"] == "11234.56")

        let failureProperties = PayAnalyticsSupport.previewFailureProperties(input: input)
        #expect(failureProperties["fx_locked"] == "false")
        #expect(failureProperties["fx_provider"] == "unknown")
    }

    private func encodedJSONObject<T: Encodable>(from value: T) throws -> [String: Any] {
        let data = try JSONEncoder().encode(value)
        return try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    private func decodedPreview(
        totalAllocated: Int,
        amountLeft: Int,
        allocations: [[String: Any]] = [],
        extraFields: [String: Any] = [:]
    ) throws -> PayPreviewResult {
        var payload: [String: Any] = [
            "allocations": allocations,
            "total_allocated": totalAllocated,
            "amount_left": amountLeft
        ]
        for (key, value) in extraFields {
            payload[key] = value
        }
        let data = try JSONSerialization.data(withJSONObject: payload)
        return try JSONDecoder().decode(PayPreviewResult.self, from: data)
    }

    private func decodedExternalIntent(
        id: String,
        method: String,
        status: String,
        nextAction: [String: Any]? = nil
    ) throws -> ExternalPaymentIntent {
        var payload: [String: Any] = [
            "id": id,
            "method": method,
            "status": status
        ]
        if let nextAction {
            payload["next_action"] = nextAction
        }
        let data = try JSONSerialization.data(withJSONObject: payload)
        return try JSONDecoder().decode(ExternalPaymentIntent.self, from: data)
    }
}
