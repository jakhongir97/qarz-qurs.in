import SwiftUI

struct BalanceListView: View {
    let type: BalanceType
    @StateObject private var viewModel: BalanceListViewModel
    @State private var quickPayRequest: BalanceQuickPayRequest?
    @State private var showPayAllScopePicker = false

    init(type: BalanceType) {
        self.type = type
        _viewModel = StateObject(wrappedValue: BalanceListViewModel(type: type))
    }

    // One vocabulary from Home to here: the bento tile says Receive/Pay, the screen
    // states the same polarity the Home hero states ("You are owed" / "You owe"),
    // and the list below is simply the details.
    private var title: String {
        type == .receive ? "home_balance_receivable".localized : "home_balance_payable".localized
    }

    // Foundation picks the plural form from Localizable.stringsdict, so Russian gets
    // one/few/many instead of the two-branch ternary this used to hard-code.
    private func itemCountText(_ count: Int) -> String {
        String(format: "item_count".localized, count)
    }

    private var headerSubtitle: String {
        type == .receive ? "button_receive".localized : "button_pay".localized
    }

    private var headerDescription: String {
        type == .receive
            ? "incoming_balances_desc".localized
            : "outstanding_balances_desc".localized
    }

    private var sectionTitle: String {
        "section_details".localized
    }

    private var sectionSubtitle: String {
        type == .receive ? "who_owes_you".localized : "what_you_owe".localized
    }

    private var summaryAmountLines: [String] {
        BalanceListSupport.summaryAmountLines(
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
        ZStack {
            ChatBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.xLarge) {
                    BalanceOverviewCard(
                        title: headerSubtitle,
                        subtitle: headerDescription,
                        amounts: summaryAmountLines,
                        // The backend total, not the loaded page: the badge must not
                        // grow from "20 items" to "57 items" while the user scrolls.
                        itemCountText: itemCountText(viewModel.totalItemCount ?? viewModel.items.count),
                        icon: type == .receive ? "arrow.down.left" : "arrow.up.right",
                        isPlaceholder: viewModel.items.isEmpty
                            && (viewModel.isLoading || viewModel.errorMessage != nil)
                    )

                    if viewModel.isLoading && viewModel.items.isEmpty {
                        BalanceLoadingCard(title: type == .receive ? "loading_receive".localized : "loading_pay".localized)
                    } else if let errorMessage = viewModel.errorMessage, viewModel.items.isEmpty {
                        // A failed first page must never render as "no items": that would
                        // assert the user owes nothing. Error and empty are never co-rendered.
                        AppErrorBanner(message: errorMessage) {
                            Task { await retryLoad() }
                        }
                    } else if viewModel.items.isEmpty {
                        BalanceEmptyStateCard(
                            icon: type == .receive ? "tray" : "creditcard",
                            title: type == .receive ? "no_receive_items".localized : "no_pay_items".localized,
                            subtitle: type == .receive
                                ? "no_receive_desc".localized
                                : "no_pay_desc".localized
                        )
                    } else {
                        BalanceSectionHeader(title: sectionTitle, subtitle: sectionSubtitle)

                        if type == .pay, canPayAll {
                            BalancePayAllButton(action: triggerPayAll)
                        }

                        LazyVStack(spacing: 0) {
                            ForEach(Array(viewModel.items.enumerated()), id: \.element.id) { index, item in
                                let payRequest = type == .pay ? BalanceListSupport.quickPayRequest(for: item) : nil
                                balanceRow(for: item)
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

                                if index < viewModel.items.count - 1 {
                                    AppRowSeparator(
                                        leadingInset: AppRowSeparator.textColumnInset(rowPadding: 0)
                                    )
                                }
                            }

                            if viewModel.isLoadingMore {
                                Divider()

                                HStack(spacing: AppSpacing.small) {
                                    ProgressView()
                                        .tint(.primary)
                                    Text("loading".localized)
                                        .font(.footnote)
                                        .foregroundStyle(AppColors.textSecondary)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, AppSpacing.medium)
                            }
                        }
                        .padding(.horizontal, AppSpacing.large)
                        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
                    }
                }
                .appScreenGutter(top: true)
                .padding(.bottom, AppSpacing.xxLarge)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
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
                // When the list is empty the inline AppErrorBanner owns the error;
                // the one-shot alert only covers failures on top of loaded content.
                get: { viewModel.errorMessage != nil && !viewModel.items.isEmpty },
                set: { if !$0 { viewModel.errorMessage = nil } }
            ),
            actions: {
                Button("ok".localized, role: .cancel) {}
            },
            message: {
                Text(viewModel.errorMessage ?? ErrorMessageResolver.fallbackMessage)
            }
        )
    }

    @ViewBuilder
    private func balanceRow(for item: MeBalanceItem) -> some View {
        let row = BalanceListRow(
            item: item,
            type: type,
            onPayNow: type == .pay ? {
                quickPay(from: item)
            } : nil
        )

        // Rows drill into the source detail (or the scoped money chat); Pay Now stays
        // as the in-row secondary action.
        if let scope = HomeObligationDestinationSupport.scope(for: item) {
            NavigationLink {
                HomeObligationDestinationSupport.destination(
                    sourceType: item.sourceType,
                    sourceId: item.sourceId,
                    scope: scope,
                    scopeTitle: HomeObligationDestinationSupport.scopeTitle(for: item)
                )
            } label: {
                row
            }
            .buttonStyle(HomeRowLinkButtonStyle())
        } else {
            row
        }
    }

    @MainActor
    private func retryLoad() async {
        viewModel.errorMessage = nil
        await viewModel.load(forceRefresh: true)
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
