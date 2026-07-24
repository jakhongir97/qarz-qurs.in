import SwiftUI
import UIKit

struct ExpenseRow: View {
    let expense: Expense
    /// Optional row affordance wired by the list host (e.g. bundle detail); the
    /// copy action below is self-contained and always available.
    var onOpen: (() -> Void)? = nil
    var onDelete: (() -> Void)? = nil
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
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
        .contextMenu {
            if let onOpen {
                Button {
                    onOpen()
                } label: {
                    Label("expense_details".localized, systemImage: "info.circle")
                }
            }

            Button {
                UIPasteboard.general.string = ExpenseAmountPresentationSupport.primaryAmountText(for: expense)
            } label: {
                Label("copy_amount".localized, systemImage: "doc.on.doc")
            }

            if expense.status == .draft, let onDelete {
                Button(role: .destructive) {
                    onDelete()
                } label: {
                    Label("expense_delete_draft".localized, systemImage: "trash")
                }
            }
        }
    }
}
