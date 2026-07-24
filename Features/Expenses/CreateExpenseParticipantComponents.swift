import SwiftUI

/// Picking who is in is one decision, so it is one row. `MemberSelectRow` owns
/// the anatomy *and* the selected treatment (tinted fill + 2pt accent outline);
/// this used to be a second struct that signalled selection with nothing but a
/// filled circle, teaching two grammars for the choice that decides who owes
/// money. It is now a thin adapter over the shared row.
struct CreateExpenseMemberToggleRow: View {
    let name: String
    let subtitle: String
    let isSelected: Bool
    let isLocked: Bool

    var body: some View {
        MemberSelectRow(
            name: name,
            handle: subtitle,
            isSelected: isSelected,
            // `isAlreadyMember` is the group picker's "in group" pill, which is
            // the wrong sentence here: the locked row is the signed-in user,
            // who is simply always a participant. It renders as a permanently
            // selected row and its subtitle says why it cannot be switched off.
            isAlreadyMember: false
        )
        // The shared row carries its own card inset because the group picker's
        // card is flush; this one already sits inside a padded section, so the
        // inset is cancelled to keep rows on the section header's alignment
        // while the selected highlight still bleeds past the text column.
        .padding(.horizontal, -AppSpacing.medium)
        // The locked row is the signed-in user: it must not pick up a tap from
        // anything wrapping it, and since no button speaks for it, it announces
        // its own selected state.
        .allowsHitTesting(!isLocked)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
