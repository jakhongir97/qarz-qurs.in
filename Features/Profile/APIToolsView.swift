import SwiftUI

@MainActor
final class APIToolsViewModel: ObservableObject {
    private let apiClient: APIClient
    private let isProductionServer: () -> Bool

    @Published var enums: AppEnumsResponse?
    @Published var isLoadingEnums = false
    @Published var isResettingDB = false
    @Published var infoMessage: String?
    @Published var errorMessage: String?

    init(
        apiClient: APIClient = .shared,
        isProductionServer: @escaping () -> Bool = { APIEndpoints.isProduction }
    ) {
        self.apiClient = apiClient
        self.isProductionServer = isProductionServer
    }

    func fetchEnums() async {
        isLoadingEnums = true
        infoMessage = nil
        errorMessage = nil

        // Enums endpoint calls are disabled in-app.
        enums = nil
        infoMessage = "Enums endpoint call is disabled."
        isLoadingEnums = false
    }

    func resetDatabase() async {
        isResettingDB = true
        infoMessage = nil
        errorMessage = nil

#if !DEBUG
        isResettingDB = false
        errorMessage = "DB reset is unavailable in release builds."
        return
#endif

        guard !isProductionServer() else {
            isResettingDB = false
            errorMessage = "DB reset is blocked on production servers."
            return
        }

        do {
            try await apiClient.requestVoid(.systemDBReset, method: "POST")
            infoMessage = "System DB reset endpoint executed."
            isResettingDB = false
        } catch {
            isResettingDB = false
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
        }
    }
}

struct APIToolsView: View {
    @StateObject private var viewModel = APIToolsViewModel()
    @State private var showDBResetConfirmation = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        ZStack {
            ChatBackground()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    APIToolsSectionCard(title: "section_enums_endpoint".localized) {
                        VStack(spacing: 10) {
                            Button {
                                Task { await viewModel.fetchEnums() }
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: "arrow.clockwise")
                                        .font(.system(size: 13, weight: .bold))
                                    Text("button_fetch_enums".localized)
                                        .font(.system(size: 14, weight: .semibold))
                                    Spacer()
                                    if viewModel.isLoadingEnums {
                                        ProgressView().tint(AppColors.background)
                                    }
                                }
                                .foregroundStyle(AppColors.background)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(AppColors.primary)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .disabled(viewModel.isLoadingEnums)
                            .buttonStyle(.plain)

                            if let enums = viewModel.enums {
                                EnumGroupCard(title: "label_shared".localized, values: enums.shared)
                                    .padding(12)
                                    .chatCardStyle(cornerRadius: 14)
                                EnumGroupCard(title: "label_debts".localized, values: enums.debts)
                                    .padding(12)
                                    .chatCardStyle(cornerRadius: 14)
                                EnumGroupCard(title: "label_expenses".localized, values: enums.expenses)
                                    .padding(12)
                                    .chatCardStyle(cornerRadius: 14)
                                EnumGroupCard(title: "label_groups".localized, values: enums.groups)
                                    .padding(12)
                                    .chatCardStyle(cornerRadius: 14)
                                EnumSingleValueCard(title: "label_scope_type".localized, value: enums.scopeType)
                                    .padding(12)
                                    .chatCardStyle(cornerRadius: 14)
                                EnumGroupCard(title: "label_expense_bundles".localized, values: enums.expenseBundles)
                                    .padding(12)
                                    .chatCardStyle(cornerRadius: 14)
                                EnumGroupCard(title: "label_payments".localized, values: enums.payments)
                                    .padding(12)
                                    .chatCardStyle(cornerRadius: 14)
                                EnumGroupCard(title: "label_users".localized, values: enums.users)
                                    .padding(12)
                                    .chatCardStyle(cornerRadius: 14)
                            }
                        }
                    }

                    APIToolsSectionCard(title: "section_app_enum_snapshot".localized) {
                        LazyVStack(spacing: 10) {
                            ForEach(AppEnumSnapshot.rows, id: \.key) { row in
                                EnumSnapshotRow(path: row.key, values: row.value)
                                    .padding(12)
                                    .chatCardStyle(cornerRadius: 14)
                            }
                        }
                    }

#if DEBUG
                    APIToolsSectionCard(title: "section_ui_state_catalog".localized) {
                        NavigationLink(destination: DebugUIStateCatalogView()) {
                            APIToolsNavigationRow(
                                icon: "rectangle.on.rectangle.square",
                                title: "title_ui_state_catalog".localized,
                                subtitle: "subtitle_ui_state_catalog".localized
                            )
                        }
                        .buttonStyle(.plain)
                    }
#endif

                    APIToolsSectionCard(title: "section_system_endpoint".localized) {
                        VStack(alignment: .leading, spacing: 10) {
                            Button(role: .destructive) {
                                showDBResetConfirmation = true
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: "trash.fill")
                                        .font(.system(size: 13, weight: .bold))
                                    Text("button_db_reset".localized)
                                        .font(.system(size: 14, weight: .semibold))
                                    Spacer()
                                    if viewModel.isResettingDB {
                                        ProgressView().tint(AppColors.background)
                                    }
                                }
                                .foregroundStyle(AppColors.background)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(AppColors.primary)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(.plain)
                            .disabled(viewModel.isResettingDB)

                            Text("subtitle_test_dev_only".localized)
                                .font(.footnote)
                                .foregroundStyle(palette.textSecondary)
                        }
                    }

                    if let infoMessage = viewModel.infoMessage {
                        APIToolsSectionCard(title: "section_status".localized) {
                            HStack(spacing: 10) {
                                Image(systemName: "info.circle.fill")
                                    .foregroundStyle(AppColors.primary)
                                Text(infoMessage)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    if let errorMessage = viewModel.errorMessage {
                        APIToolsSectionCard(title: "error".localized) {
                            HStack(spacing: 10) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(AppColors.error)
                                Text(errorMessage)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(AppColors.error)
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("title_api_tools".localized)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(colorScheme, for: .navigationBar)
        .alert("alert_reset_database".localized, isPresented: $showDBResetConfirmation) {
            Button("button_cancel".localized, role: .cancel) {}
            Button("button_reset".localized, role: .destructive) {
                Task { await viewModel.resetDatabase() }
            }
        } message: {
            Text("alert_db_reset_message".localized)
        }
    }
}

struct APIToolsSectionCard<Content: View>: View {
    let title: String
    let content: Content

    init(title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title.uppercased())
                .font(.system(size: 11, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)

            VStack(alignment: .leading, spacing: 10) {
                content
            }
            .padding(16)
            .chatCardStyle(cornerRadius: 20)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct APIToolsNavigationRow: View {
    let icon: String
    let title: String
    let subtitle: String
    var caption: String? = nil
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(palette.surfaceAlt)
                    .frame(width: 40, height: 40)
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.primary)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.primary)

                Text(subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
                    .multilineTextAlignment(.leading)

                if let caption, !caption.isEmpty {
                    Text(caption)
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(palette.textSecondary)
                }
            }

            Spacer(minLength: 8)

            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(palette.textSecondary)
        }
        .padding(12)
        .background(palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(palette.border, lineWidth: 1)
        )
    }
}

private enum AppEnumSnapshot {
    static let rows: [(key: String, value: [String])] = [
        ("shared.obligations.status", ["OPEN=1", "SETTLED=2", "CLOSED=3"]),
        ("shared.obligations.source_type", ["DEBT=1", "EXPENSE=2", "EXPENSE_BUNDLE=3"]),
        ("shared.split_type", ["EQUAL=1", "CUSTOM=2"]),
        ("debts.mode", ["COLLECT_ONLY=1", "REPAY_EXACT=2"]),
        ("debts.status", ["DRAFT=1", "ACTIVE=2", "SETTLED=3", "CANCELLED=4"]),
        ("debts.participant_status", ["PENDING=1", "FULFILLED=2", "ACCEPTED=3 (legacy)", "REJECTED=4 (legacy)"]),
        ("expenses.status", ["DRAFT=1", "ACTIVE|FINALIZED=2", "SETTLED=3", "CLOSED=4"]),
        ("groups.status", ["ACTIVE=1", "ARCHIVED=2"]),
        ("groups.member_status", ["INVITED=1", "ACTIVE=2", "LEFT=3", "REMOVED=4"]),
        ("groups.member_role", ["OWNER=1", "ADMIN=2", "MEMBER=3"]),
        ("scope_type", ["GROUP=1", "PAIR=2"]),
        ("expense_bundles.status", ["DRAFT=1", "ACTIVE|FINALIZED=2", "SETTLED=3"]),
        ("users.status", ["ACTIVE=1", "BLOCKED=2", "SUSPENDED=3", "DELETED=4"]),
        ("payments.mode", ["ALL=all", "TARGET=target"])
    ]
}

private struct EnumGroupCard: View {
    let title: String
    let values: [String: APIEnumValue]?

    private var sortedEntries: [(String, String)] {
        (values ?? [:])
            .map { ($0.key, $0.value.displayText) }
            .sorted { $0.0 < $1.0 }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)

            if sortedEntries.isEmpty {
                Text("label_no_values".localized)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
            } else {
                ForEach(sortedEntries, id: \.0) { entry in
                    HStack {
                        Text(entry.0)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(entry.1)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.primary)
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }
}

private struct EnumSingleValueCard: View {
    let title: String
    let value: APIEnumValue?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)

            Text(value?.displayText ?? "no_values".localized)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
}

private struct EnumSnapshotRow: View {
    let path: String
    let values: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(path)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.primary)

            Text(values.joined(separator: ", "))
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}
