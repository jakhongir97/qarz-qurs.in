import SwiftUI

struct BalanceEmptyStateCard: View {
    let icon: String
    let title: String
    let subtitle: String

    var body: some View {
        VStack(spacing: AppSpacing.large) {
            Image(systemName: icon)
                .font(.title.weight(.bold))
                .foregroundStyle(AppColors.onPrimary)
                .frame(width: AppIconSize.large, height: AppIconSize.large)
                .background(AppColors.primary)
                .clipShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
                .accessibilityHidden(true)

            Text(title)
                .font(.title2.bold())
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(AppColors.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 320)
        }
        .frame(maxWidth: .infinity)
        .padding(AppSpacing.xLarge)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
        .accessibilityElement(children: .combine)
    }
}

/// Rendered when the first page failed and there is nothing to show. A failed load must
/// never masquerade as "no items" — in a debt tracker that reads as data loss.
struct BalanceErrorStateCard: View {
    let message: String
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: AppSpacing.large) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.title.weight(.bold))
                .foregroundStyle(AppColors.onPrimary)
                .frame(width: AppIconSize.large, height: AppIconSize.large)
                .background(AppColors.primary)
                .clipShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
                .accessibilityHidden(true)

            Text("error".localized)
                .font(.title2.bold())
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Text(message)
                .font(.subheadline)
                .foregroundStyle(AppColors.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 320)

            Button("retry".localized, action: onRetry)
                .font(.subheadline.weight(.semibold))
                .buttonStyle(.bordered)
                .tint(AppColors.primary)
                .frame(minHeight: 44)
        }
        .frame(maxWidth: .infinity)
        .padding(AppSpacing.xLarge)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
    }
}
