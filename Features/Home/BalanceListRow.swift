import SwiftUI

struct BalanceListRow: View {
    let item: MeBalanceItem
    let type: BalanceType
    let onPayNow: (() -> Void)?

    private var presentation: BalanceListRowPresentation {
        BalanceListRowSupport.presentation(
            for: item,
            type: type,
            hasPayNowAction: onPayNow != nil
        )
    }

    var body: some View {
        BalanceListRowCard(
            presentation: presentation,
            onPayNow: onPayNow
        )
    }
}
