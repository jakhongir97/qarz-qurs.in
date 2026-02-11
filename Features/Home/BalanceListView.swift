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
    @Environment(\.colorScheme) private var colorScheme

    init(type: BalanceType) {
        self.type = type
        _viewModel = StateObject(wrappedValue: BalanceListViewModel(type: type))
    }

    private var backgroundGradient: LinearGradient {
        let top = colorScheme == .dark ? Color(hex: "0B0B0B") : Color(UIColor.systemGroupedBackground)
        let bottom = colorScheme == .dark ? Color(UIColor.systemBackground) : Color(UIColor.systemBackground)
        return LinearGradient(colors: [top, bottom], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    private var title: String {
        type == .receive ? "Receives" : "Pays"
    }

    private var summaryAmount: Int {
        type == .receive ? viewModel.totals.receive : viewModel.totals.pay
    }

    var body: some View {
        ZStack {
            backgroundGradient.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Total")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(MoneyCodec.currencyString(fromMinorUnits: summaryAmount))
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(.primary)
                    }
                    .padding(14)
                    .background(AppColors.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    if viewModel.isLoading && viewModel.items.isEmpty {
                        ProgressView()
                            .tint(.primary)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 30)
                    } else if viewModel.items.isEmpty {
                        Text("No \(title.lowercased()) found.")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.top, 30)
                    } else {
                        ForEach(viewModel.items) { item in
                            BalanceListRow(item: item, type: type)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .task { await viewModel.load() }
        .refreshable { await viewModel.load() }
        .alert(
            "Error",
            isPresented: Binding(
                get: { viewModel.errorMessage != nil },
                set: { if !$0 { viewModel.errorMessage = nil } }
            ),
            actions: {
                Button("OK", role: .cancel) {}
            },
            message: {
                Text(viewModel.errorMessage ?? "Unknown error")
            }
        )
    }
}

private struct BalanceListRow: View {
    let item: MeBalanceItem
    let type: BalanceType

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
        return "Balance item"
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
        type == .receive ? .green : .orange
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

    private var paymentProgressText: String? {
        guard let total = item.totalAmount else { return nil }
        let paid = max(item.paidAmount ?? 0, 0)
        if total <= 0 {
            return nil
        }
        return "Paid \(MoneyCodec.currencyString(fromMinorUnits: paid)) / \(MoneyCodec.currencyString(fromMinorUnits: total))"
    }

    private var metaText: String? {
        guard let counterpartyId = item.counterpartyUserId else { return nil }
        return "User #\(counterpartyId)"
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle()
                    .fill(amountColor.opacity(0.16))
                    .frame(width: 34, height: 34)

                Image(systemName: type == .receive ? "arrow.down.left" : "arrow.up.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(amountColor)
            }
            .padding(.top, 2)

            VStack(alignment: .leading, spacing: 8) {
                Text(primaryTitle)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 6) {
                    if let sourceBadge {
                        BalanceMetaPill(text: sourceBadge)
                    }
                    if let scopeBadge {
                        BalanceMetaPill(text: scopeBadge)
                    }
                }

                if let metaText {
                    Text(metaText)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                }

                if let paymentProgressText {
                    Text(paymentProgressText)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }

            VStack(alignment: .trailing, spacing: 6) {
                Text(MoneyCodec.currencyString(fromMinorUnits: amountMinor))
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(amountColor)
                    .multilineTextAlignment(.trailing)

                if let totalAmount = item.totalAmount, totalAmount > 0 {
                    Text("Total \(MoneyCodec.currencyString(fromMinorUnits: totalAmount))")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(14)
        .background(AppColors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func nonEmpty(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

private struct BalanceMetaPill: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(AppColors.surfaceHighlight)
            .clipShape(Capsule())
    }
}
