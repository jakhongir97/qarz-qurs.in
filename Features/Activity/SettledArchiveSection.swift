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
/// the list is not available yet instead of claiming emptiness. It says that in
/// the reader's terms: what a deploy carries is our problem, not theirs, and a
/// user who is told the backend is out of date has been handed a fact they can
/// do nothing with.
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
    /// The typed error behind `errorMessage`, kept so the banner can obey
    /// contract §1 instead of drawing a Retry on everything. A 403 resolves to
    /// `.notAllowed`, whose whole point is that trying again cannot help — and
    /// on this screen a live Retry did worse than fail: each tap re-fired the
    /// gated read, and with it the MyID sheet.
    @Published private(set) var errorPayload: APIErrorPayload?

    private let apiClient: APIClient
    private let pageSize = 50
    // The two directions are two INDEPENDENT keyset sequences over o.id
    // (backend §14: the cursor lives inside a type-filtered query). One merged
    // cursor fed to both would jump the direction with higher ids straight
    // past its unread rows — silently, in the tab whose whole job is being
    // the complete record. So each direction keeps its own rows, its own
    // cursor, and its own has-more.
    private var rowsByDirection: [BalanceType: [MeBalanceItem]] = [:]
    private var hasMoreByDirection: [BalanceType: Bool] = [:]

    init(apiClient: APIClient = .shared) {
        self.apiClient = apiClient
    }

    func loadInitial(force: Bool = false) async {
        guard !isLoading, force || !hasLoaded else { return }
        isLoading = true
        errorMessage = nil
        errorPayload = nil
        defer { isLoading = false }

        do {
            for direction in [BalanceType.receive, .pay] {
                let response: APIResponse<MeBalancesData> = try await apiClient.request(
                    .meBalances(type: direction, limit: pageSize, state: "settled")
                )
                adopt(rows: response.data.items, direction: direction, replacing: true)
            }
            hasLoaded = true
        } catch {
            adopt(failure: error)
        }
    }

    func loadMore() async {
        guard !isLoading, hasMore else { return }
        isLoading = true
        // Cleared with the page it describes: a failure here used to leave its
        // banner sitting over live rows until the next initial load, long after
        // the retry that fixed it.
        errorMessage = nil
        errorPayload = nil
        defer { isLoading = false }
        do {
            for direction in [BalanceType.receive, .pay] {
                guard hasMoreByDirection[direction] == true,
                      let cursor = rowsByDirection[direction]?.compactMap(\.obligationId).min()
                else { continue }
                let response: APIResponse<MeBalancesData> = try await apiClient.request(
                    .meBalances(type: direction, limit: pageSize, state: "settled", beforeId: cursor)
                )
                adopt(rows: response.data.items, direction: direction, replacing: false)
            }
        } catch {
            adopt(failure: error)
        }
    }

    /// One place where a failure becomes what the reader sees — and where the
    /// identity 403 is dropped rather than printed, exactly as the open half
    /// does (`ActivityViewModel.messageUnlessIdentityGate`). That code is a
    /// gate, not an error: the read-tier banner at the top of this tab already
    /// states it calmly, and printing it again in red beside a Retry offered a
    /// phone-only reader a button whose only effect was to raise the MyID sheet.
    private func adopt(failure error: Error) {
        errorMessage = ActivityViewModel.messageUnlessIdentityGate(for: error)
        errorPayload = APIErrorPayload.from(error)
    }

    private func adopt(rows: [MeBalanceItem], direction: BalanceType, replacing: Bool) {
        var directionRows = replacing ? [] : (rowsByDirection[direction] ?? [])
        let known = Set(directionRows.map(\.id))
        let fresh = rows.filter { !known.contains($0.id) }
        directionRows.append(contentsOf: fresh)
        rowsByDirection[direction] = directionRows
        // A page at the cap suggests more; a server that ignores `before_id`
        // repeats the same page — zero fresh rows — and the walk must end.
        hasMoreByDirection[direction] = rows.count >= pageSize && (replacing || !fresh.isEmpty)
        hasMore = hasMoreByDirection.values.contains(true)

        // The honesty gate. Only rows the server itself filed as settled enter
        // the archive.
        let merged = (rowsByDirection[.receive] ?? []) + (rowsByDirection[.pay] ?? [])
        let marked = merged.filter { $0.settledAt != nil }
        droppedUnmarkedRows = marked.count < merged.count
        items = marked.sorted { ($0.settledAt ?? "") > ($1.settledAt ?? "") }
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
                    onRetry: { Task { await model.loadInitial(force: true) } },
                    serverError: model.errorPayload
                )
            } else if mergedIsEmpty {
                if model.droppedUnmarkedRows {
                    // The server answered but without the settled_at contract:
                    // the archive is not available yet, and saying "empty"
                    // would be untrue. The copy stays on the reader's side of
                    // that — their closed debts are safe, we simply cannot list
                    // them here — and never names a release.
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
                // A failed or partial server fetch must not let notebook-only
                // content pose as the complete archive.
                if let error = model.errorMessage {
                    AppErrorBanner(
                        message: error,
                        onRetry: { Task { await model.loadInitial(force: true) } },
                        serverError: model.errorPayload
                    )
                }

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
