import SwiftUI

/// The reason, before the system asks.
///
/// iOS shows its notification alert exactly once per install and a reflexive
/// "Don't Allow" is only recoverable from Settings — so the app's one out-of-app
/// signal, including "your friend confirmed the cash", used to be lost to a prompt
/// that arrived mid-signup over an unrelated screen with nothing said. This says
/// what the notifications are for and lets the person decline here, where declining
/// costs nothing and can be undone in Profile.
///
/// It lives at the root (`RootView`) rather than inside a signup step because the
/// moment it belongs to moved: `POST /me/devices/register` came off
/// `identity.verified` (`routes/api.php:148-159`, handoff §0.0 ask 6 and §2.6), so
/// push no longer has to wait for MyID to finish, and the ask can happen as soon as
/// `verify-otp` hands over a token. A returning `login()` never walks the signup
/// steps at all, and used to get the raw system alert with no rationale anywhere.
///
/// Copy is shared with the signup-step sheet it supersedes — same `auth_push_rationale_*`
/// keys, already localized in all three storefronts.
struct PushPermissionPrimerSheet: View {
    let onEnable: () -> Void
    let onDecline: () -> Void

    // Only promises the app can keep: no due-date reminder exists anywhere in
    // the product yet, so that bullet is gone until the backend reminder job
    // ships — and returns in the same commit that turns it on.
    private static let points = [
        "auth_push_rationale_point_confirmations",
        "auth_push_rationale_point_requests",
    ]

    var body: some View {
        // Scrollable, and never at a fixed height.
        //
        // This shipped as a plain VStack at a `.medium` detent with
        // `interactiveDismissDisabled`, and the three together are a trap: raised
        // while a keyboard is up, the medium detent's usable height collapses,
        // both buttons fall below the fold, nothing scrolls, and the swipe that
        // would normally rescue the user is disabled. The sheet cannot be
        // answered and cannot be dismissed.
        //
        // Dismissal stays disabled — the answer decides whether iOS is asked at
        // all, and iOS asks once per install — so reachability has to come from
        // the layout instead: the content scrolls, and `.large` is offered so it
        // can be dragged up.
        ScrollView {
            content
        }
        .appBoundedScroll()
        // The presenting screen may still own a first responder. Its keyboard
        // would otherwise sit over this sheet, which is exactly how the trap
        // above was reached.
        .task { dismissKeyboard() }
        .interactiveDismissDisabled()
        .appSheetChrome(detents: [.medium, .large])
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("push_rationale_sheet")
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xLarge) {
            VStack(alignment: .leading, spacing: AppSpacing.small) {
                Image(systemName: "bell.badge.fill")
                    .font(.title)
                    .foregroundStyle(AppColors.primary)
                    .accessibilityHidden(true)

                Text("auth_push_rationale_title".localized)
                    .font(.title2.bold())
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                Text("auth_push_rationale_subtitle".localized)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: AppSpacing.small) {
                ForEach(Self.points, id: \.self) { point in
                    HStack(alignment: .firstTextBaseline, spacing: AppSpacing.small) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(AppColors.primary)
                            .accessibilityHidden(true)

                        Text(point.localized)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                }
            }

            Spacer(minLength: 0)

            VStack(spacing: AppSpacing.small) {
                Button("auth_push_rationale_enable".localized, action: onEnable)
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .buttonStyle(.appPrimary())
                    .accessibilityIdentifier("push_rationale_enable")

                Button("auth_push_rationale_decline".localized, action: onDecline)
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
                    .accessibilityIdentifier("push_rationale_decline")
            }
        }
        .padding(AppSpacing.xxLarge)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
