import SwiftUI
import UIKit

@MainActor
final class BalanceListViewModel: ObservableObject {
    @Published var items: [MeBalanceItem] = []
    @Published var totals: MeBalanceTotals = .init(pay: 0, receive: 0)
    @Published var isLoading = false
    @Published var errorMessage: String?

    private let type: BalanceType

    init(type: BalanceType) {
        self.type = type
    }

    func load() async {
        isLoading = true
        errorMessage = nil

        do {
            let response: APIResponse<MeBalancesData> = try await APIClient.shared.request(.meBalances(type: type))
            totals = response.data.totals
            let formatter = ISO8601DateFormatter()
            items = response.data.items
                .enumerated()
                .sorted { lhs, rhs in
                    let leftDate = lhs.element.createdAt.flatMap { formatter.date(from: $0) }
                    let rightDate = rhs.element.createdAt.flatMap { formatter.date(from: $0) }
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
            isLoading = false
        } catch {
            isLoading = false
            if let apiError = error as? APIError, let description = apiError.errorDescription {
                errorMessage = description
            } else {
                errorMessage = error.localizedDescription
            }
        }
    }
}

struct BalanceListView: View {
    let type: BalanceType
    @StateObject private var viewModel: BalanceListViewModel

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

    var body: some View {
        ZStack {
            ChatBackground()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    BalanceOverviewCard(
                        title: headerSubtitle,
                        subtitle: headerDescription,
                        amount: MoneyCodec.currencyString(fromMinorUnits: summaryAmount),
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

                        LazyVStack(spacing: 12) {
                            ForEach(viewModel.items) { item in
                                BalanceListRow(item: item, type: type)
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
        .task { await viewModel.load() }
        .refreshable { await viewModel.load() }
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

        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(accentColor.opacity(0.18))
                    .frame(width: 44, height: 44)
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .bold))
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

            VStack(alignment: .trailing, spacing: 8) {
                Text(amount)
                    .font(.system(size: 16, weight: .black))
                    .foregroundStyle(accentColor)
                    .multilineTextAlignment(.trailing)

                Text(itemCountText)
                    .font(.system(size: 10, weight: .bold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .foregroundStyle(accentColor)
                    .background(accentColor.opacity(0.16))
                    .clipShape(Capsule())
            }
        }
        .padding(14)
        .chatCardStyle(cornerRadius: 20)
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
    @Environment(\.colorScheme) private var colorScheme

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

    private var amountColor: Color {
        type == .receive ? AppColors.success : AppColors.warning
    }

    private var directionText: String {
        type == .receive ? "balance_incoming".localized : "balance_outgoing".localized
    }

    private var sourceBadge: String? {
        item.sourceType?.title
    }

    private var scopeBadge: String? {
        guard let scopeType = item.scopeType else { return nil }
        if let scopeId = item.scopeId {
            return "\(scopeType.title) #\(scopeId)"
        }
        return scopeType.title
    }

    private var metaBadge: String? {
        guard let counterpartyId = item.counterpartyUserId else { return nil }
        return "User #\(counterpartyId)"
    }

    private var paymentProgress: (paid: Int, total: Int)? {
        guard let total = item.totalAmount, total > 0 else { return nil }
        let paid = max(min(item.paidAmount ?? 0, total), 0)
        return (paid: paid, total: total)
    }

    private var paymentProgressText: String? {
        guard let paymentProgress else { return nil }
        let paidStr = MoneyCodec.currencyString(fromMinorUnits: paymentProgress.paid)
        let totalStr = MoneyCodec.currencyString(fromMinorUnits: paymentProgress.total)
        return String(format: "payment_progress_format".localized, paidStr, totalStr)
    }

    private var statusLabel: String? {
        item.status?.title.uppercased()
    }

    private var statusColor: Color {
        guard let status = item.status else { return .secondary }
        switch status {
        case .open:
            return AppColors.warning
        case .settled:
            return AppColors.success
        case .closed:
            return .secondary
        }
    }

    private var createdAtLabel: String? {
        guard let createdAt = item.createdAt else { return nil }
        let formatter = ISO8601DateFormatter()
        guard let date = formatter.date(from: createdAt) else { return nil }
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Today" }
        if calendar.isDateInYesterday(date) { return "Yesterday" }
        let df = DateFormatter()
        df.dateFormat = "MMM d"
        return df.string(from: date)
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    Circle()
                        .fill(amountColor.opacity(0.16))
                        .frame(width: 38, height: 38)
                    Image(systemName: type == .receive ? "arrow.down.left" : "arrow.up.right")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(amountColor)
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
                        .foregroundStyle(palette.textSecondary)
                }

                Spacer(minLength: 10)

                VStack(alignment: .trailing, spacing: 4) {
                    Text(MoneyCodec.currencyString(fromMinorUnits: amountMinor))
                        .font(.system(size: 16, weight: .black))
                        .foregroundStyle(amountColor)
                        .multilineTextAlignment(.trailing)

                    if let createdAtLabel {
                        Text(createdAtLabel)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(palette.textSecondary)
                    }
                }
            }

            if sourceBadge != nil || scopeBadge != nil || metaBadge != nil {
                HStack(spacing: 6) {
                    if let sourceBadge {
                        BalanceMetaPill(text: sourceBadge)
                    }
                    if let scopeBadge {
                        BalanceMetaPill(text: scopeBadge)
                    }
                    if let metaBadge {
                        BalanceMetaPill(text: metaBadge)
                    }
                }
            }

            if let paymentProgress, let paymentProgressText {
                VStack(alignment: .leading, spacing: 6) {
                    Text(paymentProgressText)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(palette.textSecondary)

                    ProgressView(value: Double(paymentProgress.paid), total: Double(paymentProgress.total))
                        .tint(amountColor)
                }
            }
        }
        .padding(14)
        .chatCardStyle(cornerRadius: 20)
    }

    private func nonEmpty(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

private struct BalanceMetaPill: View {
    let text: String
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        Text(text)
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(palette.textSecondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(palette.surfaceAlt)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(palette.border, lineWidth: 1)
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
            .foregroundStyle(color)
            .background(color.opacity(0.14))
            .clipShape(Capsule())
    }
}
