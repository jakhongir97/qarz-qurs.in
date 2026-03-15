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

private struct APIToolsSectionCard<Content: View>: View {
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

private struct APIToolsNavigationRow: View {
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

#if DEBUG
enum DebugUIStateRoute: String, CaseIterable, Identifiable {
    case catalog = "catalog"
    case authPhone = "auth-phone"
    case authPhoneEmpty = "auth-phone-empty"
    case authPhoneError = "auth-phone-error"
    case authPhoneLoading = "auth-phone-loading"
    case authOTP = "auth-otp"
    case authOTPEmpty = "auth-otp-empty"
    case authOTPError = "auth-otp-error"
    case authOTPLoading = "auth-otp-loading"
    case authProfileSetup = "auth-profile-setup"
    case authProfileSetupEmpty = "auth-profile-setup-empty"
    case authProfileSetupError = "auth-profile-setup-error"
    case authProfileSetupLoading = "auth-profile-setup-loading"
    case authProfileSetupKeyboard = "auth-profile-setup-keyboard"
    case authContactsSync = "auth-contacts-sync"
    case authContactsSyncEmpty = "auth-contacts-sync-empty"
    case authContactsSyncError = "auth-contacts-sync-error"
    case authContactsSyncLoading = "auth-contacts-sync-loading"
    case authContactsSyncPending = "auth-contacts-sync-pending"
    case authContactsSyncSuccess = "auth-contacts-sync-success"
    case activityDefault = "activity-default"
    case payReview = "pay-review"
    case payError = "pay-error"
    case payExternalPending = "pay-external-pending"
    case paySuccess = "pay-success"
    case payFailure = "pay-failure"
    case activityLoading = "activity-loading"
    case activityEmpty = "activity-empty"
    case activityError = "activity-error"
    case activityFailure = "activity-failure"
    case activityKeyboard = "activity-keyboard"
    case activityModal = "activity-modal"
    case activityPending = "activity-pending"
    case activitySuccess = "activity-success"
    case expenseDefault = "expense-default"
    case expenseKeyboard = "expense-keyboard"
    case expenseError = "expense-error"
    case expenseDiscard = "expense-discard"
    case debtDefault = "debt-default"
    case debtKeyboard = "debt-keyboard"
    case debtError = "debt-error"
    case debtDiscard = "debt-discard"
    case createGroupDefault = "create-group-default"
    case createGroupKeyboard = "create-group-keyboard"
    case createGroupError = "create-group-error"
    case createGroupPending = "create-group-pending"
    case createGroupDiscard = "create-group-discard"
    case createBundleDefault = "create-bundle-default"
    case createBundleKeyboard = "create-bundle-keyboard"
    case createBundleError = "create-bundle-error"
    case createBundlePending = "create-bundle-pending"
    case createBundleDiscard = "create-bundle-discard"
    case bundleAddItemsDefault = "bundle-add-items-default"
    case bundleAddItemsEmpty = "bundle-add-items-empty"
    case bundleAddItemsError = "bundle-add-items-error"
    case bundleAddItemsLoading = "bundle-add-items-loading"
    case bundleAddItemsPending = "bundle-add-items-pending"
    case bundleDetailDefault = "bundle-detail-default"
    case bundleDetailEmpty = "bundle-detail-empty"
    case bundleDetailError = "bundle-detail-error"
    case bundleDetailLoading = "bundle-detail-loading"
    case bundleDetailModal = "bundle-detail-modal"
    case bundleDetailPending = "bundle-detail-pending"
    case contactsDefault = "contacts-default"
    case contactsEmpty = "contacts-empty"
    case contactsError = "contacts-error"
    case contactsFailure = "contacts-failure"
    case contactsKeyboard = "contacts-keyboard"
    case contactsLoading = "contacts-loading"
    case contactsModal = "contacts-modal"
    case contactsPending = "contacts-pending"
    case contactsSuccess = "contacts-success"
    case homeDefault = "home-default"
    case homeEmpty = "home-empty"
    case homeError = "home-error"
    case homeLoading = "home-loading"
    case homeModal = "home-modal"
    case homePending = "home-pending"
    case chatsDefault = "chats-default"
    case chatsEmpty = "chats-empty"
    case chatsError = "chats-error"
    case chatsLoading = "chats-loading"
    case groupDetailDefault = "group-detail-default"
    case groupDetailEmpty = "group-detail-empty"
    case groupDetailError = "group-detail-error"
    case groupDetailLoading = "group-detail-loading"
    case groupDetailPending = "group-detail-pending"
    case chatThread = "chat-thread"
    case chatKeyboard = "chat-keyboard"
    case chatModal = "chat-modal"
    case chatLoading = "chat-loading"
    case chatEmptyThread = "chat-empty-thread"
    case groupChatThread = "group-chat-thread"
    case groupChatLoading = "group-chat-loading"
    case groupChatEmptyThread = "group-chat-empty-thread"
    case groupChatKeyboard = "group-chat-keyboard"
    case groupChatModal = "group-chat-modal"

    static var showcaseRoutes: [DebugUIStateRoute] {
        [
            .authPhone,
            .authPhoneEmpty,
            .authPhoneError,
            .authPhoneLoading,
            .authOTP,
            .authOTPEmpty,
            .authOTPError,
            .authOTPLoading,
            .authProfileSetup,
            .authProfileSetupEmpty,
            .authProfileSetupError,
            .authProfileSetupLoading,
            .authProfileSetupKeyboard,
            .authContactsSync,
            .authContactsSyncEmpty,
            .authContactsSyncError,
            .authContactsSyncLoading,
            .authContactsSyncPending,
            .authContactsSyncSuccess,
            .activityDefault,
            .payReview,
            .payError,
            .payExternalPending,
            .paySuccess,
            .payFailure,
            .activityLoading,
            .activityEmpty,
            .activityError,
            .activityFailure,
            .activityKeyboard,
            .activityModal,
            .activityPending,
            .activitySuccess,
            .expenseDefault,
            .expenseKeyboard,
            .expenseError,
            .expenseDiscard,
            .debtDefault,
            .debtKeyboard,
            .debtError,
            .debtDiscard,
            .createGroupDefault,
            .createGroupKeyboard,
            .createGroupError,
            .createGroupPending,
            .createGroupDiscard,
            .createBundleDefault,
            .createBundleKeyboard,
            .createBundleError,
            .createBundlePending,
            .createBundleDiscard,
            .bundleAddItemsDefault,
            .bundleAddItemsEmpty,
            .bundleAddItemsError,
            .bundleAddItemsLoading,
            .bundleAddItemsPending,
            .bundleDetailDefault,
            .bundleDetailEmpty,
            .bundleDetailError,
            .bundleDetailLoading,
            .bundleDetailModal,
            .bundleDetailPending,
            .contactsDefault,
            .contactsEmpty,
            .contactsError,
            .contactsFailure,
            .contactsKeyboard,
            .contactsLoading,
            .contactsModal,
            .contactsPending,
            .contactsSuccess,
            .homeDefault,
            .homeEmpty,
            .homeError,
            .homeLoading,
            .homeModal,
            .homePending,
            .chatsDefault,
            .chatsEmpty,
            .chatsError,
            .chatsLoading,
            .groupDetailDefault,
            .groupDetailEmpty,
            .groupDetailError,
            .groupDetailLoading,
            .groupDetailPending,
            .chatThread,
            .chatKeyboard,
            .chatModal,
            .chatLoading,
            .chatEmptyThread,
            .groupChatThread,
            .groupChatLoading,
            .groupChatEmptyThread,
            .groupChatKeyboard,
            .groupChatModal
        ]
    }

    var id: String { rawValue }

    var title: String {
        switch self {
        case .catalog:
            return "title_ui_state_catalog".localized
        case .authPhone:
            return "ui_state_auth_phone_title".localized
        case .authPhoneEmpty:
            return "ui_state_auth_phone_empty_title".localized
        case .authPhoneError:
            return "ui_state_auth_phone_error_title".localized
        case .authPhoneLoading:
            return "ui_state_auth_phone_loading_title".localized
        case .authOTP:
            return "ui_state_auth_otp_title".localized
        case .authOTPEmpty:
            return "ui_state_auth_otp_empty_title".localized
        case .authOTPError:
            return "ui_state_auth_otp_error_title".localized
        case .authOTPLoading:
            return "ui_state_auth_otp_loading_title".localized
        case .authProfileSetup:
            return "ui_state_auth_profile_setup_title".localized
        case .authProfileSetupEmpty:
            return "ui_state_auth_profile_setup_empty_title".localized
        case .authProfileSetupError:
            return "ui_state_auth_profile_setup_error_title".localized
        case .authProfileSetupLoading:
            return "ui_state_auth_profile_setup_loading_title".localized
        case .authProfileSetupKeyboard:
            return "ui_state_auth_profile_setup_keyboard_title".localized
        case .authContactsSync:
            return "ui_state_auth_contacts_sync_title".localized
        case .authContactsSyncEmpty:
            return "ui_state_auth_contacts_sync_empty_title".localized
        case .authContactsSyncError:
            return "ui_state_auth_contacts_sync_error_title".localized
        case .authContactsSyncLoading:
            return "ui_state_auth_contacts_sync_loading_title".localized
        case .authContactsSyncPending:
            return "ui_state_auth_contacts_sync_pending_title".localized
        case .authContactsSyncSuccess:
            return "ui_state_auth_contacts_sync_success_title".localized
        case .activityDefault:
            return "ui_state_activity_default_title".localized
        case .payReview:
            return "ui_state_pay_review_title".localized
        case .payError:
            return "ui_state_pay_error_title".localized
        case .payExternalPending:
            return "ui_state_pay_external_pending_title".localized
        case .paySuccess:
            return "ui_state_pay_success_title".localized
        case .payFailure:
            return "ui_state_pay_failure_title".localized
        case .activityLoading:
            return "ui_state_activity_loading_title".localized
        case .activityEmpty:
            return "ui_state_activity_empty_title".localized
        case .activityError:
            return "ui_state_activity_error_title".localized
        case .activityFailure:
            return "ui_state_activity_failure_title".localized
        case .activityKeyboard:
            return "ui_state_activity_keyboard_title".localized
        case .activityModal:
            return "ui_state_activity_modal_title".localized
        case .activityPending:
            return "ui_state_activity_pending_title".localized
        case .activitySuccess:
            return "ui_state_activity_success_title".localized
        case .expenseDefault:
            return "ui_state_expense_default_title".localized
        case .expenseKeyboard:
            return "ui_state_expense_keyboard_title".localized
        case .expenseError:
            return "ui_state_expense_error_title".localized
        case .expenseDiscard:
            return "ui_state_expense_discard_title".localized
        case .debtDefault:
            return "ui_state_debt_default_title".localized
        case .debtKeyboard:
            return "ui_state_debt_keyboard_title".localized
        case .debtError:
            return "ui_state_debt_error_title".localized
        case .debtDiscard:
            return "ui_state_debt_discard_title".localized
        case .createGroupDefault:
            return "ui_state_create_group_default_title".localized
        case .createGroupKeyboard:
            return "ui_state_create_group_keyboard_title".localized
        case .createGroupError:
            return "ui_state_create_group_error_title".localized
        case .createGroupPending:
            return "ui_state_create_group_pending_title".localized
        case .createGroupDiscard:
            return "ui_state_create_group_discard_title".localized
        case .createBundleDefault:
            return "ui_state_create_bundle_default_title".localized
        case .createBundleKeyboard:
            return "ui_state_create_bundle_keyboard_title".localized
        case .createBundleError:
            return "ui_state_create_bundle_error_title".localized
        case .createBundlePending:
            return "ui_state_create_bundle_pending_title".localized
        case .createBundleDiscard:
            return "ui_state_create_bundle_discard_title".localized
        case .bundleAddItemsDefault:
            return "ui_state_bundle_add_items_default_title".localized
        case .bundleAddItemsEmpty:
            return "ui_state_bundle_add_items_empty_title".localized
        case .bundleAddItemsError:
            return "ui_state_bundle_add_items_error_title".localized
        case .bundleAddItemsLoading:
            return "ui_state_bundle_add_items_loading_title".localized
        case .bundleAddItemsPending:
            return "ui_state_bundle_add_items_pending_title".localized
        case .bundleDetailDefault:
            return "ui_state_bundle_detail_default_title".localized
        case .bundleDetailEmpty:
            return "ui_state_bundle_detail_empty_title".localized
        case .bundleDetailError:
            return "ui_state_bundle_detail_error_title".localized
        case .bundleDetailLoading:
            return "ui_state_bundle_detail_loading_title".localized
        case .bundleDetailModal:
            return "ui_state_bundle_detail_modal_title".localized
        case .bundleDetailPending:
            return "ui_state_bundle_detail_pending_title".localized
        case .contactsDefault:
            return "ui_state_contacts_default_title".localized
        case .contactsEmpty:
            return "ui_state_contacts_empty_title".localized
        case .contactsError:
            return "ui_state_contacts_error_title".localized
        case .contactsFailure:
            return "ui_state_contacts_failure_title".localized
        case .contactsKeyboard:
            return "ui_state_contacts_keyboard_title".localized
        case .contactsLoading:
            return "ui_state_contacts_loading_title".localized
        case .contactsModal:
            return "ui_state_contacts_modal_title".localized
        case .contactsPending:
            return "ui_state_contacts_pending_title".localized
        case .contactsSuccess:
            return "ui_state_contacts_success_title".localized
        case .homeDefault:
            return "ui_state_home_default_title".localized
        case .homeEmpty:
            return "ui_state_home_empty_title".localized
        case .homeError:
            return "ui_state_home_error_title".localized
        case .homeLoading:
            return "ui_state_home_loading_title".localized
        case .homeModal:
            return "ui_state_home_modal_title".localized
        case .homePending:
            return "ui_state_home_pending_title".localized
        case .chatsDefault:
            return "ui_state_chats_default_title".localized
        case .chatsEmpty:
            return "ui_state_chats_empty_title".localized
        case .chatsError:
            return "ui_state_chats_error_title".localized
        case .chatsLoading:
            return "ui_state_chats_loading_title".localized
        case .groupDetailDefault:
            return "ui_state_group_detail_default_title".localized
        case .groupDetailEmpty:
            return "ui_state_group_detail_empty_title".localized
        case .groupDetailError:
            return "ui_state_group_detail_error_title".localized
        case .groupDetailLoading:
            return "ui_state_group_detail_loading_title".localized
        case .groupDetailPending:
            return "ui_state_group_detail_pending_title".localized
        case .chatThread:
            return "ui_state_chat_thread_title".localized
        case .chatKeyboard:
            return "ui_state_chat_keyboard_title".localized
        case .chatModal:
            return "ui_state_chat_modal_title".localized
        case .chatLoading:
            return "ui_state_chat_loading_title".localized
        case .chatEmptyThread:
            return "ui_state_chat_empty_title".localized
        case .groupChatThread:
            return "ui_state_group_chat_thread_title".localized
        case .groupChatLoading:
            return "ui_state_group_chat_loading_title".localized
        case .groupChatEmptyThread:
            return "ui_state_group_chat_empty_title".localized
        case .groupChatKeyboard:
            return "ui_state_group_chat_keyboard_title".localized
        case .groupChatModal:
            return "ui_state_group_chat_modal_title".localized
        }
    }

    var subtitle: String {
        switch self {
        case .catalog:
            return "subtitle_ui_state_catalog".localized
        case .authPhone:
            return "ui_state_auth_phone_subtitle".localized
        case .authPhoneEmpty:
            return "ui_state_auth_phone_empty_subtitle".localized
        case .authPhoneError:
            return "ui_state_auth_phone_error_subtitle".localized
        case .authPhoneLoading:
            return "ui_state_auth_phone_loading_subtitle".localized
        case .authOTP:
            return "ui_state_auth_otp_subtitle".localized
        case .authOTPEmpty:
            return "ui_state_auth_otp_empty_subtitle".localized
        case .authOTPError:
            return "ui_state_auth_otp_error_subtitle".localized
        case .authOTPLoading:
            return "ui_state_auth_otp_loading_subtitle".localized
        case .authProfileSetup:
            return "ui_state_auth_profile_setup_subtitle".localized
        case .authProfileSetupEmpty:
            return "ui_state_auth_profile_setup_empty_subtitle".localized
        case .authProfileSetupError:
            return "ui_state_auth_profile_setup_error_subtitle".localized
        case .authProfileSetupLoading:
            return "ui_state_auth_profile_setup_loading_subtitle".localized
        case .authProfileSetupKeyboard:
            return "ui_state_auth_profile_setup_keyboard_subtitle".localized
        case .authContactsSync:
            return "ui_state_auth_contacts_sync_subtitle".localized
        case .authContactsSyncEmpty:
            return "ui_state_auth_contacts_sync_empty_subtitle".localized
        case .authContactsSyncError:
            return "ui_state_auth_contacts_sync_error_subtitle".localized
        case .authContactsSyncLoading:
            return "ui_state_auth_contacts_sync_loading_subtitle".localized
        case .authContactsSyncPending:
            return "ui_state_auth_contacts_sync_pending_subtitle".localized
        case .authContactsSyncSuccess:
            return "ui_state_auth_contacts_sync_success_subtitle".localized
        case .activityDefault:
            return "ui_state_activity_default_subtitle".localized
        case .payReview:
            return "ui_state_pay_review_subtitle".localized
        case .payError:
            return "ui_state_pay_error_subtitle".localized
        case .payExternalPending:
            return "ui_state_pay_external_pending_subtitle".localized
        case .paySuccess:
            return "ui_state_pay_success_subtitle".localized
        case .payFailure:
            return "ui_state_pay_failure_subtitle".localized
        case .activityLoading:
            return "ui_state_activity_loading_subtitle".localized
        case .activityEmpty:
            return "ui_state_activity_empty_subtitle".localized
        case .activityError:
            return "ui_state_activity_error_subtitle".localized
        case .activityFailure:
            return "ui_state_activity_failure_subtitle".localized
        case .activityKeyboard:
            return "ui_state_activity_keyboard_subtitle".localized
        case .activityModal:
            return "ui_state_activity_modal_subtitle".localized
        case .activityPending:
            return "ui_state_activity_pending_subtitle".localized
        case .activitySuccess:
            return "ui_state_activity_success_subtitle".localized
        case .expenseDefault:
            return "ui_state_expense_default_subtitle".localized
        case .expenseKeyboard:
            return "ui_state_expense_keyboard_subtitle".localized
        case .expenseError:
            return "ui_state_expense_error_subtitle".localized
        case .expenseDiscard:
            return "ui_state_expense_discard_subtitle".localized
        case .debtDefault:
            return "ui_state_debt_default_subtitle".localized
        case .debtKeyboard:
            return "ui_state_debt_keyboard_subtitle".localized
        case .debtError:
            return "ui_state_debt_error_subtitle".localized
        case .debtDiscard:
            return "ui_state_debt_discard_subtitle".localized
        case .createGroupDefault:
            return "ui_state_create_group_default_subtitle".localized
        case .createGroupKeyboard:
            return "ui_state_create_group_keyboard_subtitle".localized
        case .createGroupError:
            return "ui_state_create_group_error_subtitle".localized
        case .createGroupPending:
            return "ui_state_create_group_pending_subtitle".localized
        case .createGroupDiscard:
            return "ui_state_create_group_discard_subtitle".localized
        case .createBundleDefault:
            return "ui_state_create_bundle_default_subtitle".localized
        case .createBundleKeyboard:
            return "ui_state_create_bundle_keyboard_subtitle".localized
        case .createBundleError:
            return "ui_state_create_bundle_error_subtitle".localized
        case .createBundlePending:
            return "ui_state_create_bundle_pending_subtitle".localized
        case .createBundleDiscard:
            return "ui_state_create_bundle_discard_subtitle".localized
        case .bundleAddItemsDefault:
            return "ui_state_bundle_add_items_default_subtitle".localized
        case .bundleAddItemsEmpty:
            return "ui_state_bundle_add_items_empty_subtitle".localized
        case .bundleAddItemsError:
            return "ui_state_bundle_add_items_error_subtitle".localized
        case .bundleAddItemsLoading:
            return "ui_state_bundle_add_items_loading_subtitle".localized
        case .bundleAddItemsPending:
            return "ui_state_bundle_add_items_pending_subtitle".localized
        case .bundleDetailDefault:
            return "ui_state_bundle_detail_default_subtitle".localized
        case .bundleDetailEmpty:
            return "ui_state_bundle_detail_empty_subtitle".localized
        case .bundleDetailError:
            return "ui_state_bundle_detail_error_subtitle".localized
        case .bundleDetailLoading:
            return "ui_state_bundle_detail_loading_subtitle".localized
        case .bundleDetailModal:
            return "ui_state_bundle_detail_modal_subtitle".localized
        case .bundleDetailPending:
            return "ui_state_bundle_detail_pending_subtitle".localized
        case .contactsDefault:
            return "ui_state_contacts_default_subtitle".localized
        case .contactsEmpty:
            return "ui_state_contacts_empty_subtitle".localized
        case .contactsError:
            return "ui_state_contacts_error_subtitle".localized
        case .contactsFailure:
            return "ui_state_contacts_failure_subtitle".localized
        case .contactsKeyboard:
            return "ui_state_contacts_keyboard_subtitle".localized
        case .contactsLoading:
            return "ui_state_contacts_loading_subtitle".localized
        case .contactsModal:
            return "ui_state_contacts_modal_subtitle".localized
        case .contactsPending:
            return "ui_state_contacts_pending_subtitle".localized
        case .contactsSuccess:
            return "ui_state_contacts_success_subtitle".localized
        case .homeDefault:
            return "ui_state_home_default_subtitle".localized
        case .homeEmpty:
            return "ui_state_home_empty_subtitle".localized
        case .homeError:
            return "ui_state_home_error_subtitle".localized
        case .homeLoading:
            return "ui_state_home_loading_subtitle".localized
        case .homeModal:
            return "ui_state_home_modal_subtitle".localized
        case .homePending:
            return "ui_state_home_pending_subtitle".localized
        case .chatsDefault:
            return "ui_state_chats_default_subtitle".localized
        case .chatsEmpty:
            return "ui_state_chats_empty_subtitle".localized
        case .chatsError:
            return "ui_state_chats_error_subtitle".localized
        case .chatsLoading:
            return "ui_state_chats_loading_subtitle".localized
        case .groupDetailDefault:
            return "ui_state_group_detail_default_subtitle".localized
        case .groupDetailEmpty:
            return "ui_state_group_detail_empty_subtitle".localized
        case .groupDetailError:
            return "ui_state_group_detail_error_subtitle".localized
        case .groupDetailLoading:
            return "ui_state_group_detail_loading_subtitle".localized
        case .groupDetailPending:
            return "ui_state_group_detail_pending_subtitle".localized
        case .chatThread:
            return "ui_state_chat_thread_subtitle".localized
        case .chatKeyboard:
            return "ui_state_chat_keyboard_subtitle".localized
        case .chatModal:
            return "ui_state_chat_modal_subtitle".localized
        case .chatLoading:
            return "ui_state_chat_loading_subtitle".localized
        case .chatEmptyThread:
            return "ui_state_chat_empty_subtitle".localized
        case .groupChatThread:
            return "ui_state_group_chat_thread_subtitle".localized
        case .groupChatLoading:
            return "ui_state_group_chat_loading_subtitle".localized
        case .groupChatEmptyThread:
            return "ui_state_group_chat_empty_subtitle".localized
        case .groupChatKeyboard:
            return "ui_state_group_chat_keyboard_subtitle".localized
        case .groupChatModal:
            return "ui_state_group_chat_modal_subtitle".localized
        }
    }

    var systemImage: String {
        switch self {
        case .catalog:
            return "rectangle.on.rectangle.square"
        case .authPhone, .authPhoneEmpty, .authPhoneError, .authPhoneLoading:
            return "phone.fill"
        case .authOTP, .authOTPEmpty, .authOTPError, .authOTPLoading:
            return "lock.shield.fill"
        case .authProfileSetup, .authProfileSetupEmpty, .authProfileSetupError, .authProfileSetupLoading, .authProfileSetupKeyboard:
            return "person.crop.circle.badge.plus"
        case .authContactsSync, .authContactsSyncEmpty, .authContactsSyncError, .authContactsSyncLoading, .authContactsSyncPending, .authContactsSyncSuccess:
            return "person.2.fill"
        case .activityDefault:
            return "list.bullet.rectangle.fill"
        case .activityKeyboard:
            return "keyboard.fill"
        case .activityModal:
            return "rectangle.bottomthird.inset.filled"
        case .activityPending:
            return "hourglass"
        case .activitySuccess:
            return "checkmark.circle.fill"
        case .activityFailure:
            return "xmark.circle.fill"
        case .payReview:
            return "doc.text.magnifyingglass"
        case .payError:
            return "exclamationmark.circle.fill"
        case .payExternalPending:
            return "arrow.up.right.circle.fill"
        case .paySuccess:
            return "checkmark.circle.fill"
        case .payFailure:
            return "xmark.circle.fill"
        case .activityLoading:
            return "hourglass"
        case .activityEmpty:
            return "clock.fill"
        case .activityError:
            return "exclamationmark.triangle.fill"
        case .expenseDefault, .expenseKeyboard, .expenseError, .expenseDiscard:
            return "cart.fill"
        case .debtDefault, .debtKeyboard, .debtError, .debtDiscard:
            return "banknote.fill"
        case .createGroupDefault, .createGroupKeyboard, .createGroupError, .createGroupPending, .createGroupDiscard:
            return "person.3.fill"
        case .createBundleDefault, .createBundleKeyboard, .createBundleError, .createBundlePending, .createBundleDiscard:
            return "square.stack.3d.up.fill"
        case .bundleAddItemsDefault, .bundleAddItemsEmpty, .bundleAddItemsError, .bundleAddItemsLoading, .bundleAddItemsPending:
            return "square.stack.3d.up.badge.a.fill"
        case .bundleDetailDefault, .bundleDetailEmpty, .bundleDetailError, .bundleDetailLoading, .bundleDetailModal, .bundleDetailPending:
            return "square.stack.3d.up.fill"
        case .contactsDefault, .contactsEmpty, .contactsError, .contactsFailure, .contactsKeyboard, .contactsLoading, .contactsModal, .contactsPending, .contactsSuccess:
            return "person.2.fill"
        case .homeDefault, .homeEmpty, .homeError, .homeLoading, .homeModal, .homePending:
            return "house.fill"
        case .chatsDefault, .chatsEmpty, .chatsError, .chatsLoading:
            return "person.2.fill"
        case .groupDetailDefault, .groupDetailEmpty, .groupDetailError, .groupDetailLoading, .groupDetailPending:
            return "person.3.sequence.fill"
        case .chatThread:
            return "bubble.left.and.text.bubble.right.fill"
        case .chatKeyboard:
            return "keyboard.fill"
        case .chatModal:
            return "rectangle.bottomthird.inset.filled"
        case .chatLoading:
            return "ellipsis.message.fill"
        case .chatEmptyThread:
            return "bubble.left.and.bubble.right.fill"
        case .groupChatThread:
            return "bubble.left.and.text.bubble.right.fill"
        case .groupChatLoading:
            return "ellipsis.message.fill"
        case .groupChatEmptyThread:
            return "bubble.left.and.bubble.right.fill"
        case .groupChatKeyboard:
            return "keyboard.fill"
        case .groupChatModal:
            return "rectangle.bottomthird.inset.filled"
        }
    }
}

struct DebugUIStateCatalogRootView: View {
    let route: DebugUIStateRoute

    var body: some View {
        NavigationStack {
            DebugUIStateScene(route: route)
        }
    }
}

struct DebugUIStateCatalogView: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            ChatBackground()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    APIToolsSectionCard(title: "section_ui_state_catalog".localized) {
                        VStack(spacing: 10) {
                            ForEach(DebugUIStateRoute.showcaseRoutes) { route in
                                NavigationLink(destination: DebugUIStateScene(route: route)) {
                                    APIToolsNavigationRow(
                                        icon: route.systemImage,
                                        title: route.title,
                                        subtitle: route.subtitle,
                                        caption: route.rawValue
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    APIToolsSectionCard(title: "section_ui_state_launch_args".localized) {
                        Text("ui_state_launch_arg_subtitle".localized)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)

                        DebugLaunchArgumentCard(
                            title: "ui_state_launch_arg_catalog_title".localized,
                            value: "-ui-state-debug catalog"
                        )

                        DebugLaunchArgumentCard(
                            title: "ui_state_launch_arg_direct_title".localized,
                            value: "-ui-state-debug pay-review"
                        )
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("title_ui_state_catalog".localized)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(colorScheme, for: .navigationBar)
    }
}

private struct DebugUIStateScene: View {
    let route: DebugUIStateRoute

    var body: some View {
        switch route {
        case .catalog:
            DebugUIStateCatalogView()
        case .authPhone:
            DebugAuthPhoneStateView()
        case .authPhoneEmpty:
            DebugAuthPhoneEmptyStateView()
        case .authPhoneError:
            DebugAuthPhoneErrorStateView()
        case .authPhoneLoading:
            DebugAuthPhoneLoadingStateView()
        case .authOTP:
            DebugAuthOTPStateView()
        case .authOTPEmpty:
            DebugAuthOTPEmptyStateView()
        case .authOTPError:
            DebugAuthOTPErrorStateView()
        case .authOTPLoading:
            DebugAuthOTPLoadingStateView()
        case .authProfileSetup:
            DebugAuthProfileSetupStateView()
        case .authProfileSetupEmpty:
            DebugAuthProfileSetupEmptyStateView()
        case .authProfileSetupError:
            DebugAuthProfileSetupErrorStateView()
        case .authProfileSetupLoading:
            DebugAuthProfileSetupLoadingStateView()
        case .authProfileSetupKeyboard:
            DebugAuthProfileSetupKeyboardStateView()
        case .authContactsSync:
            DebugAuthContactsSyncStateView()
        case .authContactsSyncEmpty:
            DebugAuthContactsSyncEmptyStateView()
        case .authContactsSyncError:
            DebugAuthContactsSyncErrorStateView()
        case .authContactsSyncLoading:
            DebugAuthContactsSyncLoadingStateView()
        case .authContactsSyncPending:
            DebugAuthContactsSyncPendingStateView()
        case .authContactsSyncSuccess:
            DebugAuthContactsSyncSuccessStateView()
        case .activityDefault:
            DebugActivityDefaultStateView()
        case .payReview:
            DebugPayReviewStateView()
        case .payError:
            DebugPayErrorStateView()
        case .payExternalPending:
            DebugPayExternalPendingStateView()
        case .paySuccess:
            DebugPaySuccessStateView()
        case .payFailure:
            DebugPayFailureStateView()
        case .activityLoading:
            DebugActivityLoadingStateView()
        case .activityEmpty:
            DebugActivityEmptyStateView()
        case .activityError:
            DebugActivityErrorStateView()
        case .activityFailure:
            DebugActivityFailureStateView()
        case .activityKeyboard:
            DebugActivityKeyboardStateView()
        case .activityModal:
            DebugActivityModalStateView()
        case .activityPending:
            DebugActivityPendingStateView()
        case .activitySuccess:
            DebugActivitySuccessStateView()
        case .expenseDefault:
            DebugExpenseDefaultStateView()
        case .expenseKeyboard:
            DebugExpenseKeyboardStateView()
        case .expenseError:
            DebugExpenseErrorStateView()
        case .expenseDiscard:
            DebugExpenseDiscardStateView()
        case .debtDefault:
            DebugDebtDefaultStateView()
        case .debtKeyboard:
            DebugDebtKeyboardStateView()
        case .debtError:
            DebugDebtErrorStateView()
        case .debtDiscard:
            DebugDebtDiscardStateView()
        case .createGroupDefault:
            DebugCreateGroupDefaultStateView()
        case .createGroupKeyboard:
            DebugCreateGroupKeyboardStateView()
        case .createGroupError:
            DebugCreateGroupErrorStateView()
        case .createGroupPending:
            DebugCreateGroupPendingStateView()
        case .createGroupDiscard:
            DebugCreateGroupDiscardStateView()
        case .createBundleDefault:
            DebugCreateBundleDefaultStateView()
        case .createBundleKeyboard:
            DebugCreateBundleKeyboardStateView()
        case .createBundleError:
            DebugCreateBundleErrorStateView()
        case .createBundlePending:
            DebugCreateBundlePendingStateView()
        case .createBundleDiscard:
            DebugCreateBundleDiscardStateView()
        case .bundleAddItemsDefault:
            DebugBundleAddItemsDefaultStateView()
        case .bundleAddItemsEmpty:
            DebugBundleAddItemsEmptyStateView()
        case .bundleAddItemsError:
            DebugBundleAddItemsErrorStateView()
        case .bundleAddItemsLoading:
            DebugBundleAddItemsLoadingStateView()
        case .bundleAddItemsPending:
            DebugBundleAddItemsPendingStateView()
        case .bundleDetailDefault:
            DebugBundleDetailDefaultStateView()
        case .bundleDetailEmpty:
            DebugBundleDetailEmptyStateView()
        case .bundleDetailError:
            DebugBundleDetailErrorStateView()
        case .bundleDetailLoading:
            DebugBundleDetailLoadingStateView()
        case .bundleDetailModal:
            DebugBundleDetailModalStateView()
        case .bundleDetailPending:
            DebugBundleDetailPendingStateView()
        case .contactsDefault:
            DebugContactsDefaultStateView()
        case .contactsEmpty:
            DebugContactsEmptyStateView()
        case .contactsError:
            DebugContactsErrorStateView()
        case .contactsFailure:
            DebugContactsFailureStateView()
        case .contactsKeyboard:
            DebugContactsKeyboardStateView()
        case .contactsLoading:
            DebugContactsLoadingStateView()
        case .contactsModal:
            DebugContactsModalStateView()
        case .contactsPending:
            DebugContactsPendingStateView()
        case .contactsSuccess:
            DebugContactsSuccessStateView()
        case .homeDefault:
            DebugHomeDefaultStateView()
        case .homeEmpty:
            DebugHomeEmptyStateView()
        case .homeError:
            DebugHomeErrorStateView()
        case .homeLoading:
            DebugHomeLoadingStateView()
        case .homeModal:
            DebugHomeModalStateView()
        case .homePending:
            DebugHomePendingStateView()
        case .chatsDefault:
            DebugChatsDefaultStateView()
        case .chatsEmpty:
            DebugChatsEmptyStateView()
        case .chatsError:
            DebugChatsErrorStateView()
        case .chatsLoading:
            DebugChatsLoadingStateView()
        case .groupDetailDefault:
            DebugGroupDetailDefaultStateView()
        case .groupDetailEmpty:
            DebugGroupDetailEmptyStateView()
        case .groupDetailError:
            DebugGroupDetailErrorStateView()
        case .groupDetailLoading:
            DebugGroupDetailLoadingStateView()
        case .groupDetailPending:
            DebugGroupDetailPendingStateView()
        case .chatThread:
            DebugChatThreadStateView()
        case .chatKeyboard:
            DebugChatKeyboardStateView()
        case .chatModal:
            DebugChatModalStateView()
        case .chatLoading:
            DebugChatLoadingStateView()
        case .chatEmptyThread:
            DebugChatEmptyThreadStateView()
        case .groupChatThread:
            DebugGroupChatThreadStateView()
        case .groupChatLoading:
            DebugGroupChatLoadingStateView()
        case .groupChatEmptyThread:
            DebugGroupChatEmptyThreadStateView()
        case .groupChatKeyboard:
            DebugGroupChatKeyboardStateView()
        case .groupChatModal:
            DebugGroupChatModalStateView()
        }
    }
}

private struct DebugLaunchArgumentCard: View {
    let title: String
    let value: String
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)

            Text(value)
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .foregroundStyle(.primary)
                .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(palette.border, lineWidth: 1)
        )
    }
}

@MainActor
private struct DebugAuthPhoneStateView: View {
    @StateObject private var viewModel: AuthViewModel

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.authPhoneViewModel())
    }

    var body: some View {
        Step1PhoneView(viewModel: viewModel)
            .toolbar(.hidden, for: .navigationBar)
    }
}

@MainActor
private struct DebugAuthPhoneEmptyStateView: View {
    @StateObject private var viewModel: AuthViewModel

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.authPhoneEmptyViewModel())
    }

    var body: some View {
        Step1PhoneView(viewModel: viewModel)
            .toolbar(.hidden, for: .navigationBar)
    }
}

@MainActor
private struct DebugAuthPhoneErrorStateView: View {
    @StateObject private var viewModel: AuthViewModel

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.authPhoneErrorViewModel())
    }

    var body: some View {
        Step1PhoneView(viewModel: viewModel)
            .toolbar(.hidden, for: .navigationBar)
    }
}

@MainActor
private struct DebugAuthPhoneLoadingStateView: View {
    @StateObject private var viewModel: AuthViewModel

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.authPhoneLoadingViewModel())
    }

    var body: some View {
        Step1PhoneView(viewModel: viewModel)
            .toolbar(.hidden, for: .navigationBar)
    }
}

@MainActor
private struct DebugAuthOTPStateView: View {
    @StateObject private var viewModel: AuthViewModel
    @StateObject private var appState = AppState()

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.authOTPViewModel())
    }

    var body: some View {
        VerifyOTPView(viewModel: viewModel)
            .toolbar(.hidden, for: .navigationBar)
            .environmentObject(appState)
    }
}

@MainActor
private struct DebugAuthOTPEmptyStateView: View {
    @StateObject private var viewModel: AuthViewModel
    @StateObject private var appState = AppState()

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.authOTPEmptyViewModel())
    }

    var body: some View {
        VerifyOTPView(viewModel: viewModel)
            .toolbar(.hidden, for: .navigationBar)
            .environmentObject(appState)
    }
}

@MainActor
private struct DebugAuthOTPErrorStateView: View {
    @StateObject private var viewModel: AuthViewModel
    @StateObject private var appState = AppState()

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.authOTPErrorViewModel())
    }

    var body: some View {
        VerifyOTPView(viewModel: viewModel)
            .toolbar(.hidden, for: .navigationBar)
            .environmentObject(appState)
    }
}

@MainActor
private struct DebugAuthOTPLoadingStateView: View {
    @StateObject private var viewModel: AuthViewModel
    @StateObject private var appState = AppState()

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.authOTPLoadingViewModel())
    }

    var body: some View {
        VerifyOTPView(viewModel: viewModel)
            .toolbar(.hidden, for: .navigationBar)
            .environmentObject(appState)
    }
}

@MainActor
private struct DebugAuthProfileSetupStateView: View {
    @StateObject private var viewModel: AuthViewModel
    @StateObject private var appState = AppState()

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.authProfileSetupViewModel())
    }

    var body: some View {
        ProfileSetupView(
            viewModel: viewModel,
            shouldFetchCurrentUser: false,
            autoFocusNameField: false
        )
        .toolbar(.hidden, for: .navigationBar)
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugAuthProfileSetupEmptyStateView: View {
    @StateObject private var viewModel: AuthViewModel
    @StateObject private var appState = AppState()

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.authProfileSetupEmptyViewModel())
    }

    var body: some View {
        ProfileSetupView(
            viewModel: viewModel,
            shouldFetchCurrentUser: false,
            autoFocusNameField: false
        )
        .toolbar(.hidden, for: .navigationBar)
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugAuthProfileSetupErrorStateView: View {
    @StateObject private var viewModel: AuthViewModel
    @StateObject private var appState = AppState()

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.authProfileSetupErrorViewModel())
    }

    var body: some View {
        ProfileSetupView(
            viewModel: viewModel,
            shouldFetchCurrentUser: false,
            autoFocusNameField: false
        )
        .toolbar(.hidden, for: .navigationBar)
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugAuthProfileSetupLoadingStateView: View {
    @StateObject private var viewModel: AuthViewModel
    @StateObject private var appState = AppState()

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.authProfileSetupLoadingViewModel())
    }

    var body: some View {
        ProfileSetupView(
            viewModel: viewModel,
            shouldFetchCurrentUser: false,
            autoFocusNameField: false
        )
        .toolbar(.hidden, for: .navigationBar)
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugAuthProfileSetupKeyboardStateView: View {
    @StateObject private var viewModel: AuthViewModel
    @StateObject private var appState = AppState()

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.authProfileSetupViewModel())
    }

    var body: some View {
        ProfileSetupView(
            viewModel: viewModel,
            shouldFetchCurrentUser: false,
            autoFocusNameField: true
        )
        .toolbar(.hidden, for: .navigationBar)
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugAuthContactsSyncStateView: View {
    @StateObject private var viewModel: AuthViewModel
    @StateObject private var contactsViewModel: ContactsViewModel
    @StateObject private var appState = AppState()

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.authContactsSyncViewModel())
        _contactsViewModel = StateObject(wrappedValue: DebugUIStateFixtures.contactsSyncViewModel())
    }

    var body: some View {
        Step4ContactsSyncView(
            viewModel: viewModel,
            contactsViewModel: contactsViewModel,
            shouldLoadExistingContacts: false,
            didSyncContacts: true
        )
        .toolbar(.hidden, for: .navigationBar)
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugAuthContactsSyncEmptyStateView: View {
    @StateObject private var viewModel: AuthViewModel
    @StateObject private var contactsViewModel: ContactsViewModel
    @StateObject private var appState = AppState()

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.authContactsSyncViewModel())
        _contactsViewModel = StateObject(wrappedValue: DebugUIStateFixtures.contactsSyncEmptyViewModel())
    }

    var body: some View {
        Step4ContactsSyncView(
            viewModel: viewModel,
            contactsViewModel: contactsViewModel,
            shouldLoadExistingContacts: false,
            didSyncContacts: false
        )
        .toolbar(.hidden, for: .navigationBar)
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugAuthContactsSyncErrorStateView: View {
    @StateObject private var viewModel: AuthViewModel
    @StateObject private var contactsViewModel: ContactsViewModel
    @StateObject private var appState = AppState()

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.authContactsSyncViewModel())
        _contactsViewModel = StateObject(wrappedValue: DebugUIStateFixtures.contactsSyncErrorViewModel())
    }

    var body: some View {
        Step4ContactsSyncView(
            viewModel: viewModel,
            contactsViewModel: contactsViewModel,
            shouldLoadExistingContacts: false,
            didSyncContacts: false
        )
        .toolbar(.hidden, for: .navigationBar)
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugAuthContactsSyncLoadingStateView: View {
    @StateObject private var viewModel: AuthViewModel
    @StateObject private var contactsViewModel: ContactsViewModel
    @StateObject private var appState = AppState()

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.authContactsSyncViewModel())
        _contactsViewModel = StateObject(wrappedValue: DebugUIStateFixtures.contactsSyncLoadingViewModel())
    }

    var body: some View {
        Step4ContactsSyncView(
            viewModel: viewModel,
            contactsViewModel: contactsViewModel,
            shouldLoadExistingContacts: false,
            didSyncContacts: false
        )
        .toolbar(.hidden, for: .navigationBar)
        .environmentObject(appState)
    }
}

private struct DebugPayReviewStateView: View {
    var body: some View {
        DebugPayFixtureScreen(
            title: DebugUIStateRoute.payReview.title,
            subtitle: DebugUIStateRoute.payReview.subtitle,
            intent: nil,
            isAutoRefreshing: false
        )
    }
}

private struct DebugPayErrorStateView: View {
    var body: some View {
        DebugPayFixtureScreen(
            title: DebugUIStateRoute.payError.title,
            subtitle: DebugUIStateRoute.payError.subtitle,
            intent: nil,
            isAutoRefreshing: false,
            inlineErrorMessage: "ui_state_pay_error_message".localized
        )
    }
}

private struct DebugPayExternalPendingStateView: View {
    var body: some View {
        DebugPayFixtureScreen(
            title: DebugUIStateRoute.payExternalPending.title,
            subtitle: DebugUIStateRoute.payExternalPending.subtitle,
            intent: DebugUIStateFixtures.externalPendingIntent,
            isAutoRefreshing: true
        )
    }
}

private struct DebugPaySuccessStateView: View {
    var body: some View {
        DebugPayFixtureScreen(
            title: DebugUIStateRoute.paySuccess.title,
            subtitle: DebugUIStateRoute.paySuccess.subtitle,
            intent: nil,
            isAutoRefreshing: false,
            outcome: DebugPaymentOutcome(
                title: "ui_state_pay_success_heading".localized,
                subtitle: "ui_state_pay_success_body".localized,
                tone: .success
            ),
            showsActionBar: false
        )
    }
}

private struct DebugPayFailureStateView: View {
    var body: some View {
        DebugPayFixtureScreen(
            title: DebugUIStateRoute.payFailure.title,
            subtitle: DebugUIStateRoute.payFailure.subtitle,
            intent: nil,
            isAutoRefreshing: false,
            outcome: DebugPaymentOutcome(
                title: "ui_state_pay_failure_heading".localized,
                subtitle: "ui_state_pay_failure_body".localized,
                tone: .failure
            ),
            showsActionBar: false
        )
    }
}

private struct DebugPayFixtureScreen: View {
    let title: String
    let subtitle: String
    let intent: ExternalPaymentIntent?
    let isAutoRefreshing: Bool
    var inlineErrorMessage: String? = nil
    var outcome: DebugPaymentOutcome? = nil
    var showsActionBar = true

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let preview = DebugUIStateFixtures.previewResult
        let palette = ChatPalette(colorScheme: colorScheme)

        ZStack {
            ChatBackground()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    PayFlowHeroCard(
                        colorScheme: colorScheme,
                        isNothingToPayState: false,
                        hasFixedTarget: true
                    )

                    Text(subtitle)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .chatCardStyle(cornerRadius: 14)

                    PayFlowReviewSummaryCard(
                        colorScheme: colorScheme,
                        modeTitle: "mode_target".localized,
                        targetTitle: "March Utilities",
                        executionChannelTitle: (intent == nil ? PayExecutionChannel.direct : PayExecutionChannel.localRedirectIntent).title,
                        settlementStrategyTitle: SettlementStrategy.simplified.title,
                        payCurrencyCode: "UZS",
                        sourceCurrencyCode: "USD"
                    )

                    PayFlowPreviewCard(
                        colorScheme: colorScheme,
                        preview: preview,
                        allocationLabel: DebugUIStateFixtures.allocationLabel(for:)
                    )

                    if let outcome {
                        DebugPaymentOutcomeCard(outcome: outcome)
                    }

                    if let intent {
                        PayFlowExternalIntentCard(
                            colorScheme: colorScheme,
                            intent: intent,
                            isAutoRefreshing: isAutoRefreshing,
                            isLoadingIntentStatus: false,
                            onRefresh: {}
                        )
                    }

                    if let inlineErrorMessage {
                        Text(inlineErrorMessage)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(AppColors.error)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, (intent == nil && showsActionBar) ? 96 : 32)
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(colorScheme, for: .navigationBar)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if intent == nil && showsActionBar {
                PayFlowBottomActionBar(
                    colorScheme: colorScheme,
                    stage: .review,
                    isLoading: false,
                    isNothingToPayState: false,
                    executionChannel: .direct,
                    executeActionTitle: PayExecutionChannel.direct.actionTitle,
                    onPreview: {},
                    onExecute: {},
                    onEditDetails: {}
                )
            }
        }
    }
}

private enum DebugPaymentOutcomeTone {
    case success
    case failure

    var accentColor: Color {
        switch self {
        case .success:
            return AppColors.success
        case .failure:
            return AppColors.error
        }
    }

    var iconName: String {
        switch self {
        case .success:
            return "checkmark.circle.fill"
        case .failure:
            return "xmark.circle.fill"
        }
    }
}

private struct DebugPaymentOutcome {
    let title: String
    let subtitle: String
    let tone: DebugPaymentOutcomeTone
}

private struct DebugPaymentOutcomeCard: View {
    let outcome: DebugPaymentOutcome
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        HStack(spacing: 12) {
            Image(systemName: outcome.tone.iconName)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(outcome.tone.accentColor)

            VStack(alignment: .leading, spacing: 4) {
                Text(outcome.title)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.primary)

                Text(outcome.subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)
        }
        .padding(14)
        .chatCardStyle(cornerRadius: 18)
    }
}

@MainActor
private struct DebugActivityDefaultStateView: View {
    @StateObject private var viewModel: ActivityViewModel

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.activityDefaultViewModel())
    }

    var body: some View {
        ActivityView(viewModel: viewModel, shouldAutoFetch: false)
    }
}

@MainActor
private struct DebugActivityLoadingStateView: View {
    @StateObject private var viewModel: ActivityViewModel

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.activityLoadingViewModel())
    }

    var body: some View {
        ActivityView(viewModel: viewModel, shouldAutoFetch: false)
    }
}

@MainActor
private struct DebugActivityEmptyStateView: View {
    @StateObject private var viewModel: ActivityViewModel

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.activityEmptyViewModel())
    }

    var body: some View {
        ActivityView(viewModel: viewModel, shouldAutoFetch: false)
    }
}

@MainActor
private struct DebugActivityErrorStateView: View {
    @StateObject private var viewModel: ActivityViewModel

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.activityErrorViewModel())
    }

    var body: some View {
        ActivityView(viewModel: viewModel, shouldAutoFetch: false)
    }
}

@MainActor
private struct DebugActivityFailureStateView: View {
    @StateObject private var viewModel: ActivityViewModel

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.activityFailureViewModel())
    }

    var body: some View {
        ActivityView(viewModel: viewModel, shouldAutoFetch: false)
    }
}

@MainActor
private struct DebugActivityKeyboardStateView: View {
    @StateObject private var viewModel: ActivityViewModel

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.activityDefaultViewModel())
    }

    var body: some View {
        ActivityView(
            viewModel: viewModel,
            shouldAutoFetch: false,
            debugSeed: ActivityViewDebugSeed(
                quickPay: DebugUIStateFixtures.activityQuickPaySeed(autoFocusAmountField: true)
            )
        )
    }
}

@MainActor
private struct DebugActivityModalStateView: View {
    @StateObject private var viewModel: ActivityViewModel

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.activityDefaultViewModel())
    }

    var body: some View {
        ActivityView(
            viewModel: viewModel,
            shouldAutoFetch: false,
            debugSeed: ActivityViewDebugSeed(
                quickPay: DebugUIStateFixtures.activityQuickPaySeed()
            )
        )
    }
}

@MainActor
private struct DebugActivityPendingStateView: View {
    @StateObject private var viewModel: ActivityViewModel

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.activityDefaultViewModel())
    }

    var body: some View {
        ActivityView(
            viewModel: viewModel,
            shouldAutoFetch: false,
            debugSeed: ActivityViewDebugSeed(isExporting: true)
        )
    }
}

@MainActor
private struct DebugActivitySuccessStateView: View {
    @StateObject private var viewModel: ActivityViewModel

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.activityDefaultViewModel())
    }

    var body: some View {
        ActivityView(
            viewModel: viewModel,
            shouldAutoFetch: false,
            debugSeed: ActivityViewDebugSeed(
                exportFileURL: DebugUIStateFixtures.activityExportDebugFileURL()
            )
        )
    }
}

@MainActor
private struct DebugAuthContactsSyncPendingStateView: View {
    @StateObject private var viewModel: AuthViewModel
    @StateObject private var contactsViewModel: ContactsViewModel
    @StateObject private var appState = AppState()

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.authContactsSyncPendingViewModel())
        _contactsViewModel = StateObject(wrappedValue: DebugUIStateFixtures.contactsSyncSuccessViewModel())
    }

    var body: some View {
        Step4ContactsSyncView(
            viewModel: viewModel,
            contactsViewModel: contactsViewModel,
            shouldLoadExistingContacts: false,
            didSyncContacts: true
        )
        .toolbar(.hidden, for: .navigationBar)
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugAuthContactsSyncSuccessStateView: View {
    @StateObject private var viewModel: AuthViewModel
    @StateObject private var contactsViewModel: ContactsViewModel
    @StateObject private var appState = AppState()

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.authContactsSyncViewModel())
        _contactsViewModel = StateObject(wrappedValue: DebugUIStateFixtures.contactsSyncSuccessViewModel())
    }

    var body: some View {
        Step4ContactsSyncView(
            viewModel: viewModel,
            contactsViewModel: contactsViewModel,
            shouldLoadExistingContacts: false,
            didSyncContacts: true
        )
        .toolbar(.hidden, for: .navigationBar)
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugExpenseDefaultStateView: View {
    @StateObject private var viewModel: ExpensesViewModel
    @StateObject private var appState: AppState

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.expenseDraftViewModel())
        _appState = StateObject(wrappedValue: DebugUIStateFixtures.debugAppState())
    }

    var body: some View {
        CreateExpenseView(
            groupId: 42,
            viewModel: viewModel,
            members: DebugUIStateFixtures.groupMembers,
            debugSeed: .init(
                title: "",
                amount: "",
                currencyCode: "UZS",
                splitType: .equal,
                selectedMemberIds: Set([17])
            )
        )
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugExpenseKeyboardStateView: View {
    @StateObject private var viewModel: ExpensesViewModel
    @StateObject private var appState: AppState

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.expenseDraftViewModel())
        _appState = StateObject(wrappedValue: DebugUIStateFixtures.debugAppState())
    }

    var body: some View {
        CreateExpenseView(
            groupId: 42,
            viewModel: viewModel,
            members: DebugUIStateFixtures.groupMembers,
            autoFocusTitleField: true,
            debugSeed: .init(
                title: "",
                amount: "",
                currencyCode: "UZS",
                splitType: .equal,
                selectedMemberIds: Set([17])
            )
        )
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugExpenseErrorStateView: View {
    @StateObject private var viewModel: ExpensesViewModel
    @StateObject private var appState: AppState

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.expenseErrorViewModel())
        _appState = StateObject(wrappedValue: DebugUIStateFixtures.debugAppState())
    }

    var body: some View {
        CreateExpenseView(
            groupId: 42,
            viewModel: viewModel,
            members: DebugUIStateFixtures.groupMembers,
            debugSeed: .init(
                title: "March Utilities",
                amount: "115000",
                currencyCode: "UZS",
                splitType: .custom,
                selectedMemberIds: Set([17, 19]),
                customShareInputs: [
                    11: "45000",
                    17: "25000",
                    19: "25000"
                ]
            )
        )
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugExpenseDiscardStateView: View {
    @StateObject private var viewModel: ExpensesViewModel
    @StateObject private var appState: AppState

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.expenseDraftViewModel())
        _appState = StateObject(wrappedValue: DebugUIStateFixtures.debugAppState())
    }

    var body: some View {
        CreateExpenseView(
            groupId: 42,
            viewModel: viewModel,
            members: DebugUIStateFixtures.groupMembers,
            debugSeed: .init(
                title: "Dinner Split",
                amount: "98000",
                currencyCode: "UZS",
                splitType: .equal,
                selectedMemberIds: Set([17, 19]),
                showDiscardDialog: true
            )
        )
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugDebtDefaultStateView: View {
    @StateObject private var viewModel: DebtsViewModel
    @StateObject private var appState: AppState

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.debtDraftViewModel())
        _appState = StateObject(wrappedValue: DebugUIStateFixtures.debugAppState())
    }

    var body: some View {
        CreateDebtView(
            groupId: 42,
            viewModel: viewModel,
            members: DebugUIStateFixtures.groupMembers,
            debugSeed: .init(
                title: "",
                mode: .repayExact,
                splitType: .equal,
                currencyCode: "UZS",
                perMemberAmount: "",
                selectedMemberIds: Set([17])
            )
        )
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugDebtKeyboardStateView: View {
    @StateObject private var viewModel: DebtsViewModel
    @StateObject private var appState: AppState

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.debtDraftViewModel())
        _appState = StateObject(wrappedValue: DebugUIStateFixtures.debugAppState())
    }

    var body: some View {
        CreateDebtView(
            groupId: 42,
            viewModel: viewModel,
            members: DebugUIStateFixtures.groupMembers,
            autoFocusTitleField: true,
            debugSeed: .init(
                title: "",
                mode: .repayExact,
                splitType: .equal,
                currencyCode: "UZS",
                perMemberAmount: "",
                selectedMemberIds: Set([17])
            )
        )
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugDebtErrorStateView: View {
    @StateObject private var viewModel: DebtsViewModel
    @StateObject private var appState: AppState

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.debtErrorViewModel())
        _appState = StateObject(wrappedValue: DebugUIStateFixtures.debugAppState())
    }

    var body: some View {
        CreateDebtView(
            groupId: 42,
            viewModel: viewModel,
            members: DebugUIStateFixtures.groupMembers,
            debugSeed: .init(
                title: "Apartment Advance",
                mode: .repayExact,
                splitType: .custom,
                currencyCode: "UZS",
                selectedMemberIds: Set([17, 19]),
                customAmountInputs: [
                    17: "30000",
                    19: "20000"
                ]
            )
        )
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugDebtDiscardStateView: View {
    @StateObject private var viewModel: DebtsViewModel
    @StateObject private var appState: AppState

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.debtDraftViewModel())
        _appState = StateObject(wrappedValue: DebugUIStateFixtures.debugAppState())
    }

    var body: some View {
        CreateDebtView(
            groupId: 42,
            viewModel: viewModel,
            members: DebugUIStateFixtures.groupMembers,
            debugSeed: .init(
                title: "Office Rent",
                mode: .repayExact,
                splitType: .equal,
                currencyCode: "UZS",
                perMemberAmount: "50000",
                selectedMemberIds: Set([17, 19]),
                showDiscardDialog: true
            )
        )
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugCreateGroupDefaultStateView: View {
    @StateObject private var viewModel: GroupsViewModel

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.createGroupDraftViewModel())
    }

    var body: some View {
        CreateGroupView(viewModel: viewModel)
    }
}

@MainActor
private struct DebugCreateGroupKeyboardStateView: View {
    @StateObject private var viewModel: GroupsViewModel

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.createGroupDraftViewModel())
    }

    var body: some View {
        CreateGroupView(
            viewModel: viewModel,
            autoFocusTitleField: true
        )
    }
}

@MainActor
private struct DebugCreateGroupErrorStateView: View {
    @StateObject private var viewModel: GroupsViewModel

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.createGroupErrorViewModel())
    }

    var body: some View {
        CreateGroupView(
            viewModel: viewModel,
            debugSeed: .init(
                title: "Roommates",
                description: "Shared apartment expenses and utilities"
            )
        )
    }
}

@MainActor
private struct DebugCreateGroupPendingStateView: View {
    @StateObject private var viewModel: GroupsViewModel

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.createGroupPendingViewModel())
    }

    var body: some View {
        CreateGroupView(
            viewModel: viewModel,
            debugSeed: .init(
                title: "Weekend Trip",
                description: "Food, taxi, and stay"
            )
        )
    }
}

@MainActor
private struct DebugCreateGroupDiscardStateView: View {
    @StateObject private var viewModel: GroupsViewModel

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.createGroupDraftViewModel())
    }

    var body: some View {
        CreateGroupView(
            viewModel: viewModel,
            debugSeed: .init(
                title: "Office Lunch",
                description: "Weekly team lunch split",
                showDiscardDialog: true
            )
        )
    }
}

@MainActor
private struct DebugCreateBundleDefaultStateView: View {
    @StateObject private var viewModel: BundlesViewModel

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.createBundleDraftViewModel())
    }

    var body: some View {
        CreateBundleView(viewModel: viewModel)
    }
}

@MainActor
private struct DebugCreateBundleKeyboardStateView: View {
    @StateObject private var viewModel: BundlesViewModel

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.createBundleDraftViewModel())
    }

    var body: some View {
        CreateBundleView(
            viewModel: viewModel,
            autoFocusTitleField: true
        )
    }
}

@MainActor
private struct DebugCreateBundleErrorStateView: View {
    @StateObject private var viewModel: BundlesViewModel

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.createBundleErrorViewModel())
    }

    var body: some View {
        CreateBundleView(
            viewModel: viewModel,
            debugSeed: .init(
                title: "Apartment Setup",
                note: "Furniture, kitchen, and cleaning supplies"
            )
        )
    }
}

@MainActor
private struct DebugCreateBundlePendingStateView: View {
    @StateObject private var viewModel: BundlesViewModel

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.createBundlePendingViewModel())
    }

    var body: some View {
        CreateBundleView(
            viewModel: viewModel,
            debugSeed: .init(
                title: "March Utilities",
                note: "Electricity and internet invoices"
            )
        )
    }
}

@MainActor
private struct DebugCreateBundleDiscardStateView: View {
    @StateObject private var viewModel: BundlesViewModel

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.createBundleDraftViewModel())
    }

    var body: some View {
        CreateBundleView(
            viewModel: viewModel,
            debugSeed: .init(
                title: "Office Supplies",
                note: "Stationery and printer paper",
                showDiscardDialog: true
            )
        )
    }
}

@MainActor
private struct DebugBundleAddItemsDefaultStateView: View {
    @StateObject private var bundleViewModel: BundlesViewModel
    @StateObject private var expensesViewModel: ExpensesViewModel

    init() {
        _bundleViewModel = StateObject(wrappedValue: DebugUIStateFixtures.bundleAddItemsViewModel())
        _expensesViewModel = StateObject(wrappedValue: DebugUIStateFixtures.bundleAddItemsExpensesViewModel())
    }

    var body: some View {
        BundleAddItemsView(
            groupId: 42,
            bundle: DebugUIStateFixtures.bundleAddItemsBundle,
            bundleViewModel: bundleViewModel,
            expensesViewModel: expensesViewModel,
            shouldAutoLoadExpenses: false
        )
    }
}

@MainActor
private struct DebugBundleAddItemsEmptyStateView: View {
    @StateObject private var bundleViewModel: BundlesViewModel
    @StateObject private var expensesViewModel: ExpensesViewModel

    init() {
        _bundleViewModel = StateObject(wrappedValue: DebugUIStateFixtures.bundleAddItemsViewModel())
        _expensesViewModel = StateObject(wrappedValue: DebugUIStateFixtures.bundleAddItemsEmptyExpensesViewModel())
    }

    var body: some View {
        BundleAddItemsView(
            groupId: 42,
            bundle: DebugUIStateFixtures.bundleAddItemsBundle,
            bundleViewModel: bundleViewModel,
            expensesViewModel: expensesViewModel,
            shouldAutoLoadExpenses: false
        )
    }
}

@MainActor
private struct DebugBundleAddItemsErrorStateView: View {
    @StateObject private var bundleViewModel: BundlesViewModel
    @StateObject private var expensesViewModel: ExpensesViewModel

    init() {
        _bundleViewModel = StateObject(wrappedValue: DebugUIStateFixtures.bundleAddItemsErrorViewModel())
        _expensesViewModel = StateObject(wrappedValue: DebugUIStateFixtures.bundleAddItemsExpensesViewModel())
    }

    var body: some View {
        BundleAddItemsView(
            groupId: 42,
            bundle: DebugUIStateFixtures.bundleAddItemsBundle,
            bundleViewModel: bundleViewModel,
            expensesViewModel: expensesViewModel,
            shouldAutoLoadExpenses: false
        )
    }
}

@MainActor
private struct DebugBundleAddItemsLoadingStateView: View {
    @StateObject private var bundleViewModel: BundlesViewModel
    @StateObject private var expensesViewModel: ExpensesViewModel

    init() {
        _bundleViewModel = StateObject(wrappedValue: DebugUIStateFixtures.bundleAddItemsViewModel())
        _expensesViewModel = StateObject(wrappedValue: DebugUIStateFixtures.bundleAddItemsLoadingExpensesViewModel())
    }

    var body: some View {
        BundleAddItemsView(
            groupId: 42,
            bundle: DebugUIStateFixtures.bundleAddItemsBundle,
            bundleViewModel: bundleViewModel,
            expensesViewModel: expensesViewModel,
            shouldAutoLoadExpenses: false
        )
    }
}

@MainActor
private struct DebugBundleAddItemsPendingStateView: View {
    @StateObject private var bundleViewModel: BundlesViewModel
    @StateObject private var expensesViewModel: ExpensesViewModel

    init() {
        _bundleViewModel = StateObject(wrappedValue: DebugUIStateFixtures.bundleAddItemsPendingViewModel())
        _expensesViewModel = StateObject(wrappedValue: DebugUIStateFixtures.bundleAddItemsExpensesViewModel())
    }

    var body: some View {
        BundleAddItemsView(
            groupId: 42,
            bundle: DebugUIStateFixtures.bundleAddItemsBundle,
            bundleViewModel: bundleViewModel,
            expensesViewModel: expensesViewModel,
            shouldAutoLoadExpenses: false,
            debugSeed: .init(selectedExpenseIds: Set([9002]))
        )
    }
}

@MainActor
private struct DebugBundleDetailDefaultStateView: View {
    @StateObject private var bundleViewModel: BundlesViewModel
    @StateObject private var appState = DebugUIStateFixtures.debugAppState()

    init() {
        _bundleViewModel = StateObject(wrappedValue: DebugUIStateFixtures.bundleDetailViewModel())
    }

    var body: some View {
        BundleDetailView(
            groupId: 42,
            bundleId: DebugUIStateFixtures.bundleDetailBundle.id,
            viewModel: bundleViewModel,
            shouldAutoLoadBundleData: false
        )
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugBundleDetailEmptyStateView: View {
    @StateObject private var bundleViewModel: BundlesViewModel
    @StateObject private var appState = DebugUIStateFixtures.debugAppState()

    init() {
        _bundleViewModel = StateObject(wrappedValue: DebugUIStateFixtures.bundleDetailEmptyViewModel())
    }

    var body: some View {
        BundleDetailView(
            groupId: 42,
            bundleId: DebugUIStateFixtures.bundleDetailEmptyBundle.id,
            viewModel: bundleViewModel,
            shouldAutoLoadBundleData: false
        )
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugBundleDetailErrorStateView: View {
    @StateObject private var bundleViewModel: BundlesViewModel
    @StateObject private var appState = DebugUIStateFixtures.debugAppState()

    init() {
        _bundleViewModel = StateObject(wrappedValue: DebugUIStateFixtures.bundleDetailErrorViewModel())
    }

    var body: some View {
        BundleDetailView(
            groupId: 42,
            bundleId: DebugUIStateFixtures.bundleDetailBundle.id,
            viewModel: bundleViewModel,
            shouldAutoLoadBundleData: false
        )
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugBundleDetailLoadingStateView: View {
    @StateObject private var bundleViewModel: BundlesViewModel
    @StateObject private var appState = DebugUIStateFixtures.debugAppState()

    init() {
        _bundleViewModel = StateObject(wrappedValue: DebugUIStateFixtures.bundleDetailLoadingViewModel())
    }

    var body: some View {
        BundleDetailView(
            groupId: 42,
            bundleId: DebugUIStateFixtures.bundleDetailBundle.id,
            viewModel: bundleViewModel,
            shouldAutoLoadBundleData: false
        )
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugBundleDetailModalStateView: View {
    @StateObject private var bundleViewModel: BundlesViewModel
    @StateObject private var expensesViewModel: ExpensesViewModel
    @StateObject private var appState = DebugUIStateFixtures.debugAppState()

    init() {
        _bundleViewModel = StateObject(wrappedValue: DebugUIStateFixtures.bundleDetailEmptyViewModel())
        _expensesViewModel = StateObject(wrappedValue: DebugUIStateFixtures.bundleAddItemsExpensesViewModel())
    }

    var body: some View {
        BundleDetailView(
            groupId: 42,
            bundleId: DebugUIStateFixtures.bundleDetailEmptyBundle.id,
            viewModel: bundleViewModel,
            shouldAutoLoadBundleData: false,
            debugSeed: .init(
                showAddItemsSheet: true,
                addItemsExpensesViewModel: expensesViewModel
            )
        )
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugBundleDetailPendingStateView: View {
    @StateObject private var bundleViewModel: BundlesViewModel
    @StateObject private var appState = DebugUIStateFixtures.debugAppState()

    init() {
        _bundleViewModel = StateObject(wrappedValue: DebugUIStateFixtures.bundleDetailPendingViewModel())
    }

    var body: some View {
        BundleDetailView(
            groupId: 42,
            bundleId: DebugUIStateFixtures.bundleDetailBundle.id,
            viewModel: bundleViewModel,
            shouldAutoLoadBundleData: false
        )
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugContactsDefaultStateView: View {
    @StateObject private var viewModel: ContactsViewModel
    @StateObject private var appState = DebugUIStateFixtures.debugAppState()

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.contactsDefaultViewModel())
    }

    var body: some View {
        ContactsView(viewModel: viewModel, shouldAutoFetch: false)
            .environmentObject(appState)
    }
}

@MainActor
private struct DebugContactsEmptyStateView: View {
    @StateObject private var viewModel: ContactsViewModel
    @StateObject private var appState = DebugUIStateFixtures.debugAppState()

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.contactsEmptyViewModel())
    }

    var body: some View {
        ContactsView(viewModel: viewModel, shouldAutoFetch: false)
            .environmentObject(appState)
    }
}

@MainActor
private struct DebugContactsErrorStateView: View {
    @StateObject private var viewModel: ContactsViewModel
    @StateObject private var appState = DebugUIStateFixtures.debugAppState()

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.contactsErrorViewModel())
    }

    var body: some View {
        ContactsView(viewModel: viewModel, shouldAutoFetch: false)
            .environmentObject(appState)
    }
}

@MainActor
private struct DebugContactsFailureStateView: View {
    @StateObject private var viewModel: ContactsViewModel
    @StateObject private var appState = DebugUIStateFixtures.debugAppState()

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.contactsDefaultViewModel())
    }

    var body: some View {
        ContactsView(
            viewModel: viewModel,
            shouldAutoFetch: false,
            debugSeed: .init(
                statusBanner: .init(
                    text: "msg_invite_failed".localized,
                    tone: .failure
                )
            )
        )
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugContactsKeyboardStateView: View {
    @StateObject private var viewModel: ContactsViewModel
    @StateObject private var appState = DebugUIStateFixtures.debugAppState()

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.contactsDefaultViewModel())
    }

    var body: some View {
        ContactsView(
            viewModel: viewModel,
            shouldAutoFetch: false,
            debugSeed: .init(
                showAcceptInviteSheet: true,
                inviteToken: "join-roommates-2026",
                autoFocusField: .inviteToken
            )
        )
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugContactsLoadingStateView: View {
    @StateObject private var viewModel: ContactsViewModel
    @StateObject private var appState = DebugUIStateFixtures.debugAppState()

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.contactsLoadingViewModel())
    }

    var body: some View {
        ContactsView(viewModel: viewModel, shouldAutoFetch: false)
            .environmentObject(appState)
    }
}

@MainActor
private struct DebugContactsModalStateView: View {
    @StateObject private var viewModel: ContactsViewModel
    @StateObject private var appState = DebugUIStateFixtures.debugAppState()

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.contactsDefaultViewModel())
    }

    var body: some View {
        ContactsView(
            viewModel: viewModel,
            shouldAutoFetch: false,
            debugSeed: .init(
                showInviteSheet: true,
                invitePhone: "+998901234567"
            )
        )
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugContactsPendingStateView: View {
    @StateObject private var viewModel: ContactsViewModel
    @StateObject private var appState = DebugUIStateFixtures.debugAppState()

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.contactsDefaultViewModel())
    }

    var body: some View {
        ContactsView(
            viewModel: viewModel,
            shouldAutoFetch: false,
            debugSeed: .init(
                showAcceptInviteSheet: true,
                inviteToken: "join-roommates-2026",
                isAcceptingInvite: true
            )
        )
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugContactsSuccessStateView: View {
    @StateObject private var viewModel: ContactsViewModel
    @StateObject private var appState = DebugUIStateFixtures.debugAppState()

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.contactsSuccessViewModel())
    }

    var body: some View {
        ContactsView(viewModel: viewModel, shouldAutoFetch: false)
            .environmentObject(appState)
    }
}

@MainActor
private struct DebugHomeDefaultStateView: View {
    @StateObject private var viewModel: HomeViewModel
    @StateObject private var pairsViewModel: PairsViewModel
    @StateObject private var appState = DebugUIStateFixtures.debugAppState(user: DebugUIStateFixtures.homeUser)

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.homeDefaultViewModel())
        _pairsViewModel = StateObject(wrappedValue: DebugUIStateFixtures.homeDefaultPairsViewModel())
    }

    var body: some View {
        HomeView(
            viewModel: viewModel,
            pairsViewModel: pairsViewModel,
            shouldAutoLoadData: false
        )
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugHomeEmptyStateView: View {
    @StateObject private var viewModel: HomeViewModel
    @StateObject private var pairsViewModel: PairsViewModel
    @StateObject private var appState = DebugUIStateFixtures.debugAppState(user: DebugUIStateFixtures.homeEmptyUser)

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.homeEmptyViewModel())
        _pairsViewModel = StateObject(wrappedValue: DebugUIStateFixtures.homeEmptyPairsViewModel())
    }

    var body: some View {
        HomeView(
            viewModel: viewModel,
            pairsViewModel: pairsViewModel,
            shouldAutoLoadData: false
        )
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugHomeErrorStateView: View {
    @StateObject private var viewModel: HomeViewModel
    @StateObject private var pairsViewModel: PairsViewModel
    @StateObject private var appState = DebugUIStateFixtures.debugAppState(user: DebugUIStateFixtures.homeUser)

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.homeErrorViewModel())
        _pairsViewModel = StateObject(wrappedValue: DebugUIStateFixtures.homeDefaultPairsViewModel())
    }

    var body: some View {
        HomeView(
            viewModel: viewModel,
            pairsViewModel: pairsViewModel,
            shouldAutoLoadData: false
        )
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugHomeLoadingStateView: View {
    @StateObject private var viewModel: HomeViewModel
    @StateObject private var pairsViewModel: PairsViewModel
    @StateObject private var appState = DebugUIStateFixtures.debugAppState(user: DebugUIStateFixtures.homeUser)

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.homeLoadingViewModel())
        _pairsViewModel = StateObject(wrappedValue: DebugUIStateFixtures.homeLoadingPairsViewModel())
    }

    var body: some View {
        HomeView(
            viewModel: viewModel,
            pairsViewModel: pairsViewModel,
            shouldAutoLoadData: false
        )
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugHomeModalStateView: View {
    @StateObject private var viewModel: HomeViewModel
    @StateObject private var pairsViewModel: PairsViewModel
    @StateObject private var appState = DebugUIStateFixtures.debugAppState(user: DebugUIStateFixtures.homeUser)

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.homeDefaultViewModel())
        _pairsViewModel = StateObject(wrappedValue: DebugUIStateFixtures.homeDefaultPairsViewModel())
    }

    var body: some View {
        HomeView(
            viewModel: viewModel,
            pairsViewModel: pairsViewModel,
            shouldAutoLoadData: false,
            debugSeed: .init(
                showQuickPaySheet: true,
                quickPaySheetContent: AnyView(
                    DebugPayFixtureScreen(
                        title: DebugUIStateRoute.payReview.title,
                        subtitle: DebugUIStateRoute.payReview.subtitle,
                        intent: nil,
                        isAutoRefreshing: false
                    )
                )
            )
        )
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugHomePendingStateView: View {
    @StateObject private var viewModel: HomeViewModel
    @StateObject private var pairsViewModel: PairsViewModel
    @StateObject private var appState = DebugUIStateFixtures.debugAppState(user: DebugUIStateFixtures.homeUser)

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.homeDefaultViewModel())
        _pairsViewModel = StateObject(wrappedValue: DebugUIStateFixtures.homeDefaultPairsViewModel())
    }

    var body: some View {
        HomeView(
            viewModel: viewModel,
            pairsViewModel: pairsViewModel,
            shouldAutoLoadData: false,
            debugSeed: .init(
                showQuickPaySheet: true,
                quickPaySheetContent: AnyView(
                    DebugPayFixtureScreen(
                        title: DebugUIStateRoute.payExternalPending.title,
                        subtitle: DebugUIStateRoute.payExternalPending.subtitle,
                        intent: DebugUIStateFixtures.externalPendingIntent,
                        isAutoRefreshing: true
                    )
                )
            )
        )
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugChatsDefaultStateView: View {
    @StateObject private var groupsViewModel: GroupsViewModel
    @StateObject private var pairsViewModel: PairsViewModel
    @StateObject private var appState = DebugUIStateFixtures.debugAppState()

    init() {
        _groupsViewModel = StateObject(wrappedValue: DebugUIStateFixtures.chatsDefaultGroupsViewModel())
        _pairsViewModel = StateObject(wrappedValue: DebugUIStateFixtures.chatsDefaultPairsViewModel())
    }

    var body: some View {
        ChatsView(
            groupsViewModel: groupsViewModel,
            pairsViewModel: pairsViewModel,
            shouldAutoLoad: false
        )
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugChatsEmptyStateView: View {
    @StateObject private var groupsViewModel: GroupsViewModel
    @StateObject private var pairsViewModel: PairsViewModel
    @StateObject private var appState = DebugUIStateFixtures.debugAppState()

    init() {
        _groupsViewModel = StateObject(wrappedValue: DebugUIStateFixtures.chatsEmptyGroupsViewModel())
        _pairsViewModel = StateObject(wrappedValue: DebugUIStateFixtures.chatsEmptyPairsViewModel())
    }

    var body: some View {
        ChatsView(
            groupsViewModel: groupsViewModel,
            pairsViewModel: pairsViewModel,
            shouldAutoLoad: false
        )
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugChatsErrorStateView: View {
    @StateObject private var groupsViewModel: GroupsViewModel
    @StateObject private var pairsViewModel: PairsViewModel
    @StateObject private var appState = DebugUIStateFixtures.debugAppState()

    init() {
        _groupsViewModel = StateObject(wrappedValue: DebugUIStateFixtures.chatsErrorGroupsViewModel())
        _pairsViewModel = StateObject(wrappedValue: DebugUIStateFixtures.chatsErrorPairsViewModel())
    }

    var body: some View {
        ChatsView(
            groupsViewModel: groupsViewModel,
            pairsViewModel: pairsViewModel,
            shouldAutoLoad: false
        )
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugChatsLoadingStateView: View {
    @StateObject private var groupsViewModel: GroupsViewModel
    @StateObject private var pairsViewModel: PairsViewModel
    @StateObject private var appState = DebugUIStateFixtures.debugAppState()

    init() {
        _groupsViewModel = StateObject(wrappedValue: DebugUIStateFixtures.chatsLoadingGroupsViewModel())
        _pairsViewModel = StateObject(wrappedValue: DebugUIStateFixtures.chatsLoadingPairsViewModel())
    }

    var body: some View {
        ChatsView(
            groupsViewModel: groupsViewModel,
            pairsViewModel: pairsViewModel,
            shouldAutoLoad: false
        )
        .environmentObject(appState)
    }
}

@MainActor
private struct DebugGroupDetailDefaultStateView: View {
    @StateObject private var viewModel: GroupDetailViewModel

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.groupDetailViewModel())
    }

    var body: some View {
        GroupDetailView(
            groupId: 42,
            viewModel: viewModel,
            shouldAutoLoadGroupDetails: false
        )
    }
}

@MainActor
private struct DebugGroupDetailEmptyStateView: View {
    @StateObject private var viewModel: GroupDetailViewModel

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.groupDetailEmptyViewModel())
    }

    var body: some View {
        GroupDetailView(
            groupId: 43,
            viewModel: viewModel,
            shouldAutoLoadGroupDetails: false
        )
    }
}

@MainActor
private struct DebugGroupDetailErrorStateView: View {
    @StateObject private var viewModel: GroupDetailViewModel

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.groupDetailErrorViewModel())
    }

    var body: some View {
        GroupDetailView(
            groupId: 42,
            viewModel: viewModel,
            shouldAutoLoadGroupDetails: false
        )
    }
}

@MainActor
private struct DebugGroupDetailLoadingStateView: View {
    @StateObject private var viewModel: GroupDetailViewModel

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.groupDetailLoadingViewModel())
    }

    var body: some View {
        GroupDetailView(
            groupId: 42,
            viewModel: viewModel,
            shouldAutoLoadGroupDetails: false
        )
    }
}

@MainActor
private struct DebugGroupDetailPendingStateView: View {
    @StateObject private var viewModel: GroupDetailViewModel

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.groupDetailPendingViewModel())
    }

    var body: some View {
        GroupDetailView(
            groupId: 42,
            viewModel: viewModel,
            shouldAutoLoadGroupDetails: false
        )
    }
}

private struct DebugChatThreadStateView: View {
    @State private var composerText = ""
    @State private var isKeyboardVisible = false
    @State private var keyboardScrollAnimation: Animation = .easeOut(duration: 0.2)

    var body: some View {
        MoneyChatScreenScaffold(
            title: "Aziza",
            isInitialLoading: false,
            itemCount: 2,
            bottomAnchorId: "debug-chat-thread-bottom",
            isKeyboardVisible: $isKeyboardVisible,
            keyboardScrollAnimation: $keyboardScrollAnimation,
            onBack: {}
        ) {
            Image(systemName: "ellipsis.circle")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.primary)
                .appToolbarGlassIconStyle()
        } contextCard: {
            MoneyChatContextCard(
                icon: "person.2.fill",
                title: "Shared balance",
                subtitle: "One open item and one settled payment in this thread",
                value: MoneyCodec.currencyString(fromMinorUnits: -90000, code: "UZS"),
                tone: .caution
            )
        } content: {
            LazyVStack(spacing: 12) {
                MoneyFlowTimeline(steps: [
                    .init(id: "expense", title: "Expense", isDone: true, isCurrent: false),
                    .init(id: "review", title: "Review", isDone: false, isCurrent: true),
                    .init(id: "pay", title: "Pay", isDone: false, isCurrent: false)
                ])

                MoneyChatBubble(
                    senderLabel: nil,
                    avatarText: nil,
                    title: "March Utilities",
                    amount: MoneyCodec.currencyString(fromMinorUnits: 90000, code: "UZS"),
                    detail: MoneyChatDetail(
                        text: "You still owe 90,000 UZS on this finalized expense.",
                        tone: .negative
                    ),
                    meta: "Targeted payment is available for this item.",
                    status: "OPEN",
                    badge: "EXPENSE",
                    cardType: .expense,
                    cardStatus: .finalized,
                    participantTags: [
                        .init(id: 11, name: "You", isCurrentUser: true),
                        .init(id: 17, name: "Aziza", isCurrentUser: false)
                    ],
                    compactParticipantTags: [],
                    timestamp: "10:15",
                    isOutgoing: true
                )

                MoneyChatBubble(
                    senderLabel: "Aziza",
                    avatarText: "AK",
                    title: "Office Lunch",
                    amount: MoneyCodec.currencyString(fromMinorUnits: 64000, code: "UZS"),
                    detail: MoneyChatDetail(
                        text: "Settled in full after the last transfer.",
                        tone: .positive
                    ),
                    meta: "Receipt archived and timeline updated.",
                    status: "SETTLED",
                    badge: "DEBT",
                    cardType: .debt,
                    cardStatus: .settled,
                    participantTags: [],
                    compactParticipantTags: [
                        .init(id: 11, name: "You", isCurrentUser: true),
                        .init(id: 17, name: "Aziza", isCurrentUser: false)
                    ],
                    timestamp: "Yesterday",
                    isOutgoing: false
                )
            }
        } composer: {
            MoneyChatComposer(
                text: $composerText,
                menuActions: [
                    MoneyChatComposerAction(title: "create_expense_button".localized, systemImage: "receipt.fill", action: {}),
                    MoneyChatComposerAction(title: "create_debt_button".localized, systemImage: "banknote.fill", action: {})
                ],
                suggestion: "Add a note or start a targeted payment",
                onSend: {}
            )
        }
    }
}

private struct DebugChatKeyboardStateView: View {
    @State private var composerText = ""
    @State private var isKeyboardVisible = false
    @State private var keyboardScrollAnimation: Animation = .easeOut(duration: 0.2)

    var body: some View {
        MoneyChatScreenScaffold(
            title: "Aziza",
            isInitialLoading: false,
            itemCount: 2,
            bottomAnchorId: "debug-chat-keyboard-bottom",
            isKeyboardVisible: $isKeyboardVisible,
            keyboardScrollAnimation: $keyboardScrollAnimation,
            onBack: {}
        ) {
            Image(systemName: "ellipsis.circle")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.primary)
                .appToolbarGlassIconStyle()
        } contextCard: {
            MoneyChatContextCard(
                icon: "person.2.fill",
                title: "Shared balance",
                subtitle: "One open item and one settled payment in this thread",
                value: MoneyCodec.currencyString(fromMinorUnits: -90000, code: "UZS"),
                tone: .caution
            )
        } content: {
            LazyVStack(spacing: 12) {
                MoneyFlowTimeline(steps: [
                    .init(id: "expense", title: "Expense", isDone: true, isCurrent: false),
                    .init(id: "review", title: "Review", isDone: false, isCurrent: true),
                    .init(id: "pay", title: "Pay", isDone: false, isCurrent: false)
                ])

                MoneyChatBubble(
                    senderLabel: nil,
                    avatarText: nil,
                    title: "March Utilities",
                    amount: MoneyCodec.currencyString(fromMinorUnits: 90000, code: "UZS"),
                    detail: MoneyChatDetail(
                        text: "You still owe 90,000 UZS on this finalized expense.",
                        tone: .negative
                    ),
                    meta: "Targeted payment is available for this item.",
                    status: "OPEN",
                    badge: "EXPENSE",
                    cardType: .expense,
                    cardStatus: .finalized,
                    participantTags: [
                        .init(id: 11, name: "You", isCurrentUser: true),
                        .init(id: 17, name: "Aziza", isCurrentUser: false)
                    ],
                    compactParticipantTags: [],
                    timestamp: "10:15",
                    isOutgoing: true
                )

                MoneyChatBubble(
                    senderLabel: "Aziza",
                    avatarText: "AK",
                    title: "Office Lunch",
                    amount: MoneyCodec.currencyString(fromMinorUnits: 64000, code: "UZS"),
                    detail: MoneyChatDetail(
                        text: "Settled in full after the last transfer.",
                        tone: .positive
                    ),
                    meta: "Receipt archived and timeline updated.",
                    status: "SETTLED",
                    badge: "DEBT",
                    cardType: .debt,
                    cardStatus: .settled,
                    participantTags: [],
                    compactParticipantTags: [
                        .init(id: 11, name: "You", isCurrentUser: true),
                        .init(id: 17, name: "Aziza", isCurrentUser: false)
                    ],
                    timestamp: "Yesterday",
                    isOutgoing: false
                )
            }
        } composer: {
            MoneyChatComposer(
                text: $composerText,
                menuActions: [
                    MoneyChatComposerAction(title: "create_expense_button".localized, systemImage: "receipt.fill", action: {}),
                    MoneyChatComposerAction(title: "create_debt_button".localized, systemImage: "banknote.fill", action: {})
                ],
                suggestion: "Add a note or start a targeted payment",
                onSend: {},
                autoFocusTextField: true
            )
        }
    }
}

private struct DebugChatModalStateView: View {
    @State private var composerText = "Split utilities 90000"
    @State private var isKeyboardVisible = false
    @State private var keyboardScrollAnimation: Animation = .easeOut(duration: 0.2)
    @State private var pendingIntent = DebugUIStateFixtures.chatModalIntent()
    @State private var showIntentSheet = false

    var body: some View {
        MoneyChatScreenScaffold(
            title: "Aziza",
            isInitialLoading: false,
            itemCount: 2,
            bottomAnchorId: "debug-chat-modal-bottom",
            isKeyboardVisible: $isKeyboardVisible,
            keyboardScrollAnimation: $keyboardScrollAnimation,
            onBack: {}
        ) {
            Image(systemName: "ellipsis.circle")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.primary)
                .appToolbarGlassIconStyle()
        } contextCard: {
            MoneyChatContextCard(
                icon: "person.2.fill",
                title: "Shared balance",
                subtitle: "One open item and one settled payment in this thread",
                value: MoneyCodec.currencyString(fromMinorUnits: -90000, code: "UZS"),
                tone: .caution
            )
        } content: {
            LazyVStack(spacing: 12) {
                MoneyFlowTimeline(steps: [
                    .init(id: "expense", title: "Expense", isDone: true, isCurrent: false),
                    .init(id: "review", title: "Review", isDone: false, isCurrent: true),
                    .init(id: "pay", title: "Pay", isDone: false, isCurrent: false)
                ])

                MoneyChatBubble(
                    senderLabel: nil,
                    avatarText: nil,
                    title: "March Utilities",
                    amount: MoneyCodec.currencyString(fromMinorUnits: 90000, code: "UZS"),
                    detail: MoneyChatDetail(
                        text: "You still owe 90,000 UZS on this finalized expense.",
                        tone: .negative
                    ),
                    meta: "Targeted payment is available for this item.",
                    status: "OPEN",
                    badge: "EXPENSE",
                    cardType: .expense,
                    cardStatus: .finalized,
                    participantTags: [
                        .init(id: 11, name: "You", isCurrentUser: true),
                        .init(id: 17, name: "Aziza", isCurrentUser: false)
                    ],
                    compactParticipantTags: [],
                    timestamp: "10:15",
                    isOutgoing: true
                )

                MoneyChatBubble(
                    senderLabel: "Aziza",
                    avatarText: "AK",
                    title: "Office Lunch",
                    amount: MoneyCodec.currencyString(fromMinorUnits: 64000, code: "UZS"),
                    detail: MoneyChatDetail(
                        text: "Settled in full after the last transfer.",
                        tone: .positive
                    ),
                    meta: "Receipt archived and timeline updated.",
                    status: "SETTLED",
                    badge: "DEBT",
                    cardType: .debt,
                    cardStatus: .settled,
                    participantTags: [],
                    compactParticipantTags: [
                        .init(id: 11, name: "You", isCurrentUser: true),
                        .init(id: 17, name: "Aziza", isCurrentUser: false)
                    ],
                    timestamp: "Yesterday",
                    isOutgoing: false
                )
            }
        } composer: {
            MoneyChatComposer(
                text: $composerText,
                menuActions: [
                    MoneyChatComposerAction(title: "create_expense_button".localized, systemImage: "receipt.fill", action: {}),
                    MoneyChatComposerAction(title: "create_debt_button".localized, systemImage: "banknote.fill", action: {})
                ],
                suggestion: "Add a note or start a targeted payment",
                onSend: {}
            )
        }
        .sheet(isPresented: $showIntentSheet) {
            ChatIntentSheet(
                intent: Binding(
                    get: { pendingIntent },
                    set: { pendingIntent = $0 }
                ),
                members: [],
                currentUserId: DebugUIStateFixtures.debugUser.id,
                isSubmitting: false,
                onConfirm: {},
                onCancel: { showIntentSheet = false }
            )
        }
        .onAppear {
            showIntentSheet = true
        }
    }
}

private struct DebugChatLoadingStateView: View {
    @State private var composerText = ""
    @State private var isKeyboardVisible = false
    @State private var keyboardScrollAnimation: Animation = .easeOut(duration: 0.2)

    var body: some View {
        MoneyChatScreenScaffold(
            title: "Aziza",
            isInitialLoading: true,
            itemCount: 0,
            bottomAnchorId: "debug-chat-loading-bottom",
            isKeyboardVisible: $isKeyboardVisible,
            keyboardScrollAnimation: $keyboardScrollAnimation,
            onBack: {}
        ) {
            Image(systemName: "ellipsis.circle")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.primary)
                .appToolbarGlassIconStyle()
        } contextCard: {
            MoneyChatContextCard(
                icon: "person.2.fill",
                title: "Shared balance",
                subtitle: "Loading latest obligations",
                value: MoneyCodec.currencyString(fromMinorUnits: 0, code: "UZS"),
                tone: .neutral
            )
        } content: {
            EmptyView()
        } composer: {
            MoneyChatComposer(
                text: $composerText,
                menuActions: [],
                suggestion: "chat_no_activity_desc".localized,
                onSend: {}
            )
        }
    }
}

private struct DebugChatEmptyThreadStateView: View {
    @State private var composerText = ""
    @State private var isKeyboardVisible = false
    @State private var keyboardScrollAnimation: Animation = .easeOut(duration: 0.2)

    var body: some View {
        MoneyChatScreenScaffold(
            title: "Aziza",
            isInitialLoading: false,
            itemCount: 0,
            bottomAnchorId: "debug-chat-bottom",
            isKeyboardVisible: $isKeyboardVisible,
            keyboardScrollAnimation: $keyboardScrollAnimation,
            onBack: {}
        ) {
            Image(systemName: "ellipsis.circle")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.primary)
                .appToolbarGlassIconStyle()
        } contextCard: {
            MoneyChatContextCard(
                icon: "person.2.fill",
                title: "Shared balance",
                subtitle: "No open obligations yet",
                value: MoneyCodec.currencyString(fromMinorUnits: 0, code: "UZS"),
                tone: .neutral
            )
        } content: {
            MoneyChatEmptyState(
                title: "ui_state_chat_empty_heading".localized,
                subtitle: "ui_state_chat_empty_body".localized
            )
            .padding(.top, 48)
        } composer: {
            MoneyChatComposer(
                text: $composerText,
                menuActions: [
                    MoneyChatComposerAction(title: "create_expense_button".localized, systemImage: "receipt.fill", action: {}),
                    MoneyChatComposerAction(title: "create_debt_button".localized, systemImage: "banknote.fill", action: {})
                ],
                suggestion: "chat_no_activity_desc".localized,
                onSend: {}
            )
        }
    }
}

private struct DebugGroupChatTimelineContent: View {
    var body: some View {
        LazyVStack(spacing: 12) {
            MoneyFlowTimeline(steps: [
                .init(id: "draft", title: "Draft", isDone: true, isCurrent: false),
                .init(id: "review", title: "Review", isDone: false, isCurrent: true),
                .init(id: "settle", title: "Settle", isDone: false, isCurrent: false)
            ])

            MoneyChatBubble(
                senderLabel: "Aziza",
                avatarText: "AK",
                title: "March Utilities",
                amount: MoneyCodec.currencyString(fromMinorUnits: 115000, code: "UZS"),
                detail: MoneyChatDetail(
                    text: "You owe 45,000 UZS after the split was finalized.",
                    tone: .negative
                ),
                meta: "Equal split across Kamola, Aziza, and Jasur.",
                status: "OPEN",
                badge: "EXPENSE",
                cardType: .expense,
                cardStatus: .finalized,
                participantTags: [
                    .init(id: 11, name: "You", isCurrentUser: true),
                    .init(id: 17, name: "Aziza", isCurrentUser: false),
                    .init(id: 19, name: "Jasur", isCurrentUser: false)
                ],
                compactParticipantTags: [],
                timestamp: "Today",
                isOutgoing: false
            )

            MoneyChatBubble(
                senderLabel: nil,
                avatarText: "KR",
                title: "Water Delivery",
                amount: MoneyCodec.currencyString(fromMinorUnits: 30000, code: "UZS"),
                detail: MoneyChatDetail(
                    text: "Draft saved while the group confirms custom shares.",
                    tone: .neutral
                ),
                meta: "Bundle draft includes two household expenses.",
                status: "DRAFT",
                badge: "BUNDLE",
                cardType: .bundle,
                cardStatus: .draft,
                participantTags: [],
                compactParticipantTags: [
                    .init(id: 11, name: "You", isCurrentUser: true),
                    .init(id: 17, name: "Aziza", isCurrentUser: false),
                    .init(id: 19, name: "Jasur", isCurrentUser: false)
                ],
                timestamp: "09:20",
                isOutgoing: true
            )
        }
    }
}

private struct DebugGroupChatThreadStateView: View {
    @State private var composerText = ""
    @State private var isKeyboardVisible = false
    @State private var keyboardScrollAnimation: Animation = .easeOut(duration: 0.2)

    var body: some View {
        MoneyChatScreenScaffold(
            title: "Roommates",
            isInitialLoading: false,
            itemCount: 2,
            bottomAnchorId: "debug-group-chat-thread-bottom",
            isKeyboardVisible: $isKeyboardVisible,
            keyboardScrollAnimation: $keyboardScrollAnimation,
            onBack: {}
        ) {
            Image(systemName: "ellipsis")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.primary)
                .appToolbarGlassIconStyle()
        } contextCard: {
            MoneyChatContextCard(
                icon: "person.3.fill",
                title: "Roommates",
                subtitle: "Two open obligations across three members",
                value: MoneyCodec.currencyString(fromMinorUnits: -115000, code: "UZS"),
                tone: .caution
            )
        } content: {
            DebugGroupChatTimelineContent()
        } composer: {
            MoneyChatComposer(
                text: $composerText,
                menuActions: [
                    MoneyChatComposerAction(title: "menu_new_expense".localized, systemImage: "cart.fill", action: {}),
                    MoneyChatComposerAction(title: "menu_new_debt".localized, systemImage: "banknote.fill", action: {}),
                    MoneyChatComposerAction(title: "menu_new_bundle".localized, systemImage: "square.stack.3d.up.fill", action: {})
                ],
                suggestion: "Add a note or prepare the next split",
                onSend: {}
            )
        }
    }
}

private struct DebugGroupChatLoadingStateView: View {
    @State private var composerText = ""
    @State private var isKeyboardVisible = false
    @State private var keyboardScrollAnimation: Animation = .easeOut(duration: 0.2)

    var body: some View {
        MoneyChatScreenScaffold(
            title: "Roommates",
            isInitialLoading: true,
            itemCount: 0,
            bottomAnchorId: "debug-group-chat-loading-bottom",
            isKeyboardVisible: $isKeyboardVisible,
            keyboardScrollAnimation: $keyboardScrollAnimation,
            onBack: {}
        ) {
            Image(systemName: "ellipsis")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.primary)
                .appToolbarGlassIconStyle()
        } contextCard: {
            MoneyChatContextCard(
                icon: "person.3.fill",
                title: "Roommates",
                subtitle: "Loading obligations for the group thread",
                value: MoneyCodec.currencyString(fromMinorUnits: 0, code: "UZS"),
                tone: .neutral
            )
        } content: {
            EmptyView()
        } composer: {
            MoneyChatComposer(
                text: $composerText,
                menuActions: [],
                suggestion: "subtitle_no_activity".localized,
                onSend: {}
            )
        }
    }
}

private struct DebugGroupChatEmptyThreadStateView: View {
    @State private var composerText = ""
    @State private var isKeyboardVisible = false
    @State private var keyboardScrollAnimation: Animation = .easeOut(duration: 0.2)

    var body: some View {
        MoneyChatScreenScaffold(
            title: "Roommates",
            isInitialLoading: false,
            itemCount: 0,
            bottomAnchorId: "debug-group-chat-empty-bottom",
            isKeyboardVisible: $isKeyboardVisible,
            keyboardScrollAnimation: $keyboardScrollAnimation,
            onBack: {}
        ) {
            Image(systemName: "ellipsis")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.primary)
                .appToolbarGlassIconStyle()
        } contextCard: {
            MoneyChatContextCard(
                icon: "person.3.fill",
                title: "Roommates",
                subtitle: "No open obligations yet",
                value: MoneyCodec.currencyString(fromMinorUnits: 0, code: "UZS"),
                tone: .neutral
            )
        } content: {
            MoneyChatEmptyState(
                title: "chat_no_activity".localized,
                subtitle: "subtitle_no_activity".localized
            )
            .padding(.top, 48)
        } composer: {
            MoneyChatComposer(
                text: $composerText,
                menuActions: [
                    MoneyChatComposerAction(title: "menu_new_expense".localized, systemImage: "cart.fill", action: {}),
                    MoneyChatComposerAction(title: "menu_new_debt".localized, systemImage: "banknote.fill", action: {}),
                    MoneyChatComposerAction(title: "menu_new_bundle".localized, systemImage: "square.stack.3d.up.fill", action: {})
                ],
                suggestion: "subtitle_no_activity".localized,
                onSend: {}
            )
        }
    }
}

private struct DebugGroupChatKeyboardStateView: View {
    @State private var composerText = ""
    @State private var isKeyboardVisible = false
    @State private var keyboardScrollAnimation: Animation = .easeOut(duration: 0.2)

    var body: some View {
        MoneyChatScreenScaffold(
            title: "Roommates",
            isInitialLoading: false,
            itemCount: 2,
            bottomAnchorId: "debug-group-chat-keyboard-bottom",
            isKeyboardVisible: $isKeyboardVisible,
            keyboardScrollAnimation: $keyboardScrollAnimation,
            onBack: {}
        ) {
            Image(systemName: "ellipsis")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.primary)
                .appToolbarGlassIconStyle()
        } contextCard: {
            MoneyChatContextCard(
                icon: "person.3.fill",
                title: "Roommates",
                subtitle: "Two open obligations across three members",
                value: MoneyCodec.currencyString(fromMinorUnits: -115000, code: "UZS"),
                tone: .caution
            )
        } content: {
            DebugGroupChatTimelineContent()
        } composer: {
            MoneyChatComposer(
                text: $composerText,
                menuActions: [
                    MoneyChatComposerAction(title: "menu_new_expense".localized, systemImage: "cart.fill", action: {}),
                    MoneyChatComposerAction(title: "menu_new_debt".localized, systemImage: "banknote.fill", action: {}),
                    MoneyChatComposerAction(title: "menu_new_bundle".localized, systemImage: "square.stack.3d.up.fill", action: {})
                ],
                suggestion: "Add a note or prepare the next split",
                onSend: {},
                autoFocusTextField: true
            )
        }
    }
}

private struct DebugGroupChatModalStateView: View {
    @State private var composerText = "Split internet and utilities"
    @State private var isKeyboardVisible = false
    @State private var keyboardScrollAnimation: Animation = .easeOut(duration: 0.2)
    @State private var pendingIntent = DebugUIStateFixtures.groupChatModalIntent()
    @State private var showIntentSheet = false

    var body: some View {
        MoneyChatScreenScaffold(
            title: "Roommates",
            isInitialLoading: false,
            itemCount: 2,
            bottomAnchorId: "debug-group-chat-modal-bottom",
            isKeyboardVisible: $isKeyboardVisible,
            keyboardScrollAnimation: $keyboardScrollAnimation,
            onBack: {}
        ) {
            Image(systemName: "ellipsis")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.primary)
                .appToolbarGlassIconStyle()
        } contextCard: {
            MoneyChatContextCard(
                icon: "person.3.fill",
                title: "Roommates",
                subtitle: "Two open obligations across three members",
                value: MoneyCodec.currencyString(fromMinorUnits: -115000, code: "UZS"),
                tone: .caution
            )
        } content: {
            DebugGroupChatTimelineContent()
        } composer: {
            MoneyChatComposer(
                text: $composerText,
                menuActions: [
                    MoneyChatComposerAction(title: "menu_new_expense".localized, systemImage: "cart.fill", action: {}),
                    MoneyChatComposerAction(title: "menu_new_debt".localized, systemImage: "banknote.fill", action: {}),
                    MoneyChatComposerAction(title: "menu_new_bundle".localized, systemImage: "square.stack.3d.up.fill", action: {})
                ],
                suggestion: "Add a note or prepare the next split",
                onSend: {}
            )
        }
        .sheet(isPresented: $showIntentSheet) {
            ChatIntentSheet(
                intent: Binding(
                    get: { pendingIntent },
                    set: { pendingIntent = $0 }
                ),
                members: DebugUIStateFixtures.groupMembers,
                currentUserId: DebugUIStateFixtures.debugUser.id,
                isSubmitting: false,
                onConfirm: {},
                onCancel: { showIntentSheet = false }
            )
        }
        .onAppear {
            showIntentSheet = true
        }
    }
}

private enum DebugUIStateFixtures {
    static let debugUser = User(
        id: 11,
        phone: "+998901234567",
        firstName: "Kamola",
        lastName: "Rasulova",
        role: "member",
        status: .active
    )

    static let groupMembers: [GroupMember] = decode(
        """
        [
          {
            "user_id": 17,
            "full_name": "Aziza Karimova",
            "role": "member",
            "status": "active"
          },
          {
            "user_id": 19,
            "full_name": "Jasur Tursunov",
            "role": "member",
            "status": "active"
          }
        ]
        """
    )

    static let syncedContacts: [Contact] = decode(
        """
        [
          {
            "id": 201,
            "first_name": "Aziza",
            "last_name": "Karimova",
            "phone": "+998901112233"
          },
          {
            "id": 202,
            "first_name": "Jasur",
            "last_name": "Tursunov",
            "phone": "+998909998877"
          }
        ]
        """
    )

    static let chatPairs: [Pair] = decode(
        """
        [
          {
            "id": 401,
            "user_min_id": 11,
            "user_max_id": 17,
            "other": {
              "id": 17,
              "full_name": "Aziza Karimova"
            },
            "current_user_owes_by_currency": {
              "UZS": 640000
            },
            "current_user_takes_by_currency": {},
            "updated_at": "2026-03-10T08:15:00Z"
          },
          {
            "id": 402,
            "user_min_id": 11,
            "user_max_id": 19,
            "other": {
              "id": 19,
              "full_name": "Jasur Tursunov"
            },
            "current_user_owes_by_currency": {},
            "current_user_takes_by_currency": {
              "USD": 1850
            },
            "updated_at": "2026-03-09T19:25:00Z"
          }
        ]
        """
    )

    static let chatGroups: [AppGroup] = decode(
        """
        [
          {
            "id": 701,
            "title": "Apartment",
            "description": "Rent, utilities, groceries",
            "status": "active",
            "owner_id": 11,
            "current_user_owes_by_currency": {
              "UZS": 1250000
            },
            "current_user_takes_by_currency": {},
            "members": [
              {
                "user_id": 11,
                "full_name": "Kamola Rasulova",
                "role": "owner",
                "status": "active"
              },
              {
                "user_id": 17,
                "full_name": "Aziza Karimova",
                "role": "member",
                "status": "active"
              }
            ]
          },
          {
            "id": 702,
            "title": "Road Trip",
            "description": "Fuel and food",
            "status": "active",
            "owner_id": 17,
            "current_user_owes_by_currency": {},
            "current_user_takes_by_currency": {
              "USD": 4500
            },
            "members": [
              {
                "user_id": 11,
                "full_name": "Kamola Rasulova",
                "role": "member",
                "status": "active"
              },
              {
                "user_id": 19,
                "full_name": "Jasur Tursunov",
                "role": "member",
                "status": "active"
              }
            ]
          }
        ]
        """
    )

    static let groupDetailMembers: [GroupMember] = decode(
        """
        [
          {
            "user_id": 11,
            "full_name": "Kamola Rasulova",
            "role": "owner",
            "status": "active"
          },
          {
            "user_id": 17,
            "full_name": "Aziza Karimova",
            "role": "member",
            "status": "active"
          },
          {
            "user_id": 19,
            "full_name": "Jasur Tursunov",
            "role": "member",
            "status": "active"
          }
        ]
        """
    )

    static let groupDetailGroup: AppGroup = decode(
        """
        {
          "id": 42,
          "title": "Studio Board",
          "description": "Shared purchases, rent advances, and team supplies",
          "status": "active",
          "owner_id": 11,
          "current_user_owes_sum": 273333,
          "current_user_takes_sum": 0,
          "created_at": "2026-03-02T10:00:00Z",
          "members": [
            {
              "user_id": 11,
              "full_name": "Kamola Rasulova",
              "role": "owner",
              "status": "active"
            },
            {
              "user_id": 17,
              "full_name": "Aziza Karimova",
              "role": "member",
              "status": "active"
            },
            {
              "user_id": 19,
              "full_name": "Jasur Tursunov",
              "role": "member",
              "status": "active"
            }
          ]
        }
        """
    )

    static let groupDetailEmptyGroup: AppGroup = decode(
        """
        {
          "id": 43,
          "title": "New Workshop",
          "description": "Waiting for the first members and ledger items",
          "status": "active",
          "owner_id": 11,
          "current_user_owes_sum": 0,
          "current_user_takes_sum": 0,
          "created_at": "2026-03-10T08:00:00Z",
          "members": []
        }
        """
    )

    static let groupDetailDebts: [Debt] = decode(
        """
        [
          {
            "id": 7701,
            "scope_type": "group",
            "scope_id": 42,
            "creator_id": 17,
            "borrower_id": 11,
            "title": "Advance Rent",
            "status": "active",
            "mode": "collect_only",
            "per_member_amount": "3200",
            "created_at": "2026-03-07T11:30:00Z"
          },
          {
            "id": 7702,
            "scope_type": "group",
            "scope_id": 42,
            "creator_id": 19,
            "borrower_id": 11,
            "title": "Taxi Reimbursement",
            "status": "settled",
            "mode": "collect_only",
            "per_member_amount": "1600",
            "created_at": "2026-03-05T09:10:00Z"
          }
        ]
        """
    )

    static let bundleAddItemsExpenses: [Expense] = decode(
        """
        [
          {
            "id": 9001,
            "scope_type": "group",
            "scope_id": 42,
            "creator_id": 11,
            "bundle_id": 501,
            "title": "Printer Toner",
            "status": "draft",
            "split_type": "equal",
            "planned_amount": 850000,
            "total_paid": 850000,
            "participants": [11, 17]
          },
          {
            "id": 9002,
            "scope_type": "group",
            "scope_id": 42,
            "creator_id": 17,
            "title": "Desk Lamps",
            "status": "finalized",
            "split_type": "equal",
            "planned_amount": 420000,
            "total_paid": 420000,
            "participants": [11, 17, 19]
          },
          {
            "id": 9003,
            "scope_type": "group",
            "scope_id": 42,
            "creator_id": 19,
            "title": "Whiteboard Markers",
            "status": "settled",
            "split_type": "equal",
            "planned_amount": 160000,
            "total_paid": 160000,
            "participants": [11, 19]
          }
        ]
        """
    )

    static let bundleAddItemsBundle: ExpenseBundle = decode(
        """
        {
          "id": 501,
          "group_id": 42,
          "creator_id": 11,
          "title": "Office Setup",
          "note": "Shared purchases for the studio",
          "status": "draft",
          "created_at": "2026-03-10T09:00:00Z",
          "expenses": [
            {
              "id": 9001,
              "scope_type": "group",
              "scope_id": 42,
              "creator_id": 11,
              "bundle_id": 501,
              "title": "Printer Toner",
              "status": "draft",
              "split_type": "equal",
              "planned_amount": 850000,
              "total_paid": 850000,
              "participants": [11, 17]
            }
          ],
          "summary": {
            "expenses_count": 1,
            "total_planned_amount": 850000,
            "total_paid": 850000,
            "currency_code": "UZS"
          }
        }
        """
    )

    static let bundleDetailBundle: ExpenseBundle = decode(
        """
        {
          "id": 502,
          "group_id": 42,
          "creator_id": 11,
          "title": "Studio Refresh",
          "note": "Lighting, storage, and meeting supplies",
          "status": "finalized",
          "finalized_at": "2026-03-09T18:30:00Z",
          "created_at": "2026-03-08T09:15:00Z",
          "expenses": [
            {
              "id": 9101,
              "scope_type": "group",
              "scope_id": 42,
              "creator_id": 11,
              "bundle_id": 502,
              "title": "Floor Lamp",
              "status": "finalized",
              "split_type": "equal",
              "planned_amount": 540000,
              "total_paid": 540000,
              "participants": [11, 17, 19]
            },
            {
              "id": 9102,
              "scope_type": "group",
              "scope_id": 42,
              "creator_id": 17,
              "bundle_id": 502,
              "title": "Storage Bins",
              "status": "finalized",
              "split_type": "equal",
              "planned_amount": 280000,
              "total_paid": 280000,
              "participants": [11, 17]
            }
          ],
          "summary": {
            "expenses_count": 2,
            "total_planned_amount": 820000,
            "total_paid": 820000,
            "currency_code": "UZS"
          }
        }
        """
    )

    static let bundleDetailEmptyBundle: ExpenseBundle = decode(
        """
        {
          "id": 503,
          "group_id": 42,
          "creator_id": 11,
          "title": "Workshop Starter Pack",
          "note": "Waiting for the first expense to be attached",
          "status": "draft",
          "created_at": "2026-03-10T07:45:00Z",
          "expenses": [],
          "summary": {
            "expenses_count": 0,
            "total_planned_amount": 0,
            "total_paid": 0,
            "currency_code": "UZS"
          }
        }
        """
    )

    static let bundleDetailObligations: [ObligationSnapshot] = decode(
        """
        [
          {
            "id": 9901,
            "creditor_id": 17,
            "debtor_id": 11,
            "from_user_id": 11,
            "to_user_id": 17,
            "currency_code": "UZS",
            "amount": 273333,
            "amount_paid": 0,
            "remaining_amount": 273333,
            "status": "open",
            "created_at": "2026-03-09T18:35:00Z"
          }
        ]
        """
    )

    static let previewResult: PayPreviewResult = decode(
        """
        {
          "allocations": [
            {
              "obligation_id": 4101,
              "source_type": "expense",
              "source_id": 2201,
              "creditor_id": 17,
              "remaining_before": 90000,
              "allocate_amount": 90000,
              "remaining_after": 0
            },
            {
              "obligation_id": 4102,
              "source_type": "debt",
              "source_id": 311,
              "creditor_id": 19,
              "remaining_before": 35000,
              "allocate_amount": 25000,
              "remaining_after": 10000
            }
          ],
          "total_allocated": 115000,
          "amount_left": 5000,
          "source_currency_code": "USD",
          "pay_currency_code": "UZS",
          "fx_rate": "12850.00"
        }
        """
    )

    static let externalPendingIntent: ExternalPaymentIntent = decode(
        """
        {
          "id": "pi_debug_001",
          "method": "local_redirect",
          "status": "pending",
          "mode": "target",
          "scope_type": "pair",
          "scope_id": 11,
          "amount": 115000,
          "pay_currency_code": "UZS",
          "source_currency_code": "UZS",
          "next_action": {
            "type": "redirect",
            "url": "https://example.com/pay/pi_debug_001"
          }
        }
        """
    )

    static let activityDefaultItems: [MeBalanceItem] = decode(
        """
        [
          {
            "obligation_id": 4101,
            "type": "pay",
            "title": "March Utilities",
            "source": {
              "type": "expense",
              "id": 2201,
              "title": "March Utilities",
              "currency_code": "UZS"
            },
            "scope": {
              "type": "group",
              "id": 42,
              "title": "Roommates"
            },
            "counterparty": {
              "user_id": 17,
              "full_name": "Aziza Karimova"
            },
            "amounts": {
              "total": "115000",
              "remaining": "90000",
              "paid": "25000",
              "currency_code": "UZS"
            },
            "status": "open",
            "created_at": "2026-03-09T10:15:00Z"
          },
          {
            "obligation_id": 5102,
            "type": "receive",
            "title": "Office Lunch",
            "source": {
              "type": "expense",
              "id": 2202,
              "title": "Office Lunch",
              "currency_code": "UZS"
            },
            "scope": {
              "type": "pair",
              "id": 51,
              "title": "Jasur"
            },
            "counterparty": {
              "user_id": 19,
              "full_name": "Jasur Tursunov"
            },
            "amounts": {
              "total": "64000",
              "remaining": "0",
              "paid": "64000",
              "currency_code": "UZS"
            },
            "status": "settled",
            "created_at": "2026-03-08T14:30:00Z"
          }
        ]
        """
    )

    static let homeUser = User(
        id: 11,
        phone: "+998901234567",
        firstName: "Kamola",
        lastName: "Rasulova",
        role: "member",
        status: .active,
        currentPay: 90000,
        currentReceive: 64000,
        currentPayByCurrency: ["UZS": 90000],
        currentReceiveByCurrency: ["UZS": 64000],
        overallByViewCurrency: ["UZS": -26000],
        selectedCurrencyCode: "UZS"
    )

    static let homeEmptyUser = User(
        id: 11,
        phone: "+998901234567",
        firstName: "Kamola",
        lastName: "Rasulova",
        role: "member",
        status: .active,
        currentPay: 0,
        currentReceive: 0,
        currentPayByCurrency: [:],
        currentReceiveByCurrency: [:],
        overallByViewCurrency: [:],
        selectedCurrencyCode: "UZS"
    )

    @MainActor
    static func debugAppState(user: User = debugUser) -> AppState {
        let appState = AppState()
        appState.currentUser = user
        appState.isLoggedIn = true
        appState.isOnboardingComplete = true
        return appState
    }

    @MainActor
    static func activityDefaultViewModel() -> ActivityViewModel {
        let viewModel = ActivityViewModel()
        let payObligation = activityDefaultItems[0].asObligation(
            direction: .pay,
            fallbackId: 1,
            fallbackDate: "2026-03-09T10:15:00Z"
        )
        let receiveObligation = activityDefaultItems[1].asObligation(
            direction: .receive,
            fallbackId: 2,
            fallbackDate: "2026-03-08T14:30:00Z"
        )
        viewModel.applyDebugSnapshot(
            obligations: [payObligation, receiveObligation],
            itemLookup: [
                payObligation.id: activityDefaultItems[0],
                receiveObligation.id: activityDefaultItems[1]
            ]
        )
        return viewModel
    }

    @MainActor
    static func homeDefaultViewModel() -> HomeViewModel {
        let viewModel = HomeViewModel()
        let payObligation = activityDefaultItems[0].asObligation(
            direction: .pay,
            fallbackId: 1,
            fallbackDate: "2026-03-09T10:15:00Z"
        )
        let receiveObligation = activityDefaultItems[1].asObligation(
            direction: .receive,
            fallbackId: 2,
            fallbackDate: "2026-03-08T14:30:00Z"
        )
        viewModel.updateStats(currentUser: homeUser)
        viewModel.applyDebugSnapshot(
            obligations: [payObligation, receiveObligation],
            balanceItemByObligationID: [
                payObligation.id: activityDefaultItems[0],
                receiveObligation.id: activityDefaultItems[1]
            ],
            stats: viewModel.stats
        )
        return viewModel
    }

    @MainActor
    static func homeEmptyViewModel() -> HomeViewModel {
        let viewModel = HomeViewModel()
        viewModel.updateStats(currentUser: homeEmptyUser)
        viewModel.applyDebugSnapshot(
            obligations: [],
            stats: viewModel.stats
        )
        return viewModel
    }

    @MainActor
    static func homeErrorViewModel() -> HomeViewModel {
        let viewModel = HomeViewModel()
        viewModel.updateStats(currentUser: homeUser)
        viewModel.applyDebugSnapshot(
            obligations: [],
            activityErrorMessage: "ui_state_home_error_message".localized,
            stats: viewModel.stats
        )
        return viewModel
    }

    @MainActor
    static func homeLoadingViewModel() -> HomeViewModel {
        let viewModel = HomeViewModel()
        viewModel.updateStats(currentUser: homeUser)
        viewModel.applyDebugSnapshot(
            obligations: [],
            isLoadingActivity: true,
            stats: viewModel.stats
        )
        return viewModel
    }

    @MainActor
    static func homeDefaultPairsViewModel() -> PairsViewModel {
        chatsDefaultPairsViewModel()
    }

    @MainActor
    static func homeEmptyPairsViewModel() -> PairsViewModel {
        chatsEmptyPairsViewModel()
    }

    @MainActor
    static func homeLoadingPairsViewModel() -> PairsViewModel {
        chatsLoadingPairsViewModel()
    }

    static func chatModalIntent() -> ChatIntent {
        ChatIntent(
            type: .expense,
            amount: 90000,
            currency: "UZS",
            title: "March Utilities",
            rawText: "Split utilities 90000 UZS with Aziza",
            counterpartyName: "Aziza Karimova",
            counterpartyId: 17,
            participantIds: [17],
            isBorrowerCurrentUser: true,
            debtMode: .repayExact,
            debtSplitType: .equal,
            debtCustomAmounts: [:]
        )
    }

    static func groupChatModalIntent() -> ChatIntent {
        ChatIntent(
            type: .expense,
            amount: 115000,
            currency: "UZS",
            title: "March Utilities",
            rawText: "Split internet and utilities 115000 UZS among the roommates",
            counterpartyName: nil,
            counterpartyId: nil,
            participantIds: [17, 19],
            isBorrowerCurrentUser: true,
            debtMode: .repayExact,
            debtSplitType: .equal,
            debtCustomAmounts: [:]
        )
    }

    @MainActor
    static func activityLoadingViewModel() -> ActivityViewModel {
        let viewModel = ActivityViewModel()
        viewModel.isLoading = true
        return viewModel
    }

    @MainActor
    static func activityEmptyViewModel() -> ActivityViewModel {
        ActivityViewModel()
    }

    @MainActor
    static func activityErrorViewModel() -> ActivityViewModel {
        let viewModel = ActivityViewModel()
        viewModel.errorMessage = "ui_state_activity_error_message".localized
        return viewModel
    }

    @MainActor
    static func activityFailureViewModel() -> ActivityViewModel {
        let viewModel = activityDefaultViewModel()
        viewModel.exportErrorMessage = "ui_state_activity_failure_message".localized
        return viewModel
    }

    static func activityQuickPaySeed(autoFocusAmountField: Bool = false) -> ActivityViewDebugSeed.QuickPaySeed {
        ActivityViewDebugSeed.QuickPaySeed(
            scope: .group(42),
            target: PayTarget(sourceType: .expense, sourceId: 2201),
            defaultAmount: 90000,
            defaultPayCurrencyCode: "UZS",
            defaultSourceCurrencyCode: "UZS",
            autoFocusAmountField: autoFocusAmountField
        )
    }

    static func activityExportDebugFileURL() -> URL {
        let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent("activity-debug-export.csv")
        if !FileManager.default.fileExists(atPath: fileURL.path) {
            let contents = """
            date,title,amount,currency,status
            2026-03-09,March Utilities,90000,UZS,open
            2026-03-08,Office Lunch,64000,UZS,settled
            """
            try? contents.write(to: fileURL, atomically: true, encoding: .utf8)
        }
        return fileURL
    }

    @MainActor
    static func createGroupDraftViewModel() -> GroupsViewModel {
        GroupsViewModel()
    }

    @MainActor
    static func createGroupErrorViewModel() -> GroupsViewModel {
        let viewModel = GroupsViewModel()
        viewModel.errorMessage = "ui_state_create_group_error_message".localized
        return viewModel
    }

    @MainActor
    static func createGroupPendingViewModel() -> GroupsViewModel {
        let viewModel = GroupsViewModel()
        viewModel.isLoading = true
        return viewModel
    }

    @MainActor
    static func createBundleDraftViewModel() -> BundlesViewModel {
        BundlesViewModel(groupId: 42)
    }

    @MainActor
    static func createBundleErrorViewModel() -> BundlesViewModel {
        let viewModel = BundlesViewModel(groupId: 42)
        viewModel.errorMessage = "ui_state_create_bundle_error_message".localized
        return viewModel
    }

    @MainActor
    static func createBundlePendingViewModel() -> BundlesViewModel {
        let viewModel = BundlesViewModel(groupId: 42)
        viewModel.isLoading = true
        return viewModel
    }

    @MainActor
    static func authPhoneViewModel() -> AuthViewModel {
        let viewModel = AuthViewModel()
        viewModel.currentStep = 1
        viewModel.setPhoneDigits(from: "901234567")
        viewModel.errorMessage = nil
        return viewModel
    }

    @MainActor
    static func authPhoneEmptyViewModel() -> AuthViewModel {
        let viewModel = AuthViewModel()
        viewModel.currentStep = 1
        viewModel.setPhoneDigits(from: "")
        viewModel.errorMessage = nil
        return viewModel
    }

    @MainActor
    static func authPhoneErrorViewModel() -> AuthViewModel {
        let viewModel = AuthViewModel()
        viewModel.currentStep = 1
        viewModel.setPhoneDigits(from: "90123")
        viewModel.errorMessage = "ui_state_auth_phone_error_message".localized
        return viewModel
    }

    @MainActor
    static func authPhoneLoadingViewModel() -> AuthViewModel {
        let viewModel = AuthViewModel()
        viewModel.currentStep = 1
        viewModel.setPhoneDigits(from: "901234567")
        viewModel.isLoading = true
        viewModel.errorMessage = nil
        return viewModel
    }

    @MainActor
    static func authOTPViewModel() -> AuthViewModel {
        let viewModel = AuthViewModel()
        viewModel.currentStep = 2
        viewModel.phone = "901234567"
        viewModel.setOTPCode(from: "123456")
        viewModel.errorMessage = nil
        return viewModel
    }

    @MainActor
    static func authOTPEmptyViewModel() -> AuthViewModel {
        let viewModel = AuthViewModel()
        viewModel.currentStep = 2
        viewModel.phone = "901234567"
        viewModel.setOTPCode(from: "")
        viewModel.errorMessage = nil
        return viewModel
    }

    @MainActor
    static func authOTPErrorViewModel() -> AuthViewModel {
        let viewModel = AuthViewModel()
        viewModel.currentStep = 2
        viewModel.phone = "901234567"
        viewModel.setOTPCode(from: "1234")
        viewModel.errorMessage = "ui_state_auth_otp_error_message".localized
        return viewModel
    }

    @MainActor
    static func authOTPLoadingViewModel() -> AuthViewModel {
        let viewModel = AuthViewModel()
        viewModel.currentStep = 2
        viewModel.phone = "901234567"
        viewModel.setOTPCode(from: "123456")
        viewModel.isLoading = true
        viewModel.errorMessage = nil
        return viewModel
    }

    @MainActor
    static func authProfileSetupViewModel() -> AuthViewModel {
        let viewModel = AuthViewModel()
        viewModel.currentStep = 3
        viewModel.fullName = "Kamola Rasulova"
        viewModel.errorMessage = nil
        return viewModel
    }

    @MainActor
    static func authProfileSetupEmptyViewModel() -> AuthViewModel {
        let viewModel = AuthViewModel()
        viewModel.currentStep = 3
        viewModel.fullName = ""
        viewModel.errorMessage = nil
        return viewModel
    }

    @MainActor
    static func authProfileSetupErrorViewModel() -> AuthViewModel {
        let viewModel = AuthViewModel()
        viewModel.currentStep = 3
        viewModel.fullName = "Kamola Rasulova"
        viewModel.errorMessage = "error_update_profile".localized
        return viewModel
    }

    @MainActor
    static func authProfileSetupLoadingViewModel() -> AuthViewModel {
        let viewModel = AuthViewModel()
        viewModel.currentStep = 3
        viewModel.fullName = "Kamola Rasulova"
        viewModel.isLoading = true
        viewModel.errorMessage = nil
        return viewModel
    }

    @MainActor
    static func authContactsSyncViewModel() -> AuthViewModel {
        let viewModel = AuthViewModel()
        viewModel.currentStep = 4
        viewModel.fullName = "Kamola Rasulova"
        viewModel.errorMessage = nil
        return viewModel
    }

    @MainActor
    static func contactsSyncViewModel() -> ContactsViewModel {
        let viewModel = ContactsViewModel()
        viewModel.applyDebugSnapshot(
            contacts: syncedContacts
        )
        return viewModel
    }

    @MainActor
    static func authContactsSyncPendingViewModel() -> AuthViewModel {
        let viewModel = AuthViewModel()
        viewModel.currentStep = 4
        viewModel.fullName = "Kamola Rasulova"
        viewModel.isLoading = true
        viewModel.errorMessage = nil
        return viewModel
    }

    @MainActor
    static func contactsSyncSuccessViewModel() -> ContactsViewModel {
        let viewModel = ContactsViewModel()
        viewModel.applyDebugSnapshot(
            contacts: syncedContacts,
            syncStatusMessage: "ui_state_auth_contacts_sync_status".localized
        )
        return viewModel
    }

    @MainActor
    static func contactsSyncEmptyViewModel() -> ContactsViewModel {
        let viewModel = ContactsViewModel()
        viewModel.applyDebugSnapshot(
            contacts: [],
            syncStatusMessage: "ui_state_auth_contacts_sync_empty_message".localized
        )
        return viewModel
    }

    @MainActor
    static func contactsSyncErrorViewModel() -> ContactsViewModel {
        let viewModel = ContactsViewModel()
        viewModel.applyDebugSnapshot(
            contacts: [],
            errorMessage: "ui_state_auth_contacts_sync_error_message".localized
        )
        return viewModel
    }

    @MainActor
    static func contactsSyncLoadingViewModel() -> ContactsViewModel {
        let viewModel = ContactsViewModel()
        viewModel.applyDebugSnapshot(
            contacts: [],
            isLoading: true
        )
        return viewModel
    }

    @MainActor
    static func contactsDefaultViewModel() -> ContactsViewModel {
        contactsSyncViewModel()
    }

    @MainActor
    static func contactsSuccessViewModel() -> ContactsViewModel {
        contactsSyncSuccessViewModel()
    }

    @MainActor
    static func contactsEmptyViewModel() -> ContactsViewModel {
        let viewModel = ContactsViewModel()
        viewModel.applyDebugSnapshot(contacts: [])
        return viewModel
    }

    @MainActor
    static func contactsErrorViewModel() -> ContactsViewModel {
        contactsSyncErrorViewModel()
    }

    @MainActor
    static func contactsLoadingViewModel() -> ContactsViewModel {
        contactsSyncLoadingViewModel()
    }

    @MainActor
    static func chatsDefaultPairsViewModel() -> PairsViewModel {
        let viewModel = PairsViewModel()
        viewModel.applyDebugSnapshot(pairs: chatPairs)
        return viewModel
    }

    @MainActor
    static func chatsDefaultGroupsViewModel() -> GroupsViewModel {
        let viewModel = GroupsViewModel()
        viewModel.applyDebugSnapshot(groups: chatGroups)
        return viewModel
    }

    @MainActor
    static func chatsEmptyPairsViewModel() -> PairsViewModel {
        let viewModel = PairsViewModel()
        viewModel.applyDebugSnapshot(pairs: [])
        return viewModel
    }

    @MainActor
    static func chatsEmptyGroupsViewModel() -> GroupsViewModel {
        let viewModel = GroupsViewModel()
        viewModel.applyDebugSnapshot(groups: [])
        return viewModel
    }

    @MainActor
    static func chatsLoadingPairsViewModel() -> PairsViewModel {
        let viewModel = PairsViewModel()
        viewModel.applyDebugSnapshot(pairs: [], isLoading: true)
        return viewModel
    }

    @MainActor
    static func chatsLoadingGroupsViewModel() -> GroupsViewModel {
        let viewModel = GroupsViewModel()
        viewModel.applyDebugSnapshot(groups: [], isLoading: true)
        return viewModel
    }

    @MainActor
    static func chatsErrorPairsViewModel() -> PairsViewModel {
        let viewModel = PairsViewModel()
        viewModel.applyDebugSnapshot(
            pairs: [],
            errorMessage: "ui_state_chats_error_message".localized
        )
        return viewModel
    }

    @MainActor
    static func chatsErrorGroupsViewModel() -> GroupsViewModel {
        let viewModel = GroupsViewModel()
        viewModel.applyDebugSnapshot(groups: [])
        return viewModel
    }

    @MainActor
    static func groupDetailViewModel() -> GroupDetailViewModel {
        let viewModel = GroupDetailViewModel(groupId: 42)
        viewModel.applyDebugSnapshot(
            group: groupDetailGroup,
            members: groupDetailMembers,
            expenses: bundleAddItemsExpenses,
            debts: groupDetailDebts,
            bundles: [bundleDetailBundle]
        )
        return viewModel
    }

    @MainActor
    static func groupDetailEmptyViewModel() -> GroupDetailViewModel {
        let viewModel = GroupDetailViewModel(groupId: 43)
        viewModel.applyDebugSnapshot(
            group: groupDetailEmptyGroup,
            members: [],
            expenses: [],
            debts: [],
            bundles: []
        )
        return viewModel
    }

    @MainActor
    static func groupDetailErrorViewModel() -> GroupDetailViewModel {
        let viewModel = GroupDetailViewModel(groupId: 42)
        viewModel.applyDebugSnapshot(
            group: groupDetailGroup,
            members: groupDetailMembers,
            expenses: bundleAddItemsExpenses,
            debts: groupDetailDebts,
            bundles: [bundleDetailBundle],
            errorMessage: "ui_state_group_detail_error_message".localized
        )
        return viewModel
    }

    @MainActor
    static func groupDetailLoadingViewModel() -> GroupDetailViewModel {
        let viewModel = GroupDetailViewModel(groupId: 42)
        viewModel.applyDebugSnapshot(
            group: nil,
            isLoading: true
        )
        return viewModel
    }

    @MainActor
    static func groupDetailPendingViewModel() -> GroupDetailViewModel {
        let viewModel = GroupDetailViewModel(groupId: 42)
        viewModel.applyDebugSnapshot(
            group: groupDetailGroup,
            members: groupDetailMembers,
            expenses: bundleAddItemsExpenses,
            debts: groupDetailDebts,
            bundles: [bundleDetailBundle],
            isLoading: true
        )
        return viewModel
    }

    @MainActor
    static func bundleAddItemsExpensesViewModel() -> ExpensesViewModel {
        let viewModel = ExpensesViewModel(scope: .group(42))
        viewModel.applyDebugSnapshot(expenses: bundleAddItemsExpenses)
        return viewModel
    }

    @MainActor
    static func bundleAddItemsEmptyExpensesViewModel() -> ExpensesViewModel {
        let viewModel = ExpensesViewModel(scope: .group(42))
        viewModel.applyDebugSnapshot(expenses: [])
        return viewModel
    }

    @MainActor
    static func bundleAddItemsLoadingExpensesViewModel() -> ExpensesViewModel {
        let viewModel = ExpensesViewModel(scope: .group(42))
        viewModel.applyDebugSnapshot(expenses: [], isLoading: true)
        return viewModel
    }

    @MainActor
    static func bundleAddItemsViewModel() -> BundlesViewModel {
        let viewModel = BundlesViewModel(groupId: 42)
        viewModel.applyDebugSnapshot(
            bundles: [bundleAddItemsBundle],
            selectedBundle: bundleAddItemsBundle
        )
        return viewModel
    }

    @MainActor
    static func bundleAddItemsErrorViewModel() -> BundlesViewModel {
        let viewModel = BundlesViewModel(groupId: 42)
        viewModel.applyDebugSnapshot(
            bundles: [bundleAddItemsBundle],
            selectedBundle: bundleAddItemsBundle,
            errorMessage: "ui_state_bundle_add_items_error_message".localized
        )
        return viewModel
    }

    @MainActor
    static func bundleAddItemsPendingViewModel() -> BundlesViewModel {
        let viewModel = BundlesViewModel(groupId: 42)
        viewModel.applyDebugSnapshot(
            bundles: [bundleAddItemsBundle],
            selectedBundle: bundleAddItemsBundle,
            isLoading: true
        )
        return viewModel
    }

    @MainActor
    static func bundleDetailViewModel() -> BundlesViewModel {
        let viewModel = BundlesViewModel(groupId: 42)
        viewModel.applyDebugSnapshot(
            bundles: [bundleDetailBundle],
            selectedBundle: bundleDetailBundle,
            bundleObligations: bundleDetailObligations
        )
        return viewModel
    }

    @MainActor
    static func bundleDetailEmptyViewModel() -> BundlesViewModel {
        let viewModel = BundlesViewModel(groupId: 42)
        viewModel.applyDebugSnapshot(
            bundles: [bundleDetailEmptyBundle],
            selectedBundle: bundleDetailEmptyBundle
        )
        return viewModel
    }

    @MainActor
    static func bundleDetailErrorViewModel() -> BundlesViewModel {
        let viewModel = BundlesViewModel(groupId: 42)
        viewModel.applyDebugSnapshot(
            errorMessage: "ui_state_bundle_detail_error_message".localized
        )
        return viewModel
    }

    @MainActor
    static func bundleDetailLoadingViewModel() -> BundlesViewModel {
        let viewModel = BundlesViewModel(groupId: 42)
        viewModel.applyDebugSnapshot(isLoading: true)
        return viewModel
    }

    @MainActor
    static func bundleDetailPendingViewModel() -> BundlesViewModel {
        let viewModel = BundlesViewModel(groupId: 42)
        viewModel.applyDebugSnapshot(
            bundles: [bundleDetailBundle],
            selectedBundle: bundleDetailBundle,
            bundleObligations: bundleDetailObligations,
            isLoading: true
        )
        return viewModel
    }

    @MainActor
    static func expenseDraftViewModel() -> ExpensesViewModel {
        ExpensesViewModel(scope: .group(42))
    }

    @MainActor
    static func expenseErrorViewModel() -> ExpensesViewModel {
        let viewModel = ExpensesViewModel(scope: .group(42))
        viewModel.errorMessage = "error_custom_shares_total".localized
        return viewModel
    }

    @MainActor
    static func debtDraftViewModel() -> DebtsViewModel {
        DebtsViewModel(scope: .group(42))
    }

    @MainActor
    static func debtErrorViewModel() -> DebtsViewModel {
        let viewModel = DebtsViewModel(scope: .group(42))
        viewModel.errorMessage = "custom_amounts_total_mismatch".localized
        return viewModel
    }

    static func allocationLabel(for allocation: PayAllocation) -> String {
        switch allocation.sourceType {
        case .debt:
            return "Debt #\(allocation.sourceId)"
        case .expense:
            return "Expense #\(allocation.sourceId)"
        case .expenseBundle:
            return "Bundle #\(allocation.sourceId)"
        }
    }

    private static func decode<T: Decodable>(_ json: String) -> T {
        let data = Data(json.utf8)
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            fatalError("Failed to decode debug UI state fixture: \(error)")
        }
    }
}
#endif
