import SwiftUI

struct BalanceListView: View {
    let type: BalanceType
    @EnvironmentObject private var appState: AppState
    @StateObject private var viewModel: BalanceListViewModel
    @State private var quickPayRequest: BalanceQuickPayRequest?
    @State private var showPayAllScopePicker = false
    // The whole balance set arrives in one page, so search and sort run on-device:
    // Davron's 50+ debtors are all loaded and instantly filterable/reorderable.
    @State private var searchText = ""
    @State private var sortOption: BalanceSortOption = .recent

    init(type: BalanceType) {
        self.type = type
        _viewModel = StateObject(wrappedValue: BalanceListViewModel(type: type))
    }

    private var displayedItems: [MeBalanceItem] {
        BalanceListSupport.displayItems(
            viewModel.items,
            searchText: searchText,
            sort: sortOption
        )
    }

    private var isSearching: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    // One vocabulary from Home to here: the bento tile says Receive/Pay, the screen
    // states the same polarity the Home hero states ("You are owed" / "You owe"),
    // and the list below is simply the details.
    private var title: String {
        type == .receive ? "home_balance_receivable".localized : "home_balance_payable".localized
    }

    // Foundation picks the plural form from Localizable.stringsdict, so Russian gets
    // one/few/many instead of the two-branch ternary this used to hard-code. The
    // locale has to be the in-app one: the app selects its language itself
    // (LocalizationManager loads the ru/uz .lproj directly) while `String(format:)`
    // picks the plural CATEGORY from the process locale, so a Russian speaker on an
    // English or Uzbek device got the `other` form for everything — "5 позиции",
    // "21 позиции" — until the next launch.
    private func itemCountText(_ count: Int) -> String {
        String(
            format: "item_count".localized,
            locale: LocalizationManager.shared.locale,
            count
        )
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

    /// Cash this user has already physically handed over inside one of the scopes on
    /// this screen, and that nobody has confirmed yet.
    ///
    /// `/me/balances` cannot see a pending reservation — it reports `remaining_amount`
    /// gross — so every figure above still contains money that has left the payer's
    /// hands, and the screen whose whole job is "how much do I owe" said nothing about
    /// it. `CashPaymentRequest` carries only `scope_type`/`scope_id`; there are no
    /// per-obligation ids on the row and the allocation breakdown is server-side only.
    /// So this can be stated at scope granularity and no finer, which is why it is a
    /// note under the totals and never an adjustment to a row's or the pay sheet's
    /// figure: subtracting a scope total from one obligation would understate every
    /// other obligation in that scope.
    private var pendingCashHandoversInView: [CashPaymentRequest] {
        // Only the Pay direction: an outgoing handover can never change what someone
        // else owes this user.
        guard type == .pay else { return [] }

        let scopes = Set(viewModel.items.compactMap(HomeObligationDestinationSupport.scope(for:)))
        guard !scopes.isEmpty else { return [] }

        return appState.pendingOutgoingCashPaymentRequests.filter { request in
            guard let scopeType = request.scopeType, let scopeId = request.scopeId else {
                return false
            }
            switch scopeType {
            case .group:
                return scopes.contains(.group(scopeId))
            case .pair:
                return scopes.contains(.pair(scopeId))
            }
        }
    }

    @ViewBuilder
    private var pendingCashHandoverNotice: some View {
        let handovers = pendingCashHandoversInView
        if !handovers.isEmpty {
            // Same component, same words and the same per-currency sum Home already
            // shows for these requests, so a handover does not read two ways on two
            // screens.
            HomeOutgoingCashHandoversSection(
                count: handovers.count,
                amountLines: HomeOutgoingCashHandoverSupport.amountLines(for: handovers)
            )
        }
    }

    var body: some View {
        ZStack {
            ChatBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.xLarge) {
                    // Above the totals, because it qualifies every figure below
                    // it. Home already says this about the same numbers; the
                    // full list said nothing, so money restored from disk read
                    // here as money confirmed a moment ago.
                    if let capturedAt = viewModel.snapshotCapturedAt {
                        OfflineSnapshotBanner(capturedAt: capturedAt)
                    }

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

                    // Directly under the totals it qualifies: the figure above still
                    // counts cash this user handed over and is waiting to have
                    // confirmed. Above the totals it would read as an action item,
                    // and nothing here is waiting on this reader.
                    pendingCashHandoverNotice

                    if viewModel.isLoading && viewModel.items.isEmpty {
                        BalanceLoadingCard(title: type == .receive ? "loading_receive".localized : "loading_pay".localized)
                    } else if let errorMessage = viewModel.errorMessage, viewModel.items.isEmpty {
                        // A failed first page must never render as "no items": that would
                        // assert the user owes nothing. Error and empty are never co-rendered.
                        AppErrorBanner(
                            message: errorMessage,
                            onRetry: { Task { await retryLoad() } },
                            serverError: viewModel.errorPayload
                        )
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

                        // Pay All settles every eligible obligation, ignoring the search
                        // filter; hide it while searching so the two never contradict.
                        if type == .pay, canPayAll, !isSearching {
                            BalancePayAllButton(action: triggerPayAll)
                        }

                        // Read once. `displayedItems` re-runs the whole filter+sort on
                        // every access, and the ForEach below used to read it twice per
                        // rendered row.
                        let visibleItems = displayedItems
                        if visibleItems.isEmpty {
                            // The list has items but the query matched none of them —
                            // a filtered empty, distinct from "you owe nothing".
                            AppEmptyState(
                                systemImage: "magnifyingglass",
                                title: "balance_no_results_title".localized,
                                subtitle: "subtitle_try_search".localized
                            )
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, AppSpacing.large)
                            .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)

                            // "No matches" is only true of the rows the client HAS. On a
                            // truncated page it would be a false statement about the
                            // reader's own ledger, so the cap is stated alongside it.
                            if viewModel.isTruncatedAtRequestLimit {
                                BalanceListTruncationNote(limit: viewModel.requestedItemLimit)
                            }
                        } else {
                            LazyVStack(spacing: 0) {
                                ForEach(Array(visibleItems.enumerated()), id: \.element.id) { index, item in
                                    // The row card already carries the shared long-press
                                    // vocabulary (Record payment, Copy amount, Share) via
                                    // appMoneyContextMenu; a second, sparser contextMenu here
                                    // shadowed it. Keep the one rich menu.
                                    balanceRow(for: item)

                                    if index < visibleItems.count - 1 {
                                        AppRowSeparator(
                                            leadingInset: AppRowSeparator.textColumnInset(rowPadding: 0)
                                        )
                                    }
                                }
                            }
                            .padding(.horizontal, AppSpacing.large)
                            .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)

                            // Otherwise the rows just stop, and the reader has no way to
                            // tell a complete ledger from a capped one.
                            if viewModel.isTruncatedAtRequestLimit {
                                BalanceListTruncationNote(limit: viewModel.requestedItemLimit)
                            }
                        }
                    }
                }
                .appScreenGutter(top: true)
                .padding(.bottom, AppSpacing.xxLarge)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        // Native search field under the title, filtering the loaded set by
        // counterparty name or item title. Only the balance list lacked one.
        .searchable(
            text: $searchText,
            placement: .navigationBarDrawer(displayMode: .automatic),
            prompt: Text("balance_search_prompt".localized)
        )
        .toolbar {
            // The sort control only makes sense once there are rows to reorder.
            if !viewModel.items.isEmpty {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Picker("balance_sort_title".localized, selection: $sortOption) {
                            ForEach(BalanceSortOption.allCases) { option in
                                Label(option.title, systemImage: option.systemImage)
                                    .tag(option)
                            }
                        }
                    } label: {
                        Image(systemName: "arrow.up.arrow.down.circle")
                            .appMinimumHitTarget(AppIconSize.medium)
                    }
                    .accessibilityLabel("balance_sort_title".localized)
                }
            }
        }
        .task { await viewModel.load(forceRefresh: false) }
        .refreshable { await viewModel.load(forceRefresh: true) }
        .sheet(item: $quickPayRequest, onDismiss: {
            Task { await viewModel.load(forceRefresh: true) }
        }) { request in
            PayFlowView(
                selection: request.selection,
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
            Button("pay_everything_you_owe".localized) {
                openPayEverything()
            }
            ForEach(payAllScopeOptions) { option in
                Button(option.title) {
                    openPayAll(for: option)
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

        if options.count == 1, let onlyOption = options.first {
            openPayAll(for: onlyOption)
            return
        }

        // More than one scope. The dialog now leads with the whole account
        // (§5.7's `POST /pay {}`) rather than only offering the scopes one at a
        // time: a payer owing in three groups had to run three pay flows, which
        // is exactly the round-trip §0.0.10 removed. The per-scope options stay
        // beneath it, because settling one group is still a thing people mean.
        showPayAllScopePicker = true
    }

    /// Settles everything the payer owes anybody, in one call.
    ///
    /// The currency is only forwarded when the entire account is denominated in
    /// one — a selection spanning two currencies is refused with
    /// `409 payment.multi_currency_not_supported`, and pre-filling one of them
    /// would put a figure on screen the call cannot honour.
    private func openPayEverything() {
        let codes = Set(payAllScopeOptions.compactMap(\.currencyCode))
        let mixed = payAllScopeOptions.contains { $0.currencyCode == nil } || codes.count > 1
        quickPayRequest = BalanceQuickPayRequest.payEverything(
            currencyCode: mixed ? nil : codes.first
        )
    }

    /// The option already knows the scope's single currency (nil when the scope mixes
    /// several), so the sheet opens denominated in the money it is actually settling
    /// instead of falling back to the deployment default.
    private func openPayAll(for option: BalancePayAllScopeOption) {
        quickPayRequest = BalanceQuickPayRequest.payAll(
            scope: option.scope,
            currencyCode: option.currencyCode
        )
    }

    private func quickPay(from item: MeBalanceItem) {
        guard let request = BalanceListSupport.quickPayRequest(for: item) else {
            viewModel.errorMessage = "error_something_wrong".localized
            return
        }
        quickPayRequest = request
    }
}
