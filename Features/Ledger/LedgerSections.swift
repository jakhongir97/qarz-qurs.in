import SwiftUI

/// A compact notebook row for the merged Home/Activity surfaces. Visually
/// distinct from a two-sided obligation on purpose: the book glyph, the
/// "unconfirmed · only in your notebook" chip, and no signed-document
/// affordances of any kind (spec §4).
struct LedgerEntryRowCard: View {
    let entry: PersonalLedgerEntry
    let onOpen: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    private var directionText: String {
        switch entry.direction {
        case .theyOweMe, .none:
            return "ledger_direction_they_owe".localized
        case .iOweThem:
            return "ledger_direction_i_owe".localized
        }
    }

    private var dueDateLabel: String? {
        guard let date = DateParser.parse(entry.dueDate) else { return nil }
        return String(format: "due_date_value".localized, AppDateFormat.date(date))
    }

    var body: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: AppSpacing.small) {
                HStack(alignment: .firstTextBaseline) {
                    Text(entry.counterpartyName ?? "user_default_name".localized)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Spacer()
                    Text(MoneyCodec.currencyString(
                        fromMinorUnits: entry.remainingMinor,
                        code: entry.currency ?? "UZS"
                    ))
                    .font(.subheadline.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                    .accessibilityLabel(MoneyCodec.voiceOverAmountString(
                        fromMinorUnits: entry.remainingMinor,
                        code: entry.currency ?? "UZS"
                    ))
                }

                HStack(spacing: AppSpacing.small) {
                    AppStatusPill(
                        "ledger_chip_unconfirmed".localized,
                        systemImage: "text.book.closed",
                        tint: AppColors.textSecondary
                    )
                    if let dueDateLabel {
                        Text(dueDateLabel)
                            .font(.caption)
                            .foregroundStyle(palette.textSecondary)
                    }
                    Spacer()
                    Text(directionText)
                        .font(.caption)
                        .foregroundStyle(palette.textSecondary)
                }
            }
            .padding(AppSpacing.medium)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .appSurface(cornerRadius: AppRadius.medium, shadow: .none)
        .accessibilityElement(children: .combine)
        .accessibilityHint("chat_item_details_hint".localized)
    }
}

/// The notebook section Home and Activity both mount: open entries, newest
/// first, with the section header carrying the same honesty chip vocabulary.
/// Renders NOTHING when the store is empty, unavailable (pre-deploy server) or
/// never loaded — a merged surface must not gain an empty shell.
struct LedgerEntriesSection: View {
    @ObservedObject var store: LedgerStore
    let onOpenEntry: (PersonalLedgerEntry) -> Void
    let onCreateEntry: () -> Void
    var maxRows: Int? = nil

    private var visibleEntries: [PersonalLedgerEntry] {
        let open = store.openEntries
        guard let maxRows else { return open }
        return Array(open.prefix(maxRows))
    }

    var body: some View {
        if !visibleEntries.isEmpty {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                AppSectionHeader(
                    title: "ledger_section_title".localized,
                    count: store.openEntries.count
                )

                VStack(spacing: AppSpacing.small) {
                    ForEach(visibleEntries) { entry in
                        LedgerEntryRowCard(entry: entry) {
                            onOpenEntry(entry)
                        }
                    }
                }

                Button(action: onCreateEntry) {
                    Label(
                        "ledger_add_entry_button".localized,
                        systemImage: "plus.circle"
                    )
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppColors.primary)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}
