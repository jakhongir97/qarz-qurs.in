import SwiftUI

struct BalancePayAllButton: View {
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: "creditcard.fill")
                    .font(.system(size: 13, weight: .bold))
                Text("button_pay_all".localized)
                    .font(.system(size: 14, weight: .bold))
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .bold))
            }
            .foregroundStyle(AppColors.background)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(AppColors.primary)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(palette.border.opacity(0.1), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}
