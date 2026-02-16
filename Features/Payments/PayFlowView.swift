import SwiftUI

private enum PayExecutionChannel: String, CaseIterable, Identifiable {
    case direct
    case applePayIntent
    case localRedirectIntent

    var id: String { rawValue }

    var title: String {
        switch self {
        case .direct:
            return "Direct"
        case .applePayIntent:
            return "Apple Pay intent"
        case .localRedirectIntent:
            return "Local redirect intent"
        }
    }

    var actionTitle: String {
        switch self {
        case .direct:
            return "button_pay_now".localized
        case .applePayIntent:
            return "Create Apple Pay intent"
        case .localRedirectIntent:
            return "Create redirect intent"
        }
    }

    var requiresAmountForAllMode: Bool {
        switch self {
        case .direct:
            return false
        case .applePayIntent, .localRedirectIntent:
            return true
        }
    }
}

struct PayFlowView: View {
    let scope: ScopeContext
    let allowTargetSelection: Bool
    let defaultAmount: Int?
    let defaultMode: PayMode
    let fixedTarget: PayTarget?
    let defaultPayCurrencyCode: String?
    let defaultSourceCurrencyCode: String?

    @StateObject private var viewModel: PayViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("preferred_pay_currency_code") private var preferredPayCurrencyCode = "DEFAULT"
    @AppStorage("supported_currency_codes") private var supportedCurrencyCodesStorage = "UZS,USD"

    @State private var amountText: String = ""
    @State private var mode: PayMode
    @State private var targetType: ObligationSourceType = .expense
    @State private var selectedTargetOptionId: String?
    @State private var payCurrencySelection: String = "DEFAULT"
    @State private var sourceCurrencySelection: String = "AUTO"
    @State private var executionChannel: PayExecutionChannel = .direct

    private var currencyOptions: [String] {
        let parsed = supportedCurrencyCodesStorage
            .split(separator: ",")
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines).uppercased() }
            .filter { !$0.isEmpty }
        if parsed.isEmpty {
            return ["UZS", "USD"]
        }
        return Array(Set(parsed)).sorted()
    }

    init(
        scope: ScopeContext,
        allowTargetSelection: Bool = true,
        defaultAmount: Int? = nil,
        defaultMode: PayMode = .all,
        fixedTarget: PayTarget? = nil,
        defaultPayCurrencyCode: String? = nil,
        defaultSourceCurrencyCode: String? = nil
    ) {
        self.scope = scope
        self.allowTargetSelection = allowTargetSelection
        self.defaultAmount = defaultAmount
        self.defaultMode = defaultMode
        self.fixedTarget = fixedTarget
        self.defaultPayCurrencyCode = defaultPayCurrencyCode
        self.defaultSourceCurrencyCode = defaultSourceCurrencyCode
        _viewModel = StateObject(wrappedValue: PayViewModel(scope: scope))
        _mode = State(initialValue: fixedTarget == nil ? defaultMode : .target)
        if let fixedTarget {
            _targetType = State(initialValue: fixedTarget.sourceType)
        }
    }

    private var amountSection: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        return VStack(alignment: .leading, spacing: 8) {
            Text(mode == .all ? "label_amount_optional".localized : "label_amount".localized)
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
        .padding(14)
        .chatCardStyle(cornerRadius: 18)
    }

    private var modeSection: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        return VStack(alignment: .leading, spacing: 10) {
            Text("label_pay_mode".localized)
                .font(.system(size: 11, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(palette.textSecondary)

            Picker("label_mode".localized, selection: $mode) {
                Text("mode_all".localized).tag(PayMode.all)
                Text("mode_target".localized).tag(PayMode.target)
            }
            .pickerStyle(.segmented)
            .padding(4)
            .background(palette.surfaceAlt)
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .padding(14)
        .chatCardStyle(cornerRadius: 18)
    }

    private var targetSection: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        return VStack(alignment: .leading, spacing: 12) {
            Text("label_target".localized)
                .font(.system(size: 11, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(palette.textSecondary)

            Picker("label_type".localized, selection: $targetType) {
                Text("type_debt".localized).tag(ObligationSourceType.debt)
                Text("type_expense".localized).tag(ObligationSourceType.expense)
                Text("type_bundle".localized).tag(ObligationSourceType.expenseBundle)
            }
            .pickerStyle(.segmented)
            .padding(4)
            .background(palette.surfaceAlt)
            .clipShape(RoundedRectangle(cornerRadius: 14))

            if viewModel.isLoadingTargets {
                HStack(spacing: 8) {
                    ProgressView()
                        .tint(.primary)
                    Text("loading_pay".localized)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(palette.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            } else if filteredTargetOptions.isEmpty {
                Text("no_pay_items".localized)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(palette.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            } else {
                VStack(spacing: 10) {
                    ForEach(filteredTargetOptions) { option in
                        Button {
                            selectedTargetOptionId = option.id
                            viewModel.errorMessage = nil
                        } label: {
                            HStack(spacing: 10) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(option.title)
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)

                                    if let subtitle = option.subtitle {
                                        Text(subtitle)
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundStyle(palette.textSecondary)
                                            .lineLimit(1)
                                    }
                                }

                                Spacer(minLength: 8)

                                VStack(alignment: .trailing, spacing: 4) {
                                    Text(formatCurrency(option.remainingAmount))
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundStyle(.primary)

                                    Image(systemName: option.id == selectedTargetOptionId ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(option.id == selectedTargetOptionId ? Color(hex: "3B82F6") : palette.textSecondary)
                                }
                            }
                            .padding(12)
                            .background(palette.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(
                                        option.id == selectedTargetOptionId ? Color(hex: "3B82F6") : palette.border,
                                        lineWidth: 1
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if let targetLoadError = viewModel.targetLoadError, !targetLoadError.isEmpty {
                Text(targetLoadError)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.red)
            }
        }
        .padding(14)
        .chatCardStyle(cornerRadius: 18)
    }

    private var payCurrencySection: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        return VStack(alignment: .leading, spacing: 10) {
            Text("label_pay_currency".localized)
                .font(.system(size: 11, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(palette.textSecondary)

            Picker("label_pay_currency".localized, selection: $payCurrencySelection) {
                Text("option_default_currency".localized).tag("DEFAULT")
                ForEach(currencyOptions, id: \.self) { code in
                    Text(code).tag(code)
                }
            }
            .pickerStyle(.menu)
            .padding(4)
            .background(palette.surfaceAlt)
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .padding(14)
        .chatCardStyle(cornerRadius: 18)
    }

    private var sourceCurrencySection: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        return VStack(alignment: .leading, spacing: 10) {
            Text("Source Currency (optional)")
                .font(.system(size: 11, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(palette.textSecondary)

            Picker("Source Currency", selection: $sourceCurrencySelection) {
                Text("Auto").tag("AUTO")
                ForEach(currencyOptions, id: \.self) { code in
                    Text(code).tag(code)
                }
            }
            .pickerStyle(.menu)
            .padding(4)
            .background(palette.surfaceAlt)
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .padding(14)
        .chatCardStyle(cornerRadius: 18)
    }

    private var executionChannelSection: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        return VStack(alignment: .leading, spacing: 10) {
            Text("Payment Channel")
                .font(.system(size: 11, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(palette.textSecondary)

            Picker("Payment Channel", selection: $executionChannel) {
                ForEach(PayExecutionChannel.allCases) { channel in
                    Text(channel.title).tag(channel)
                }
            }
            .pickerStyle(.menu)
            .padding(4)
            .background(palette.surfaceAlt)
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .padding(14)
        .chatCardStyle(cornerRadius: 18)
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        NavigationStack {
            ZStack {
                ChatBackground()

                ScrollView {
                    VStack(spacing: 20) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("title_send_payment".localized)
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(.primary)
                            Text(fixedTarget == nil
                                 ? "desc_pay_mode_all".localized
                                 : "desc_pay_mode_target".localized)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(palette.textSecondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        amountSection
                        
                        Text(fixedTarget == nil
                             ? "desc_auto_allocate".localized
                             : "desc_target_payment".localized)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .chatCardStyle(cornerRadius: 14)

                        if allowTargetSelection && fixedTarget == nil {
                            modeSection
                        }

                        if allowTargetSelection && fixedTarget == nil && mode == .target {
                            targetSection
                        }

                        executionChannelSection
                        payCurrencySection
                        sourceCurrencySection

                        previewSection
                        externalIntentSection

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
                                HStack(spacing: 8) {
                                    if viewModel.isLoading {
                                        ProgressView()
                                            .tint(.primary)
                                    }
                                    Text("button_preview".localized)
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundStyle(.primary)
                                }
                                .frame(maxWidth: .infinity)
                                .frame(height: 52)
                                .background(palette.surface)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .stroke(palette.border, lineWidth: 1)
                                )
                            }
                            .disabled(viewModel.isLoading)

                            Button {
                                Task { await runExecute() }
                            } label: {
                                HStack(spacing: 8) {
                                    if viewModel.isLoading {
                                        ProgressView()
                                            .tint(.white)
                                    }
                                    Text(executionChannel.actionTitle)
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundStyle(.white)
                                }
                                .frame(maxWidth: .infinity)
                                .frame(height: 52)
                                .background(
                                    LinearGradient(
                                        colors: [Color(hex: "3B82F6"), Color(hex: "2563EB")],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                            }
                            .disabled(viewModel.isLoading)
                        }
                    }
                    .padding(24)
                }
            }
            .navigationTitle("title_send_payment".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("close".localized) { dismiss() }
                        .foregroundStyle(palette.textSecondary)
                }
            }
            .onAppear {
                if let defaultAmount {
                    amountText = MoneyCodec.inputString(fromMinorUnits: defaultAmount)
                }

                if let forcedPayCurrency = MoneyCodec.normalizedCurrencyCode(defaultPayCurrencyCode),
                   currencyOptions.contains(forcedPayCurrency) {
                    payCurrencySelection = forcedPayCurrency
                } else {
                    let preferred = MoneyCodec.normalizedCurrencyCode(preferredPayCurrencyCode)
                    if preferredPayCurrencyCode == "DEFAULT" || preferred == nil {
                        payCurrencySelection = "DEFAULT"
                    } else if let preferred {
                        payCurrencySelection = currencyOptions.contains(preferred) ? preferred : "DEFAULT"
                    }
                }

                if let forcedSourceCurrency = MoneyCodec.normalizedCurrencyCode(defaultSourceCurrencyCode),
                   currencyOptions.contains(forcedSourceCurrency) {
                    sourceCurrencySelection = forcedSourceCurrency
                } else {
                    sourceCurrencySelection = "AUTO"
                }

                if fixedTarget != nil {
                    mode = .target
                }
                if allowTargetSelection, fixedTarget == nil {
                    Task {
                        await viewModel.fetchTargetOptions()
                        syncSelectedTargetOption()
                    }
                }
            }
            .onChange(of: targetType) {
                syncSelectedTargetOption()
            }
            .onChange(of: mode) {
                if mode == .target {
                    if allowTargetSelection, fixedTarget == nil {
                        Task { await viewModel.fetchTargetOptions(forceRefresh: viewModel.targetOptions.isEmpty) }
                    }
                    syncSelectedTargetOption()
                }
            }
            .onChange(of: viewModel.targetOptions) {
                syncSelectedTargetOption()
            }
            .onChange(of: payCurrencySelection) { newValue in
                preferredPayCurrencyCode = newValue
            }
        }
    }

    @ViewBuilder
    private var previewSection: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        if let preview = viewModel.preview {
            let displayCurrencyCode = previewDisplayCurrencyCode(from: preview)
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

                            Text(formatCurrency(allocation.allocateAmount, code: displayCurrencyCode))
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
                    Text(formatCurrency(preview.totalAllocated, code: displayCurrencyCode))
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.primary)
                }

                HStack {
                    Text("label_left".localized)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                    Spacer()
                    Text(formatCurrency(preview.amountLeft, code: displayCurrencyCode))
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.primary)
                }

                if let source = preview.sourceCurrencyCode, !source.isEmpty {
                    HStack {
                        Text("label_source_currency".localized)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(palette.textSecondary)
                        Spacer()
                        Text(MoneyCodec.normalizedCurrencyCode(source) ?? source)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.primary)
                    }
                }

                if let pay = preview.payCurrencyCode, !pay.isEmpty {
                    HStack {
                        Text("label_pay_currency".localized)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(palette.textSecondary)
                        Spacer()
                        Text(MoneyCodec.normalizedCurrencyCode(pay) ?? pay)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.primary)
                    }
                }

                if let fxRate = preview.fxRate, !fxRate.isEmpty {
                    HStack {
                        Text("label_fx_rate".localized)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(palette.textSecondary)
                        Spacer()
                        Text(fxRate)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.primary)
                    }
                }
            }
            .padding(14)
            .chatCardStyle(cornerRadius: 18)
        }
    }

    @ViewBuilder
    private var externalIntentSection: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        if let intent = viewModel.externalIntent {
            VStack(alignment: .leading, spacing: 12) {
                Text("External Intent")
                    .font(.system(size: 11, weight: .bold))
                    .tracking(1.5)
                    .foregroundStyle(palette.textSecondary)

                HStack {
                    Text("ID")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                    Spacer()
                    Text(intent.id)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.primary)
                }

                if let method = intent.method?.title {
                    HStack {
                        Text("Method")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(palette.textSecondary)
                        Spacer()
                        Text(method)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.primary)
                    }
                }

                if let status = intent.status, !status.isEmpty {
                    HStack {
                        Text("Status")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(palette.textSecondary)
                        Spacer()
                        Text(status.uppercased())
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.primary)
                    }
                }

                if let actionType = intent.nextAction?.type, !actionType.isEmpty {
                    HStack {
                        Text("Next action")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(palette.textSecondary)
                        Spacer()
                        Text(actionType)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.primary)
                    }
                }

                if let urlString = intent.nextAction?.resolvedURLString,
                   let url = URL(string: urlString) {
                    Link(destination: url) {
                        Text("Open payment link")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Color(hex: "3B82F6"))
                    }
                }

                Button {
                    Task { await viewModel.refreshExternalIntentStatus() }
                } label: {
                    HStack(spacing: 8) {
                        if viewModel.isLoadingIntentStatus {
                            ProgressView()
                                .tint(.primary)
                        }
                        Text("Refresh intent status")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.primary)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(palette.surfaceAlt)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(viewModel.isLoadingIntentStatus)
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

    private var filteredTargetOptions: [PayTargetOption] {
        viewModel.targetOptions.filter { $0.sourceType == targetType }
    }

    private var selectedTargetOption: PayTargetOption? {
        guard let selectedTargetOptionId else { return nil }
        return viewModel.targetOptions.first { $0.id == selectedTargetOptionId }
    }

    private func syncSelectedTargetOption() {
        let options = filteredTargetOptions
        guard !options.isEmpty else {
            selectedTargetOptionId = nil
            return
        }

        if let selectedTargetOptionId,
           options.contains(where: { $0.id == selectedTargetOptionId }) {
            return
        }

        selectedTargetOptionId = options.first?.id
    }



    private func runPreview() async {
        guard !viewModel.isLoading else { return }
        let target = makeTargetIfNeeded()
        let amountResolution = requestAmountForCurrentMode(
            target: target,
            requiresAmountForAllMode: executionChannel.requiresAmountForAllMode
        )
        guard case let .value(requestAmount) = amountResolution else { return }

        _ = await viewModel.previewPay(
            amount: requestAmount,
            mode: mode,
            target: target,
            payCurrencyCode: selectedPayCurrencyCode,
            sourceCurrencyCode: selectedSourceCurrencyCode
        )
    }

    private func runExecute() async {
        guard !viewModel.isLoading else { return }
        let target = makeTargetIfNeeded()
        let amountResolution = requestAmountForCurrentMode(
            target: target,
            requiresAmountForAllMode: executionChannel.requiresAmountForAllMode
        )
        guard case let .value(requestAmount) = amountResolution else { return }

        let previewSucceeded = await viewModel.previewPay(
            amount: requestAmount,
            mode: mode,
            target: target,
            payCurrencyCode: selectedPayCurrencyCode,
            sourceCurrencyCode: selectedSourceCurrencyCode
        )
        guard previewSucceeded else { return }

        switch executionChannel {
        case .direct:
            if await viewModel.executePay(
                amount: requestAmount,
                mode: mode,
                target: target,
                payCurrencyCode: selectedPayCurrencyCode,
                sourceCurrencyCode: selectedSourceCurrencyCode
            ) {
                dismiss()
            }
        case .applePayIntent:
            guard let requestAmount else {
                viewModel.errorMessage = "enter_valid_amount".localized
                return
            }
            _ = await viewModel.createExternalIntent(
                amount: requestAmount,
                mode: mode,
                target: target,
                payCurrencyCode: selectedPayCurrencyCode,
                sourceCurrencyCode: selectedSourceCurrencyCode,
                method: .applePay
            )
        case .localRedirectIntent:
            guard let requestAmount else {
                viewModel.errorMessage = "enter_valid_amount".localized
                return
            }
            _ = await viewModel.createExternalIntent(
                amount: requestAmount,
                mode: mode,
                target: target,
                payCurrencyCode: selectedPayCurrencyCode,
                sourceCurrencyCode: selectedSourceCurrencyCode,
                method: .localRedirect
            )
        }
    }

    private func makeTargetIfNeeded() -> PayTarget? {
        if let fixedTarget {
            return fixedTarget
        }
        guard allowTargetSelection, mode == .target else { return nil }
        guard let selectedTargetOption else { return nil }
        return selectedTargetOption.target
    }

    private enum RequestAmountResolution {
        case value(Int?)
        case invalid
    }

    private func requestAmountForCurrentMode(target: PayTarget?, requiresAmountForAllMode: Bool) -> RequestAmountResolution {
        let parsedAmount = MoneyCodec.minorUnits(fromMajorString: amountText)

        if mode == .target {
            guard target != nil else {
                viewModel.errorMessage = "error_select_target".localized
                return .invalid
            }
            guard let parsedAmount, parsedAmount > 0 else {
                viewModel.errorMessage = "enter_valid_amount".localized
                return .invalid
            }
            return .value(parsedAmount)
        }

        if let parsedAmount {
            guard parsedAmount > 0 else {
                viewModel.errorMessage = "error_enter_amount".localized
                return .invalid
            }
            return .value(parsedAmount)
        }

        if requiresAmountForAllMode {
            viewModel.errorMessage = "error_enter_amount".localized
            return .invalid
        }

        // Unified /api/pay supports mode=all without amount.
        return .value(nil)
    }

    private func previewDisplayCurrencyCode(from preview: PayPreviewResult) -> String {
        MoneyCodec.normalizedCurrencyCode(preview.payCurrencyCode)
            ?? MoneyCodec.normalizedCurrencyCode(preview.sourceCurrencyCode)
            ?? "UZS"
    }

    private func formatCurrency(_ amount: Int, code: String = "UZS") -> String {
        MoneyCodec.currencyString(fromMinorUnits: amount, code: code)
    }

    private func label(for allocation: PayAllocation) -> String {
        targetDescription(for: allocation)
    }

    private var selectedPayCurrencyCode: String? {
        payCurrencySelection == "DEFAULT" ? nil : MoneyCodec.normalizedCurrencyCode(payCurrencySelection)
    }

    private var selectedSourceCurrencyCode: String? {
        sourceCurrencySelection == "AUTO" ? nil : MoneyCodec.normalizedCurrencyCode(sourceCurrencySelection)
    }
}
