import SwiftUI

struct BalanceLoadingCard: View {
    let title: String
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        HStack(spacing: 10) {
            ProgressView()
                .tint(.primary)
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.primary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(palette.border, lineWidth: 1)
        )
    }
}
