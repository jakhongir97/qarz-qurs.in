import SwiftUI

struct BalancePayAllButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: AppSpacing.small) {
                Image(systemName: "creditcard.fill")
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
