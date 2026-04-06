import SwiftUI

struct AuthCard<Content: View>: View {
    let metrics: AuthMetrics
    let content: Content

    init(metrics: AuthMetrics, @ViewBuilder content: () -> Content) {
        self.metrics = metrics
        self.content = content()
    }

    var body: some View {
        content
            .padding(.horizontal, metrics.cardPaddingHorizontal)
            .padding(.vertical, metrics.cardPaddingVertical)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(OnboardingColors.card)
            .clipShape(RoundedRectangle(cornerRadius: metrics.cardRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: metrics.cardRadius, style: .continuous)
                    .stroke(OnboardingColors.cardFocus, lineWidth: 1)
            )
    }
}
