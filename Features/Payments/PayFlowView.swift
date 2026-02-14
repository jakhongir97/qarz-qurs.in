import SwiftUI

struct PayFlowView: View {
    let scope: ScopeContext
    let allowTargetSelection: Bool
    let defaultAmount: Int?
    let defaultMode: PayMode
    let fixedTarget: PayTarget?

    @StateObject private var viewModel: PayViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var amountText: String = ""
    @State private var mode: PayMode
    @State private var targetType: ObligationSourceType = .expense
    @State private var targetIdText: String = ""

    init(
        scope: ScopeContext,
        allowTargetSelection: Bool = true,
        defaultAmount: Int? = nil,
        defaultMode: PayMode = .all,
        fixedTarget: PayTarget? = nil
    ) {
        self.scope = scope
        self.allowTargetSelection = allowTargetSelection
        self.defaultAmount = defaultAmount
        self.defaultMode = defaultMode
        self.fixedTarget = fixedTarget
        _viewModel = StateObject(wrappedValue: PayViewModel(scope: scope))
        _mode = State(initialValue: fixedTarget == nil ? defaultMode : .target)
        if let fixedTarget {
            _targetType = State(initialValue: fixedTarget.sourceType)
            _targetIdText = State(initialValue: String(fixedTarget.sourceId))
        }
    }

    private var formContent: some View {
        Form {
            Section {
                HStack {
                    Text(mode == .all ? "label_amount_optional".localized : "label_amount".localized)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                
                TextField("0", text: $amountText)
                    .font(.title2)
                    .keyboardType(.decimalPad)
            }
            
            if allowTargetSelection && fixedTarget == nil {
                Section {
                    HStack {
                        Text("label_pay_mode".localized)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                    }
                    
                    Picker("label_mode".localized, selection: $mode) {
                        Text("mode_all".localized).tag(PayMode.all)
                        Text("mode_target".localized).tag(PayMode.target)
                    }
                    .pickerStyle(.segmented)
                }
            }
            
            if allowTargetSelection && fixedTarget == nil && mode == .target {
                Section {
                    HStack {
                        Text("label_target".localized)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                    }
                    
                    Picker("label_type".localized, selection: $targetType) {
                        Text("type_debt".localized).tag(ObligationSourceType.debt)
                        Text("type_expense".localized).tag(ObligationSourceType.expense)
                        Text("type_bundle".localized).tag(ObligationSourceType.expenseBundle)
                    }
                    .pickerStyle(.segmented)
                    
                    TextField("placeholder_source_id".localized, text: $targetIdText)
                        .keyboardType(.numberPad)
                }
            }
            
            if let response = viewModel.preview {
                Section {
                    HStack {
                        Text("label_preview".localized)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                    }
                    
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("label_allocated".localized)
                            Spacer()
                            Text(formatCurrency(response.totalAllocated))
                                .fontWeight(.bold)
                        }
                        
                        HStack {
                            Text("label_left".localized)
                            Spacer()
                            Text(formatCurrency(response.amountLeft))
                                .foregroundStyle(.secondary)
                        }
                        
                        Divider()
                        
                        ForEach(response.allocations, id: \.sourceId) { allocation in
                            HStack {
                                Text(targetDescription(for: allocation))
                                    .font(.system(size: 14))
                                Spacer()
                                Text(formatCurrency(allocation.allocateAmount))
                                    .font(.system(size: 14, weight: .semibold))
                            }
                        }
                    }
                }
            }
        }
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        NavigationStack {
            ZStack {
                ChatBackground()

                ScrollView {
                    VStack(spacing: 8) {
                        Text("title_send_payment".localized)
                            .font(.headline)

                        Text(mode == .all
                             ? "desc_pay_mode_all".localized
                             : "desc_pay_mode_target".localized)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)

                        Text(mode == .all
                             ? "desc_auto_allocate".localized
                             : "desc_target_payment".localized)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    }
                    .padding()

                    formContent

                    if viewModel.isLoading {
                        ProgressView()
                    } else {
                        Button {
                            if viewModel.preview != nil {
                                Task {
                                    await runExecute()
                                }
                            } else {
                                Task {
                                    await runPreview()
                                }
                            }
                        } label: {
                            Text(viewModel.preview != nil ? "button_pay_now".localized : "button_preview".localized)
                                .fontWeight(.bold)
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(
                                    LinearGradient(
                                        colors: [Color(hex: "3B82F6"), Color(hex: "2563EB")],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .foregroundStyle(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .disabled(viewModel.isLoading)
                        .padding()
                    }
                }
            }
            .background(Color(hex: "F2F2F7"))
            .navigationTitle("title_send_payment".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("close".localized) { dismiss() }
                }
            }
            .onAppear {
                if let defaultAmount {
                    amountText = MoneyCodec.inputString(fromMinorUnits: defaultAmount)
                }
                if fixedTarget != nil {
                    mode = .target
                }
            }
        }
    }

    @ViewBuilder
    private var previewSection: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        if let preview = viewModel.preview {
            VStack(alignment: .leading, spacing: 12) {
                Text("title_preview".localized)
                    .font(.system(size: 11, weight: .bold))
                    .tracking(1.5)
                    .foregroundStyle(palette.textSecondary)

                VStack(spacing: 10) {
                    ForEach(preview.allocations) { allocation in
                        HStack {
                            Text(label(for: allocation))
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.primary)

                            Spacer()

                            Text(MoneyCodec.currencyString(fromMinorUnits: allocation.allocateAmount))
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.primary)
                        }
                        .padding(14)
                        .background(palette.surfaceAlt)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(palette.border, lineWidth: 1)
                        )
                    }
                }

                HStack {
                    Text("label_allocated".localized)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                    Spacer()
                    Text(MoneyCodec.currencyString(fromMinorUnits: preview.totalAllocated))
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.primary)
                }

                HStack {
                    Text("label_left".localized)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                    Spacer()
                    Text(MoneyCodec.currencyString(fromMinorUnits: preview.amountLeft))
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.primary)
                }
            }
            .padding(14)
            .chatCardStyle(cornerRadius: 18)
        }
    }

    private func targetDescription(for allocation: PayAllocation) -> String {
        switch allocation.sourceType {
        case .debt: return String(format: "format_debt_id".localized, allocation.sourceId)
        case .expense: return String(format: "format_expense_id".localized, allocation.sourceId)
        case .expenseBundle: return String(format: "format_bundle_id".localized, allocation.sourceId)
        }
    }



    private func runPreview() async {
        let target = makeTargetIfNeeded()
        guard let requestAmount = requestAmountForCurrentMode(target: target) else { return }
        _ = await viewModel.previewPay(amount: requestAmount, mode: mode, target: target)
    }

    private func runExecute() async {
        let target = makeTargetIfNeeded()
        guard let requestAmount = requestAmountForCurrentMode(target: target) else { return }
        if await viewModel.executePay(amount: requestAmount, mode: mode, target: target) {
            dismiss()
        }
    }

    private func makeTargetIfNeeded() -> PayTarget? {
        if let fixedTarget {
            return fixedTarget
        }
        guard allowTargetSelection, mode == .target else { return nil }
        let targetId = Int(targetIdText) ?? 0
        guard targetId > 0 else { return nil }
        return PayTarget(sourceType: targetType, sourceId: targetId)
    }

    private func requestAmountForCurrentMode(target: PayTarget?) -> Int? {
        let parsedAmount = MoneyCodec.minorUnits(fromMajorString: amountText)

        if mode == .target {
            guard target != nil else {
                viewModel.errorMessage = "error_select_target".localized
                return nil
            }
            guard let parsedAmount, parsedAmount > 0 else {
                viewModel.errorMessage = "Enter a valid amount"
                return nil
            }
            return parsedAmount
        }

        if let parsedAmount {
            guard parsedAmount > 0 else {
                viewModel.errorMessage = "error_enter_amount".localized
                return nil
            }
            return parsedAmount
        }

        // Unified /api/pay supports mode=all without amount.
        return nil
    }
    private func formatCurrency(_ amount: Int) -> String {
        MoneyCodec.currencyString(fromMinorUnits: amount)
    }

    private func label(for allocation: PayAllocation) -> String {
        targetDescription(for: allocation)
    }
}

