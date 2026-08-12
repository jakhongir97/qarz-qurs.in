import SwiftUI

/// Everything the one-sided form edits (spec §4): name required, phone optional
/// and ANY valid E.164 from day one — no +998 restriction on this field, ever —
/// direction, amount+currency, due date, note.
struct LedgerEntryDraft {
    var name = ""
    var phone = ""
    var direction: LedgerDirection = .theyOweMe
    var amount = ""
    var currencyCode = CurrencyPreferences.defaultSelectionFromDefaults()
    var dueDate = ""
    var note = ""

    var normalizedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var amountMinor: Int? {
        guard let parsed = MoneyCodec.minorUnits(fromMajorString: amount), parsed > 0 else {
            return nil
        }
        return parsed
    }

    /// Separators stripped, a missing leading + restored. Empty is valid (the
    /// field is optional); junk is nil and blocks submit with an inline line.
    var normalizedPhone: String?? {
        let stripped = phone.filter { !" -()".contains($0) }
        if stripped.isEmpty { return .some(nil) }
        let digits = stripped.hasPrefix("+") ? String(stripped.dropFirst()) : stripped
        guard digits.count >= 6, digits.count <= 15, digits.allSatisfy(\.isNumber) else {
            return nil
        }
        return .some("+\(digits)")
    }

    var isValid: Bool {
        !normalizedName.isEmpty && amountMinor != nil && normalizedPhone != nil
    }

    var hasContent: Bool {
        !normalizedName.isEmpty || amountMinor != nil
            || !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// §3's Duplicate, applied to the notebook: terms copy, dates rebase.
    static func duplicating(_ entry: PersonalLedgerEntry) -> LedgerEntryDraft {
        var draft = LedgerEntryDraft()
        draft.name = entry.counterpartyName ?? ""
        draft.phone = entry.counterpartyPhone ?? ""
        draft.direction = entry.direction ?? .theyOweMe
        draft.amount = DuplicateDatePolicy.amountInput(fromMinorUnits: entry.amountMinor)
        draft.currencyCode = entry.currency ?? CurrencyPreferences.defaultSelectionFromDefaults()
        draft.dueDate = DuplicateDatePolicy.rebasedDueDate(
            sourceDueDate: entry.dueDate,
            sourceCreatedAt: entry.createdAt
        )
        draft.note = entry.note ?? ""
        return draft
    }

    static func editing(_ entry: PersonalLedgerEntry) -> LedgerEntryDraft {
        var draft = duplicating(entry)
        // Editing corrects THIS entry; its own due date stays its own.
        draft.dueDate = entry.dueDate ?? ""
        return draft
    }
}

/// The "someone not on Qarz-Qurs yet" form (spec §4 Cut 1): no draft, no
/// finalize, no acceptance ceremony — Create writes immediately on the
/// phone-only token. Also serves Edit (PATCH, status-1 entries only) and
/// Duplicate (a fresh create seeded from an old entry).
struct LedgerEntryFormView: View {
    enum Mode {
        case create
        case edit(PersonalLedgerEntry)
    }

    private let mode: Mode
    @ObservedObject private var store: LedgerStore
    @State private var draft: LedgerEntryDraft
    @State private var isSubmitting = false
    /// Identifies THIS form instance for the create idempotency key, so every
    /// retry from this sheet replays one write while a deliberately identical
    /// second entry (typed in a new sheet) is its own intent.
    @State private var formToken = UUID().uuidString
    @State private var showDiscardDialog = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(AppPreferenceKey.supportedCurrencyCodes)
    private var supportedCurrencyCodesStorage = AppPreferenceDefaults.supportedCurrencyCodes
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case name, phone, amount, note
    }

    /// `@MainActor` so the `.shared` default argument resolves where reading a
    /// main-actor isolated singleton is legal. Every call site is a view body,
    /// which is already on the main actor.
    @MainActor
    init(
        mode: Mode = .create,
        prefill: LedgerEntryDraft? = nil,
        store: LedgerStore = .shared
    ) {
        self.mode = mode
        self.store = store
        switch mode {
        case .create:
            _draft = State(initialValue: prefill ?? LedgerEntryDraft())
        case .edit(let entry):
            _draft = State(initialValue: prefill ?? .editing(entry))
        }
    }

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    private var isEditing: Bool {
        if case .edit = mode { return true }
        return false
    }

    private var currencyOptions: [String] {
        CurrencySelectionSupport.options(from: supportedCurrencyCodesStorage)
    }

    private var phoneInvalid: Bool {
        draft.normalizedPhone == nil
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ChatBackground()

                ScrollView {
                    VStack(alignment: .leading, spacing: AppSpacing.large) {
                        // The honest banner: this page is the user's own
                        // notebook, nobody else ever sees it.
                        Label("ledger_form_private_notice".localized, systemImage: "lock")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(palette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)

                        formCard

                        AppErrorBanner(message: store.errorMessage ?? "")
                            .opacity(store.errorMessage == nil ? 0 : 1)
                            .frame(maxHeight: store.errorMessage == nil ? 0 : nil)

                        submitButton
                    }
                    .appScreenGutter(top: true)
                    .padding(.bottom, AppSpacing.xxLarge)
                    // Amount is a `.decimalPad` and phone a `.phonePad`: neither
                    // has a return key, so without these the pad can cover the
                    // fields below it with no way back. Same three guards the
                    // receive-cash sheet carries.
                    .dismissKeyboardOnTap()
                }
                .appBoundedScroll()
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle(
                (isEditing ? "ledger_edit_title" : "ledger_create_title").localized
            )
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("cancel".localized) { handleCancel() }
                        .foregroundStyle(.secondary)
                }
            }
        }
        .appSheetChrome()
        // Outside the NavigationStack, after the chrome — a keyboard toolbar
        // declared deeper does not reliably resolve.
        .keyboardToolbar()
        .interactiveDismissDisabled(draft.hasContent)
        .confirmationDialog(
            "discard_changes_title".localized,
            isPresented: $showDiscardDialog,
            titleVisibility: .visible
        ) {
            Button("discard_changes_action".localized, role: .destructive) { dismiss() }
            Button("cancel".localized, role: .cancel) {}
        }
        .onAppear {
            draft.currencyCode = CurrencySelectionSupport.validatedSelection(
                current: draft.currencyCode,
                preferredRaw: draft.currencyCode,
                supportedRaw: supportedCurrencyCodesStorage
            )
            // A duplicate of a EUR entry opened while EUR is not in the
            // supported list lands here with the code rewritten to UZS and the
            // prefilled "150.50" untouched. Re-run the fraction rule over the
            // amount under whatever currency actually survived.
            draft.amount = MoneyInput.normalizedForDisplay(
                draft.amount,
                currencyCode: draft.currencyCode
            )
        }
    }

    private var formCard: some View {
        VStack(alignment: .leading, spacing: AppSpacing.large) {
            VStack(alignment: .leading, spacing: 6) {
                Text("ledger_field_name".localized)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.textSecondary)
                TextField("ledger_field_name_prompt".localized, text: $draft.name)
                    .focused($focusedField, equals: .name)
                    .textContentType(.name)
                    .frame(minHeight: 44)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("debt_direction_prompt".localized)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.textSecondary)
                Picker("debt_direction_prompt".localized, selection: $draft.direction) {
                    Text("debt_dir_they_owe".localized).tag(LedgerDirection.theyOweMe)
                    Text("debt_dir_i_owe".localized).tag(LedgerDirection.iOweThem)
                }
                .pickerStyle(.segmented)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("label_amount".localized)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.textSecondary)
                HStack(spacing: AppSpacing.small) {
                    TextField("0", text: $draft.amount)
                        .focused($focusedField, equals: .amount)
                        .keyboardType(.decimalPad)
                        .font(.title2.weight(.bold))
                        .monospacedDigit()
                        .frame(minHeight: 44)
                        .onChange(of: draft.amount) { newValue in
                            let normalized = MoneyInput.normalizedForDisplay(
                                newValue,
                                currencyCode: draft.currencyCode
                            )
                            if normalized != newValue {
                                draft.amount = normalized
                            }
                        }
                        // The currency is half of what makes an amount valid,
                        // so switching it has to re-run the same pass — every
                        // other amount field in the app pairs these two. Typing
                        // "12.34" under USD and then picking UZS otherwise left
                        // the tiyin in the field and sent them, earning
                        // `422 amount.sub_unit_not_allowed` or, worse, recording
                        // a different number than the one on screen.
                        .onChange(of: draft.currencyCode) { newCurrency in
                            let normalized = MoneyInput.normalizedForDisplay(
                                draft.amount,
                                currencyCode: newCurrency
                            )
                            if normalized != draft.amount {
                                draft.amount = normalized
                            }
                        }
                        .accessibilityLabel("label_amount".localized)

                    CurrencyPickerControl(
                        selection: $draft.currencyCode,
                        options: currencyOptions,
                        title: "label_currency".localized,
                        allowsSegmented: false
                    )
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("ledger_field_phone".localized)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.textSecondary)
                TextField("ledger_field_phone_prompt".localized, text: $draft.phone)
                    .focused($focusedField, equals: .phone)
                    .keyboardType(.phonePad)
                    .textContentType(.telephoneNumber)
                    .frame(minHeight: 44)
                if phoneInvalid {
                    Text("ledger_phone_invalid".localized)
                        .font(.footnote)
                        .foregroundStyle(palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            AppDueDateField(
                title: "label_due_date".localized,
                isoDate: $draft.dueDate
            )

            VStack(alignment: .leading, spacing: 6) {
                Text("label_note".localized)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.textSecondary)
                TextField("ledger_field_note_prompt".localized, text: $draft.note, axis: .vertical)
                    .focused($focusedField, equals: .note)
                    .lineLimit(1...4)
                    .frame(minHeight: 44)
            }
        }
        .padding(AppSpacing.large)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
    }

    private var submitButton: some View {
        Button {
            Task { await submit() }
        } label: {
            HStack {
                if isSubmitting {
                    ProgressView().tint(AppColors.onPrimary)
                }
                Text((isEditing ? "ledger_save_button" : "ledger_create_button").localized)
                    .font(.headline.weight(.semibold))
            }
        }
        // `.borderedProminent` paints its label white whatever the tint, and
        // `AppColors.primary` IS near-white in dark mode — the only submit on
        // this screen rendered as a blank pill. The app's own primary style
        // pins `onPrimary` against that same fill, and owns the full-width
        // geometry the label used to declare for itself.
        .buttonStyle(.appPrimary(isLoading: isSubmitting))
        .disabled(!draft.isValid || isSubmitting)
    }

    private func handleCancel() {
        if draft.hasContent, !isEditing {
            showDiscardDialog = true
        } else {
            dismiss()
        }
    }

    @MainActor
    private func submit() async {
        guard let amountMinor = draft.amountMinor,
              case .some(let phone) = draft.normalizedPhone else { return }
        isSubmitting = true
        defer { isSubmitting = false }

        let dueDate = draft.dueDate.isEmpty ? nil : draft.dueDate
        let note = draft.note.trimmingCharacters(in: .whitespacesAndNewlines)

        let succeeded: Bool
        switch mode {
        case .create:
            succeeded = await store.create(
                counterpartyName: draft.normalizedName,
                counterpartyPhone: phone,
                direction: draft.direction,
                amountMinor: amountMinor,
                currency: MoneyCodec.normalizedCurrencyCode(draft.currencyCode) ?? "UZS",
                dueDate: dueDate,
                note: note.isEmpty ? nil : note,
                formToken: formToken
            )
        case .edit(let entry):
            succeeded = await store.update(
                entryId: entry.id,
                request: UpdateLedgerEntryRequest(
                    counterpartyName: draft.normalizedName,
                    counterpartyPhone: phone,
                    direction: draft.direction.rawValue,
                    amountMinor: amountMinor,
                    currency: MoneyCodec.normalizedCurrencyCode(draft.currencyCode) ?? "UZS",
                    dueDate: dueDate,
                    note: note.isEmpty ? nil : note
                )
            )
        }

        if succeeded {
            AppHaptics.success()
            dismiss()
        } else {
            AppHaptics.error()
        }
    }
}
