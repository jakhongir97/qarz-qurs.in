import SwiftUI

/// One notebook entry, with everything Cut 1 lets its owner do: settle (partial
/// or full, defaulting to the remainder), edit (status 1 only), void, duplicate
/// (spec §4). Unmistakably one-sided: the chip says "only in your notebook",
/// there is no agreement button and no signed-document affordance anywhere.
struct LedgerEntryDetailView: View {
    let entryId: Int
    @ObservedObject private var store: LedgerStore
    @State private var settleAmountText = ""
    @State private var isSettleFieldShown = false
    @State private var isWorking = false
    @State private var showVoidConfirmation = false
    @State private var editRequest: PersonalLedgerEntry?
    @State private var duplicateDraft: LedgerDuplicateDraftRequest?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    /// §8: photos on the entry. Ledger attachments are phone-only end to end.
    @StateObject private var attachmentsModel: RecordAttachmentsModel

    init(entryId: Int, store: LedgerStore = .shared) {
        self.entryId = entryId
        self.store = store
        _attachmentsModel = StateObject(wrappedValue: RecordAttachmentsModel(
            attachableType: .ledgerEntry,
            attachableId: entryId
        ))
    }

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    private var entry: PersonalLedgerEntry? {
        store.entries.first { $0.id == entryId }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ChatBackground()

                if let entry {
                    ScrollView {
                        VStack(alignment: .leading, spacing: AppSpacing.large) {
                            LedgerEntryHeaderCard(entry: entry, palette: palette)

                            if let error = store.errorMessage {
                                AppErrorBanner(message: error)
                            }

                            if entry.isOpen {
                                settleCard(for: entry)
                            }

                            // §8: the receipt photo. No write gate — ledger
                            // attachments are the phone-only attachable.
                            RecordAttachmentsSection(
                                model: attachmentsModel,
                                performWrite: { work in work() }
                            )

                            actionList(for: entry)
                        }
                        .appScreenGutter(top: true)
                        .padding(.bottom, AppSpacing.xxLarge)
                    }
                    .appBoundedScroll()
                } else {
                    AppEmptyState(
                        systemImage: "text.book.closed",
                        title: "ledger_entry_missing".localized
                    )
                }
            }
            .navigationTitle("ledger_entry_title".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("close".localized) { dismiss() }
                        .foregroundStyle(.secondary)
                }
            }
        }
        .appSheetChrome()
        .sheet(item: $editRequest) { entry in
            LedgerEntryFormView(mode: .edit(entry), store: store)
        }
        .sheet(item: $duplicateDraft) { request in
            LedgerEntryFormView(mode: .create, prefill: request.draft, store: store)
        }
        .confirmationDialog(
            "ledger_void_confirm_title".localized,
            isPresented: $showVoidConfirmation,
            titleVisibility: .visible
        ) {
            Button("ledger_void_action".localized, role: .destructive) {
                Task { await performVoid() }
            }
            Button("cancel".localized, role: .cancel) {}
        } message: {
            Text("ledger_void_confirm_message".localized)
        }
    }

    /// "Karim 200 000 berdi" — one field, defaulting to the remainder; a full
    /// settle celebrates and the entry archives to the settled view.
    private func settleCard(for entry: PersonalLedgerEntry) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            Text("ledger_settle_title".localized)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(palette.textSecondary)

            if isSettleFieldShown {
                HStack(spacing: AppSpacing.small) {
                    TextField(
                        MoneyCodec.inputString(fromMinorUnits: entry.remainingMinor),
                        text: $settleAmountText
                    )
                    .keyboardType(.decimalPad)
                    .font(.title3.weight(.bold))
                    .monospacedDigit()
                    .frame(minHeight: 44)
                    .onChange(of: settleAmountText) { newValue in
                        let normalized = MoneyInput.normalizedForDisplay(
                            newValue,
                            currencyCode: entry.currency ?? "UZS",
                            capMinor: entry.remainingMinor
                        )
                        if normalized != newValue {
                            settleAmountText = normalized
                        }
                    }

                    Text(MoneyCodec.currencySymbol(for: entry.currency ?? "UZS"))
                        .font(.headline)
                        .foregroundStyle(palette.textSecondary)
                }

                if !isSettleAmountValid {
                    Text("ledger_settle_amount_invalid".localized)
                        .font(.footnote)
                        .foregroundStyle(palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Button {
                    Task { await performSettle(entry: entry) }
                } label: {
                    HStack {
                        if isWorking { ProgressView().tint(AppColors.onPrimary) }
                        Text("ledger_settle_confirm".localized)
                            .font(.headline.weight(.semibold))
                    }
                    .frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(.borderedProminent)
                .tint(AppColors.primary)
                .disabled(isWorking || !isSettleAmountValid)
            } else {
                Button {
                    settleAmountText = ""
                    isSettleFieldShown = true
                } label: {
                    Label("ledger_settle_button".localized, systemImage: "checkmark.circle")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(AppColors.primary)
            }
        }
        .padding(AppSpacing.large)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
    }

    private func actionList(for entry: PersonalLedgerEntry) -> some View {
        VStack(spacing: 0) {
            if entry.isOpen {
                actionRow(
                    title: "ledger_edit_action".localized,
                    systemImage: "pencil"
                ) {
                    editRequest = entry
                }
                AppRowSeparator()
            }

            actionRow(
                title: "duplicate_action".localized,
                systemImage: "plus.square.on.square"
            ) {
                duplicateDraft = LedgerDuplicateDraftRequest(draft: .duplicating(entry))
            }

            if entry.isOpen {
                AppRowSeparator()
                actionRow(
                    title: "ledger_void_action".localized,
                    systemImage: "trash",
                    role: .destructive
                ) {
                    showVoidConfirmation = true
                }
            }
        }
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
    }

    private func actionRow(
        title: String,
        systemImage: String,
        role: ButtonRole? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(role: role, action: action) {
            Label(title, systemImage: systemImage)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                .contentShape(Rectangle())
                .padding(.horizontal, AppSpacing.large)
        }
        .buttonStyle(.plain)
        .foregroundStyle(role == .destructive ? AppColors.error : AppColors.primary)
        .disabled(isWorking)
    }

    /// Whether the typed figure can be sent. An EMPTY field is valid and means
    /// "the remainder"; anything typed must parse to a positive amount.
    ///
    /// The distinction is load-bearing: `amount_minor: null` tells the server to
    /// settle the WHOLE remainder, so letting a stray "0", a lone ".", or a
    /// mid-keystroke "12." collapse to nil would silently close a 500 000 soʻm
    /// entry — with the success haptic — and status 4 is terminal, so nothing in
    /// Cut 1 could undo it.
    private var isSettleAmountValid: Bool {
        let trimmed = settleAmountText.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return true }
        guard let parsed = MoneyCodec.minorUnits(fromMajorString: trimmed), parsed > 0 else {
            return false
        }
        return true
    }

    @MainActor
    private func performSettle(entry: PersonalLedgerEntry) async {
        guard isSettleAmountValid else { return }
        isWorking = true
        defer { isWorking = false }

        // ONLY an empty field means the remainder. A typed figure that failed to
        // parse never reaches here (`isSettleAmountValid` blocks the button).
        let trimmed = settleAmountText.trimmingCharacters(in: .whitespacesAndNewlines)
        let requested = trimmed.isEmpty
            ? nil
            : MoneyCodec.minorUnits(fromMajorString: trimmed)
        let settlesInFull = requested == nil || requested == entry.remainingMinor

        if await store.settle(entryId: entry.id, amountMinor: requested) {
            isSettleFieldShown = false
            settleAmountText = ""
            if settlesInFull {
                AppHaptics.success()
            } else {
                AppHaptics.selection()
            }
        } else {
            AppHaptics.error()
        }
    }

    @MainActor
    private func performVoid() async {
        isWorking = true
        defer { isWorking = false }
        if await store.void(entryId: entryId) {
            AppHaptics.warning()
            dismiss()
        } else {
            AppHaptics.error()
        }
    }
}

/// Identifiable wrapper so Duplicate's seeded form travels with its sheet.
struct LedgerDuplicateDraftRequest: Identifiable {
    let id = UUID()
    let draft: LedgerEntryDraft
}

/// The entry's facts plus the one chip that keeps it honest — "faqat sizning
/// daftaringizda" — visually distinct from any two-sided obligation.
struct LedgerEntryHeaderCard: View {
    let entry: PersonalLedgerEntry
    let palette: ChatPalette

    private var directionText: String {
        switch entry.direction {
        case .theyOweMe, .none:
            return "ledger_direction_they_owe".localized
        case .iOweThem:
            return "ledger_direction_i_owe".localized
        }
    }

    private var statusChip: (title: String, tint: Color) {
        switch entry.status {
        case .settled:
            return ("ledger_status_settled".localized, AppColors.primary)
        case .void:
            return ("ledger_status_void".localized, .secondary)
        default:
            return ("ledger_chip_unconfirmed".localized, .secondary)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.counterpartyName ?? "user_default_name".localized)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.primary)
                    Text(directionText)
                        .font(.footnote)
                        .foregroundStyle(palette.textSecondary)
                }
                Spacer()
                AppStatusPill(
                    statusChip.title,
                    systemImage: "text.book.closed",
                    tint: statusChip.tint
                )
            }

            Text(MoneyCodec.currencyString(
                fromMinorUnits: entry.amountMinor ?? 0,
                code: entry.currency ?? "UZS"
            ))
            .font(.system(.largeTitle, design: .rounded, weight: .bold))
            .monospacedDigit()
            .accessibilityLabel(MoneyCodec.voiceOverAmountString(
                fromMinorUnits: entry.amountMinor ?? 0,
                code: entry.currency ?? "UZS"
            ))

            if let settled = entry.settledMinor, settled > 0, entry.isOpen {
                Text(String(
                    format: "ledger_settled_progress".localized,
                    MoneyCodec.currencyString(fromMinorUnits: settled, code: entry.currency ?? "UZS"),
                    MoneyCodec.currencyString(fromMinorUnits: entry.remainingMinor, code: entry.currency ?? "UZS")
                ))
                .font(.footnote.weight(.medium))
                .foregroundStyle(palette.textSecondary)
            }

            VStack(alignment: .leading, spacing: 6) {
                if let phone = entry.counterpartyPhone, !phone.isEmpty {
                    factRow(icon: "phone", text: phone)
                }
                if let date = DateParser.parse(entry.dueDate) {
                    factRow(
                        icon: "calendar",
                        text: String(format: "due_date_value".localized, AppDateFormat.date(date))
                    )
                }
                if let note = entry.note, !note.isEmpty {
                    factRow(icon: "text.alignleft", text: note)
                }
                if let created = DateParser.parse(entry.createdAt) {
                    factRow(icon: "clock", text: AppDateFormat.date(created))
                }
            }
        }
        .padding(AppSpacing.large)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
    }

    private func factRow(icon: String, text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: AppSpacing.small) {
            Image(systemName: icon)
                .font(.footnote)
                .foregroundStyle(palette.textSecondary)
                .accessibilityHidden(true)
            Text(text)
                .font(.footnote)
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
