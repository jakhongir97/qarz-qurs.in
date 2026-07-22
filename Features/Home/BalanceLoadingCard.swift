import SwiftUI

struct BalanceLoadingCard: View {
    let title: String

    var body: some View {
        HStack(spacing: AppSpacing.small) {
            ProgressView()
                .tint(.primary)
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.primary)
        }
        .frame(maxWidth: .infinity)
        .padding(AppSpacing.xLarge)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
        .accessibilityElement(children: .combine)
    }
}
