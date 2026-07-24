import SwiftUI

struct BalanceEmptyStateCard: View {
    let icon: String
    let title: String
    let subtitle: String

    var body: some View {
        // One empty-state grammar app-wide: the tinted-circle glyph of AppEmptyState,
        // placed on the list's own card surface. A solid near-black tile is reserved
        // for actionable feature icons, never for "nothing here yet".
        AppEmptyState(
            systemImage: icon,
            title: title,
            subtitle: subtitle
        )
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
        .accessibilityElement(children: .combine)
    }
}

// A failed first page must never masquerade as "no items" — in a debt tracker
// that reads as data loss — but the failure itself now speaks the app-wide error
// grammar: AppErrorBanner (message plus an in-place Retry) instead of a bespoke
// hero card. The empty state above stays a hero because it is not a failure.
