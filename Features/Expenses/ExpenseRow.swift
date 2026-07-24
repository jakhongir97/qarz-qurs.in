import SwiftUI

struct ExpenseRow: View {
    let expense: Expense
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(palette.surfaceAlt)
                    .frame(width: 42, height: 42)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(palette.border, lineWidth: 1)
                    )
                // Same glyph the expense detail hero carries, so the object
                // keeps one identity across list and detail.
                Image(systemName: "receipt.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(expense.title)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.primary)

                if let note = expense.note, !note.isEmpty {
                    Text(note)
                        .font(.subheadline)
                        .foregroundStyle(AppColors.textSecondary)
                }

                // A draft creates no obligations and nobody was asked to
                // approve it — it must not look identical to a live expense.
                if expense.status == .draft {
                    Label("expense_row_draft_hint".localized, systemImage: "pencil")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppColors.textSecondary)
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(ExpenseAmountPresentationSupport.primaryAmountText(for: expense))
                    .font(.headline.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                    .numericMoney(ExpenseAmountPresentationSupport.primaryAmountText(for: expense))

                // Scanning a list is about what still needs doing, not how the
                // amount was divided. Drafts already carry their own hint on
                // the leading side, so they don't repeat it here.
                //
                // This caption carries real state at the smallest size on the
                // card, so it uses the warm-gray ink token (~7:1 on the white
                // surface) rather than the system `.secondary` label, which
                // composites to roughly 3:1 and made it the weakest text here.
                if expense.status != .draft {
                    Text(expense.status.title)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(
                            expense.status == .rejected ? AppColors.error : AppColors.textSecondary
                        )
                }
            }
        }
        .padding(AppSpacing.medium)
    }
}
