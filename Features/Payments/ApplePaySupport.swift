import Foundation
import PassKit
import StripeApplePay
import StripePayments

struct ApplePayLineItem: Hashable {
    let label: String
    let amount: Int
}

struct ApplePaySheetConfiguration: Hashable {
    let merchantIdentifier: String
    let merchantLabel: String
    let countryCode: String
    let currencyCode: String
    let lineItems: [ApplePayLineItem]

    var totalAmount: Int {
        lineItems.last?.amount ?? 0
    }
}

enum ApplePayIntegrationError: LocalizedError {
    case unavailable
    case missingMerchantIdentifier
    case missingClientSecret
    case missingPublishableKey

    var errorDescription: String? {
        switch self {
        case .unavailable:
            return "apple_pay_unavailable_error".localized
        case .missingMerchantIdentifier:
            return "apple_pay_missing_merchant_error".localized
        case .missingClientSecret:
            return "apple_pay_missing_client_secret_error".localized
        case .missingPublishableKey:
            return "apple_pay_missing_publishable_key_error".localized
        }
    }
}

enum ApplePaySupport {
    private static let merchantIdentifierKey = "APPLE_PAY_MERCHANT_ID"
    private static let merchantLabelKey = "APPLE_PAY_MERCHANT_LABEL"
    private static let countryCodeKey = "APPLE_PAY_COUNTRY_CODE"

    static func configuredMerchantIdentifier(bundle: Bundle = .main) -> String? {
        normalizedString(bundle.object(forInfoDictionaryKey: merchantIdentifierKey) as? String)
    }

    static func configuredMerchantLabel(bundle: Bundle = .main) -> String {
        normalizedString(bundle.object(forInfoDictionaryKey: merchantLabelKey) as? String)
            ?? normalizedString(bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
            ?? normalizedString(bundle.object(forInfoDictionaryKey: "CFBundleName") as? String)
            ?? "Qarz Qurs"
    }

    static func configuredCountryCode(bundle: Bundle = .main) -> String {
        normalizedString(bundle.object(forInfoDictionaryKey: countryCodeKey) as? String) ?? "UZ"
    }

    static func isAvailable(bundle: Bundle = .main) -> Bool {
        guard configuredMerchantIdentifier(bundle: bundle) != nil else {
            return false
        }
        return PKPaymentAuthorizationController.canMakePayments()
    }

    static func buildSheetConfiguration(
        preview: PayPreviewResult,
        targetTitle: String?,
        bundle: Bundle = .main
    ) throws -> ApplePaySheetConfiguration {
        guard let merchantIdentifier = configuredMerchantIdentifier(bundle: bundle) else {
            throw ApplePayIntegrationError.missingMerchantIdentifier
        }

        let currencyCode =
            MoneyCodec.normalizedCurrencyCode(preview.payCurrencyCode)
            ?? MoneyCodec.normalizedCurrencyCode(preview.sourceCurrencyCode)
            ?? "UZS"
        let merchantLabel = configuredMerchantLabel(bundle: bundle)
        let payableAmount = preview.totalAllocatedPayAmount ?? preview.totalAllocated
        let detailLabel =
            normalizedString(targetTitle)
            ?? "title_send_payment".localized

        return ApplePaySheetConfiguration(
            merchantIdentifier: merchantIdentifier,
            merchantLabel: merchantLabel,
            countryCode: configuredCountryCode(bundle: bundle),
            currencyCode: currencyCode,
            lineItems: [
                ApplePayLineItem(label: detailLabel, amount: payableAmount),
                ApplePayLineItem(label: merchantLabel, amount: payableAmount),
            ]
        )
    }

    static func makePaymentRequest(from configuration: ApplePaySheetConfiguration) -> PKPaymentRequest {
        let paymentRequest = StripeAPI.paymentRequest(
            withMerchantIdentifier: configuration.merchantIdentifier,
            country: configuration.countryCode,
            currency: configuration.currencyCode
        )
        paymentRequest.requiredBillingContactFields = []
        paymentRequest.requiredShippingContactFields = []
        paymentRequest.paymentSummaryItems = configuration.lineItems.map { item in
            PKPaymentSummaryItem(
                label: item.label,
                amount: NSDecimalNumber(string: MoneyCodec.decimalString(fromMinorUnits: item.amount))
            )
        }
        return paymentRequest
    }

    private static func normalizedString(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let normalized = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return normalized.isEmpty ? nil : normalized
    }
}

@MainActor
final class ApplePayController: NSObject, ObservableObject, ApplePayContextDelegate {
    private var activeContext: STPApplePayContext?
    private var createIntent: (() async throws -> ExternalPaymentIntent)?
    private var completion: ((STPApplePayContext.PaymentStatus, ExternalPaymentIntent?, Error?) -> Void)?
    private var latestIntent: ExternalPaymentIntent?

    func present(
        configuration: ApplePaySheetConfiguration,
        createIntent: @escaping () async throws -> ExternalPaymentIntent,
        completion: @escaping (STPApplePayContext.PaymentStatus, ExternalPaymentIntent?, Error?) -> Void
    ) throws {
        guard ApplePaySupport.isAvailable() else {
            throw ApplePayIntegrationError.unavailable
        }

        let paymentRequest = ApplePaySupport.makePaymentRequest(from: configuration)
        guard let context = STPApplePayContext(paymentRequest: paymentRequest, delegate: self) else {
            throw ApplePayIntegrationError.unavailable
        }

        self.activeContext = context
        self.createIntent = createIntent
        self.completion = completion
        latestIntent = nil

        context.presentApplePay()
    }

    func applePayContext(
        _ context: STPApplePayContext,
        didCreatePaymentMethod paymentMethod: StripeAPI.PaymentMethod,
        paymentInformation: PKPayment
    ) async throws -> String {
        guard let createIntent else {
            throw ApplePayIntegrationError.unavailable
        }

        let intent = try await createIntent()
        latestIntent = intent

        guard let publishableKey = intent.publishableKey?.trimmingCharacters(in: .whitespacesAndNewlines),
              !publishableKey.isEmpty else {
            throw ApplePayIntegrationError.missingPublishableKey
        }
        guard let clientSecret = intent.clientSecret?.trimmingCharacters(in: .whitespacesAndNewlines),
              !clientSecret.isEmpty else {
            throw ApplePayIntegrationError.missingClientSecret
        }

        context.apiClient = STPAPIClient(publishableKey: publishableKey)
        return clientSecret
    }

    func applePayContext(
        _ context: STPApplePayContext,
        didCompleteWith status: STPApplePayContext.PaymentStatus,
        error: Error?
    ) {
        completion?(status, latestIntent, error)
        cleanup()
    }

    private func cleanup() {
        activeContext = nil
        createIntent = nil
        completion = nil
        latestIntent = nil
    }
}
