import SwiftUI

struct ActivityView: View {
    @StateObject private var viewModel = ActivityViewModel()
    @State private var selectedFilter: ActivityFilter = .all
    @State private var quickPayRequest: ActivityQuickPayRequest?

    private enum ActivityFilter: String, CaseIterable, Identifiable {
        case all
        case open
        case settled

        var id: String { rawValue }

        var title: String {
            switch self {
            case .all: return "total".localized
            case .open: return "open".localized
            case .settled: return "settled".localized
            }
        }

        func includes(_ obligation: Obligation) -> Bool {
            switch self {
            case .all:
                return true
            case .open:
                return obligation.status == .open
            case .settled:
                return obligation.status == .settled || obligation.status == .closed
            }
        }
    }

    private var summaryCounts: ActivitySummaryCounts {
        var counts = ActivitySummaryCounts()

        for obligation in viewModel.obligations {
            counts.total += 1
            if obligation.status == .open {
                counts.open += 1
            }
        }

        counts.settled = max(counts.total - counts.open, 0)
        return counts
    }

    private var filteredSections: [ActivityViewModel.ActivitySection] {
        if selectedFilter == .all {
            return viewModel.sections
        }

        return viewModel.sections.compactMap { section -> ActivityViewModel.ActivitySection? in
            let items = section.items.filter { selectedFilter.includes($0) }
            guard !items.isEmpty else { return nil }
            return ActivityViewModel.ActivitySection(
                id: section.id,
                title: section.title,
                date: section.date,
                items: items
            )
        }
    }

    private var lastVisibleItemID: Int? {
        filteredSections.last?.items.last?.id
    }

    var body: some View {
        ZStack {
            AuthFlowPalette.background.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    headerSection
                    activityContent
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("activity_title".localized)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .task {
            await viewModel.fetchObligations(forceRefresh: false)
        }
        .refreshable {
            await viewModel.fetchObligations(forceRefresh: true)
        }
        .sheet(item: $quickPayRequest, onDismiss: {
            Task { await viewModel.fetchObligations(forceRefresh: true) }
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

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(OnboardingColors.cardFocus)
                        .frame(width: 46, height: 46)

                    Image(systemName: "waveform.path.ecg")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(AppColors.info)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text("activity_title".localized)
                        .font(.system(size: 28, weight: .heavy, design: .rounded))
                        .foregroundStyle(AuthFlowPalette.textPrimary)

                    Text("activity_header_subtitle".localized)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(AuthFlowPalette.textSecondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: 10) {
                ActivityHeaderMetricCard(
                    title: "total".localized,
                    value: "\(summaryCounts.total)",
                    icon: "tray.full.fill"
                )
                ActivityHeaderMetricCard(
                    title: "open".localized,
                    value: "\(summaryCounts.open)",
                    icon: "clock.fill"
                )
                ActivityHeaderMetricCard(
                    title: "settled".localized,
                    value: "\(summaryCounts.settled)",
                    icon: "checkmark.seal.fill"
                )
            }

            filterBar

            if let error = viewModel.errorMessage, !error.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 12, weight: .semibold))
                    Text(error)
                        .font(.system(size: 12, weight: .semibold))
                        .lineLimit(2)
                }
                .foregroundStyle(AppColors.error)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(OnboardingColors.cardFocus)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .authFlowCardStyle(cornerRadius: 26)
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 8) {
                ForEach(ActivityFilter.allCases) { filter in
                    Button {
                        selectedFilter = filter
                    } label: {
                        Text(filter.title.uppercased())
                            .font(.system(size: 10, weight: .bold))
                            .tracking(1.0)
                            .foregroundStyle(
                                selectedFilter == filter
                                    ? AuthFlowPalette.background
                                    : AuthFlowPalette.textSecondary
                            )
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .fill(
                                        selectedFilter == filter
                                            ? AuthFlowPalette.textPrimary
                                            : OnboardingColors.cardFocus
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder
    private var activityContent: some View {
        if viewModel.isLoading {
            ProgressView()
                .tint(AuthFlowPalette.textPrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
        } else if filteredSections.isEmpty {
            emptyState
        } else {
            activityList
        }
    }

    private var activityList: some View {
        LazyVStack(alignment: .leading, spacing: 16) {
            ForEach(filteredSections) { section in
                VStack(alignment: .leading, spacing: 10) {
                    Text(section.title.uppercased())
                        .font(.system(size: 11, weight: .bold))
                        .tracking(1.4)
                        .foregroundStyle(AuthFlowPalette.textTertiary)

                    LazyVStack(spacing: 10) {
                        ForEach(section.items) { item in
                            let payRequest = makePayRequest(for: item)
                            ActivityRowCard(obligation: item)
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
                                            lastVisibleItemID: lastVisibleItemID
                                        )
                                    }
                                }
                        }
                    }
                }
            }

            if viewModel.isLoadingMore {
                HStack(spacing: 10) {
                    ProgressView()
                        .tint(AuthFlowPalette.textPrimary)
                    Text("loading".localized)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(AuthFlowPalette.textSecondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(OnboardingColors.cardFocus)
                    .frame(width: 72, height: 72)

                Image(systemName: "clock.fill")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(AuthFlowPalette.textPrimary)
            }

            Text("no_activity".localized)
                .font(.headline)
                .foregroundStyle(AuthFlowPalette.textSecondary)

            Text("no_activity_desc".localized)
                .font(.subheadline)
                .foregroundStyle(AuthFlowPalette.textTertiary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 30)
        .authFlowCardStyle(cornerRadius: 22)
    }

    private func makePayRequest(for obligation: Obligation) -> ActivityQuickPayRequest? {
        guard obligation.status == .open,
              let item = viewModel.item(for: obligation.id),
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

        return ActivityQuickPayRequest(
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

    private func minorUnits(from obligation: Obligation) -> Int {
        if let minor = MoneyCodec.minorUnits(fromMajorString: obligation.amount) {
            return minor
        }
        let doubleValue = Double(obligation.amount) ?? 0
        return MoneyCodec.minorUnits(fromMajorDecimal: Decimal(doubleValue))
    }
}

private struct ActivitySummaryCounts {
    var total = 0
    var open = 0
    var settled = 0
}

private struct ActivityQuickPayRequest: Identifiable {
    let id = UUID()
    let scope: ScopeContext
    let target: PayTarget
    let defaultAmount: Int?
    let defaultPayCurrencyCode: String?
    let defaultSourceCurrencyCode: String?
}

private struct ActivityHeaderMetricCard: View {
    let title: String
    let value: String
    let icon: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(AuthFlowPalette.textSecondary)
                Text(title.uppercased())
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.9)
                    .foregroundStyle(AuthFlowPalette.textSecondary)
            }

            Text(value)
                .font(.system(size: 20, weight: .heavy, design: .rounded))
                .foregroundStyle(AuthFlowPalette.textPrimary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(OnboardingColors.cardFocus)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

private struct ActivityRowCard: View {
    let obligation: Obligation

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(OnboardingColors.cardFocus)
                    .frame(width: 44, height: 44)

                Image(systemName: iconName)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(accentColor)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(obligation.sourceType.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(AuthFlowPalette.textPrimary)

                Text(obligation.status.title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(AuthFlowPalette.textSecondary)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 4) {
                Text(formatAmountString(obligation.amount))
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(AuthFlowPalette.textPrimary)

                Text(formatHeaderDate(obligation.createdAt))
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(AuthFlowPalette.textSecondary)
            }
        }
        .padding(14)
        .authFlowCardStyle(cornerRadius: 18)
    }

    private var iconName: String {
        switch obligation.sourceType {
        case .expense: return "bag.fill"
        case .debt: return "creditcard.fill"
        case .expenseBundle: return "square.stack.3d.up.fill"
        }
    }

    private var accentColor: Color {
        switch obligation.sourceType {
        case .expense: return AppColors.warning
        case .debt: return AppColors.info
        case .expenseBundle: return AppColors.success
        }
    }

    private func formatHeaderDate(_ isoString: String) -> String {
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
