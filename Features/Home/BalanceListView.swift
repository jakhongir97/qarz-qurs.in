import SwiftUI
import UIKit

@MainActor
final class BalanceListViewModel: ObservableObject {
    @Published var items: [MeBalanceItem] = []
    @Published var totals: MeBalanceTotals = .init(pay: 0, receive: 0)
    @Published var isLoading = false
    @Published var isLoadingMore = false
    @Published var errorMessage: String?

    private let type: BalanceType
    private let pageSize = 20
    private var nextPage = 1
    private var hasMorePages = true

    init(type: BalanceType) {
        self.type = type
    }

    private func isTransientCancellation(_ error: Error) -> Bool {
        if error is CancellationError { return true }

        if let urlError = error as? URLError, urlError.code == .cancelled {
            return true
        }

        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain, nsError.code == NSURLErrorCancelled {
            return true
        }

        if case APIError.serverError(let message) = error,
           message.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "cancelled" {
            return true
        }

        return error.localizedDescription
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased() == "cancelled"
    }

    func load(forceRefresh: Bool = false) async {
        if isLoading { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            if forceRefresh || items.isEmpty {
                resetPagination()
            }

            let data = try await fetchPage(page: 1, forceRefresh: forceRefresh)
            totals = data.totals
            items = sortedItems(data.items)
            hasMorePages = resolveHasMore(data: data, loadedCount: items.count, fetchedCount: data.items.count)
            nextPage = 2
        } catch {
            if isTransientCancellation(error) {
                // Pull-to-refresh and view lifecycle can cancel in-flight tasks; don't surface as an error.
                return
            }

            if let apiError = error as? APIError, let description = apiError.errorDescription {
                errorMessage = description
            } else {
                errorMessage = error.localizedDescription
            }
        }
    }

    func loadMoreIfNeeded(currentItemID: String, lastVisibleItemID: String?) async {
        guard let lastVisibleItemID, currentItemID == lastVisibleItemID else { return }
        await loadMore()
    }

    private func loadMore() async {
        guard !isLoading, !isLoadingMore, hasMorePages else { return }
        isLoadingMore = true
        defer { isLoadingMore = false }

        do {
            let page = nextPage
            let data = try await fetchPage(page: page, forceRefresh: false)
            totals = data.totals

            let previousCount = items.count
            var merged = items
            appendUnique(data.items, to: &merged)
            items = sortedItems(merged)
            let appendedCount = max(items.count - previousCount, 0)

            var resolvedHasMore = resolveHasMore(
                data: data,
                loadedCount: items.count,
                fetchedCount: data.items.count
            )
            if page > 1, appendedCount == 0 {
                resolvedHasMore = false
            }
            hasMorePages = resolvedHasMore
            nextPage = page + 1
        } catch {
            if isTransientCancellation(error) { return }
            if let apiError = error as? APIError, let description = apiError.errorDescription {
                errorMessage = description
            } else {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func resetPagination() {
        items = []
        nextPage = 1
        hasMorePages = true
    }

    private func fetchPage(page: Int, forceRefresh: Bool) async throws -> MeBalancesData {
        if page == 1 {
            let result = await MeBalancesRepository.shared.fetch(
                type: type,
                forceRefresh: forceRefresh,
                page: 1,
                perPage: pageSize
            )
            switch result {
            case .success(let data):
                return data
            case .failure(let error):
                throw error
            }
        }

        let response: APIResponse<MeBalancesData> = try await APIClient.shared.request(
            .meBalances(type: type, page: page, perPage: pageSize)
        )
        return response.data
    }

    private func resolveHasMore(data: MeBalancesData, loadedCount: Int, fetchedCount: Int) -> Bool {
        if let pagination = data.pagination {
            return pagination.hasMorePages
        }
        if let totalCount = data.itemsCount, totalCount >= 0 {
            return loadedCount < totalCount
        }
        return fetchedCount >= pageSize && fetchedCount > 0
    }

    private func appendUnique(_ incoming: [MeBalanceItem], to target: inout [MeBalanceItem]) {
        var seen = Set(target.map(\.id))
        for item in incoming where seen.insert(item.id).inserted {
            target.append(item)
        }
    }

    private func sortedItems(_ source: [MeBalanceItem]) -> [MeBalanceItem] {
        source
            .enumerated()
            .sorted { lhs, rhs in
                let leftDate = DateParser.parse(lhs.element.createdAt)
                let rightDate = DateParser.parse(rhs.element.createdAt)
                switch (leftDate, rightDate) {
                case let (.some(left), .some(right)):
                    if left != right { return left > right }
                case (.some, .none):
                    return true
                case (.none, .some):
                    return false
                case (.none, .none):
                    break
                }
                return lhs.offset < rhs.offset
            }
            .map(\.element)
    }
}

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
                                        .tint(AuthFlowPalette.textPrimary)
                                    Text("loading".localized)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(AuthFlowPalette.textSecondary)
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

private struct BalanceOverviewCard: View {
    let title: String
    let subtitle: String
    let amount: String
    let itemCountText: String
    let accentColor: Color
    let icon: String
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(accentColor.opacity(0.2))
                        .frame(width: 46, height: 46)
                        .overlay(
                            Circle()
                                .stroke(accentColor.opacity(0.28), lineWidth: 1)
                        )
                    Image(systemName: icon)
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(accentColor)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(2)
                }

                Spacer(minLength: 10)

                Text(itemCountText)
                    .font(.system(size: 10, weight: .bold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .foregroundStyle(accentColor)
                    .background(accentColor.opacity(0.14))
                    .clipShape(Capsule())
            }

            Text(amount)
                .font(.system(size: amount.contains("+") ? 24 : 30, weight: .black, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(accentColor)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            accentColor.opacity(colorScheme == .dark ? 0.2 : 0.14),
                            palette.surface
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(accentColor.opacity(colorScheme == .dark ? 0.3 : 0.2), lineWidth: 1)
                )
        )
    }
}

private struct BalanceSectionHeader: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(.primary)
            Text(subtitle)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 4)
    }
}

private struct BalancePayAllButton: View {
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: "creditcard.fill")
                    .font(.system(size: 13, weight: .bold))
                Text("button_pay_all".localized)
                    .font(.system(size: 14, weight: .bold))
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .bold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                LinearGradient(
                    colors: [AppColors.warning, AppColors.warning.opacity(0.76)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(palette.border.opacity(0.1), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct BalanceLoadingCard: View {
    let title: String
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        HStack(spacing: 10) {
            ProgressView()
                .tint(.primary)
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.primary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(palette.border, lineWidth: 1)
        )
    }
}

private struct BalanceEmptyStateCard: View {
    let icon: String
    let title: String
    let subtitle: String
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(palette.surfaceAlt)
                    .frame(width: 58, height: 58)
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.primary)
            }

            Text(title)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(.primary)
            Text(subtitle)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(palette.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 18)
        .padding(.vertical, 28)
        .chatCardStyle(cornerRadius: 24)
    }
}

private struct BalanceListRow: View {
    let item: MeBalanceItem
    let type: BalanceType
    let onPayNow: (() -> Void)?
    @Environment(\.colorScheme) private var colorScheme

    private enum BalanceCardState {
        case draft
        case open
        case settled
        case closed
        case unknown
    }

    private struct BalancePersonTag: Identifiable {
        let id: String
        let name: String
        let isCurrentUser: Bool
    }

    private var primaryTitle: String {
        if let explicit = nonEmpty(item.title) {
            return explicit
        }
        if let sourceTitle = nonEmpty(item.sourceTitle) {
            return sourceTitle
        }
        if let sourceType = item.sourceType {
            return sourceType.title
        }
        return "balance_item".localized
    }

    private var subtitle: String? {
        if let counterparty = nonEmpty(item.counterpartyFullName) {
            return counterparty
        }
        if let scopeTitle = nonEmpty(item.scopeTitle) {
            return scopeTitle
        }
        if let scopeType = item.scopeType {
            if let scopeId = item.scopeId {
                return "\(scopeType.title) #\(scopeId)"
            }
            return scopeType.title
        }
        if let sourceId = item.sourceId {
            return "ID #\(sourceId)"
        }
        return nil
    }

    private var amountMinor: Int {
        max(item.remainingAmount ?? item.amount ?? item.totalAmount ?? 0, 0)
    }

    private var currencyCode: String {
        item.displayCurrencyCode ?? "UZS"
    }

    private var directionAccentColor: Color {
        type == .receive ? AppColors.success : AppColors.warning
    }

    private var sourceTypeAccentColor: Color {
        switch item.quickPayResolvedSourceType {
        case .expense:
            return AppColors.warning
        case .debt:
            return AppColors.info
        case .expenseBundle:
            return AppColors.success
        case .none:
            return directionAccentColor
        }
    }

    private var isDraftLike: Bool {
        containsDraftKeyword(in: item.title) ||
        containsDraftKeyword(in: item.sourceTitle) ||
        containsDraftKeyword(in: item.status?.title)
    }

    private var cardState: BalanceCardState {
        if isDraftLike { return .draft }

        guard let status = item.status else { return .open }
        switch status {
        case .open:
            return .open
        case .settled:
            return .settled
        case .closed:
            return .closed
        }
    }

    private var rowAccentColor: Color {
        switch cardState {
        case .draft:
            return AppColors.warning
        case .open:
            return sourceTypeAccentColor
        case .settled:
            return AppColors.success
        case .closed:
            return AppColors.muted
        case .unknown:
            return sourceTypeAccentColor
        }
    }

    private var amountColor: Color {
        switch cardState {
        case .closed:
            return colorScheme == .dark ? Color.white.opacity(0.84) : Color.primary.opacity(0.72)
        default:
            return rowAccentColor
        }
    }

    private var directionText: String {
        type == .receive ? "balance_incoming".localized : "balance_outgoing".localized
    }

    private var sourceBadge: String? {
        item.quickPayResolvedSourceType?.title
    }

    private var scopeBadge: String? {
        guard let scopeType = item.scopeType else { return nil }
        if let scopeId = item.scopeId {
            return "\(scopeType.title) #\(scopeId)"
        }
        return scopeType.title
    }

    private var participantTags: [BalancePersonTag] {
        var tags: [BalancePersonTag] = []

        if let name = nonEmpty(item.counterpartyFullName) {
            let stableId = item.counterpartyUserId.map(String.init) ?? name.lowercased()
            tags.append(
                BalancePersonTag(
                    id: "counterparty-\(stableId)",
                    name: name,
                    isCurrentUser: false
                )
            )
        } else if let counterpartyId = item.counterpartyUserId {
            tags.append(
                BalancePersonTag(
                    id: "counterparty-\(counterpartyId)",
                    name: String(format: "user_id_format".localized, counterpartyId),
                    isCurrentUser: false
                )
            )
        }

        if !tags.isEmpty {
            tags.append(
                BalancePersonTag(
                    id: "current-user",
                    name: "label_you_lowercase".localized,
                    isCurrentUser: true
                )
            )
        }

        return tags
    }

    private var paymentProgress: (paid: Int, total: Int)? {
        guard let total = item.totalAmount, total > 0 else { return nil }
        let paid = max(min(item.paidAmount ?? 0, total), 0)
        return (paid: paid, total: total)
    }

    private var paymentProgressText: String? {
        guard let paymentProgress else { return nil }
        let paidStr = MoneyCodec.currencyString(fromMinorUnits: paymentProgress.paid, code: currencyCode)
        let totalStr = MoneyCodec.currencyString(fromMinorUnits: paymentProgress.total, code: currencyCode)
        return String(format: "payment_progress_format".localized, paidStr, totalStr)
    }

    private var statusLabel: String? {
        switch cardState {
        case .draft:
            return "expense_draft".localized
        case .open:
            return item.status?.title ?? "obligation_status_open".localized
        case .settled:
            return item.status?.title ?? "settled".localized
        case .closed:
            return item.status?.title ?? "obligation_status_closed".localized
        case .unknown:
            return item.status?.title
        }
    }

    private var statusColor: Color {
        rowAccentColor
    }

    private var isSettledOrClosed: Bool {
        cardState == .settled || cardState == .closed
    }

    private var hasRequiredPayTargetData: Bool {
        item.scopeType != nil &&
        item.scopeId != nil &&
        item.quickPayResolvedSourceType != nil &&
        item.sourceId != nil
    }

    private var canPayNow: Bool {
        type == .pay &&
        onPayNow != nil &&
        amountMinor > 0 &&
        hasRequiredPayTargetData &&
        !isSettledOrClosed &&
        cardState != .draft
    }

    private var createdAtLabel: String? {
        DateParser.shortDateLabel(from: item.createdAt)
    }

    private var borderColor: Color {
        switch cardState {
        case .draft:
            return AppColors.warning.opacity(colorScheme == .dark ? 0.66 : 0.50)
        case .settled:
            return AppColors.success.opacity(colorScheme == .dark ? 0.48 : 0.38)
        case .closed:
            return AppColors.muted.opacity(colorScheme == .dark ? 0.44 : 0.34)
        case .open, .unknown:
            return rowAccentColor.opacity(colorScheme == .dark ? 0.44 : 0.32)
        }
    }

    private var borderWidth: CGFloat {
        cardState == .draft ? 1.2 : 1
    }

    private func topBackgroundColor(using palette: ChatPalette) -> Color {
        switch cardState {
        case .draft:
            return rowAccentColor.opacity(colorScheme == .dark ? 0.06 : 0.10)
        case .open:
            return rowAccentColor.opacity(colorScheme == .dark ? 0.14 : 0.10)
        case .settled:
            return rowAccentColor.opacity(colorScheme == .dark ? 0.16 : 0.11)
        case .closed:
            return rowAccentColor.opacity(colorScheme == .dark ? 0.10 : 0.07)
        case .unknown:
            return rowAccentColor.opacity(colorScheme == .dark ? 0.12 : 0.09)
        }
    }

    private func bottomBackgroundColor(using palette: ChatPalette) -> Color {
        switch cardState {
        case .draft:
            return palette.surface.opacity(colorScheme == .dark ? 0.97 : 0.99)
        case .closed:
            return palette.surface.opacity(colorScheme == .dark ? 0.91 : 0.97)
        default:
            return palette.surface.opacity(colorScheme == .dark ? 0.88 : 0.98)
        }
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        let topBackground = topBackgroundColor(using: palette)
        let bottomBackground = bottomBackgroundColor(using: palette)

        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    Circle()
                        .fill(rowAccentColor.opacity(colorScheme == .dark ? 0.16 : 0.11))
                        .frame(width: 38, height: 38)
                        .overlay(
                            Circle()
                                .stroke(rowAccentColor.opacity(colorScheme == .dark ? 0.30 : 0.20), lineWidth: 1)
                        )
                    Image(systemName: type == .receive ? "arrow.down.left" : "arrow.up.right")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(rowAccentColor)
                }
                .padding(.top, 2)

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text(primaryTitle)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)

                        if let statusLabel {
                            BalanceStatusPill(text: statusLabel, color: statusColor)
                        }
                    }

                    if let subtitle {
                        Text(subtitle)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(palette.textSecondary)
                            .lineLimit(2)
                    }

                    Text(directionText)
                        .font(.system(size: 11, weight: .bold))
                        .tracking(0.8)
                        .foregroundStyle(rowAccentColor.opacity(colorScheme == .dark ? 0.74 : 0.62))
                }

                Spacer(minLength: 10)

                VStack(alignment: .trailing, spacing: 4) {
                    Text(MoneyCodec.currencyString(fromMinorUnits: amountMinor, code: currencyCode))
                        .font(.system(size: 18, weight: .black, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(amountColor)
                        .multilineTextAlignment(.trailing)

                    if let createdAtLabel {
                        Text(createdAtLabel)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(palette.textSecondary)
                    }
                }
            }

            if sourceBadge != nil || scopeBadge != nil {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        if let sourceBadge {
                            BalanceMetaPill(text: sourceBadge, accent: rowAccentColor)
                        }
                        if let scopeBadge {
                            BalanceMetaPill(text: scopeBadge, accent: rowAccentColor)
                        }
                    }
                }
            }

            if !participantTags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(participantTags) { tag in
                            participantPill(for: tag)
                        }
                    }
                }
            }

            if let paymentProgress, let paymentProgressText {
                VStack(alignment: .leading, spacing: 6) {
                    Text(paymentProgressText)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(palette.textSecondary)

                    ProgressView(value: Double(paymentProgress.paid), total: Double(paymentProgress.total))
                        .tint(rowAccentColor)
                }
            }

            if type == .pay {
                payNowSection
            }
        }
        .padding(15)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [topBackground, bottomBackground],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(borderColor, lineWidth: borderWidth)
                )
        )
        .shadow(
            color: Color.black.opacity(colorScheme == .dark ? 0.24 : 0.04),
            radius: colorScheme == .dark ? 14 : 9,
            x: 0,
            y: 6
        )
    }

    @ViewBuilder
    private var payNowSection: some View {
        if canPayNow, let onPayNow {
            let buttonAccent = rowAccentColor
            Button(action: onPayNow) {
                HStack(spacing: 8) {
                    Image(systemName: "creditcard.fill")
                        .font(.system(size: 13, weight: .bold))
                    Text("button_pay_now".localized)
                        .font(.system(size: 13, weight: .bold))
                    Spacer(minLength: 8)
                    Text(MoneyCodec.currencyString(fromMinorUnits: amountMinor, code: currencyCode))
                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    LinearGradient(
                        colors: [buttonAccent, buttonAccent.opacity(0.84)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
        } else if isSettledOrClosed, let statusLabel {
            HStack {
                Spacer(minLength: 0)
                BalanceStatusPill(text: statusLabel, color: statusColor)
                Spacer(minLength: 0)
            }
        }
    }

    @ViewBuilder
    private func participantPill(for tag: BalancePersonTag) -> some View {
        HStack(spacing: 6) {
            Text(initials(from: tag.name))
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(.primary)
                .frame(width: 15, height: 15)
                .background(
                    Circle()
                        .fill(rowAccentColor.opacity(colorScheme == .dark ? 0.22 : 0.14))
                )

            Text(tag.name)
                .font(.system(size: 10, weight: .semibold))
                .lineLimit(1)
                .foregroundStyle(.primary.opacity(tag.isCurrentUser ? 0.82 : 0.9))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(
            Capsule()
                .fill(rowAccentColor.opacity(colorScheme == .dark ? 0.11 : 0.07))
        )
        .overlay(
            Capsule()
                .stroke(rowAccentColor.opacity(colorScheme == .dark ? 0.30 : 0.22), lineWidth: 0.9)
        )
    }

    private func initials(from name: String) -> String {
        let words = name.split(separator: " ")
        if let first = words.first?.first {
            if words.count > 1, let second = words.last?.first {
                return "\(first)\(second)".uppercased()
            }
            return String(first).uppercased()
        }
        return "?"
    }

    private func containsDraftKeyword(in text: String?) -> Bool {
        guard let normalized = nonEmpty(text)?
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .lowercased() else {
            return false
        }
        return normalized.contains("draft") || normalized.contains("qoralama")
    }

    private func nonEmpty(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

private struct BalanceMetaPill: View {
    let text: String
    let accent: Color
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(accent.opacity(colorScheme == .dark ? 0.84 : 0.76))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(accent.opacity(colorScheme == .dark ? 0.11 : 0.07))
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(accent.opacity(colorScheme == .dark ? 0.30 : 0.20), lineWidth: 1)
            )
    }
}

private struct BalanceStatusPill: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.system(size: 9, weight: .bold))
            .tracking(1)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .foregroundStyle(color.opacity(0.88))
            .background(color.opacity(0.10))
            .clipShape(Capsule())
    }
}
