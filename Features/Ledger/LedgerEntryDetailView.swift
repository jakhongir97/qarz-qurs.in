import SwiftUI

/// One notebook entry, with everything Cut 1 lets its owner do: settle (partial
/// or full, defaulting to the remainder), edit (status 1 only), void, duplicate
/// (spec §4). Unmistakably one-sided: the chip says "only in your notebook",
/// there is no agreement button and no signed-document affordance anywhere.
struct LedgerEntryDetailView: View {
    let entryId: Int
    /// The row's `client_ref`, when the presenter knew it. Identity that
    /// survives the §0.0.23 replay: the sheet is held on a numeric id the
    /// presenter captured, and a local row's id is retired the moment its
    /// upload lands — so a sheet opened on a negative id would otherwise go
    /// blank under the reader while the row is being uploaded.
    let openedClientRef: String?
    @ObservedObject private var store: LedgerStore
    @State private var settleAmountText = ""
    @State private var isSettleFieldShown = false
    @State private var isWorking = false
    @State private var showVoidConfirmation = false
    @State private var showFullSettleConfirmation = false
    @State private var editRequest: PersonalLedgerEntry?
    @State private var duplicateDraft: LedgerDuplicateDraftRequest?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    /// §8: photos on the entry. Ledger attachments are phone-only end to end.
    @StateObject private var attachmentsModel: RecordAttachmentsModel

    /// The attachments model is built for every entry, including the on-device
    /// ones the section is not mounted for: a `@StateObject` has to be given a
    /// value in `init`, and this one costs nothing until something renders it —
    /// its initializer performs no I/O, and every request it makes comes from
    /// the section's own `.task`.
    ///
    /// `@MainActor` so the `.shared` default argument resolves where reading a
    /// main-actor isolated singleton is legal; every call site is a view body.
    @MainActor
    init(entryId: Int, openedClientRef: String? = nil, store: LedgerStore = .shared) {
        self.entryId = entryId
        self.openedClientRef = openedClientRef
        self.store = store
        _attachmentsModel = StateObject(wrappedValue: RecordAttachmentsModel(
            attachableType: .ledgerEntry,
            attachableId: entryId
        ))
    }

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    /// The row by id, then by the ref it was opened on. The second lookup is
    /// what keeps this sheet alive across the §0.0.23 replay: the local id is
    /// deleted the moment the upload lands, and the server's copy of the same
    /// row carries the same `client_ref` — so the sheet follows the row to its
    /// new id instead of falling to "entry missing" under the reader's hands.
    private var entry: PersonalLedgerEntry? {
        store.entries.first { $0.id == entryId }
            ?? openedClientRef.flatMap { ref in
                store.entries.first { $0.clientRef == ref }
            }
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
                            //
                            // Mounted only for a row the server holds. An
                            // attachment pins to an `attachable_id`, and a
                            // notebook row that has not been replayed yet
                            // (§0.0.23) has only this phone's negative id, which
                            // names no record at all. The section used to hide
                            // itself on the 404 that answered such a query, but
                            // §0.0.22 shipped `GET /attachments` and an empty
                            // record now answers 200 with `[]` — so it would
                            // paint an Add button whose upload could only
                            // orphan the photo the moment the row acquires its
                            // real id. Not mounting is the whole guard: `init`
                            // does no I/O, and the only request comes from the
                            // section's own `.task`.
                            if LedgerStore.isLocalRow(entryId) {
                                localRowAttachmentsNote
                            } else {
                                RecordAttachmentsSection(
                                    model: attachmentsModel,
                                    performWrite: { work in work() }
                                )
                            }

                            actionList(for: entry)
                        }
                        .appScreenGutter(top: true)
                        .padding(.bottom, AppSpacing.xxLarge)
                        // The settle field is a `.decimalPad` and the only text
                        // field on this screen: no return key, and nothing else
                        // to escape through once the pad is up.
                        .dismissKeyboardOnTap()
                    }
                    .appBoundedScroll()
                    .scrollDismissesKeyboard(.interactively)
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
        // Outside the NavigationStack, after the chrome — a keyboard toolbar
        // declared deeper does not reliably resolve.
        .keyboardToolbar()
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
        .confirmationDialog(
            "ledger_settle_full_confirm_title".localized,
            isPresented: $showFullSettleConfirmation,
            titleVisibility: .visible
        ) {
            Button("ledger_settle_confirm".localized) {
                Task { await performSettle() }
            }
            Button("cancel".localized, role: .cancel) {}
        } message: {
            Text(fullSettleConfirmationMessage)
        }
    }

    /// The attachments section's stand-in on a row that only this phone holds.
    /// Says why there is no Add button instead of leaving a gap where one was,
    /// and frames it as a wait rather than a refusal — the §0.0.23 replay
    /// happens on its own, with nothing for the user to do.
    private var localRowAttachmentsNote: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            Text("attachments_section_title".localized)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(palette.textSecondary)
            Text("attachment_unavailable_local_entry".localized)
                .font(.footnote)
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AppSpacing.large)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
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
                    // An empty field means "the remainder", so the cheapest
                    // gesture on this card is also the terminal one — status 4
                    // cannot be undone in Cut 1. Void, which is strictly less
                    // final, already asks; this had to as well.
                    if settleClosesEntry {
                        showFullSettleConfirmation = true
                    } else {
                        Task { await performSettle() }
                    }
                } label: {
                    HStack {
                        if isWorking { ProgressView().tint(AppColors.onPrimary) }
                        Text("ledger_settle_confirm".localized)
                            .font(.headline.weight(.semibold))
                    }
                }
                // `.borderedProminent` paints its label white whatever the
                // tint, and `AppColors.primary` IS near-white in dark mode —
                // this CTA was a blank pill. The app's own primary style pins
                // `onPrimary` and owns the full-width geometry.
                .buttonStyle(.appPrimary(isLoading: isWorking))
                .disabled(isWorking || !isSettleAmountValid)
            } else {
                Button {
                    settleAmountText = ""
                    isSettleFieldShown = true
                } label: {
                    Label(settleButtonTitle(for: entry), systemImage: "checkmark.circle")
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

    /// The notebook's money verb has to follow the direction. On an `iOweThem`
    /// entry the user is the one handing money over, so the one-directional
    /// "Pul oldim" sat directly under a header reading "Siz unga qarzsiz" and
    /// named the wrong party. Same `case .theyOweMe, .none:` shape as every
    /// other direction switch on this screen — an unknown integer decodes to
    /// nil (§19.1) and must read as the common case, not crash the caption.
    private func settleButtonTitle(for entry: PersonalLedgerEntry) -> String {
        switch entry.direction {
        case .theyOweMe, .none:
            return "ledger_settle_button".localized
        case .iOweThem:
            return "ledger_settle_button_paid".localized
        }
    }

    /// Whether confirming right now would close the entry outright. An EMPTY
    /// field is the default and means the whole remainder, so this is true
    /// before the user types anything — the grey placeholder reads as a filled
    /// figure, and that misreading costs the entire entry.
    private var settleClosesEntry: Bool {
        guard let entry else { return false }
        let trimmed = settleAmountText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return true }
        guard let parsed = MoneyCodec.minorUnits(fromMajorString: trimmed) else { return false }
        return parsed >= entry.remainingMinor
    }

    /// The remainder stated exactly — this is a figure the user is warned
    /// about, not a list row, so tiyin must not round away.
    private var fullSettleConfirmationMessage: String {
        guard let entry else { return "" }
        return String(
            format: "ledger_settle_full_confirm_message".localized,
            MoneyCodec.exactCurrencyString(
                fromMinorUnits: entry.remainingMinor,
                code: entry.currency ?? "UZS"
            )
        )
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
            // Padding BEFORE `contentShape`: the shape is taken from the frame
            // it wraps, so padding applied afterwards lies outside the hit
            // region and left a dead strip down both edges of a row the
            // full-bleed card makes look uniformly tappable.
            Label(title, systemImage: systemImage)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                .padding(.horizontal, AppSpacing.large)
                .contentShape(Rectangle())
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

    /// Reads the entry back off the store rather than taking it as a parameter:
    /// the confirmation dialog runs a frame after the tap that raised it, and
    /// the figure that gets settled must be the one the store holds now.
    @MainActor
    private func performSettle() async {
        guard let entry, isSettleAmountValid else { return }
        isWorking = true
        defer { isWorking = false }

        // ONLY an empty field means the remainder. A typed figure that failed to
        // parse never reaches here (`isSettleAmountValid` blocks the button).
        let trimmed = settleAmountText.trimmingCharacters(in: .whitespacesAndNewlines)
        let requested = trimmed.isEmpty
            ? nil
            : MoneyCodec.minorUnits(fromMajorString: trimmed)
        let settlesInFull = settleClosesEntry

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

    /// Voids the id the RESOLVED entry carries, not the one the sheet was opened
    /// on — the same reason `performSettle` reads the store back. After a
    /// §0.0.23 replay the opening id names a row that no longer exists.
    @MainActor
    private func performVoid() async {
        guard let entry else { return }
        isWorking = true
        defer { isWorking = false }
        if await store.void(entryId: entry.id) {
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

    /// Shared with the row card (`PersonalLedgerEntry.ledgerStatusChip`) — the
    /// two screens describe the same row and used to disagree about it.
    private var statusChip: (title: String, tint: Color) {
        entry.ledgerStatusChip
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
