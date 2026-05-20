import SwiftUI

struct HomeView: View {
    struct DebugSeed {
        var showQuickPaySheet = false
        var quickPaySheetContent: AnyView? = nil
    }

    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(AppPreferenceKey.appTheme) private var appThemeRaw = AppPreferenceDefaults.appTheme

    let onHomeVisibilityChanged: (Bool) -> Void

    @StateObject private var viewModel: HomeViewModel
    @StateObject private var pairsViewModel: PairsViewModel
    @State private var quickPayRequest: HomeQuickPayRequest?
    @State private var showDebugQuickPaySheet = false
    @State private var hasLoadedHomeContent = false

    private let shouldAutoLoadData: Bool
    private let debugSeed: DebugSeed?
    private var totalBalanceText: String {
        MoneyCodec.currencyString(
            fromMinorUnits: viewModel.stats.totalBalanceDisplayMinorUnits,
            code: viewModel.stats.totalBalanceCurrencyCode
        )
    }

    private var totalBalanceSecondaryText: String? {
        viewModel.stats.overallByViewSummaryText
    }

    private var activityMetrics: HomeActivityMetrics {
        viewModel.obligations.reduce(into: HomeActivityMetrics()) { partialResult, obligation in
            let units = minorUnits(from: obligation)
            if units > 0 {
                partialResult.oweMeCount += 1
            } else if units < 0 {
                partialResult.iOweCount += 1
            }
        }
    }

    private var frequentContactItems: [HomeContactSummary] {
        Array(pairsViewModel.pairs.prefix(10)).map { pair in
            let displayName = pairDisplayName(pair)
            return HomeContactSummary(
                pairId: pair.id,
                displayName: displayName,
                initials: initials(for: displayName),
                color: color(for: pair)
            )
        }
    }

    private var recentActivityEntries: [HomeRecentActivityEntry] {
        Array(viewModel.obligations.prefix(6)).map { obligation in
            HomeRecentActivityEntry(
                obligation: obligation,
                item: viewModel.balanceItem(for: obligation.id),
                payRequest: makePayRequest(for: obligation)
            )
        }
    }

    init(onHomeVisibilityChanged: @escaping (Bool) -> Void = { _ in }) {
        self.onHomeVisibilityChanged = onHomeVisibilityChanged
        _viewModel = StateObject(wrappedValue: HomeViewModel())
        _pairsViewModel = StateObject(wrappedValue: PairsViewModel())
        self.shouldAutoLoadData = true
        self.debugSeed = nil
    }

    @MainActor
    init(
        onHomeVisibilityChanged: @escaping (Bool) -> Void = { _ in },
        viewModel: HomeViewModel,
        pairsViewModel: PairsViewModel,
        shouldAutoLoadData: Bool,
        debugSeed: DebugSeed? = nil
    ) {
        self.onHomeVisibilityChanged = onHomeVisibilityChanged
        _viewModel = StateObject(wrappedValue: viewModel)
        _pairsViewModel = StateObject(wrappedValue: pairsViewModel)
        _showDebugQuickPaySheet = State(initialValue: debugSeed?.showQuickPaySheet == true)
        self.shouldAutoLoadData = shouldAutoLoadData
        self.debugSeed = debugSeed
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        ZStack {
            ChatBackground()

            ScrollView(showsIndicators: false) {
                VStack(spacing: AppSpacing.xLarge) {
                    HomeHeroBalanceSection(
                        totalBalanceText: totalBalanceText,
                        totalBalanceSecondaryText: totalBalanceSecondaryText,
                        activityMetrics: activityMetrics
                    )

                    HomeFrequentContactsSection(
                        contacts: frequentContactItems,
                        isLoading: pairsViewModel.isLoading,
                        errorMessage: pairsViewModel.errorMessage
                    )

                    HomeBalanceBentoSection(
                        receiveSummaryText: viewModel.stats.receiveSummaryText,
                        paySummaryText: viewModel.stats.paySummaryText
                    )

                    HomeRecentActivitiesSection(
                        items: recentActivityEntries,
                        isLoading: viewModel.isLoadingActivity,
                        errorMessage: viewModel.activityErrorMessage,
                        onPayNow: presentQuickPay
                    )
                }
                .padding(.horizontal, AppSpacing.large)
                .padding(.top, AppSpacing.xLarge)
                .padding(.bottom, AppSpacing.xxLarge)
            }
            .refreshable {
                await refreshHome()
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(colorScheme, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                ZStack {
                    QarzQursLogo(size: 28, variant: .icon, animateWordmark: false)
                        .foregroundStyle(Color.black)
                        .allowsHitTesting(false)
                }
                .frame(width: 44, height: 44)
                .background(
                    GeometryReader { proxy in
                        Color.clear
                            .preference(
                                key: ToolbarLogoFrameKey.self,
                                value: proxy.frame(in: .global)
                            )
                    }
                )
                .opacity(appState.isLaunchHeroActive ? 0 : 1)
            }

            ToolbarItem(placement: .navigationBarTrailing) {
                NavigationLink(destination: ProfileView(showsBackButton: true)) {
                    Image(systemName: "person.crop.circle")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(palette.textSecondary)
                        .appToolbarGlassIconStyle()
                }
                .buttonStyle(.plain)
                .accessibilityLabel("profile_title".localized)
            }
        }
        .onAppear(perform: handleAppear)
        .onDisappear {
            onHomeVisibilityChanged(false)
        }
        .onChange(of: appState.currentUser) { currentUser in
            viewModel.updateStats(currentUser: currentUser)
        }
        .sheet(item: $quickPayRequest, onDismiss: handleQuickPayDismiss) { request in
            PayFlowView(
                scope: request.scope,
                allowTargetSelection: false,
                defaultAmount: request.defaultAmount,
                defaultMode: .target,
                fixedTarget: request.target,
                defaultPayCurrencyCode: request.defaultPayCurrencyCode,
                defaultSourceCurrencyCode: request.defaultSourceCurrencyCode
            )
        }
        .sheet(isPresented: $showDebugQuickPaySheet, content: debugQuickPaySheet)
    }

    private func handleAppear() {
        onHomeVisibilityChanged(true)
        viewModel.updateStats(currentUser: appState.currentUser)

        guard shouldAutoLoadData else { return }
        appState.fetchMe(force: false)

        guard !hasLoadedHomeContent else { return }
        hasLoadedHomeContent = true
        Task {
            await loadHomeContent(forceRefresh: false)
        }
    }

    @MainActor
    private func refreshHome() async {
        guard shouldAutoLoadData else { return }

        appState.fetchMe(force: true)
        viewModel.updateStats(currentUser: appState.currentUser)
        await loadHomeContent(forceRefresh: true)
    }

    @MainActor
    private func loadHomeContent(forceRefresh: Bool) async {
        async let obligationsTask: Void = viewModel.fetchRecentObligations(limit: 8, forceRefresh: forceRefresh)
        async let pairsTask: Void = pairsViewModel.fetchPairs(forceRefresh: forceRefresh)
        _ = await (obligationsTask, pairsTask)
    }

    private func handleQuickPayDismiss() {
        Task {
            appState.fetchMe(force: true)
            await viewModel.fetchRecentObligations(limit: 8, forceRefresh: true)
        }
    }

    @ViewBuilder
    private func debugQuickPaySheet() -> some View {
        if let quickPaySheetContent = debugSeed?.quickPaySheetContent {
            quickPaySheetContent
        }
    }

    private func presentQuickPay(_ request: HomeQuickPayRequest) {
        quickPayRequest = request
    }

    private func pairDisplayName(_ pair: Pair) -> String {
        MoneyChatFormatSupport.pairDisplayName(
            pair,
            currentUserId: appState.currentUser?.id
        )
    }

    private func initials(for name: String) -> String {
        let tokens = name
            .split(whereSeparator: { $0.isWhitespace || $0.isNewline })
            .map(String.init)

        if tokens.count >= 2 {
            let first = tokens[0].prefix(1)
            let second = tokens[1].prefix(1)
            return "\(first)\(second)".uppercased()
        }

        return String(name.prefix(2)).uppercased()
    }

    private func color(for pair: Pair) -> Color {
        AppColors.contactAccent(for: pair.id)
    }

    private func minorUnits(from obligation: Obligation) -> Int {
        if let minor = MoneyCodec.minorUnits(fromMajorString: obligation.amount) {
            return minor
        }

        let doubleValue = Double(obligation.amount) ?? 0
        return MoneyCodec.minorUnits(fromMajorDecimal: Decimal(doubleValue))
    }

    private func makePayRequest(for obligation: Obligation) -> HomeQuickPayRequest? {
        guard obligation.status == .open,
              let item = viewModel.balanceItem(for: obligation.id),
              isPayDirection(item: item, obligation: obligation),
              let scope = scopeContext(from: item) else {
            return nil
        }

        let targetSourceType = item.quickPayResolvedSourceType ?? obligation.sourceType
        guard isPayableSourceType(targetSourceType) else { return nil }
        guard let targetSourceId = item.sourceId ?? (obligation.sourceId > 0 ? obligation.sourceId : nil) else {
            return nil
        }

        let target = PayTarget(sourceType: targetSourceType, sourceId: targetSourceId)
        let defaultAmount = max(
            item.remainingAmount
                ?? item.amount
                ?? item.totalAmount
                ?? abs(minorUnits(from: obligation)),
            0
        )
        let currencyCode = item.displayCurrencyCode ?? MoneyCodec.normalizedCurrencyCode(obligation.currencyCode)

        return HomeQuickPayRequest(
            scope: scope,
            target: target,
            defaultAmount: defaultAmount > 0 ? defaultAmount : nil,
            defaultPayCurrencyCode: currencyCode,
            defaultSourceCurrencyCode: currencyCode
        )
    }

    private func scopeContext(from item: MeBalanceItem) -> ScopeContext? {
        guard let scopeType = item.scopeType,
              let scopeId = item.scopeId else {
            return nil
        }

        switch scopeType {
        case .group:
            return .group(scopeId)
        case .pair:
            return .pair(scopeId)
        }
    }

    private func isPayDirection(item: MeBalanceItem, obligation: Obligation) -> Bool {
        if let balanceType = item.balanceType {
            return balanceType == .pay
        }
        return minorUnits(from: obligation) < 0
    }

    private func isPayableSourceType(_ sourceType: ObligationSourceType) -> Bool {
        sourceType == .expense || sourceType == .debt || sourceType == .consolidation
    }
}
