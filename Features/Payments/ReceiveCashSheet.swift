import SwiftUI

/// "Pul oldim" — the creditor records cash that arrived (spec §5, backend §4).
///
/// Mirrors the pay sheet's shape: an amount, an advisory allocation preview,
/// one submit. The preview comes from `POST /receipts/preview` and is display
/// only — the server applies the real allocation on record, marks affected
/// rows `pending_receipt`, and the client never invents provisional math.
struct ReceiveCashSheet: View {
    let counterpartyUserId: Int
    let counterpartyName: String?
    /// Scope filters, when the sheet was opened from inside one (a pair
    /// thread). Nil = unscoped: everything this person owes the creditor.
    var scopeType: Int? = nil
    var scopeId: Int? = nil
    var defaultCurrencyCode: String? = nil

    @ObservedObject private var store: CashReceiptsStore
    @State private var amountText = ""
    @State private var preview: CashReceiptPreview?
    @State private var isSubmitting = false
    @State private var previewTask: Task<Void, Never>?
    /// The currency the SERVER allocates in, as stated by its own preview.
    ///
    /// Latched rather than read off `preview` directly because `schedulePreview`
    /// clears the breakdown on every keystroke: the allocation currency belongs
    /// to this counterparty and scope, not to the last request, so re-guessing it
    /// between debounces would flicker the label on the amount field and, worse,
    /// re-open the decimal rule the server already closed.
    @State private var serverCurrencyCode: String?
    /// One sheet = one intent; retries replay, a second sheet is a new act.
    @State private var formToken = UUID().uuidString
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    init(
        counterpartyUserId: Int,
        counterpartyName: String?,
        scopeType: Int? = nil,
        scopeId: Int? = nil,
        defaultCurrencyCode: String? = nil,
        store: CashReceiptsStore = .shared
    ) {
        self.counterpartyUserId = counterpartyUserId
        self.counterpartyName = counterpartyName
        self.scopeType = scopeType
        self.scopeId = scopeId
        self.defaultCurrencyCode = defaultCurrencyCode
        self.store = store
    }

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    /// What the figures on this sheet are stated in.
    ///
    /// `defaultCurrencyCode` is the caller's DISPLAY currency — from a pair it is
    /// `balances_currency_code`, which `Models/Pair.swift` documents as the FX
    /// currency of two converted scalars that "carry no currency of their own".
    /// It is not the currency of any obligation, so it may seed the field but it
    /// must never survive an answer from the server: `POST /receipts/preview`
    /// returns the currency it actually allocates in, and that is the only party
    /// entitled to name it — `CreateCashReceiptRequest` carries no currency at
    /// all, so the client cannot state one and must not pretend otherwise.
    private var currencyCode: String {
        MoneyCodec.normalizedCurrencyCode(serverCurrencyCode)
            ?? MoneyCodec.normalizedCurrencyCode(defaultCurrencyCode)
            ?? "UZS"
    }

    private var amountMinor: Int? {
        guard let parsed = MoneyCodec.minorUnits(fromMajorString: amountText),
              parsed > 0 else {
            return nil
        }
        return parsed
    }

    private var request: CreateCashReceiptRequest? {
        guard let amountMinor else { return nil }
        return CreateCashReceiptRequest(
            counterpartyUserId: counterpartyUserId,
            amountMinor: amountMinor,
            scopeType: scopeType,
            scopeId: scopeId
        )
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ChatBackground()

                ScrollView {
                    VStack(alignment: .leading, spacing: AppSpacing.large) {
                        if let counterpartyName, !counterpartyName.isEmpty {
                            Text(String(format: "receipt_sheet_subtitle".localized, counterpartyName))
                                .font(.subheadline)
                                .foregroundStyle(palette.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        amountCard

                        if let preview, !preview.allocations.isEmpty {
                            previewCard(preview)
                        }

                        if let error = store.errorMessage {
                            AppErrorBanner(message: error)
                        }

                        submitButton
                    }
                    .appScreenGutter(top: true)
                    .padding(.bottom, AppSpacing.xxLarge)
                    // The one field here is a `.decimalPad`: no return key, so
                    // without a background tap the pad can only be dismissed by
                    // scrolling — and `appBoundedScroll`'s `.basedOnSize` bounce
                    // means a sheet this short does not scroll at all. The Done
                    // toolbar below is compiled out on the simulator, so this is
                    // the only escape a rig can ever see.
                    .dismissKeyboardOnTap()
                }
                .appBoundedScroll()
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle("receipt_sheet_title".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("cancel".localized) { dismiss() }
                        .foregroundStyle(.secondary)
                }
            }
        }
        .appSheetChrome()
        // Outside the NavigationStack, after the chrome — the placement every
        // other create sheet uses. A `ToolbarItemGroup(placement: .keyboard)`
        // declared deeper in the hierarchy does not reliably resolve.
        .keyboardToolbar()
        .onDisappear { previewTask?.cancel() }
    }

    private var amountCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("receipt_amount_label".localized)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(palette.textSecondary)

            HStack(spacing: AppSpacing.small) {
                TextField("0", text: $amountText)
                    .keyboardType(.decimalPad)
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .monospacedDigit()
                    .frame(minHeight: 52)
                    .onChange(of: amountText) { newValue in
                        let normalized = MoneyInput.normalizedForDisplay(
                            newValue,
                            currencyCode: currencyCode
                        )
                        if normalized != newValue {
                            amountText = normalized
                        }
                        schedulePreview()
                    }
                    // The sanitizer only ever saw keystrokes, and until the
                    // preview lands the code behind it is the caller's display
                    // guess. When the server names a zero-decimal currency the
                    // tiyin typed under that guess have to go, or the record
                    // comes back 422 amount.sub_unit_not_allowed.
                    .onChange(of: currencyCode) { newCode in
                        let current = amountText
                        let normalized = MoneyInput.normalizedForDisplay(
                            current,
                            currencyCode: newCode
                        )
                        if normalized != current {
                            amountText = normalized
                        }
                    }
                    .accessibilityLabel("receipt_amount_label".localized)

                Text(MoneyCodec.currencySymbol(for: currencyCode))
                    .font(.headline)
                    .foregroundStyle(palette.textSecondary)
                    .accessibilityHidden(true)
            }
        }
        .padding(AppSpacing.large)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
    }

    /// Where the money would land — advisory, from the server's own preview.
    private func previewCard(_ preview: CashReceiptPreview) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            Text("receipt_preview_title".localized)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(palette.textSecondary)

            ForEach(preview.allocations) { allocation in
                HStack(alignment: .firstTextBaseline) {
                    Text(allocation.title ?? "receipt_preview_row_fallback".localized)
                        .font(.footnote)
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                    Spacer()
                    if let minor = allocation.amountMinor {
                        Text(MoneyCodec.currencyString(fromMinorUnits: minor, code: currencyCode))
                            .font(.footnote.weight(.semibold))
                            .monospacedDigit()
                    }
                }
            }
        }
        .padding(AppSpacing.large)
        .appSurface(cornerRadius: AppRadius.large, shadow: .none)
    }

    private var submitButton: some View {
        Button {
            Task { await submit() }
        } label: {
            HStack {
                if isSubmitting { ProgressView().tint(AppColors.onPrimary) }
                Text("receipt_record_button".localized)
                    .font(.headline.weight(.semibold))
            }
            .frame(maxWidth: .infinity, minHeight: 52)
        }
        .buttonStyle(.borderedProminent)
        .tint(AppColors.primary)
        .disabled(request == nil || isSubmitting)
        .contentShape(Rectangle())
    }

    /// Debounced: the endpoint is a real request, not a keystroke service.
    private func schedulePreview() {
        previewTask?.cancel()
        preview = nil
        guard let request else { return }
        previewTask = Task {
            try? await Task.sleep(nanoseconds: 600_000_000)
            guard !Task.isCancelled else { return }
            let result = await store.preview(request)
            guard !Task.isCancelled else { return }
            preview = result
            // Latch the currency the server actually allocated in, and keep the
            // last one it named: `preview` is cleared on every keystroke, so
            // reading the code off it directly would drop the sheet back to the
            // caller's display guess between debounces — relabelling live money
            // mid-typing. Only ever widened by an answer, never by a request.
            if let named = MoneyCodec.normalizedCurrencyCode(result?.currency) {
                serverCurrencyCode = named
            }
        }
    }

    @MainActor
    private func submit() async {
        guard let request else { return }
        isSubmitting = true
        defer { isSubmitting = false }

        if await store.record(request, formToken: formToken) != nil {
            AppHaptics.success()
            dismiss()
        } else {
            AppHaptics.error()
        }
    }
}
