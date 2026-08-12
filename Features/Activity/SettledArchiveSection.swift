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
/// (backend §9.2/§14).
///
/// This section used to gate on `settled_at`'s PRESENCE — a pre-deploy guard
/// against a server that ignored `state` and answered with the same OPEN rows,
/// which would have filed live money as settled. The parameter is served now,
/// and the gate has to go, because it discards exactly the rows the archive was
/// extended to show: §0.0.6 closes a FORGIVEN obligation with `settled_at` still
/// null, since no money moved, and §0.0.20 puts forgiven and voided obligations
/// in this archive too — it answers "is this over?", not "how did it end?". So
/// every row `state=settled` returns is rendered, and `settled_at` is a date to
/// print when there is one rather than a membership test.
///
/// Settled notebook entries (§4) merge in client-side, chip-marked, exactly as
/// they do on the open surfaces.
@MainActor
final class SettledArchiveModel: ObservableObject {
    @Published private(set) var items: [MeBalanceItem] = []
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
                adopt(
                    rows: response.data.items,
                    serverHasMore: response.data.hasMore,
                    direction: direction,
                    replacing: true
                )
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
                adopt(
                    rows: response.data.items,
                    serverHasMore: response.data.hasMore,
                    direction: direction,
                    replacing: false
                )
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

    private func adopt(
        rows: [MeBalanceItem],
        serverHasMore: Bool?,
        direction: BalanceType,
        replacing: Bool
    ) {
        var directionRows = replacing ? [] : (rowsByDirection[direction] ?? [])
        let known = Set(directionRows.map(\.id))
        let fresh = rows.filter { !known.contains($0.id) }
        directionRows.append(contentsOf: fresh)
        rowsByDirection[direction] = directionRows
        if let serverHasMore {
            // §0.0.20's `has_more`. It is the only answer that is right at the
            // boundary — a page landing exactly ON the cap is indistinguishable
            // from a truncated one by row count — but a server that repeats the
            // same page still has to stop the walk, so the no-fresh-rows guard
            // survives underneath it.
            hasMoreByDirection[direction] = serverHasMore && (replacing || !fresh.isEmpty)
        } else {
            // A page at the cap suggests more; a server that ignores `before_id`
            // repeats the same page — zero fresh rows — and the walk must end.
            hasMoreByDirection[direction] = rows.count >= pageSize && (replacing || !fresh.isEmpty)
        }
        hasMore = hasMoreByDirection.values.contains(true)

        // Every row the server filed under `state=settled` is shown. There is no
        // `settled_at` filter here by design: a forgiven obligation closes with
        // that field null (§0.0.6) and still belongs in this archive (§0.0.20), so
        // filtering on it would drop precisely the rows this section was extended
        // to list.
        let merged = (rowsByDirection[.receive] ?? []) + (rowsByDirection[.pay] ?? [])
        items = merged.sorted { lhs, rhs in
            let lhsDate = Self.archiveSortDate(for: lhs)
            let rhsDate = Self.archiveSortDate(for: rhs)
            if lhsDate != rhsDate { return lhsDate > rhsDate }
            // Deterministic tail so equal (or equally undated) rows do not reorder
            // between refreshes; the server itself orders each direction on this id.
            return (lhs.obligationId ?? 0) > (rhs.obligationId ?? 0)
        }
    }

    /// When this row stopped being live. `settled_at` where money moved, and the
    /// row's own `created_at` otherwise — guaranteed present on every balance item
    /// since §0.0.15, and the reason forgiven rows no longer collapse to the end
    /// of the list as one undated clump.
    private static func archiveSortDate(for item: MeBalanceItem) -> Date {
        DateParser.parse(item.settledAt)
            ?? DateParser.parse(item.createdAt)
            ?? .distantPast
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
                // Empty now means empty. The "not available yet" variant is gone
                // with the `settled_at` gate that produced it: the server serves
                // `state=settled`, so nothing arrives that this section has to
                // refuse to show.
                AppEmptyState(
                    systemImage: "archivebox",
                    title: "settled_archive_empty_title".localized,
                    subtitle: "settled_archive_empty_subtitle".localized
                )
                .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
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

    /// Nil on a forgiven or voided row, and that is the honest answer: §0.0.6
    /// leaves `settled_at` null when no money moved, so there is no settlement
    /// date to print. The row keeps its title and figure and simply says nothing
    /// about a date rather than borrowing one from another field.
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
