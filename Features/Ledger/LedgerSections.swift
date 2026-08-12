import SwiftUI

extension PersonalLedgerEntry {
    /// The one place a notebook row's chip is decided, for the row card and the
    /// detail header alike.
    ///
    /// It has to be shared because the row card is NOT only used for open
    /// entries: the settled archive feeds it `settledEntries`, and a hardcoded
    /// "unconfirmed" there captioned a repaid entry as an outstanding claim.
    /// The honesty §0.0.16 asks for cuts both ways — an unsigned row must say
    /// so, and a closed one must not be left saying it is still owed.
    ///
    /// The muted tint is `AppColors.textSecondary` rather than the system
    /// `.secondary` the detail header used: the pill is drawn on the app's own
    /// surface colours, and the two are visibly different greys side by side.
    var ledgerStatusChip: (title: String, tint: Color) {
        switch status {
        case .settled:
            return ("ledger_status_settled".localized, AppColors.primary)
        case .void:
            return ("ledger_status_void".localized, AppColors.textSecondary)
        default:
            return ("ledger_chip_unconfirmed".localized, AppColors.textSecondary)
        }
    }

    /// What the row's headline figure should be.
    ///
    /// `remainingMinor` is the live number while an entry is open, but it is 0
    /// on every settled row by definition — so the settled archive printed
    /// "0 so'm" next to a person's name, which reads as a debt of nothing
    /// rather than as a debt that was paid. A closed row is described by what
    /// it was for.
    var headlineMinor: Int {
        isOpen ? remainingMinor : (amountMinor ?? 0)
    }
}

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
                // Through the app's money row rather than a bare HStack: the
                // visible grouping separator is an ASCII space (`currencyString`
                // keeps it that way on purpose), so an unconstrained figure is
                // free to break "1 200 000 soʻm" across lines the moment the
                // reader is at an accessibility size and the one-line name
                // beside it truncates instead of yielding width.
                AppAdaptiveMoneyRow(verticalAlignment: .firstTextBaseline) {
                    Text(entry.counterpartyName ?? "user_default_name".localized)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                } trailing: { _ in
                    Text(MoneyCodec.currencyString(
                        fromMinorUnits: entry.headlineMinor,
                        code: entry.currency ?? "UZS"
                    ))
                    .font(.subheadline.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                    .accessibilityLabel(MoneyCodec.voiceOverAmountString(
                        fromMinorUnits: entry.headlineMinor,
                        code: entry.currency ?? "UZS"
                    ))
                }

                HStack(spacing: AppSpacing.small) {
                    let chip = entry.ledgerStatusChip
                    AppStatusPill(
                        chip.title,
                        systemImage: "text.book.closed",
                        tint: chip.tint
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
