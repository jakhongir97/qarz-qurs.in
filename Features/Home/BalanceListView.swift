import SwiftUI

private struct BalanceQuickPayRequest: Identifiable {
    let id = UUID()
    let scope: ScopeContext
    let target: PayTarget?
    let allowTargetSelection: Bool
    let defaultAmount: Int?
    let defaultMode: PayMode
    let defaultPayCurrencyCode: String?
    let defaultSourceCurrencyCode: String?
}

private struct BalancePayAllScopeOption: Identifiable, Hashable {
    let scope: ScopeContext
    let title: String

    var id: String {
        "\(scope.scopeType.rawValue)-\(scope.id)"
    }
}

struct BalanceListView: View {
    let type: BalanceType
    @StateObject private var viewModel: BalanceListViewModel
    @State private var quickPayRequest: BalanceQuickPayRequest?
    @State private var showPayAllScopePicker = false
    @Environment(\.colorScheme) private var colorScheme

    init(type: BalanceType) {
        self.type = type
        _viewModel = StateObject(wrappedValue: BalanceListViewModel(type: type))
    }

    private var title: String {
        type == .receive ? "receive_list".localized : "pay_list".localized
    }

    private func itemCountText(_ count: Int) -> String {
        return count == 1 ? "item_count_one".localized : String(format: "item_count_other".localized, count)
    }

    private var accentColor: Color {
        type == .receive ? AppColors.success : AppColors.warning
    }

    private var headerSubtitle: String {
        type == .receive ? "should_receive".localized : "should_pay".localized
    }

    private var headerDescription: String {
        type == .receive
            ? "incoming_balances_desc".localized
            : "outstanding_balances_desc".localized
    }

    private var sectionTitle: String {
        type == .receive ? "incoming_items".localized : "outgoing_items".localized
    }

    private var sectionSubtitle: String {
        type == .receive ? "who_owes_you".localized : "what_you_owe".localized
    }

    private var summaryAmount: Int {
        type == .receive ? viewModel.totals.receive : viewModel.totals.pay
    }

    private var summaryByCurrency: [String: Int] {
        type == .receive ? viewModel.totals.receiveByCurrency : viewModel.totals.payByCurrency
    }

    private var summaryByCurrencyFromItems: [String: Int] {
        var aggregated: [String: Int] = [:]

        for item in viewModel.items {
            guard let currencyCode = MoneyCodec.normalizedCurrencyCode(item.displayCurrencyCode) else {
                continue
            }
            let amount = max(item.remainingAmount ?? item.amount ?? item.totalAmount ?? 0, 0)
            guard amount > 0 else { continue }
            aggregated[currencyCode, default: 0] += amount
        }

        return aggregated
    }

    private var resolvedSummaryByCurrency: [String: Int] {
        let fromTotals = summaryByCurrency.filter { $0.value > 0 }
        if !fromTotals.isEmpty {
            return fromTotals
        }
        return summaryByCurrencyFromItems.filter { $0.value > 0 }
    }

    private var summaryCurrencyCode: String {
        MoneyCodec.normalizedCurrencyCode(viewModel.totals.selectedCurrencyCode) ?? "UZS"
    }

    private var summaryAmountText: String {
        let nonZeroByCurrency = resolvedSummaryByCurrency

        if !nonZeroByCurrency.isEmpty {
            let sortedAmounts = nonZeroByCurrency
                .sorted { lhs, rhs in
                    if lhs.key == "USD" && rhs.key != "USD" { return true }
                    if lhs.key != "USD" && rhs.key == "USD" { return false }
                    return lhs.key < rhs.key
                }
            if sortedAmounts.count == 1,
               let single = sortedAmounts.first {
                return MoneyCodec.currencyString(fromMinorUnits: single.value, code: single.key)
            }

            let parts = sortedAmounts
                .map { MoneyCodec.currencyString(fromMinorUnits: $0.value, code: $0.key) }

            return parts.joined(separator: " + ")
        }

        return MoneyCodec.currencyString(fromMinorUnits: summaryAmount, code: summaryCurrencyCode)
    }

    private var payAllScopeOptions: [BalancePayAllScopeOption] {
        guard type == .pay else { return [] }

        var scopes: Set<ScopeContext> = []
        var titlesByScope: [ScopeContext: String] = [:]

        for item in viewModel.items {
            guard isPayAllEligible(item),
                  let scope = scopeContext(from: item) else {
                continue
            }

            scopes.insert(scope)

            if titlesByScope[scope] == nil {
                if let scopeTitle = normalizedText(item.scopeTitle) {
                    titlesByScope[scope] = scopeTitle
                } else {
                    titlesByScope[scope] = "\(scope.scopeType.title) #\(scope.id)"
                }
            }
        }

        return scopes
            .map { scope in
                BalancePayAllScopeOption(
                    scope: scope,
                    title: titlesByScope[scope] ?? "\(scope.scopeType.title) #\(scope.id)"
                )
            }
            .sorted { lhs, rhs in
                lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }
    }

    private var canPayAll: Bool {
        !payAllScopeOptions.isEmpty
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        ZStack {
            ChatBackground()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    BalanceOverviewCard(
                        title: headerSubtitle,
                        subtitle: headerDescription,
                        amount: summaryAmountText,
                        itemCountText: itemCountText(viewModel.items.count),
                        accentColor: accentColor,
                        icon: type == .receive ? "arrow.down.left.circle.fill" : "arrow.up.right.circle.fill"
                    )

                    if viewModel.isLoading && viewModel.items.isEmpty {
                        BalanceLoadingCard(title: type == .receive ? "loading_receive".localized : "loading_pay".localized)
                            .padding(.horizontal)
                    } else if viewModel.items.isEmpty {
                        BalanceEmptyStateCard(
                            icon: type == .receive ? "tray.fill" : "creditcard.fill",
                            title: type == .receive ? "no_receive_items".localized : "no_pay_items".localized,
                            subtitle: type == .receive
                                ? "no_receive_desc".localized
                                : "no_pay_desc".localized
                        )
                        .padding(.horizontal)
                    } else {
                        BalanceSectionHeader(title: sectionTitle, subtitle: sectionSubtitle)

                        if type == .pay, canPayAll {
                            BalancePayAllButton(action: triggerPayAll)
                        }

                        LazyVStack(spacing: 12) {
                            ForEach(viewModel.items) { item in
                                let payRequest = type == .pay ? makeQuickPayRequest(from: item) : nil
                                BalanceListRow(
                                    item: item,
                                    type: type,
                                    onPayNow: type == .pay ? {
                                        quickPay(from: item)
                                    } : nil
                                )
                                .contextMenu {
                                    if let payRequest {
                                        Button {
                                            quickPayRequest = payRequest
                                        } label: {
                                            Label("button_pay_now".localized, systemImage: "creditcard.fill")
                                        }
                                    }
                                }
                                .onAppear {
                                    Task {
                                        await viewModel.loadMoreIfNeeded(
                                            currentItemID: item.id,
                                            lastVisibleItemID: viewModel.items.last?.id
                                        )
                                    }
                                }
                            }

                            if viewModel.isLoadingMore {
                                HStack(spacing: 10) {
                                    ProgressView()
                                        .tint(.primary)
                                    Text("loading".localized)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(palette.textSecondary)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(colorScheme, for: .navigationBar)
        .task { await viewModel.load(forceRefresh: false) }
        .refreshable { await viewModel.load(forceRefresh: true) }
        .sheet(item: $quickPayRequest, onDismiss: {
            Task { await viewModel.load(forceRefresh: true) }
        }) { request in
            PayFlowView(
                scope: request.scope,
                allowTargetSelection: request.allowTargetSelection,
                defaultAmount: request.defaultAmount,
                defaultMode: request.defaultMode,
                fixedTarget: request.target,
                defaultPayCurrencyCode: request.defaultPayCurrencyCode,
                defaultSourceCurrencyCode: request.defaultSourceCurrencyCode
            )
        }
        .confirmationDialog(
            "select_scope_to_pay_all".localized,
            isPresented: $showPayAllScopePicker,
            titleVisibility: .visible
        ) {
            ForEach(payAllScopeOptions) { option in
                Button(option.title) {
                    openPayAll(for: option.scope)
                }
            }
            Button("cancel".localized, role: .cancel) {}
        }
        .alert(
            "error".localized,
            isPresented: Binding(
                get: { viewModel.errorMessage != nil },
                set: { if !$0 { viewModel.errorMessage = nil } }
            ),
            actions: {
                Button("ok".localized, role: .cancel) {}
            },
            message: {
                Text(viewModel.errorMessage ?? "Unknown error")
            }
        )
    }

    private func triggerPayAll() {
        let options = payAllScopeOptions
        guard !options.isEmpty else { return }

        if options.count == 1, let onlyScope = options.first?.scope {
            openPayAll(for: onlyScope)
            return
        }

        showPayAllScopePicker = true
    }

    private func openPayAll(for scope: ScopeContext) {
        quickPayRequest = BalanceQuickPayRequest(
            scope: scope,
            target: nil,
            allowTargetSelection: false,
            defaultAmount: nil,
            defaultMode: .all,
            defaultPayCurrencyCode: nil,
            defaultSourceCurrencyCode: nil
        )
    }

    private func quickPay(from item: MeBalanceItem) {
        guard let request = makeQuickPayRequest(from: item) else {
            viewModel.errorMessage = "error_something_wrong".localized
            return
        }
        quickPayRequest = request
    }

    private func makeQuickPayRequest(from item: MeBalanceItem) -> BalanceQuickPayRequest? {
        guard let scopeType = item.scopeType,
              let scopeId = item.scopeId,
              let sourceType = item.quickPayResolvedSourceType,
              let sourceId = item.sourceId else {
            return nil
        }

        if let status = item.status,
           status == .settled || status == .closed {
            return nil
        }

        let scope: ScopeContext = scopeType == .group ? .group(scopeId) : .pair(scopeId)
        let defaultAmount = max(item.remainingAmount ?? item.amount ?? item.totalAmount ?? 0, 0)

        return BalanceQuickPayRequest(
            scope: scope,
            target: PayTarget(sourceType: sourceType, sourceId: sourceId),
            allowTargetSelection: false,
            defaultAmount: defaultAmount > 0 ? defaultAmount : nil,
            defaultMode: .target,
            defaultPayCurrencyCode: item.displayCurrencyCode,
            defaultSourceCurrencyCode: item.displayCurrencyCode
        )
    }

    private func isPayAllEligible(_ item: MeBalanceItem) -> Bool {
        let amount = max(item.remainingAmount ?? item.amount ?? item.totalAmount ?? 0, 0)
        guard amount > 0 else { return false }

        if let status = item.status,
           status == .settled || status == .closed {
            return false
        }

        return item.scopeType != nil && item.scopeId != nil
    }

    private func scopeContext(from item: MeBalanceItem) -> ScopeContext? {
        guard let scopeType = item.scopeType,
              let scopeId = item.scopeId else {
            return nil
        }
        return scopeType == .group ? .group(scopeId) : .pair(scopeId)
    }

    private func normalizedText(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
