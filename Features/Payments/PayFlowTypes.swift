import Foundation

enum PayExecutionChannel: String, CaseIterable, Identifiable {
    case direct
    case applePayIntent
    case localRedirectIntent
    case cashOffline

    static func supportedCases(applePayAvailable: Bool) -> [PayExecutionChannel] {
        if applePayAvailable {
            return [.direct, .applePayIntent, .localRedirectIntent, .cashOffline]
        }
        return [.direct, .localRedirectIntent, .cashOffline]
    }

    var id: String { rawValue }

    var title: String {
        switch self {
        case .direct:
            return "pay_channel_direct".localized
        case .applePayIntent:
            return "pay_channel_apple_pay_intent".localized
        case .localRedirectIntent:
            return "pay_channel_local_redirect_intent".localized
        case .cashOffline:
            return "pay_channel_cash_offline".localized
        }
    }

    var actionTitle: String {
        switch self {
        case .direct:
            return "button_pay_now".localized
        case .applePayIntent:
            return "pay_action_create_apple_pay_intent".localized
        case .localRedirectIntent:
            return "pay_action_create_redirect_intent".localized
        case .cashOffline:
            return "pay_action_record_cash_payment".localized
        }
    }

    var requiresAmountForAllMode: Bool {
        switch self {
        case .direct:
            return false
        case .applePayIntent, .localRedirectIntent, .cashOffline:
            return true
        }
    }

    var paymentChannel: PaymentChannel {
        switch self {
        case .direct:
            return .direct
        case .applePayIntent:
            return .applePay
        case .localRedirectIntent:
            return .localRedirect
        case .cashOffline:
            return .cashOffline
        }
    }
}

struct PayFlowDebugSeed {
    let autoFocusAmountField: Bool

    init(autoFocusAmountField: Bool = false) {
        self.autoFocusAmountField = autoFocusAmountField
    }
}
