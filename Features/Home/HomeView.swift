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
    @Binding var hideBottomButtons: Bool
    let onHomeVisibilityChanged: (Bool) -> Void

    @StateObject private var viewModel = HomeViewModel()
    @StateObject private var pairsViewModel = PairsViewModel()
    @State private var quickPayRequest: HomeQuickPayRequest?
    @EnvironmentObject private var appState: AppState

    private let pairBubbleColors: [Color] = [
        Color(hex: "3A3A3C"),
        Color(hex: "2F2F31"),
        Color(hex: "363638"),
        Color(hex: "2B2B2D")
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

    var body: some View {
        ZStack {
            AuthFlowPalette.background.ignoresSafeArea()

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
                appState.fetchMe(force: true)
                viewModel.updateStats(currentUser: appState.currentUser)
                async let obligationsTask: Void = viewModel.fetchRecentObligations(limit: 8, forceRefresh: true)
                async let pairsTask: Void = pairsViewModel.fetchPairs(forceRefresh: true)
                _ = await (obligationsTask, pairsTask)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                QarzQursLogo(size: 28, variant: .icon, animateWordmark: false)
                    .foregroundStyle(AuthFlowPalette.textPrimary)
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
                NavigationLink(
                    destination: ProfileView()
                        .onAppear { hideBottomButtons = true }
                ) {
                    Image(systemName: "person.crop.circle")
                        .foregroundStyle(AuthFlowPalette.textPrimary)
                }
            }
        }
        .onAppear {
            hideBottomButtons = false
            onHomeVisibilityChanged(true)
            viewModel.updateStats(currentUser: appState.currentUser)
            appState.fetchMe(force: true)

            Task {
                async let obligationsTask: Void = viewModel.fetchRecentObligations(limit: 8, forceRefresh: false)
                async let pairsTask: Void = pairsViewModel.fetchPairs(forceRefresh: false)
                _ = await (obligationsTask, pairsTask)
            }
        }
        .onDisappear {
            hideBottomButtons = true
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
    }

    private var heroBalanceCard: some View {
        VStack(spacing: 14) {
            Text("total_balance".localized.uppercased())
                .font(.system(size: 11, weight: .bold))
                .tracking(2)
                .foregroundStyle(AuthFlowPalette.textTertiary)

            Text(totalBalanceText)
                .font(.system(size: 50, weight: .heavy, design: .rounded))
                .foregroundStyle(AuthFlowPalette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)

            if let totalBalanceSecondaryText, !totalBalanceSecondaryText.isEmpty {
                Text(totalBalanceSecondaryText)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(AuthFlowPalette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            HStack(spacing: 8) {
                HomeBalanceChip(
                    title: String(format: "home_receive_count".localized, activityMetrics.oweMeCount),
                    foreground: AuthFlowPalette.textSecondary
                )

                HomeBalanceChip(
                    title: String(format: "home_pay_count".localized, activityMetrics.iOweCount),
                    foreground: AuthFlowPalette.textSecondary
                )
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 26)
        .padding(.horizontal, 18)
        .background(OnboardingColors.card)
        .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .stroke(OnboardingColors.cardFocus, lineWidth: 1)
        )
    }

    private var frequentContactsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HomeSectionLabel(title: "section_direct_messages".localized)

            if pairsViewModel.isLoading && directPairs.isEmpty {
                HStack(spacing: 10) {
                    ProgressView()
                        .tint(AuthFlowPalette.textPrimary)
                    Text("loading_direct_chats".localized)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(AuthFlowPalette.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .authFlowCardStyle(cornerRadius: 22)
            } else if directPairs.isEmpty {
                Text("no_direct_chats".localized)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AuthFlowPalette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .authFlowCardStyle(cornerRadius: 22)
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
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                HomeSectionLabel(title: "recent_activity".localized)
                Spacer()

                NavigationLink(destination: ActivityView()) {
                    Text("view_all".localized.uppercased())
                        .font(.system(size: 10, weight: .bold))
                        .tracking(1.1)
                        .foregroundStyle(AuthFlowPalette.textSecondary)
                }
            }

            if viewModel.isLoadingActivity {
                ProgressView()
                    .tint(AuthFlowPalette.textPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 22)
                    .authFlowCardStyle(cornerRadius: 22)
            } else if viewModel.obligations.isEmpty {
                VStack(spacing: 8) {
                    Text("no_activity".localized)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(AuthFlowPalette.textPrimary)
                    Text("no_activity_desc".localized)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(AuthFlowPalette.textTertiary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 22)
                .padding(.horizontal, 14)
                .authFlowCardStyle(cornerRadius: 22)
            } else {
                LazyVStack(spacing: 10) {
                    ForEach(Array(viewModel.obligations.prefix(6).enumerated()), id: \.offset) { _, obligation in
                        let payRequest = makePayRequest(for: obligation)
                        HomeRecentActivityRow(obligation: obligation)
                            .contextMenu {
                                if let payRequest {
                                    Button {
                                        quickPayRequest = payRequest
                                    } label: {
                                        Label("button_pay_now".localized, systemImage: "creditcard.fill")
                                    }
                                }
                            }
                    }
                }
            }
        }
    }

    private func pairDisplayName(_ pair: Pair) -> String {
        if let name = cleanedName(pair.other?.fullName) {
            return name
        }

        if let users = pair.users {
            if let currentUserId = appState.currentUser?.id,
               let otherName = users.first(where: { $0.id != currentUserId }).flatMap({ cleanedName($0.fullName) }) {
                return otherName
            }

            if let firstNamed = users.compactMap({ cleanedName($0.fullName) }).first {
                return firstNamed
            }
        }

        if let currentUserId = appState.currentUser?.id {
            if let otherId = [pair.userMinId, pair.userMaxId].compactMap({ $0 }).first(where: { $0 != currentUserId }) {
                return String(format: "user_id_format".localized, otherId)
            }
        }

        if let knownId = pair.userMinId ?? pair.userMaxId {
            return String(format: "user_id_format".localized, knownId)
        }

        return "user_default_name".localized
    }

    private func cleanedName(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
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
            .foregroundStyle(AuthFlowPalette.textTertiary)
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
            .background(OnboardingColors.cardFocus)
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
                    .foregroundStyle(AuthFlowPalette.textPrimary)
            }

            Text(displayName)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(AuthFlowPalette.textSecondary)
                .lineLimit(1)
                .frame(width: 64)
        }
    }
}

private struct HomeBentoCard: View {
    let icon: String
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(OnboardingColors.cardFocus)
                    .frame(width: 40, height: 40)

                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(AuthFlowPalette.textPrimary)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(AuthFlowPalette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Text(value)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(AuthFlowPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .leading)
        .padding(16)
        .authFlowCardStyle(cornerRadius: 28)
    }
}

private struct HomeRecentActivityRow: View {
    let obligation: Obligation

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(OnboardingColors.cardFocus)
                    .frame(width: 46, height: 46)

                Image(systemName: iconName)
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(AuthFlowPalette.textPrimary)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(obligation.sourceType.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(AuthFlowPalette.textPrimary)

                Text(obligation.status.title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(AuthFlowPalette.textSecondary)
            }

            Spacer(minLength: 10)

            VStack(alignment: .trailing, spacing: 3) {
                Text(formatAmountString(obligation.amount))
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(AuthFlowPalette.textPrimary)

                Text(formatDate(obligation.createdAt).uppercased())
                    .font(.system(size: 9, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(AuthFlowPalette.textSecondary)
            }
        }
        .padding(14)
        .authFlowCardStyle(cornerRadius: 22)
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
