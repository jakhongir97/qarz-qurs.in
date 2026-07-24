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

// A failed first page must never masquerade as "no items" — in a debt tracker
// that reads as data loss — but the failure itself now speaks the app-wide error
// grammar: AppErrorBanner (message plus an in-place Retry) instead of a bespoke
// hero card. The empty state above stays a hero because it is not a failure.
