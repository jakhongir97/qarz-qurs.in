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
            .appSurface(
                cornerRadius: metrics.cardRadius,
                shadow: .subtle,
                fill: AppColors.surface,
                border: AppColors.border
            )
    }
}

struct AuthFieldCaption: View {
    let title: String

    init(_ title: String) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(AppColors.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}
