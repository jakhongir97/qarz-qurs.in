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

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        NavigationStack {
            ZStack {
                ChatBackground()

                ScrollView {
                    VStack(spacing: 20) {
                        amountSection
                        Text(fixedTarget == nil
                             ? "Auto-allocates across outstanding debts, expenses, and bundles."
                             : "Applies payment only to the selected target.")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        if allowTargetSelection && fixedTarget == nil {
                            modeSection
                        }

                        if allowTargetSelection && fixedTarget == nil && mode == .target {
                            targetSection
                        }

                        previewSection

                        if let error = viewModel.errorMessage {
                            Text(error)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.red)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        HStack(spacing: 12) {
                            Button {
                                Task { await runPreview() }
                            } label: {
                                Text("Preview")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(.black)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 52)
                                    .background(.white)
                                    .clipShape(RoundedRectangle(cornerRadius: 16))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                            .stroke(colorScheme == .dark ? Color.clear : palette.border, lineWidth: colorScheme == .dark ? 0 : 1)
                                    )
                            }

                            Button {
                                Task { await runExecute() }
                            } label: {
                                Text("Pay Now")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(.black)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 52)
                                    .background(Color.white.opacity(colorScheme == .dark ? 0.9 : 1))
                                    .clipShape(RoundedRectangle(cornerRadius: 16))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                            .stroke(colorScheme == .dark ? Color.clear : palette.border, lineWidth: colorScheme == .dark ? 0 : 1)
                                    )
                            }
                        }
                    }
                    .padding(24)
                }
            }
            .navigationTitle("Send Payment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                        .foregroundStyle(palette.textSecondary)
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

    private var amountSection: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        return VStack(alignment: .leading, spacing: 8) {
            Text(mode == .all ? "AMOUNT (UZS, OPTIONAL FOR ALL)" : "AMOUNT (UZS)")
                .font(.system(size: 11, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(palette.textSecondary)

            TextField("0", text: $amountText)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(.primary)
                .padding(16)
                .background(palette.surface)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .keyboardType(.decimalPad)
        }
    }

    private var modeSection: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        return VStack(alignment: .leading, spacing: 10) {
            Text("PAY MODE")
                .font(.system(size: 11, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(palette.textSecondary)

            Picker("Mode", selection: $mode) {
                Text("All").tag(PayMode.all)
                Text("Target").tag(PayMode.target)
            }
            .pickerStyle(.segmented)
            .padding(4)
            .background(palette.surfaceAlt)
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
    }

    private var targetSection: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        return VStack(alignment: .leading, spacing: 12) {
            Text("TARGET")
                .font(.system(size: 11, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(palette.textSecondary)

            Picker("Type", selection: $targetType) {
                Text("Debt").tag(ObligationSourceType.debt)
                Text("Expense").tag(ObligationSourceType.expense)
                Text("Bundle").tag(ObligationSourceType.expenseBundle)
            }
            .pickerStyle(.segmented)
            .padding(4)
            .background(palette.surfaceAlt)
            .clipShape(RoundedRectangle(cornerRadius: 14))

            TextField("Source ID", text: $targetIdText)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(.primary)
                .padding(16)
                .background(palette.surface)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .keyboardType(.numberPad)
        }
    }

    private var previewSection: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        return VStack(alignment: .leading, spacing: 12) {
            if let preview = viewModel.preview {
                Text("PREVIEW")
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
                        .background(palette.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                }

                HStack {
                    Text("Allocated")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                    Spacer()
                    Text(MoneyCodec.currencyString(fromMinorUnits: preview.totalAllocated))
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.primary)
                }

                HStack {
                    Text("Left")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                    Spacer()
                    Text(MoneyCodec.currencyString(fromMinorUnits: preview.amountLeft))
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.primary)
                }
            }
        }
    }

    private func label(for allocation: PayAllocation) -> String {
        switch allocation.sourceType {
        case .debt: return "Debt #\(allocation.sourceId)"
        case .expense: return "Expense #\(allocation.sourceId)"
        case .expenseBundle: return "Bundle #\(allocation.sourceId)"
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
                viewModel.errorMessage = "Select a valid target"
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
                viewModel.errorMessage = "Enter a valid amount"
                return nil
            }
            return parsedAmount
        }

        // Unified /api/pay supports mode=all without amount.
        return nil
    }
}
