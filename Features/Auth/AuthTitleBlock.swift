import SwiftUI

struct AuthTitleBlock: View {
    let title: String
    let subtitle: String
    let metrics: AuthMetrics

    var body: some View {
        VStack(alignment: .leading, spacing: metrics.isCondensed ? 8 : AppSpacing.small) {
            Text(title)
                .font(.system(metrics.titleTextStyle, design: .rounded, weight: .bold))
                .foregroundStyle(AppColors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            Text(subtitle)
                .font(.system(metrics.subtitleTextStyle))
                .foregroundStyle(AppColors.textSecondary)
                .lineSpacing(metrics.isCondensed ? 1 : 2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
