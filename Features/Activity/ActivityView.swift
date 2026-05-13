import SwiftUI

struct ActivityView: View {
    @StateObject private var viewModel: ActivityViewModel
    @State private var selectedFilter: ActivityFilter = .all
    @State private var quickPayRequest: ActivityQuickPayRequest?
    @State private var isExporting = false
    @State private var exportItem: ActivityExportShareItem?
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(AppPreferenceKey.appTheme) private var appThemeRaw = AppPreferenceDefaults.appTheme
    private let shouldAutoFetch: Bool

    private var summaryCounts: ActivitySummaryCounts {
        ActivitySummaryCounts.make(from: viewModel.obligations)
    }

    private var filteredSections: [ActivityViewModel.ActivitySection] {
        if selectedFilter == .all {
            return viewModel.sections
        }

        return viewModel.sections.compactMap { section in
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

    @MainActor
    init(
        viewModel: ActivityViewModel? = nil,
        shouldAutoFetch: Bool = true,
        debugSeed: ActivityViewDebugSeed? = nil
    ) {
        _viewModel = StateObject(wrappedValue: viewModel ?? ActivityViewModel())
        _quickPayRequest = State(initialValue: debugSeed?.quickPay.map(ActivityQuickPayRequest.init(seed:)))
        _isExporting = State(initialValue: debugSeed?.isExporting ?? false)
        _exportItem = State(initialValue: debugSeed?.exportFileURL.map(ActivityExportShareItem.init(fileURL:)))
        self.shouldAutoFetch = shouldAutoFetch
    }

    var body: some View {
        ZStack {
            ChatBackground()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    ActivityHeaderSection(
                        selectedFilter: $selectedFilter,
                        summaryCounts: summaryCounts,
                        errorMessage: viewModel.errorMessage,
                        exportErrorMessage: viewModel.exportErrorMessage
                    )

                    ActivityContentSection(
                        isLoading: viewModel.isLoading,
                        filteredSections: filteredSections,
                        isLoadingMore: viewModel.isLoadingMore,
                        itemForObligation: { obligation in
                            viewModel.item(for: obligation.id)
                        },
                        makePayRequest: { obligation in
                            makePayRequest(for: obligation)
                        },
                        onSelectPayRequest: { request in
                            presentPayRequest(request)
                        },
                        onItemVisible: { itemID in
                            handleVisibleItem(itemID)
                        }
                    )
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("activity_title".localized)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(colorScheme, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                ActivityExportToolbarButton(
                    isExporting: isExporting,
                    onExportCSV: {
                        Task { await exportActivity(.csv) }
                    },
                    onExportPDF: {
                        Task { await exportActivity(.pdf) }
                    }
                )
            }
        }
        .task {
            await fetchIfNeeded()
        }
        .refreshable {
            await refreshActivities()
        }
        .sheet(item: $quickPayRequest, onDismiss: refreshAfterQuickPay) { request in
            quickPaySheet(for: request)
        }
        .sheet(item: $exportItem) { item in
            ActivityShareSheet(items: [item.fileURL])
        }
    }

    private func fetchIfNeeded() async {
        guard shouldAutoFetch else { return }
        guard viewModel.obligations.isEmpty else { return }
        await viewModel.fetchObligations(forceRefresh: false)
    }

    private func refreshActivities() async {
        await viewModel.fetchObligations(forceRefresh: true)
    }

    private func refreshAfterQuickPay() {
        Task {
            await refreshActivities()
        }
    }

    @ViewBuilder
    private func quickPaySheet(for request: ActivityQuickPayRequest) -> some View {
        PayFlowView(
            scope: request.scope,
            allowTargetSelection: false,
            defaultAmount: request.defaultAmount,
            defaultMode: .target,
            fixedTarget: request.target,
            defaultPayCurrencyCode: request.defaultPayCurrencyCode,
            defaultSourceCurrencyCode: request.defaultSourceCurrencyCode,
            debugSeed: request.payFlowDebugSeed
        )
    }

    private func makePayRequest(for obligation: Obligation) -> ActivityQuickPayRequest? {
        ActivityQuickPaySupport.makeRequest(
            obligation: obligation,
            item: viewModel.item(for: obligation.id)
        )
    }

    private func presentPayRequest(_ request: ActivityQuickPayRequest) {
        quickPayRequest = request
    }

    private func handleVisibleItem(_ itemID: Int) {
        guard itemID == lastVisibleItemID else { return }
        Task {
            await viewModel.loadMoreIfNeeded(
                currentItemID: itemID,
                lastVisibleItemID: itemID
            )
        }
    }

    private func exportActivity(_ format: ActivityExportFormat) async {
        guard !isExporting else { return }
        isExporting = true
        defer { isExporting = false }

        if let exportedURL = await viewModel.exportActivity(format: format) {
            exportItem = ActivityExportShareItem(fileURL: exportedURL)
        }
    }
}
