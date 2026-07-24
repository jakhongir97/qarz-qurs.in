import SwiftUI

struct BalancePayAllButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: AppSpacing.small) {
                // Cash glyph, not a credit card: this flow records money that changed
                // hands, the same act the Activity pending-cash hero illustrates.
                Image(systemName: "banknote.fill")
                    .font(.headline)
                Text("button_pay_all".localized)
                    .font(.headline)
                Spacer(minLength: AppSpacing.small)
                Image(systemName: "chevron.right")
                    .font(.subheadline.bold())
            }
        }
        .buttonStyle(.appPrimary())
    }
}
