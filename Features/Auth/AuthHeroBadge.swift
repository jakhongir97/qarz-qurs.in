import SwiftUI

struct AuthHeroBadge: View {
    let icon: String
    let metrics: AuthMetrics

    var body: some View {
        HStack {
            ZStack {
                Circle()
                    .fill(OnboardingColors.card)
                    .frame(width: metrics.isCompactHeight ? 64 : 74, height: metrics.isCompactHeight ? 64 : 74)
                    .overlay(
                        Circle()
                            .stroke(OnboardingColors.cardFocus, lineWidth: 1)
                    )

                Image(systemName: icon)
                    .font(.system(size: metrics.isCompactHeight ? 24 : 28, weight: .semibold))
                    .foregroundStyle(OnboardingColors.textPrimary)
            }
            Spacer()
        }
    }
}
