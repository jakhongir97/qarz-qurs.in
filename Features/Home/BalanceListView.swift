import SwiftUI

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
        type == .receive ? AppColors.moneyPositive : AppColors.moneyNegative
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

    private var summaryAmountText: String {
        BalanceListSupport.summaryAmountText(
            type: type,
            totals: viewModel.totals,
            items: viewModel.items
        )
    }

    private var payAllScopeOptions: [BalancePayAllScopeOption] {
        BalanceListSupport.payAllScopeOptions(
            for: type,
            items: viewModel.items
        )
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
                                let payRequest = type == .pay ? BalanceListSupport.quickPayRequest(for: item) : nil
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
        quickPayRequest = BalanceQuickPayRequest.payAll(scope: scope)
    }

    private func quickPay(from item: MeBalanceItem) {
        guard let request = BalanceListSupport.quickPayRequest(for: item) else {
            viewModel.errorMessage = "error_something_wrong".localized
            return
        }
        quickPayRequest = request
    }
}
