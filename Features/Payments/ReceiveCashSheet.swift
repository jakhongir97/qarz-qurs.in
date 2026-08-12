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

    /// What the sheet knows about `POST /receipts/preview` right now.
    ///
    /// A bare `CashReceiptPreview?` conflated three different states, and the
    /// one that matters was invisible: §0.0.22 has the endpoint answer **200
    /// with an empty allocation list** when the person owes nothing, which read
    /// here exactly like "no preview yet" — so the sheet stayed silent, kept
    /// Submit armed, and walked the recorder into a `422
    /// receipt.nothing_to_allocate` that the resolver renders as a complaint
    /// about what they typed.
    private enum PreviewState {
        /// Nothing on screen: nothing typed yet, a keystroke has cleared the
        /// last answer, or the preview request itself failed. A FAILURE lands
        /// here on purpose — the preview is advisory, and a call that did not
        /// answer must never block a recording the server would have accepted.
        case idle
        /// The server answered, and this person owes the recorder nothing that
        /// the amount could be allocated against.
        case empty
        case allocations(CashReceiptPreview)
    }

    @ObservedObject private var store: CashReceiptsStore
    @State private var amountText = ""
    @State private var previewState: PreviewState = .idle
    @State private var isSubmitting = false
    @State private var previewTask: Task<Void, Never>?
    /// The currency the SERVER allocates in, as stated by its own preview.
    ///
    /// Latched rather than read off `previewState` directly because `schedulePreview`
    /// clears the breakdown on every keystroke: the allocation currency belongs
    /// to this counterparty and scope, not to the last request, so re-guessing it
    /// between debounces would flicker the label on the amount field and, worse,
    /// re-open the decimal rule the server already closed.
    @State private var serverCurrencyCode: String?
    /// One sheet = one intent; retries replay, a second sheet is a new act.
    @State private var formToken = UUID().uuidString
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    /// `@MainActor` so the `.shared` default argument resolves where reading a
    /// main-actor isolated singleton is legal; every call site is a view body.
    @MainActor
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

    /// The only preview state that gates Submit. Deliberately not "no preview":
    /// see `PreviewState.idle`.
    private var hasNothingToAllocate: Bool {
        if case .empty = previewState { return true }
        return false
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

                        previewSection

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
        // The store is process-wide, so its `errorMessage` outlives whichever
        // surface set it: a failed confirm in the Activity inbox opened this
        // sheet with a red banner about a receipt nobody is recording here, and
        // a failed record left one painted over the inbox after the sheet was
        // gone. The message belongs to the act, so it is cleared at both ends —
        // `record` only dismisses on success, so a real failure still keeps the
        // sheet up with its own message.
        .onAppear { store.errorMessage = nil }
        .onDisappear {
            previewTask?.cancel()
            store.errorMessage = nil
        }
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

    @ViewBuilder
    private var previewSection: some View {
        switch previewState {
        case .allocations(let preview):
            previewCard(preview)
        case .empty:
            // Said where the breakdown would have been, because that is the
            // question the recorder is asking of this space. Stated as a fact
            // about the counterparty's balance, not as a validation error:
            // nothing they typed is wrong.
            Text("receipt_preview_nothing_to_allocate".localized)
                .font(.footnote)
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(AppSpacing.large)
                .appSurface(cornerRadius: AppRadius.large, shadow: .none)
        case .idle:
            EmptyView()
        }
    }

    /// Where the money would land — advisory, from the server's own preview.
    private func previewCard(_ preview: CashReceiptPreview) -> some View {
        let unallocatedMinor = Self.unallocatedMinorUnits(in: preview)

        return VStack(alignment: .leading, spacing: AppSpacing.small) {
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

            if preview.amountMinor != nil || unallocatedMinor != nil {
                Divider()
            }

            // `amount_minor` is what the server WOULD allocate, not what was
            // typed: `PreviewCashReceiptController` answers a partial plan as a
            // clean 200, and `RecordCashReceiptAction` then stores "what was
            // actually allocated, not what was asked for". With only the
            // per-obligation rows on screen, a receipt written for more than the
            // open debts recorded less than the cash that changed hands and the
            // difference was never said out loud.
            if let allocatedMinor = preview.amountMinor {
                summaryRow(title: "label_allocated".localized, minorUnits: allocatedMinor)
            }

            if let unallocatedMinor {
                summaryRow(
                    title: "pay_amount_not_allocated".localized,
                    minorUnits: unallocatedMinor
                )
            }
        }
        .padding(AppSpacing.large)
        .appSurface(cornerRadius: AppRadius.large, shadow: .none)
    }

    /// A total line under the breakdown: the allocation row's own shape, with
    /// the weight moved onto the label so it reads as a sum, not an obligation.
    private func summaryRow(title: String, minorUnits: Int) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(palette.textSecondary)
                .lineLimit(2)
            Spacer()
            Text(MoneyCodec.currencyString(fromMinorUnits: minorUnits, code: currencyCode))
                .font(.footnote.weight(.semibold))
                .monospacedDigit()
        }
    }

    /// What the receipt could NOT be allocated against, when there is such a
    /// figure to state. Static so the rule can be pinned without hosting a view.
    ///
    /// Nil covers both silences: a deploy predating `amount_left_minor` (the key
    /// decodes nil, never a fabricated zero) and a receipt that landed entirely
    /// on open debts, which has no remainder to announce.
    static func unallocatedMinorUnits(in preview: CashReceiptPreview) -> Int? {
        guard let left = preview.amountLeftMinor, left > 0 else { return nil }
        return left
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
        }
        // `.borderedProminent` paints its label white whatever the tint, and
        // `AppColors.primary` IS near-white in dark mode — the one submit on a
        // real-cash sheet rendered as a blank pill. The app's own primary style
        // pins `onPrimary` and owns the full-width geometry.
        .buttonStyle(.appPrimary(isLoading: isSubmitting))
        // The empty preview is a refusal the server has already stated (§0.0.22
        // answers 200 with an empty list, then 422s the record). Submitting
        // anyway can only produce that 422, so the button reflects it.
        .disabled(request == nil || isSubmitting || hasNothingToAllocate)
    }

    /// Debounced: the endpoint is a real request, not a keystroke service.
    private func schedulePreview() {
        previewTask?.cancel()
        previewState = .idle
        guard let request else { return }
        previewTask = Task {
            try? await Task.sleep(nanoseconds: 600_000_000)
            guard !Task.isCancelled else { return }
            let result = await store.preview(request)
            guard !Task.isCancelled else { return }
            if let result {
                previewState = result.allocations.isEmpty ? .empty : .allocations(result)
            } else {
                previewState = .idle
            }
            // Latch the currency the server actually allocated in, and keep the
            // last one it named: `previewState` is cleared on every keystroke,
            // so reading the code off it directly would drop the sheet back to the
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
        // The button is already disabled for this, but a debounce landing on the
        // same frame as the tap could beat it — and the only outcome would be a
        // 422 the recorder can do nothing about.
        guard !hasNothingToAllocate else { return }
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
