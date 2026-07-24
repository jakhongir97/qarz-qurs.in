import SwiftUI

private struct PairChatPresentationModifier: ViewModifier {
    let pairId: Int
    let scopeContext: ScopeContext
    let counterpartyName: String?
    let defaultPayAmount: Int
    let debtsViewModel: DebtsViewModel
    let expensesViewModel: ExpensesViewModel
    let pairDetailViewModel: PairDetailViewModel
    @Binding var selectedSummary: ChatSummaryItem?
    @Binding var targetedPayRequest: MoneyChatTargetedPayRequest?
    @Binding var showPaySheet: Bool
    @Binding var showCreateExpenseSheet: Bool
    @Binding var showCreateDebtSheet: Bool
    @Binding var showBorrowRequestSheet: Bool
    @Binding var showConsolidationSheet: Bool
    @Binding var detailNavigationTarget: PairChatView.DetailNavigationTarget?
    let presentPendingTargetedPayIfNeeded: () -> Void
    let scheduleRefresh: () -> Void

    func body(content: Content) -> some View {
        content
            .moneyChatCommonSheets(
                scopeContext: scopeContext,
                selectedSummary: $selectedSummary,
                targetedPayRequest: $targetedPayRequest,
                presentPendingTargetedPayIfNeeded: presentPendingTargetedPayIfNeeded,
                scheduleRefresh: scheduleRefresh
            )
            .sheet(isPresented: $showPaySheet, onDismiss: scheduleRefresh) {
                PayFlowView(
                    scope: scopeContext,
                    allowTargetSelection: true,
                    defaultAmount: defaultPayAmount,
                    defaultMode: .all
                )
            }
            .sheet(isPresented: $showCreateExpenseSheet, onDismiss: scheduleRefresh) {
                CreatePairExpenseView(viewModel: expensesViewModel)
            }
            .sheet(isPresented: $showCreateDebtSheet, onDismiss: scheduleRefresh) {
                CreatePairDebtView(
                    viewModel: debtsViewModel,
                    counterpartyName: counterpartyName
                )
            }
            .sheet(isPresented: $showBorrowRequestSheet, onDismiss: scheduleRefresh) {
                PairBorrowRequestSheet(viewModel: pairDetailViewModel)
            }
            .sheet(isPresented: $showConsolidationSheet, onDismiss: scheduleRefresh) {
                PairConsolidationSheet(viewModel: pairDetailViewModel)
            }
            .navigationDestination(
                isPresented: MoneyChatNavigationSupport.detailNavigationBinding(
                    target: $detailNavigationTarget
                )
            ) {
                PairChatDetailDestination(
                    pairId: pairId,
                    detailNavigationTarget: detailNavigationTarget,
                    pairDetailViewModel: pairDetailViewModel
                )
            }
    }
}

private struct PairChatDetailDestination: View {
    let pairId: Int
    let detailNavigationTarget: PairChatView.DetailNavigationTarget?
    let pairDetailViewModel: PairDetailViewModel

    var body: some View {
        switch detailNavigationTarget {
        case .expense(let expenseId):
            ExpenseDetailView(scope: .pair(pairId), expenseId: expenseId)
        case .debt(let debtId):
            DebtDetailView(scope: .pair(pairId), debtId: debtId)
        case .consolidation(let proposalId):
            PairConsolidationDetailView(
                proposalId: proposalId,
                viewModel: pairDetailViewModel
            )
        case .none:
            EmptyView()
        }
    }
}

private struct PairBorrowRequestSheet: View {
    @ObservedObject var viewModel: PairDetailViewModel
    @Environment(\.dismiss) private var dismiss
    @AppStorage(AppPreferenceKey.supportedCurrencyCodes)
    private var supportedCurrencyCodesStorage = AppPreferenceDefaults.supportedCurrencyCodes
    @State private var title = ""
    @State private var amount = ""
    @State private var note = ""
    @State private var currencyCode = "UZS"

    private var currencyOptions: [String] {
        PayFlowCurrencySupport.currencyOptions(from: supportedCurrencyCodesStorage)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("label_request".localized) {
                    TextField("label_title".localized, text: $title)
                    TextField("label_amount".localized, text: $amount)
                        .keyboardType(.decimalPad)
                    Picker("label_currency".localized, selection: $currencyCode) {
                        ForEach(currencyOptions, id: \.self) { code in
                            Text(code).tag(code)
                        }
                    }
                    TextField("label_note_optional".localized, text: $note, axis: .vertical)
                        .lineLimit(2...4)
                }

                if let error = viewModel.errorMessage {
                    Section {
                        Text(error)
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(AppColors.error)
                    }
                }
            }
            .navigationTitle("menu_borrow_request_plain".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("cancel".localized) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(viewModel.isLoading ? "status_creating".localized : "button_create".localized) {
                        Task { await createRequest() }
                    }
                    .disabled(viewModel.isLoading || title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                if !currencyOptions.contains(currencyCode) {
                    currencyCode = currencyOptions.first ?? "UZS"
                }
            }
        }
    }

    private func createRequest() async {
        let success = await viewModel.createBorrowRequest(
            title: title,
            amount: amount,
            note: note,
            currencyCode: currencyCode
        )
        if success {
            dismiss()
        }
    }
}

private struct PairConsolidationSheet: View {
    @ObservedObject var viewModel: PairDetailViewModel
    @AppStorage(AppPreferenceKey.supportedCurrencyCodes)
    private var supportedCurrencyCodesStorage = AppPreferenceDefaults.supportedCurrencyCodes
    @State private var currencyCode = "UZS"
    @State private var includeDueDate = false
    @State private var dueDate = Date()
    @State private var preview: ConsolidationProposal?
    @State private var previewInput: ConsolidationPreviewRequest?

    private var currencyOptions: [String] {
        PayFlowCurrencySupport.currencyOptions(from: supportedCurrencyCodesStorage)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("menu_consolidate_plain".localized)
                            .font(.system(.title2, design: .rounded, weight: .bold))
                            .foregroundStyle(.primary)
                        Text("desc_consolidate_plain".localized)
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        Picker("label_target_currency".localized, selection: $currencyCode) {
                            ForEach(currencyOptions, id: \.self) { code in
                                Text(code).tag(code)
                            }
                        }
                        .pickerStyle(.segmented)

                        Toggle("label_set_due_date".localized, isOn: $includeDueDate)
                        if includeDueDate {
                            DatePicker("label_due_date".localized, selection: $dueDate, displayedComponents: .date)
                        }
                    }
                    .padding(16)
                    .chatCardStyle(cornerRadius: 18)

                    if let proposal = preview {
                        PairConsolidationPreviewCard(proposal: proposal)
                    } else {
                        Text("consolidation_preview_first".localized)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                    }

                    if let error = viewModel.errorMessage {
                        AppErrorBanner(message: error)
                    }
                }
                .padding(20)
                .padding(.bottom, 90)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                HStack(spacing: 12) {
                    Button {
                        Task { await previewProposal() }
                    } label: {
                        Text("button_preview".localized)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isLoading)

                    Button {
                        Task { await createProposal() }
                    } label: {
                        Text(viewModel.isLoading ? "status_working".localized : "button_create".localized)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(viewModel.isLoading || !canCreateReviewedProposal)
                }
                .padding(16)
                .background(AppColors.background)
            }
            .navigationTitle("menu_consolidate_plain".localized)
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                if !currencyOptions.contains(currencyCode) {
                    currencyCode = currencyOptions.first ?? "UZS"
                }
            }
            .onChange(of: currencyCode) { _ in invalidatePreview() }
            .onChange(of: includeDueDate) { _ in invalidatePreview() }
            .onChange(of: dueDate) { _ in invalidatePreview() }
        }
    }

    private func previewProposal() async {
        let input = currentInput
        let result = await viewModel.previewConsolidation(
            targetCurrencyCode: input.targetCurrencyCode,
            obligationIds: input.obligationIds,
            dueDate: input.dueDate
        )
        guard input == currentInput else { return }
        preview = result
        previewInput = result == nil ? nil : input
    }

    private func createProposal() async {
        guard canCreateReviewedProposal,
              let reviewedProposal = preview,
              let input = previewInput else { return }
        guard let obligationIds = PairConsolidationPresentationSupport.reviewedObligationIds(
            proposal: reviewedProposal,
            reviewedInput: input,
            currentInput: currentInput
        ) else { return }

        preview = await viewModel.createConsolidation(
            targetCurrencyCode: input.targetCurrencyCode,
            obligationIds: obligationIds,
            dueDate: input.dueDate
        )
        previewInput = nil
    }

    private var currentInput: ConsolidationPreviewRequest {
        ConsolidationPreviewRequest(
            targetCurrencyCode: MoneyCodec.normalizedCurrencyCode(currencyCode) ?? currencyCode,
            obligationIds: nil,
            dueDate: dueDateString
        )
    }

    private var canCreateReviewedProposal: Bool {
        guard let preview, let previewInput else { return false }
        return PairConsolidationPresentationSupport.reviewedObligationIds(
            proposal: preview,
            reviewedInput: previewInput,
            currentInput: currentInput
        ) != nil
    }

    private func invalidatePreview() {
        preview = nil
        previewInput = nil
    }

    private var dueDateString: String? {
        guard includeDueDate else { return nil }
        return Self.dateFormatter.string(from: dueDate)
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()
}

private struct PairConsolidationPreviewCard: View {
    let proposal: ConsolidationProposal

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(proposal.id > 0 ? "label_consolidation".localized : "button_preview".localized)
                .font(.system(.subheadline, design: .rounded, weight: .bold))
                .foregroundStyle(.primary)

            if let total = proposal.targetTotal {
                Text(PairConsolidationPresentationSupport.amountText(total, currencyCode: proposal.targetCurrencyCode))
                    .font(.system(.title2, design: .rounded, weight: .bold))
                    .foregroundStyle(.primary)
            }

            PairConsolidationTermsView(proposal: proposal)
        }
        .padding(16)
        .chatCardStyle(cornerRadius: 18)
    }
}

struct PairConsolidationTermsView: View {
    let proposal: ConsolidationProposal
    var currentUserId: Int? = nil
    @State private var showsAgreementReference = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let status = proposal.statusLabel?.trimmingCharacters(in: .whitespacesAndNewlines),
               !status.isEmpty {
                AppStatusPill(status, systemImage: "doc.text.magnifyingglass", tint: AppColors.primary)
            }

            if let dueDate = proposal.dueDate {
                Text(String(format: "due_date_value".localized, Self.readableDate(dueDate)))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            // Plain-language direction instead of legalese "Debtor: Member"
            // rows that read like a database dump.
            if let directionText {
                Text(directionText)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)
            }

            if let summary = proposal.acceptanceDocument?.summary, !summary.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(summary, id: \.self) { item in
                        Text("• \(item)")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if let items = proposal.items, !items.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(items) { item in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.title?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
                                 ? item.title ?? ""
                                 : item.sourceType?.title ?? "type_debt".localized)
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.primary)

                            if let originalAmount = item.originalAmount {
                                termLine(
                                    "consolidation_original_amount".localized,
                                    PairConsolidationPresentationSupport.amountText(
                                        originalAmount,
                                        currencyCode: item.currencyCode
                                    )
                                )
                            }
                            if let remainingAmount = item.remainingAmount {
                                termLine(
                                    "remaining".localized,
                                    PairConsolidationPresentationSupport.amountText(
                                        remainingAmount,
                                        currencyCode: item.currencyCode
                                    )
                                )
                            }
                            if let convertedAmount = item.convertedAmount {
                                termLine(
                                    "consolidation_converted_amount".localized,
                                    PairConsolidationPresentationSupport.amountText(
                                        convertedAmount,
                                        currencyCode: item.targetCurrencyCode ?? proposal.targetCurrencyCode
                                    )
                                )
                            }
                            // A conversion rate only means something when the
                            // item is actually being converted.
                            if let fxLine = fxRateLine(for: item) {
                                termLine("label_fx_rate".localized, fxLine)
                            }
                            if let period = item.period?.trimmingCharacters(in: .whitespacesAndNewlines),
                               !period.isEmpty {
                                termLine("label_period".localized, period)
                            }
                            if let dueDate = item.dueDate?.trimmingCharacters(in: .whitespacesAndNewlines),
                               !dueDate.isEmpty {
                                termLine("label_due_date".localized, Self.readableDate(dueDate))
                            }
                        }
                        .padding(10)
                        .appSurface(cornerRadius: AppRadius.small, shadow: .none)
                    }
                }
            }

            if let document = proposal.acceptanceDocument {
                if let acceptanceText = document.acceptanceText {
                    Text(acceptanceText)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.primary)
                }
                if let checkboxLabel = document.checkboxLabel {
                    Label(checkboxLabel, systemImage: "checkmark.square")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                }
                if let legalNote = document.legalNote {
                    Text(legalNote)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                }

                // The raw content hash is a developer internal; keep it
                // reachable for support, but off the card by default.
                DisclosureGroup(isExpanded: $showsAgreementReference) {
                    Text(document.contentHash)
                        .font(.system(.caption2, design: .monospaced, weight: .regular))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                        .padding(.top, 4)
                } label: {
                    Text("consolidation_agreement_reference".localized)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.secondary)
                }
                .tint(AppColors.primary)
            }
        }
    }

    private var directionText: String? {
        guard let currentUserId else { return nil }
        if proposal.debtorId == currentUserId {
            return "consolidation_direction_you_owe".localized
        }
        if proposal.creditorId == currentUserId {
            return "consolidation_direction_owed_to_you".localized
        }
        return nil
    }

    // Server strings are wire-format "yyyy-MM-dd"; users get their locale's
    // date rendering instead.
    static func readableDate(_ rawValue: String) -> String {
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let date = Self.wireDateFormatter.date(from: trimmed) else {
            return trimmed
        }
        return AppDateFormat.date(date)
    }

    private static let wireDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    private func fxRateLine(for item: ConsolidationProposalItem) -> String? {
        guard let raw = item.fxRate?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty else {
            return nil
        }

        let sourceCode = MoneyCodec.normalizedCurrencyCode(item.currencyCode)
        let targetCode = MoneyCodec.normalizedCurrencyCode(
            item.targetCurrencyCode ?? proposal.targetCurrencyCode
        )

        // Same-currency items are not converted; a rate row is pure noise.
        if let sourceCode, let targetCode, sourceCode == targetCode {
            return nil
        }

        guard let sourceCode,
              let targetCode,
              let rate = Decimal(string: raw, locale: Locale(identifier: "en_US_POSIX")) else {
            return raw
        }

        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 4
        let rateText = formatter.string(from: rate as NSDecimalNumber) ?? raw
        return "1 \(sourceCode) = \(rateText) \(targetCode)"
    }

    private func termLine(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title)
            Spacer(minLength: 8)
            Text(value)
                .multilineTextAlignment(.trailing)
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(.secondary)
    }
}

enum PairConsolidationPresentationSupport {
    static func amountText(_ amount: Int, currencyCode: String?) -> String {
        guard let currencyCode = MoneyCodec.normalizedCurrencyCode(currencyCode) else {
            return MoneyCodec.decimalString(fromMinorUnits: amount)
        }
        return MoneyCodec.currencyString(fromMinorUnits: amount, code: currencyCode)
    }

    static func reviewedObligationIds(
        proposal: ConsolidationProposal,
        reviewedInput: ConsolidationPreviewRequest,
        currentInput: ConsolidationPreviewRequest
    ) -> [Int]? {
        guard reviewedInput == currentInput,
              let items = proposal.items,
              !items.isEmpty else { return nil }
        let ids = items.compactMap(\.obligationId)
        guard ids.count == items.count,
              ids.allSatisfy({ $0 > 0 }),
              Set(ids).count == ids.count else { return nil }
        return ids
    }
}

private struct PairConsolidationDetailView: View {
    let proposalId: Int
    @ObservedObject var viewModel: PairDetailViewModel
    @State private var proposal: ConsolidationProposal?
    @State private var isLoading = true

    var body: some View {
        ZStack {
            ChatBackground()

            if isLoading {
                ProgressView()
            } else if let proposal {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("label_consolidation".localized)
                            .font(.system(.title2, design: .rounded, weight: .bold))

                        if let total = proposal.targetTotal {
                            Text(PairConsolidationPresentationSupport.amountText(
                                total,
                                currencyCode: proposal.targetCurrencyCode
                            ))
                            .font(.system(.largeTitle, design: .rounded, weight: .bold))
                        }

                        PairConsolidationTermsView(proposal: proposal)
                            .padding(16)
                            .chatCardStyle(cornerRadius: 20)
                    }
                    .padding(20)
                }
            } else {
                VStack(spacing: 12) {
                    Image(systemName: "doc.text.magnifyingglass")
                        .font(.largeTitle.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text("title_consolidation_proposal".localized)
                        .font(.headline)
                    Text(viewModel.errorMessage ?? "error_try_again".localized)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(24)
            }
        }
        .navigationTitle("title_consolidation_proposal".localized)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: proposalId) {
            isLoading = true
            proposal = await viewModel.consolidationProposal(id: proposalId)
            isLoading = false
        }
    }
}

extension View {
    func pairChatPresentations(
        pairId: Int,
        scopeContext: ScopeContext,
        counterpartyName: String?,
        defaultPayAmount: Int,
        debtsViewModel: DebtsViewModel,
        expensesViewModel: ExpensesViewModel,
        selectedSummary: Binding<ChatSummaryItem?>,
        targetedPayRequest: Binding<MoneyChatTargetedPayRequest?>,
        showPaySheet: Binding<Bool>,
        showCreateExpenseSheet: Binding<Bool>,
        showCreateDebtSheet: Binding<Bool>,
        showBorrowRequestSheet: Binding<Bool>,
        showConsolidationSheet: Binding<Bool>,
        pairDetailViewModel: PairDetailViewModel,
        detailNavigationTarget: Binding<PairChatView.DetailNavigationTarget?>,
        presentPendingTargetedPayIfNeeded: @escaping () -> Void,
        scheduleRefresh: @escaping () -> Void
    ) -> some View {
        modifier(
            PairChatPresentationModifier(
                pairId: pairId,
                scopeContext: scopeContext,
                counterpartyName: counterpartyName,
                defaultPayAmount: defaultPayAmount,
                debtsViewModel: debtsViewModel,
                expensesViewModel: expensesViewModel,
                pairDetailViewModel: pairDetailViewModel,
                selectedSummary: selectedSummary,
                targetedPayRequest: targetedPayRequest,
                showPaySheet: showPaySheet,
                showCreateExpenseSheet: showCreateExpenseSheet,
                showCreateDebtSheet: showCreateDebtSheet,
                showBorrowRequestSheet: showBorrowRequestSheet,
                showConsolidationSheet: showConsolidationSheet,
                detailNavigationTarget: detailNavigationTarget,
                presentPendingTargetedPayIfNeeded: presentPendingTargetedPayIfNeeded,
                scheduleRefresh: scheduleRefresh
            )
        )
    }
}
