import SwiftUI

/// Presentation only. The long-press grammar (lift + Copy amount) belongs to the
/// list host, which wraps the row in `appMoneyContextMenu` — the row must not
/// declare a second menu over the same pixels.
struct ExpenseRow: View {
    let expense: Expense
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        // Title beside money only works while both columns can hold a word. At
        // accessibility sizes the figure alone wants most of the row, so the
        // money and its status drop below the title as a full-width line
        // instead of starving the column that says what was bought.
        AppAdaptiveMoneyRow(verticalAlignment: .center, spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                        .fill(palette.surfaceAlt)
                        .frame(width: AppIconSize.medium, height: AppIconSize.medium)
                        .overlay(
                            RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                                .stroke(palette.border, lineWidth: AppHairline.width(for: colorScheme))
                        )
                    // Same glyph the expense detail hero carries, so the object
                    // keeps one identity across list and detail.
                    Image(systemName: "cart.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(expense.title)
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(.primary)
                        // A long trailing status pill (uz "Tasdiqlash kutilmoqda")
                        // used to crush this column until the title wrapped one
                        // character per line ("Xa/raj/at"). Hold it to a single
                        // truncating line so it can never char-stack — an ellipsis
                        // is readable where a letter tower is not, and the stacked
                        // layout above is what actually gives the title its width
                        // back. Tighten and shrink a little first: with the whole
                        // row to itself, "Floor Lamp" fits at AX5 rather than
                        // arriving as "Floor La…".
                        .lineLimit(1)
                        .allowsTightening(true)
                        .minimumScaleFactor(0.85)

                    if let note = expense.note, !note.isEmpty {
                        Text(note)
                            .font(.subheadline)
                            .foregroundStyle(AppColors.textSecondary)
                            .lineLimit(2)
                    }

                    // A draft creates no obligations and nobody was asked to
                    // approve it — it must not look identical to a live expense.
                    if expense.status == .draft {
                        Label("expense_row_draft_hint".localized, systemImage: "pencil")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppColors.textSecondary)
                    }
                }
            }
        } trailing: { alignment in
            VStack(alignment: alignment, spacing: 2) {
                Text(ExpenseAmountPresentationSupport.primaryAmountText(for: expense))
                    .font(.headline.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                    // One shrink-to-fit line; the row measures this column before
                    // the title beside it, so scaling is a last resort rather than
                    // the routine outcome of a long title winning the width
                    // contest — and once stacked there is no contest at all.
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                    .numericMoney(ExpenseAmountPresentationSupport.primaryAmountText(for: expense))

                // Scanning a list is about what still needs doing, not how the
                // amount was divided. Drafts already carry their own hint on
                // the leading side, so they don't repeat it here.
                //
                // This caption carries real state at the smallest size on the
                // card, so it uses the warm-gray ink token (~7:1 on the white
                // surface) rather than the system `.secondary` label, which
                // composites to roughly 3:1 and made it the weakest text here.
                // `if let`: a status this build does not know (handoff §19.1)
                // shows no caption at all rather than a state the server never
                // claimed.
                if let status = expense.status, status != .draft {
                    Text(status.title)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(
                            status == .rejected ? AppColors.error : AppColors.textSecondary
                        )
                        // A long localized status must stay on one line: it is
                        // the lower-priority sibling, so it truncates rather
                        // than wrapping and stealing width from the title.
                        .lineLimit(1)
                }
            }
        }
        .padding(AppSpacing.medium)
    }
}
