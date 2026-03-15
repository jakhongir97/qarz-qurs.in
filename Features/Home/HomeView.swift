import SwiftUI

struct ToolbarLogoFrameKey: PreferenceKey {
    static var defaultValue: CGRect? = nil

    static func reduce(value: inout CGRect?, nextValue: () -> CGRect?) {
        if let next = nextValue() {
            value = next
        }
    }
}

struct HomeView: View {
    struct DebugSeed {
        var showQuickPaySheet = false
        var quickPaySheetContent: AnyView? = nil
    }

    let onHomeVisibilityChanged: (Bool) -> Void

    @StateObject private var viewModel: HomeViewModel
    @StateObject private var pairsViewModel: PairsViewModel
    @State private var quickPayRequest: HomeQuickPayRequest?
    @State private var showDebugQuickPaySheet = false
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    private let shouldAutoLoadData: Bool
    private let debugSeed: DebugSeed?

    private let pairBubbleColors: [Color] = [
        AppColors.primary.opacity(0.22),
        AppColors.primary.opacity(0.20),
        AppColors.zinc500.opacity(0.28),
        AppColors.zinc400.opacity(0.24)
    ]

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

    private var directPairs: [Pair] {
        Array(pairsViewModel.pairs.prefix(10))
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
                VStack(spacing: 24) {
                    heroBalanceCard
                    frequentContactsSection
                    bentoSection
                    recentActivitiesSection
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 24)
            }
            .refreshable {
                guard shouldAutoLoadData else { return }
                appState.fetchMe(force: true)
                viewModel.updateStats(currentUser: appState.currentUser)
                async let obligationsTask: Void = viewModel.fetchRecentObligations(limit: 8, forceRefresh: true)
                async let pairsTask: Void = pairsViewModel.fetchPairs(forceRefresh: true)
                _ = await (obligationsTask, pairsTask)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(colorScheme, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                QarzQursLogo(size: 28, variant: .icon, animateWordmark: false)
                    .foregroundStyle(.primary)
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

            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(destination: ProfileView()) {
                    Image(systemName: "person.crop.circle")
                        .foregroundStyle(palette.textSecondary)
                        .appToolbarGlassIconStyle()
                }
                .buttonStyle(.plain)
            }
        }
        .onAppear {
            onHomeVisibilityChanged(true)
            viewModel.updateStats(currentUser: appState.currentUser)
            if shouldAutoLoadData {
                appState.fetchMe(force: true)
            }

            Task {
                guard shouldAutoLoadData else { return }
                async let obligationsTask: Void = viewModel.fetchRecentObligations(limit: 8, forceRefresh: false)
                async let pairsTask: Void = pairsViewModel.fetchPairs(forceRefresh: false)
                _ = await (obligationsTask, pairsTask)
            }
        }
        .onDisappear {
            onHomeVisibilityChanged(false)
        }
        .onChange(of: appState.currentUser) { currentUser in
            viewModel.updateStats(currentUser: currentUser)
        }
        .sheet(item: $quickPayRequest, onDismiss: {
            Task {
                appState.fetchMe(force: true)
                await viewModel.fetchRecentObligations(limit: 8, forceRefresh: true)
            }
        }) { request in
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
        .sheet(isPresented: $showDebugQuickPaySheet) {
            if let quickPaySheetContent = debugSeed?.quickPaySheetContent {
                quickPaySheetContent
            }
        }
    }

    private var heroBalanceCard: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        return VStack(spacing: 14) {
            Text("total_balance".localized.uppercased())
                .font(.system(size: 11, weight: .bold))
                .tracking(2)
                .foregroundStyle(palette.textSecondary)

            Text(totalBalanceText)
                .font(.system(size: 50, weight: .heavy, design: .rounded))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)

            if let totalBalanceSecondaryText, !totalBalanceSecondaryText.isEmpty {
                Text(totalBalanceSecondaryText)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            HStack(spacing: 8) {
                HomeBalanceChip(
                    title: String(format: "home_receive_count".localized, activityMetrics.oweMeCount),
                    foreground: palette.textSecondary
                )

                HomeBalanceChip(
                    title: String(format: "home_pay_count".localized, activityMetrics.iOweCount),
                    foreground: palette.textSecondary
                )
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 26)
        .padding(.horizontal, 18)
        .background(palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .stroke(palette.border, lineWidth: 1)
        )
    }

    private var frequentContactsSection: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        return VStack(alignment: .leading, spacing: 12) {
            HomeSectionLabel(title: "section_direct_messages".localized)

            if pairsViewModel.isLoading && directPairs.isEmpty {
                HStack(spacing: 10) {
                    ProgressView()
                        .tint(.primary)
                    Text("loading_direct_chats".localized)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(palette.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .chatCardStyle(cornerRadius: 22)
            } else if let errorMessage = pairsViewModel.errorMessage, directPairs.isEmpty {
                HomeStatusCard(
                    icon: "exclamationmark.triangle.fill",
                    tint: AppColors.error,
                    message: errorMessage
                )
            } else if directPairs.isEmpty {
                Text("no_direct_chats".localized)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .chatCardStyle(cornerRadius: 22)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 12) {
                        ForEach(directPairs) { pair in
                            let displayName = pairDisplayName(pair)
                            NavigationLink(destination: PairChatView(pairId: pair.id)) {
                                HomeContactBubble(
                                    displayName: displayName,
                                    initials: initials(for: displayName),
                                    color: color(for: pair)
                                )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(displayName)
                            .accessibilityHint("start_chat_button".localized)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var bentoSection: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 2)

        return LazyVGrid(columns: columns, spacing: 12) {
            NavigationLink(destination: BalanceListView(type: .receive)) {
                HomeBentoCard(
                    icon: "arrow.down.left",
                    title: "button_receive".localized,
                    value: viewModel.stats.receiveSummaryText
                )
            }
            .buttonStyle(.plain)

            NavigationLink(destination: BalanceListView(type: .pay)) {
                HomeBentoCard(
                    icon: "arrow.up.right",
                    title: "button_pay".localized,
                    value: viewModel.stats.paySummaryText
                )
            }
            .buttonStyle(.plain)
        }
    }

    private var recentActivitiesSection: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                HomeSectionLabel(title: "recent_activity".localized)
                Spacer()

                NavigationLink(destination: ActivityView()) {
                    Text("view_all".localized.uppercased())
                        .font(.system(size: 10, weight: .bold))
                        .tracking(1.1)
                        .foregroundStyle(palette.textSecondary)
                }
            }

            if viewModel.isLoadingActivity {
                ProgressView()
                    .tint(.primary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 22)
                    .chatCardStyle(cornerRadius: 22)
            } else if let errorMessage = viewModel.activityErrorMessage, viewModel.obligations.isEmpty {
                HomeStatusCard(
                    icon: "exclamationmark.triangle.fill",
                    tint: AppColors.error,
                    message: errorMessage
                )
            } else if viewModel.obligations.isEmpty {
                VStack(spacing: 8) {
                    Text("no_activity".localized)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text("no_activity_desc".localized)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 22)
                .padding(.horizontal, 14)
                .chatCardStyle(cornerRadius: 22)
            } else {
                LazyVStack(spacing: 10) {
                    ForEach(Array(viewModel.obligations.prefix(6).enumerated()), id: \.offset) { _, obligation in
                        let payRequest = makePayRequest(for: obligation)
                        HomeRecentActivityRow(
                            obligation: obligation,
                            onPayNow: payRequest.map { request in
                                { quickPayRequest = request }
                            }
                        )
                    }
                }
            }
        }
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
        let index = abs(pair.id) % pairBubbleColors.count
        return pairBubbleColors[index]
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
        sourceType == .expense || sourceType == .debt
    }
}

private struct HomeActivityMetrics {
    var oweMeCount = 0
    var iOweCount = 0
}

private struct HomeStatusCard: View {
    let icon: String
    let tint: Color
    let message: String
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(tint)

            Text(message)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.surfaceAlt)
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(palette.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct HomeQuickPayRequest: Identifiable {
    let id = UUID()
    let scope: ScopeContext
    let target: PayTarget
    let defaultAmount: Int?
    let defaultPayCurrencyCode: String?
    let defaultSourceCurrencyCode: String?
}

private struct HomeSectionLabel: View {
    let title: String

    var body: some View {
        Text(title.uppercased())
            .font(.system(size: 11, weight: .bold))
            .tracking(1.4)
            .foregroundStyle(.secondary)
    }
}

private struct HomeBalanceChip: View {
    let title: String
    let foreground: Color

    var body: some View {
        Text(title.uppercased())
            .font(.system(size: 10, weight: .bold))
            .tracking(1)
            .foregroundStyle(foreground)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(AppColors.surfaceHighlight)
            .clipShape(Capsule())
    }
}

private struct HomeContactBubble: View {
    let displayName: String
    let initials: String
    let color: Color

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .fill(color)
                    .frame(width: 54, height: 54)

                Text(initials)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(AppColors.primary)
            }

            Text(displayName)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(width: 64)
        }
    }
}

private struct HomeBentoCard: View {
    let icon: String
    let title: String
    let value: String
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: 18) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(palette.surfaceAlt)
                    .frame(width: 40, height: 40)

                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.primary)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Text(value)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .leading)
        .padding(16)
        .chatCardStyle(cornerRadius: 28)
    }
}

private struct HomeRecentActivityRow: View {
    let obligation: Obligation
    let onPayNow: (() -> Void)?
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(palette.surfaceAlt)
                        .frame(width: 46, height: 46)

                    Image(systemName: iconName)
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(.primary)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(obligation.sourceType.title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.primary)

                    Text(obligation.status.title)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                }

                Spacer(minLength: 10)

                VStack(alignment: .trailing, spacing: 3) {
                    Text(formatAmountString(obligation.amount))
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.primary)

                    Text(formatDate(obligation.createdAt).uppercased())
                        .font(.system(size: 10, weight: .bold))
                        .tracking(0.8)
                        .foregroundStyle(palette.textSecondary)
                }
            }

            if let onPayNow {
                Button(action: onPayNow) {
                    HStack(spacing: 8) {
                        Image(systemName: "creditcard.fill")
                            .font(.system(size: 13, weight: .bold))
                        Text("button_pay_now".localized)
                            .font(.system(size: 13, weight: .bold))
                        Spacer()
                    }
                    .foregroundStyle(AppColors.background)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(AppColors.primary)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .chatCardStyle(cornerRadius: 22)
    }

    private var iconName: String {
        switch obligation.sourceType {
        case .expense: return "bag.fill"
        case .debt: return "creditcard.fill"
        case .expenseBundle: return "square.stack.3d.up.fill"
        }
    }

    private func formatDate(_ isoString: String) -> String {
        DateParser.shortDateLabel(from: isoString) ?? "—"
    }

    private func formatAmountString(_ amount: String) -> String {
        if let minorUnits = MoneyCodec.minorUnits(fromMajorString: amount) {
            return MoneyCodec.currencyString(fromMinorUnits: minorUnits, code: obligation.currencyCode ?? "UZS")
        }

        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = " "
        let value = Double(amount) ?? 0
        let text = formatter.string(from: NSNumber(value: value)) ?? amount
        return "\(text) \(obligation.currencyCode ?? "UZS")"
    }
}
