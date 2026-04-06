import SwiftUI

struct AuthTitleBlock: View {
    let title: String
    let subtitle: String
    let metrics: AuthMetrics

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: metrics.titleSize, weight: .heavy, design: .rounded))
                .foregroundStyle(OnboardingColors.textPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.85)

            Text(subtitle)
                .font(.system(size: metrics.subtitleSize, weight: .medium))
                .foregroundStyle(OnboardingColors.textSecondary)
                .lineSpacing(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
