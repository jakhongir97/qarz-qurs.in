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

    private var currencyCode: String {
        defaultCurrencyCode ?? "UZS"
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
                }
                .appBoundedScroll()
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
