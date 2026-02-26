import SwiftUI

struct ExpenseRow: View {
    let expense: Expense

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(AppColors.warning.opacity(0.2))
                    .frame(width: 42, height: 42)
                Image(systemName: "cart.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(AppColors.warning)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(expense.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)

                if let note = expense.note, !note.isEmpty {
                    Text(note)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(MoneyCodec.currencyString(fromMinorUnits: expense.totalPaid))
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(AppColors.warning)

                Text(expense.splitType.title.capitalized)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .liquidCardStyle(accent: AppColors.warning, cornerRadius: 18)
    }
}
