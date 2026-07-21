import SwiftUI

struct AuthHeroBadge: View {
    let icon: String
    let metrics: AuthMetrics

    var body: some View {
        let size: CGFloat = metrics.isCondensed ? 48 : 56

        HStack {
            ZStack {
                RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    .fill(AppColors.primary)
                    .frame(width: size, height: size)

                Image(systemName: icon)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(AppColors.onPrimary)
            }
            Spacer()
        }
        .accessibilityHidden(true)
    }
}
