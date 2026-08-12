import SwiftUI

/// `sheet(item:)` needs identity; the request triple IS the identity.
extension AgreementRequest: Identifiable {
    var id: String {
        "\(sourceType.rawValue)-\(sourceId)-\(participantUserId ?? 0)"
    }
}

/// §11.2's "Yopilganlar": what has been finished, filed where it stops
/// crowding the open ledger.
///
/// Backed by `GET /me/balances?state=settled` with `before_id` keyset paging
/// (backend §9.2/§14). The honesty gate is `settled_at`'s PRESENCE: a server
/// that predates the parameter ignores it and returns the same OPEN rows, and
/// filing live money as settled would be the worst kind of lie — so rows
/// without the marker are dropped, and when any were dropped the section says
/// the archive needs a server update instead of claiming emptiness.
///
/// Settled notebook entries (§4) merge in client-side, chip-marked, exactly as
/// they do on the open surfaces.
@MainActor
final class SettledArchiveModel: ObservableObject {
    @Published private(set) var items: [MeBalanceItem] = []
    @Published private(set) var droppedUnmarkedRows = false
    @Published private(set) var isLoading = false
    @Published private(set) var hasMore = false
    @Published private(set) var hasLoaded = false
    @Published var errorMessage: String?

    private let apiClient: APIClient
    private let pageSize = 50

    init(apiClient: APIClient = .shared) {
        self.apiClient = apiClient
    }

    func loadInitial(force: Bool = false) async {
        guard !isLoading, force || !hasLoaded else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let response: APIResponse<MeBalancesData> = try await apiClient.request(
                .meBalances(type: .receive, limit: pageSize, state: "settled")
            )
            let payResponse: APIResponse<MeBalancesData> = try await apiClient.request(
                .meBalances(type: .pay, limit: pageSize, state: "settled")
            )
            adopt(rows: response.data.items + payResponse.data.items, replacing: true)
            hasLoaded = true
        } catch {
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
        }
    }

    func loadMore() async {
        guard !isLoading, hasMore, let oldest = items.compactMap(\.obligationId).min() else {
            return
        }
        isLoading = true
        defer { isLoading = false }
        do {
            let response: APIResponse<MeBalancesData> = try await apiClient.request(
                .meBalances(type: .receive, limit: pageSize, state: "settled", beforeId: oldest)
            )
            let payResponse: APIResponse<MeBalancesData> = try await apiClient.request(
                .meBalances(type: .pay, limit: pageSize, state: "settled", beforeId: oldest)
            )
            adopt(rows: response.data.items + payResponse.data.items, replacing: false)
        } catch {
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
        }
    }

    private func adopt(rows: [MeBalanceItem], replacing: Bool) {
        // The honesty gate. Only rows the server itself filed as settled enter
        // the archive.
        let marked = rows.filter { $0.settledAt != nil }
        droppedUnmarkedRows = marked.count < rows.count

        var next = replacing ? [] : items
        let known = Set(next.map(\.id))
        next.append(contentsOf: marked.filter { !known.contains($0.id) })
        next.sort { ($0.settledAt ?? "") > ($1.settledAt ?? "") }
        items = next
        // A page at the cap suggests more; the marker discipline makes an
        // over-ask harmless (unmarked rows drop).
        hasMore = rows.count >= pageSize
    }
}

struct SettledArchiveSection: View {
    @ObservedObject var model: SettledArchiveModel
    @ObservedObject var ledgerStore: LedgerStore
    let onOpenLedgerEntry: (PersonalLedgerEntry) -> Void
    @Environment(\.colorScheme) private var colorScheme

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    /// One merged, newest-first archive: server-settled obligations and
    /// client-notebook settlements, the latter chip-marked.
    private var mergedIsEmpty: Bool {
        model.items.isEmpty && ledgerStore.settledEntries.isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            if model.isLoading && mergedIsEmpty {
                HStack(spacing: AppSpacing.small) {
                    ProgressView()
                    Text("loading".localized)
                        .font(.subheadline)
                        .foregroundStyle(palette.textSecondary)
                }
                .frame(maxWidth: .infinity, minHeight: 96)
            } else if let error = model.errorMessage, mergedIsEmpty {
                AppErrorBanner(
                    message: error,
                    onRetry: { Task { await model.loadInitial(force: true) } }
                )
            } else if mergedIsEmpty {
                if model.droppedUnmarkedRows {
                    // The server answered but without the settled_at contract:
                    // the archive is not available yet, and saying "empty"
                    // would be untrue.
                    AppEmptyState(
                        systemImage: "archivebox",
                        title: "settled_archive_unavailable_title".localized,
                        subtitle: "settled_archive_unavailable_subtitle".localized
                    )
                    .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
                } else {
                    AppEmptyState(
                        systemImage: "archivebox",
                        title: "settled_archive_empty_title".localized,
                        subtitle: "settled_archive_empty_subtitle".localized
                    )
                    .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
                }
            } else {
                ForEach(model.items, id: \.id) { item in
                    SettledArchiveRow(item: item)
                }

                ForEach(ledgerStore.settledEntries) { entry in
                    LedgerEntryRowCard(entry: entry) {
                        onOpenLedgerEntry(entry)
                    }
                }

                if model.hasMore {
                    Button {
                        Task { await model.loadMore() }
                    } label: {
                        Text("settled_archive_load_more".localized)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppColors.primary)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(model.isLoading)
                }
            }
        }
        .task {
            await model.loadInitial()
        }
    }
}

/// One archived obligation: what, with whom, how much, and when it settled.
/// Links to the keepable agreement where one can exist (`/agreements` is the
/// read path — never the debt payload).
private struct SettledArchiveRow: View {
    let item: MeBalanceItem
    @State private var agreementRequest: AgreementRequest?
    @Environment(\.colorScheme) private var colorScheme

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    private var title: String {
        item.sourceTitle ?? item.title ?? "obligation_type_generic".localized
    }

    private var settledLabel: String? {
        guard let date = DateParser.parse(item.settledAt) else { return nil }
        return String(format: "settled_archive_on".localized, AppDateFormat.date(date))
    }

    /// The agreement exists for debts and expense shares; other source types
    /// have nothing to download.
    private var linkableRequest: AgreementRequest? {
        guard let sourceId = item.sourceId else { return nil }
        switch item.quickPayResolvedSourceType {
        case .debt:
            return AgreementRequest(sourceType: .debt, sourceId: sourceId)
        case .expense:
            return AgreementRequest(sourceType: .expense, sourceId: sourceId)
        default:
            return nil
        }
    }

    var body: some View {
        Button {
            guard let linkableRequest else { return }
            agreementRequest = linkableRequest
        } label: {
            VStack(alignment: .leading, spacing: AppSpacing.small) {
                HStack(alignment: .firstTextBaseline) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Spacer()
                    Text(MoneyCodec.currencyString(
                        fromMinorUnits: item.totalAmount ?? item.amount ?? 0,
                        code: item.displayCurrencyCode ?? "UZS"
                    ))
                    .font(.subheadline.weight(.bold))
                    .monospacedDigit()
                }

                HStack(spacing: AppSpacing.small) {
                    if let settledLabel {
                        Text(settledLabel)
                            .font(.caption)
                            .foregroundStyle(palette.textSecondary)
                    }
                    Spacer()
                    if linkableRequest != nil {
                        Label("settled_archive_agreement_link".localized, systemImage: "doc.text")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppColors.primary)
                    }
                }
            }
            .padding(AppSpacing.medium)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .appSurface(cornerRadius: AppRadius.medium, shadow: .none)
        .sheet(item: $agreementRequest) { request in
            AgreementView(request: request)
        }
        .accessibilityElement(children: .combine)
    }
}
