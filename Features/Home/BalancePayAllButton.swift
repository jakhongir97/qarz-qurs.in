import SwiftUI

struct BalancePayAllButton: View {
    let action: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Button(action: action) {
            HStack(spacing: AppSpacing.small) {
                // Cash glyph, not a credit card: this flow records money that changed
                // hands, the same act the Activity pending-cash hero illustrates.
                Image(systemName: "banknote.fill")
                    .font(.headline)
                Text("button_pay_all".localized)
                    .font(.headline)
                    // Sharing the row with a glyph, a Spacer and a chevron, a long
                    // localized label ("Hammasini to'lash") must truncate on one line
                    // instead of wrapping the chevron down a row on a 320pt phone.
                    // At accessibility sizes there is no scale factor that fits it on
                    // one line at all, so the cap comes off and the button grows —
                    // "Hammasini…" is not a label anyone can act on.
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                    .minimumScaleFactor(0.8)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: AppSpacing.small)
                Image(systemName: "chevron.right")
                    .font(.subheadline.bold())
            }
        }
        .buttonStyle(.appPrimary())
    }
}
