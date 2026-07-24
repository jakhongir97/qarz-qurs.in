import SwiftUI

struct AuthHeroBadge: View {
    let icon: String
    let metrics: AuthMetrics
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let size: CGFloat = metrics.isCondensed ? 48 : 56

        HStack {
            ZStack {
                RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    .fill(AppColors.primary)
                    .frame(width: size, height: size)

                heroIcon
            }
            Spacer()
        }
        .accessibilityHidden(true)
    }

    // Steps that swap the badge glyph for a state change (e.g. the contacts
    // step flipping to a checkmark on success) get a symbol-replace morph
    // instead of a hard cut; constant-icon steps are unaffected.
    @ViewBuilder
    private var heroIcon: some View {
        let image = Image(systemName: icon)
            .font(.title3.weight(.semibold))
            .foregroundStyle(AppColors.onPrimary)

        if #available(iOS 17, *), !reduceMotion {
            image.contentTransition(.symbolEffect(.replace))
        } else {
            image
        }
    }
}
