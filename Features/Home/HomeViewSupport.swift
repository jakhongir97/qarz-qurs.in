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
