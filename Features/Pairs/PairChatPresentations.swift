import SwiftUI

private struct PairChatPresentationModifier: ViewModifier {
    let pairId: Int
    let scopeContext: ScopeContext
    let currentUserId: Int?
    let defaultPayAmount: Int
    let debtsViewModel: DebtsViewModel
    let expensesViewModel: ExpensesViewModel
    let pairDetailViewModel: PairDetailViewModel
    @Binding var selectedSummary: ChatSummaryItem?
    @Binding var targetedPayRequest: MoneyChatTargetedPayRequest?
    @Binding var showIntentSheet: Bool
    @Binding var pendingIntent: ChatIntent?
    @Binding var isSubmittingIntent: Bool
    @Binding var showPaySheet: Bool
    @Binding var showCreateExpenseSheet: Bool
    @Binding var showCreateDebtSheet: Bool
    @Binding var showBorrowRequestSheet: Bool
    @Binding var showConsolidationSheet: Bool
    @Binding var detailNavigationTarget: PairChatView.DetailNavigationTarget?
    @Binding var intentError: String?
    let presentPendingTargetedPayIfNeeded: () -> Void
    let scheduleRefresh: () -> Void
    let submitIntent: () -> Void

    func body(content: Content) -> some View {
        content
            .moneyChatCommonSheets(
                scopeContext: scopeContext,
                currentUserId: currentUserId,
                members: [],
                selectedSummary: $selectedSummary,
                targetedPayRequest: $targetedPayRequest,
                showIntentSheet: $showIntentSheet,
                pendingIntent: $pendingIntent,
                isSubmittingIntent: $isSubmittingIntent,
                presentPendingTargetedPayIfNeeded: presentPendingTargetedPayIfNeeded,
                scheduleRefresh: scheduleRefresh,
                submitIntent: submitIntent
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
                CreatePairDebtView(viewModel: debtsViewModel)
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
                    detailNavigationTarget: detailNavigationTarget
                )
            }
            .moneyChatIntentErrorAlert(
                title: "chat_error_understand".localized,
                dismissButtonTitle: "ok".localized,
                intentError: $intentError
            )
    }
}

private struct PairChatDetailDestination: View {
    let pairId: Int
    let detailNavigationTarget: PairChatView.DetailNavigationTarget?

    var body: some View {
        switch detailNavigationTarget {
        case .expense(let expenseId):
            ExpenseDetailView(scope: .pair(pairId), expenseId: expenseId)
        case .debt(let debtId):
            DebtDetailView(scope: .pair(pairId), debtId: debtId)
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
                Section("Request") {
                    TextField("Title", text: $title)
                    TextField("Amount", text: $amount)
                        .keyboardType(.decimalPad)
                    Picker("Currency", selection: $currencyCode) {
                        ForEach(currencyOptions, id: \.self) { code in
                            Text(code).tag(code)
                        }
                    }
                    TextField("Note", text: $note, axis: .vertical)
                        .lineLimit(2...4)
                }

                if let error = viewModel.errorMessage {
                    Section {
                        Text(error)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(AppColors.error)
                    }
                }
            }
            .navigationTitle("Borrow request")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(viewModel.isLoading ? "Creating..." : "Create") {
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

    private var currencyOptions: [String] {
        PayFlowCurrencySupport.currencyOptions(from: supportedCurrencyCodesStorage)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Consolidate obligations")
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundStyle(.primary)
                        Text("Uses all open pair obligations that you owe unless the backend receives explicit obligation ids.")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        Picker("Target currency", selection: $currencyCode) {
                            ForEach(currencyOptions, id: \.self) { code in
                                Text(code).tag(code)
                            }
                        }
                        .pickerStyle(.segmented)

                        Toggle("Set due date", isOn: $includeDueDate)
                        if includeDueDate {
                            DatePicker("Due date", selection: $dueDate, displayedComponents: .date)
                        }
                    }
                    .padding(16)
                    .chatCardStyle(cornerRadius: 18)

                    if let proposal = preview ?? viewModel.latestConsolidationProposal {
                        PairConsolidationPreviewCard(proposal: proposal)
                    }

                    if let error = viewModel.errorMessage {
                        Text(error)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(AppColors.error)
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
                        Text("Preview")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isLoading)

                    Button {
                        Task { await createProposal() }
                    } label: {
                        Text(viewModel.isLoading ? "Working..." : "Create")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(viewModel.isLoading)
                }
                .padding(16)
                .background(.ultraThinMaterial)
            }
            .navigationTitle("Consolidation")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                if !currencyOptions.contains(currencyCode) {
                    currencyCode = currencyOptions.first ?? "UZS"
                }
            }
        }
    }

    private func previewProposal() async {
        preview = await viewModel.previewConsolidation(
            targetCurrencyCode: currencyCode,
            dueDate: dueDateString
        )
    }

    private func createProposal() async {
        preview = await viewModel.createConsolidation(
            targetCurrencyCode: currencyCode,
            dueDate: dueDateString
        )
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
            Text("Proposal #\(proposal.id)")
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundStyle(.primary)

            if let total = proposal.targetTotal {
                Text(MoneyCodec.currencyString(fromMinorUnits: total, code: proposal.targetCurrencyCode ?? "UZS"))
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
            }

            if let items = proposal.items, !items.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(items) { item in
                        HStack {
                            Text(item.sourceType?.title ?? "Obligation")
                            Spacer()
                            if let remaining = item.remainingAmount {
                                Text(MoneyCodec.currencyString(fromMinorUnits: remaining, code: item.currencyCode ?? "UZS"))
                            }
                        }
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(16)
        .chatCardStyle(cornerRadius: 18)
    }
}

extension View {
    func pairChatPresentations(
        pairId: Int,
        scopeContext: ScopeContext,
        currentUserId: Int?,
        defaultPayAmount: Int,
        debtsViewModel: DebtsViewModel,
        expensesViewModel: ExpensesViewModel,
        selectedSummary: Binding<ChatSummaryItem?>,
        targetedPayRequest: Binding<MoneyChatTargetedPayRequest?>,
        showIntentSheet: Binding<Bool>,
        pendingIntent: Binding<ChatIntent?>,
        isSubmittingIntent: Binding<Bool>,
        showPaySheet: Binding<Bool>,
        showCreateExpenseSheet: Binding<Bool>,
        showCreateDebtSheet: Binding<Bool>,
        showBorrowRequestSheet: Binding<Bool>,
        showConsolidationSheet: Binding<Bool>,
        pairDetailViewModel: PairDetailViewModel,
        detailNavigationTarget: Binding<PairChatView.DetailNavigationTarget?>,
        intentError: Binding<String?>,
        presentPendingTargetedPayIfNeeded: @escaping () -> Void,
        scheduleRefresh: @escaping () -> Void,
        submitIntent: @escaping () -> Void
    ) -> some View {
        modifier(
            PairChatPresentationModifier(
                pairId: pairId,
                scopeContext: scopeContext,
                currentUserId: currentUserId,
                defaultPayAmount: defaultPayAmount,
                debtsViewModel: debtsViewModel,
                expensesViewModel: expensesViewModel,
                pairDetailViewModel: pairDetailViewModel,
                selectedSummary: selectedSummary,
                targetedPayRequest: targetedPayRequest,
                showIntentSheet: showIntentSheet,
                pendingIntent: pendingIntent,
                isSubmittingIntent: isSubmittingIntent,
                showPaySheet: showPaySheet,
                showCreateExpenseSheet: showCreateExpenseSheet,
                showCreateDebtSheet: showCreateDebtSheet,
                showBorrowRequestSheet: showBorrowRequestSheet,
                showConsolidationSheet: showConsolidationSheet,
                detailNavigationTarget: detailNavigationTarget,
                intentError: intentError,
                presentPendingTargetedPayIfNeeded: presentPendingTargetedPayIfNeeded,
                scheduleRefresh: scheduleRefresh,
                submitIntent: submitIntent
            )
        )
    }
}
