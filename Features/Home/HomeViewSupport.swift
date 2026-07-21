import SwiftUI

struct ToolbarLogoFrameKey: PreferenceKey {
    static var defaultValue: CGRect? = nil

    static func reduce(value: inout CGRect?, nextValue: () -> CGRect?) {
        if let next = nextValue() {
            value = next
        }
    }
}

struct HomeActivityMetrics {
    var oweMeCount = 0
    var iOweCount = 0
}

enum HomeBalancePolarity {
    case receivable
    case payable
    case settled

    init(netMinorUnits: Int) {
        if netMinorUnits > 0 {
            self = .receivable
        } else if netMinorUnits < 0 {
            self = .payable
        } else {
            self = .settled
        }
    }

    var title: String {
        switch self {
        case .receivable:
            return "home_balance_receivable".localized
        case .payable:
            return "home_balance_payable".localized
        case .settled:
            return "home_balance_settled".localized
        }
    }

    var systemImage: String {
        switch self {
        case .receivable:
            return "arrow.down.left.circle.fill"
        case .payable:
            return "arrow.up.right.circle.fill"
        case .settled:
            return "checkmark.circle"
        }
    }

    var color: Color {
        switch self {
        case .receivable:
            return AppColors.moneyPositive
        case .payable:
            return AppColors.moneyNegative
        case .settled:
            return .secondary
        }
    }
}

struct HomeQuickPayRequest: Identifiable {
    let id = UUID()
    let scope: ScopeContext
    let target: PayTarget
    let defaultAmount: Int?
    let defaultPayCurrencyCode: String?
    let defaultSourceCurrencyCode: String?
}

struct HomeContactSummary: Identifiable {
    let pairId: Int
    let displayName: String
    let initials: String
    let color: Color

    var id: Int { pairId }
}

struct HomeRecentActivityEntry: Identifiable {
    let obligation: Obligation
    let item: MeBalanceItem?
    let payRequest: HomeQuickPayRequest?

    var id: Int { obligation.id }
}
