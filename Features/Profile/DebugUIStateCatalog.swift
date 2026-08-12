import SwiftUI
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
    case authMyIDDetails = "auth-myid-details"
    case authMyIDReady = "auth-myid-ready"
    case authMyIDReadyEmpty = "auth-myid-ready-empty"
    case authMyIDReadyError = "auth-myid-ready-error"
    case authMyIDReadyLoading = "auth-myid-ready-loading"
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
    case chatLoading = "chat-loading"
    case chatEmptyThread = "chat-empty-thread"
    case groupChatThread = "group-chat-thread"
    case groupChatLoading = "group-chat-loading"
    case groupChatEmptyThread = "group-chat-empty-thread"
    case agreementDocument = "agreement-document"
    case agreementDocumentUnsigned = "agreement-document-unsigned"
    case phoneOnlySession = "phone-only-session"
    case ledgerEntryOpen = "ledger-entry-open"
    case ledgerEntryPartSettled = "ledger-entry-part-settled"
    case ledgerEntrySettled = "ledger-entry-settled"
    case ledgerCreateForm = "ledger-create-form"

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
            .authMyIDDetails,
            .authMyIDReady,
            .authMyIDReadyEmpty,
            .authMyIDReadyError,
            .authMyIDReadyLoading,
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
            .chatLoading,
            .chatEmptyThread,
            .groupChatThread,
            .groupChatLoading,
            .groupChatEmptyThread,
            .agreementDocument,
            .agreementDocumentUnsigned,
            .phoneOnlySession,
            .ledgerEntryOpen,
            .ledgerEntryPartSettled,
            .ledgerEntrySettled,
            .ledgerCreateForm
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
        case .authMyIDDetails:
            return "MyID details"
        case .authMyIDReady:
            return "MyID ready"
        case .authMyIDReadyEmpty:
            return "MyID ready · Empty"
        case .authMyIDReadyError:
            return "MyID ready · Error"
        case .authMyIDReadyLoading:
            return "MyID ready · Loading"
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
        case .agreementDocument:
            return "ui_state_agreement_document_title".localized
        case .agreementDocumentUnsigned:
            return "ui_state_agreement_document_unsigned_title".localized
        case .phoneOnlySession:
            return "Phone-only session"
        case .ledgerEntryOpen:
            return "Notebook \u{00b7} Open"
        case .ledgerEntryPartSettled:
            return "Notebook \u{00b7} Part-settled"
        case .ledgerEntrySettled:
            return "Notebook \u{00b7} Settled"
        case .ledgerCreateForm:
            return "Notebook \u{00b7} New entry"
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
        case .authMyIDDetails:
            return "Step 3 · Identity details and legal consent"
        case .authMyIDReady:
            return "Step 4 · Ready to open the MyID camera"
        case .authMyIDReadyEmpty:
            return "Step 4 · SDK session is not available"
        case .authMyIDReadyError:
            return "Step 4 · Recoverable MyID error"
        case .authMyIDReadyLoading:
            return "Step 4 · MyID launch in progress"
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
        case .agreementDocument:
            return "ui_state_agreement_document_subtitle".localized
        case .agreementDocumentUnsigned:
            return "ui_state_agreement_document_unsigned_subtitle".localized
        case .phoneOnlySession:
            return "Read tier \u{00b7} every tab renders, writes raise MyID"
        case .ledgerEntryOpen:
            return "One-sided entry, nothing settled yet"
        case .ledgerEntryPartSettled:
            return "Partial repayment recorded"
        case .ledgerEntrySettled:
            return "Terminal by payment \u{00b7} no actions offered"
        case .ledgerCreateForm:
            return "The phone-only create form"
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
        case .authMyIDDetails:
            return "person.text.rectangle"
        case .authMyIDReady, .authMyIDReadyEmpty, .authMyIDReadyError, .authMyIDReadyLoading:
            return "person.crop.circle.badge.checkmark"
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
        case .agreementDocument:
            return "checkmark.seal.fill"
        case .agreementDocumentUnsigned:
            return "doc.text"
        case .phoneOnlySession:
            return "person.badge.shield.checkmark"
        case .ledgerEntryOpen, .ledgerEntryPartSettled, .ledgerEntrySettled, .ledgerCreateForm:
            return "text.book.closed"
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

            ScrollView {
                VStack(spacing: 16) {
                    DebugCatalogSectionCard(title: "section_ui_state_catalog".localized) {
                        VStack(spacing: 10) {
                            ForEach(DebugUIStateRoute.showcaseRoutes) { route in
                                NavigationLink(destination: DebugUIStateScene(route: route)) {
                                    DebugCatalogNavigationRow(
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

                    DebugCatalogSectionCard(title: "section_ui_state_launch_args".localized) {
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
            .appBoundedScroll()
        }
        .navigationTitle("title_ui_state_catalog".localized)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(colorScheme, for: .navigationBar)
    }
}

private struct DebugCatalogSectionCard<Content: View>: View {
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

private struct DebugCatalogNavigationRow: View {
    let icon: String
    let title: String
    let subtitle: String
    let caption: String?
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
                    .accessibilityHidden(true)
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
                .accessibilityHidden(true)
        }
        .padding(12)
        .background(palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(palette.border, lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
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
        case .authMyIDDetails:
            DebugAuthMyIDDetailsStateView()
        case .authMyIDReady:
            DebugAuthMyIDReadyStateView()
        case .authMyIDReadyEmpty:
            DebugAuthMyIDReadyEmptyStateView()
        case .authMyIDReadyError:
            DebugAuthMyIDReadyErrorStateView()
        case .authMyIDReadyLoading:
            DebugAuthMyIDReadyLoadingStateView()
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
        case .agreementDocument:
            DebugAgreementDocumentStateView(signed: true)
        case .agreementDocumentUnsigned:
            DebugAgreementDocumentStateView(signed: false)
        case .phoneOnlySession:
            DebugPhoneOnlySessionStateView()
        case .ledgerEntryOpen:
            DebugLedgerEntryStateView(kind: .open)
        case .ledgerEntryPartSettled:
            DebugLedgerEntryStateView(kind: .partSettled)
        case .ledgerEntrySettled:
            DebugLedgerEntryStateView(kind: .settled)
        case .ledgerCreateForm:
            DebugLedgerCreateFormStateView()
        }
    }
}

/// §2.2's QA lane: the whole tab shell as a phone-only (read-tier) session —
/// `requires_identification: true`, no MyID. Every tab must render content with
/// the one-line verify banner and ZERO blank walls; every write must raise the
/// MyID sheet at the tap. The transport fails fast offline-style so a real 401
/// can never tear the seeded session down mid-screenshot, and the token store
/// is in-memory so the catalog never touches this simulator's real keychain.
@MainActor
private struct DebugPhoneOnlySessionStateView: View {
    @StateObject private var appState: AppState

    init() {
        _appState = StateObject(wrappedValue: DebugUIStateFixtures.phoneOnlySessionAppState())
    }

    var body: some View {
        MainTabView()
            .environmentObject(appState)
    }
}

/// The three states a §4 notebook entry can be seen in (§13's rig lane).
private enum DebugLedgerEntryKind {
    case open
    case partSettled
    case settled
}

@MainActor
private struct DebugLedgerEntryStateView: View {
    let kind: DebugLedgerEntryKind
    @StateObject private var store: LedgerStore

    init(kind: DebugLedgerEntryKind) {
        self.kind = kind
        _store = StateObject(wrappedValue: DebugUIStateFixtures.ledgerStore(kind: kind))
    }

    var body: some View {
        LedgerEntryDetailView(entryId: 1, store: store)
    }
}

@MainActor
private struct DebugLedgerCreateFormStateView: View {
    @StateObject private var store = DebugUIStateFixtures.ledgerStore(kind: .open)

    var body: some View {
        LedgerEntryFormView(store: store)
    }
}

private final class DebugPhoneOnlyTokenStore: SessionTokenStore {
    private var token: String?
    var isLoggedIn: Bool { token != nil }
    func saveToken(_ token: String) -> Bool {
        self.token = token
        return true
    }
    func getToken() -> String? { token }
    func clearToken() { token = nil }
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

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.authOTPViewModel())
    }

    var body: some View {
        Step2PhoneCodeView(viewModel: viewModel)
            .toolbar(.hidden, for: .navigationBar)
    }
}

@MainActor
private struct DebugAuthOTPEmptyStateView: View {
    @StateObject private var viewModel: AuthViewModel

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.authOTPEmptyViewModel())
    }

    var body: some View {
        Step2PhoneCodeView(viewModel: viewModel)
            .toolbar(.hidden, for: .navigationBar)
    }
}

@MainActor
private struct DebugAuthOTPErrorStateView: View {
    @StateObject private var viewModel: AuthViewModel

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.authOTPErrorViewModel())
    }

    var body: some View {
        Step2PhoneCodeView(viewModel: viewModel)
            .toolbar(.hidden, for: .navigationBar)
    }
}

@MainActor
private struct DebugAuthOTPLoadingStateView: View {
    @StateObject private var viewModel: AuthViewModel

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.authOTPLoadingViewModel())
    }

    var body: some View {
        Step2PhoneCodeView(viewModel: viewModel)
            .toolbar(.hidden, for: .navigationBar)
    }
}

@MainActor
private struct DebugAuthMyIDDetailsStateView: View {
    @StateObject private var viewModel: AuthViewModel

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.authMyIDDetailsViewModel())
    }

    var body: some View {
        AuthMyIDDetailsView(viewModel: viewModel)
            .toolbar(.hidden, for: .navigationBar)
    }
}

@MainActor
private struct DebugAuthMyIDReadyStateView: View {
    @StateObject private var viewModel: AuthViewModel
    @StateObject private var appState = AppState()

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.authMyIDReadyViewModel())
    }

    var body: some View {
        VerifyOTPView(viewModel: viewModel)
            .toolbar(.hidden, for: .navigationBar)
            .environmentObject(appState)
    }
}

@MainActor
private struct DebugAuthMyIDReadyEmptyStateView: View {
    @StateObject private var viewModel: AuthViewModel
    @StateObject private var appState = AppState()

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.authMyIDReadyEmptyViewModel())
    }

    var body: some View {
        VerifyOTPView(viewModel: viewModel)
            .toolbar(.hidden, for: .navigationBar)
            .environmentObject(appState)
    }
}

@MainActor
private struct DebugAuthMyIDReadyErrorStateView: View {
    @StateObject private var viewModel: AuthViewModel
    @StateObject private var appState = AppState()

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.authMyIDReadyErrorViewModel())
    }

    var body: some View {
        VerifyOTPView(viewModel: viewModel)
            .toolbar(.hidden, for: .navigationBar)
            .environmentObject(appState)
    }
}

@MainActor
private struct DebugAuthMyIDReadyLoadingStateView: View {
    @StateObject private var viewModel: AuthViewModel
    @StateObject private var appState = AppState()

    init() {
        _viewModel = StateObject(wrappedValue: DebugUIStateFixtures.authMyIDReadyLoadingViewModel())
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
            subtitle: DebugUIStateRoute.payReview.subtitle
        )
    }
}

private struct DebugPayErrorStateView: View {
    var body: some View {
        DebugPayFixtureScreen(
            title: DebugUIStateRoute.payError.title,
            subtitle: DebugUIStateRoute.payError.subtitle,
            inlineErrorMessage: "ui_state_pay_error_message".localized
        )
    }
}

private struct DebugPaySuccessStateView: View {
    var body: some View {
        DebugPayFixtureScreen(
            title: DebugUIStateRoute.paySuccess.title,
            subtitle: DebugUIStateRoute.paySuccess.subtitle,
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
    var inlineErrorMessage: String? = nil
    var outcome: DebugPaymentOutcome? = nil
    var showsActionBar = true

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let preview = DebugUIStateFixtures.previewResult

        ZStack {
            ChatBackground()

            ScrollView {
                VStack(spacing: 20) {
                    PayFlowPreviewCard(
                        colorScheme: colorScheme,
                        preview: preview,
                        reviewTitle: "March Utilities",
                        allocationLabel: DebugUIStateFixtures.allocationLabel(for:)
                    )

                    if let outcome {
                        DebugPaymentOutcomeCard(outcome: outcome)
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
                .padding(.bottom, showsActionBar ? 96 : 32)
            }
            .appBoundedScroll()
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(colorScheme, for: .navigationBar)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if showsActionBar {
                PayFlowBottomActionBar(
                    colorScheme: colorScheme,
                    stage: .review,
                    isLoading: false,
                    isNothingToPayState: false,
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
        ActivityView(
            viewModel: viewModel,
            shouldAutoFetch: false,
            debugSeed: ActivityViewDebugSeed(currentUserId: DebugUIStateFixtures.debugUser.id)
        )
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
                        subtitle: DebugUIStateRoute.payReview.subtitle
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
                        title: DebugUIStateRoute.payReview.title,
                        subtitle: DebugUIStateRoute.homePending.subtitle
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
    var body: some View {
        MoneyChatScreenScaffold(
            title: "Aziza",
            isInitialLoading: false,
            itemCount: 2,
            bottomAnchorId: "debug-chat-thread-bottom",
            onBack: {}
        ) {
            Image(systemName: "ellipsis.circle")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.primary)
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
                        text: "You still owe 900 UZS on this finalized expense.",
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
        } bottomBar: {
            MoneyChatTransactionActions(
                actions: [
                    MoneyChatTransactionAction(title: "create_debt_button".localized, systemImage: "banknote.fill", action: {}),
                    MoneyChatTransactionAction(title: "create_expense_button".localized, systemImage: "cart.fill", isPrimary: false, action: {}),
                    MoneyChatTransactionAction(id: "pay", title: "menu_pay".localized, systemImage: "arrow.up.right", action: {})
                ]
            )
        }
    }
}

private struct DebugChatLoadingStateView: View {
    var body: some View {
        MoneyChatScreenScaffold(
            title: "Aziza",
            isInitialLoading: true,
            itemCount: 0,
            bottomAnchorId: "debug-chat-loading-bottom",
            onBack: {}
        ) {
            Image(systemName: "ellipsis.circle")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.primary)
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
        } bottomBar: {
            MoneyChatTransactionActions(actions: [])
        }
    }
}

private struct DebugChatEmptyThreadStateView: View {
    var body: some View {
        MoneyChatScreenScaffold(
            title: "Aziza",
            isInitialLoading: false,
            itemCount: 0,
            bottomAnchorId: "debug-chat-bottom",
            onBack: {}
        ) {
            Image(systemName: "ellipsis.circle")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.primary)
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
        } bottomBar: {
            MoneyChatTransactionActions(
                actions: [
                    MoneyChatTransactionAction(title: "create_debt_button".localized, systemImage: "banknote.fill", action: {}),
                    MoneyChatTransactionAction(title: "create_expense_button".localized, systemImage: "cart.fill", isPrimary: false, action: {}),
                    MoneyChatTransactionAction(id: "pay", title: "menu_pay".localized, systemImage: "arrow.up.right", action: {})
                ]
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
                    text: "You owe 450 UZS after the split was finalized.",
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
    var body: some View {
        MoneyChatScreenScaffold(
            title: "Roommates",
            isInitialLoading: false,
            itemCount: 2,
            bottomAnchorId: "debug-group-chat-thread-bottom",
            onBack: {}
        ) {
            Image(systemName: "ellipsis")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.primary)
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
        } bottomBar: {
            MoneyChatTransactionActions(
                actions: [
                    MoneyChatTransactionAction(title: "menu_new_expense".localized, systemImage: "cart.fill", action: {}),
                    MoneyChatTransactionAction(title: "menu_new_debt".localized, systemImage: "banknote.fill", isPrimary: false, action: {}),
                    MoneyChatTransactionAction(title: "menu_new_bundle".localized, systemImage: "square.stack.3d.up.fill", isPrimary: false, action: {}),
                    MoneyChatTransactionAction(id: "pay", title: "menu_pay".localized, systemImage: "arrow.up.right", action: {})
                ]
            )
        }
    }
}

private struct DebugGroupChatLoadingStateView: View {
    var body: some View {
        MoneyChatScreenScaffold(
            title: "Roommates",
            isInitialLoading: true,
            itemCount: 0,
            bottomAnchorId: "debug-group-chat-loading-bottom",
            onBack: {}
        ) {
            Image(systemName: "ellipsis")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.primary)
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
        } bottomBar: {
            MoneyChatTransactionActions(actions: [])
        }
    }
}

private struct DebugGroupChatEmptyThreadStateView: View {
    var body: some View {
        MoneyChatScreenScaffold(
            title: "Roommates",
            isInitialLoading: false,
            itemCount: 0,
            bottomAnchorId: "debug-group-chat-empty-bottom",
            onBack: {}
        ) {
            Image(systemName: "ellipsis")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.primary)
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
                subtitle: "chat_no_activity_desc".localized
            )
            .padding(.top, 48)
        } bottomBar: {
            MoneyChatTransactionActions(
                actions: [
                    MoneyChatTransactionAction(title: "menu_new_expense".localized, systemImage: "cart.fill", action: {}),
                    MoneyChatTransactionAction(title: "menu_new_debt".localized, systemImage: "banknote.fill", isPrimary: false, action: {}),
                    MoneyChatTransactionAction(title: "menu_new_bundle".localized, systemImage: "square.stack.3d.up.fill", isPrimary: false, action: {}),
                    MoneyChatTransactionAction(id: "pay", title: "menu_pay".localized, systemImage: "arrow.up.right", action: {})
                ]
            )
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
          "current_user_owes_sum": "273333.00",
          "current_user_takes_sum": "0.00",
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
          "current_user_owes_sum": "0.00",
          "current_user_takes_sum": "0.00",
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
            "creditor_id": 11,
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
            "creditor_id": 11,
            "title": "Taxi Reimbursement",
            "status": "settled",
            "mode": "collect_only",
            "per_member_amount": "1600",
            "created_at": "2026-03-05T09:10:00Z"
          }
        ]
        """
    )

    /// Money is a MAJOR-unit decimal string in both directions (contract §1) —
    /// every response builds its amounts through `Money::fromMinor()`. Bare JSON
    /// numbers are off-contract and the decoder has to guess at them, so fixtures
    /// spell money the way the server does.
    ///
    /// `total_paid` reports money that ACTUALLY moved, so it is "0.00" here: these
    /// expenses have no payment allocations, and the ones already carrying a
    /// `bundle_id` structurally cannot (their per-expense obligations are deleted
    /// when they join a bundle). The old fixture echoed `planned_amount` into
    /// `total_paid` — the pre-fix meaning — which marked every row `.hasPayments`
    /// and left this screen with nothing selectable and no submit bar at all.
    /// 9004 keeps that state reachable on purpose, with a real partial payment.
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
            "currency_code": "UZS",
            "planned_amount": "850000.00",
            "total_paid": "0.00",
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
            "currency_code": "UZS",
            "planned_amount": "420000.00",
            "total_paid": "0.00",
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
            "currency_code": "UZS",
            "planned_amount": "160000.00",
            "total_paid": "160000.00",
            "participants": [11, 19]
          },
          {
            "id": 9004,
            "scope_type": "group",
            "scope_id": 42,
            "creator_id": 11,
            "title": "Meeting Room Chairs",
            "status": "finalized",
            "split_type": "equal",
            "currency_code": "UZS",
            "planned_amount": "980000.00",
            "total_paid": "245000.00",
            "participants": [11, 17, 19]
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
              "currency_code": "UZS",
              "planned_amount": "850000.00",
              "total_paid": "0.00",
              "participants": [11, 17]
            }
          ],
          "summary": {
            "expenses_count": 1,
            "total_planned_amount": "850000.00",
            "total_paid": "0.00"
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
              "currency_code": "UZS",
              "planned_amount": "540000.00",
              "total_paid": "0.00",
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
              "currency_code": "UZS",
              "planned_amount": "280000.00",
              "total_paid": "0.00",
              "participants": [11, 17]
            }
          ],
          "summary": {
            "expenses_count": 2,
            "total_planned_amount": "820000.00",
            "total_paid": "0.00"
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
            "total_planned_amount": null,
            "total_paid": null
          }
        }
        """
    )

    /// GET groups/{group}/expense-bundles/{bundle}/obligations emits exactly these
    /// keys: no `creditor_id`/`debtor_id`, and — importantly — no `amount_paid` or
    /// `remaining_amount`. Inventing those two here is what would let the bundle
    /// screen show a payment figure the live endpoint can never supply.
    static let bundleDetailObligations: [ObligationSnapshot] = decode(
        """
        [
          {
            "id": 9901,
            "from_user_id": 11,
            "to_user_id": 17,
            "currency_code": "UZS",
            "amount": "273333.00",
            "status": 1,
            "settled_at": null
          }
        ]
        """
    )

    /// POST pay/preview answers with the allocation plan and the fx figures and
    /// nothing else. It has never issued a `review_token` (nor a `review_expires_at`
    /// or a per-allocation `source_title`) — those three were fiction that made this
    /// debug screen look healthier than the real, then-dead, pay flow.
    static let previewResult: PayPreviewResult = decode(
        """
        {
          "allocations": [
            {
              "obligation_id": 4101,
              "source_type": 2,
              "source_id": 2201,
              "creditor_id": 17,
              "currency_code": "USD",
              "remaining_before": "900.00",
              "allocate_amount": "900.00",
              "remaining_after": "0.00"
            }
          ],
          "total_allocated": "900.00",
          "amount_left": "0.00",
          "requested_amount": "900.00",
          "requested_pay_amount": "11565000.00",
          "total_allocated_pay_amount": "11565000.00",
          "amount_left_pay_amount": "0.00",
          "source_currency_code": "USD",
          "pay_currency_code": "UZS",
          "fx_rate": "12850.00"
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
              "total": "1150.00",
              "remaining": "900.00",
              "paid": "250.00",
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
              "total": "640.00",
              "remaining": "0.00",
              "paid": "640.00",
              "currency_code": "UZS"
            },
            "status": "settled",
            "created_at": "2026-03-08T14:30:00Z"
          }
        ]
        """
    )

    static let activityPendingCashPaymentRequests: [CashPaymentRequest] = decode(
        """
        [
          {
            "id": 6301,
            "scope_type": 1,
            "scope_id": 42,
            "payer_id": 17,
            "receiver_id": 11,
            "amount": "9.00",
            "currency_code": "USD",
            "tender_amount": "108000.00",
            "tender_currency_code": "UZS",
            "reviewed_fx_rate": "12000.000000000000",
            "status": 1,
            "created_at": "2026-03-09T18:40:00Z"
          },
          {
            "id": 6302,
            "scope_type": 2,
            "scope_id": 51,
            "payer_id": 11,
            "receiver_id": 19,
            "amount": "125000.00",
            "currency_code": "UZS",
            "status": 1,
            "created_at": "2026-03-09T18:35:00Z"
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
        appState.debugSeedAuthenticatedSession(user: user)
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
            ],
            pendingCashPaymentRequests: activityPendingCashPaymentRequests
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
        viewModel.errorMessage = nil
        return viewModel
    }

    @MainActor
    static func authPhoneErrorViewModel() -> AuthViewModel {
        let viewModel = AuthViewModel()
        viewModel.currentStep = 1
        viewModel.setPhoneDigits(from: "901234567")
        viewModel.errorMessage = "Unable to send code. Try again."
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
        viewModel.setPhoneDigits(from: "901234567")
        viewModel.isPhoneOTPSent = true
        viewModel.setOTPCode(from: "111")
        viewModel.errorMessage = nil
        return viewModel
    }

    @MainActor
    static func authOTPEmptyViewModel() -> AuthViewModel {
        let viewModel = AuthViewModel()
        viewModel.currentStep = 2
        viewModel.setPhoneDigits(from: "901234567")
        viewModel.isPhoneOTPSent = true
        viewModel.errorMessage = nil
        return viewModel
    }

    @MainActor
    static func authOTPErrorViewModel() -> AuthViewModel {
        let viewModel = AuthViewModel()
        viewModel.currentStep = 2
        viewModel.setPhoneDigits(from: "901234567")
        viewModel.isPhoneOTPSent = true
        viewModel.setOTPCode(from: "11111")
        viewModel.errorMessage = "The verification code is incorrect."
        return viewModel
    }

    @MainActor
    static func authOTPLoadingViewModel() -> AuthViewModel {
        let viewModel = AuthViewModel()
        viewModel.currentStep = 2
        viewModel.setPhoneDigits(from: "901234567")
        viewModel.isPhoneOTPSent = true
        viewModel.setOTPCode(from: "111111")
        viewModel.isLoading = true
        viewModel.errorMessage = nil
        return viewModel
    }

    @MainActor
    static func authMyIDDetailsViewModel() -> AuthViewModel {
        let viewModel = AuthViewModel()
        viewModel.currentStep = 3
        viewModel.setMyIDBirthDate(from: "1994-05-17")
        viewModel.setMyIDPassData(from: "AD1234567")
        viewModel.requiredLegalDocuments = [sampleLegalDocument()]
        viewModel.acceptedLegalTerms = true
        viewModel.errorMessage = nil
        return viewModel
    }

    @MainActor
    static func authMyIDReadyViewModel() -> AuthViewModel {
        myIDReadyViewModel()
    }

    @MainActor
    static func authMyIDReadyEmptyViewModel() -> AuthViewModel {
        let viewModel = AuthViewModel()
        viewModel.currentStep = 4
        viewModel.errorMessage = nil
        return viewModel
    }

    @MainActor
    static func authMyIDReadyErrorViewModel() -> AuthViewModel {
        let viewModel = myIDReadyViewModel()
        viewModel.errorMessage = "MyID verification was cancelled."
        return viewModel
    }

    @MainActor
    static func authMyIDReadyLoadingViewModel() -> AuthViewModel {
        let viewModel = myIDReadyViewModel()
        viewModel.isLoading = true
        return viewModel
    }

    @MainActor
    private static func myIDReadyViewModel() -> AuthViewModel {
        let viewModel = AuthViewModel()
        viewModel.currentStep = 4
        viewModel.myIDSessionId = "debug-session-id-not-valid"
        viewModel.myIDVerificationId = "debug-verification-id-not-valid"
        viewModel.myIDSDKSession = sampleMyIDSDKSession()
        viewModel.errorMessage = nil
        return viewModel
    }

    private static func sampleLegalDocument() -> LegalDocument {
        LegalDocument(
            code: "qarz_qurs_terms",
            type: "public_offer",
            version: "2026-05-02",
            title: "Qarz-Qurs Public Offer and Personal Data Consent",
            acceptanceText: "By continuing, I confirm that I have read and agree to the Qarz-Qurs terms.",
            summary: [
                "I agree to the Qarz-Qurs public offer and app terms.",
                "I agree that Qarz-Qurs may process identity and liveness data for verification."
            ],
            bodyFormat: "markdown",
            body: nil,
            contentHash: "debug-content-hash",
            requiresReacceptance: true,
            effectiveAt: nil,
            publishedAt: "2026-05-02T10:00:00+05:00"
        )
    }

    private static func sampleMyIDSDKSession() -> MyIDSDKSession {
        MyIDSDKSession(
            provider: "myid",
            sessionId: "debug-production-session-not-valid",
            clientHash: "debug-client-hash-not-valid",
            clientHashId: "debug-client-hash-id-not-valid",
            environment: "production",
            flow: "mobile_sdk",
            expiresInSeconds: 600
        )
    }

    @MainActor
    static func authProfileSetupViewModel() -> AuthViewModel {
        let viewModel = AuthViewModel()
        viewModel.currentStep = 5
        viewModel.fullName = "Kamola Rasulova"
        viewModel.errorMessage = nil
        return viewModel
    }

    @MainActor
    static func authProfileSetupEmptyViewModel() -> AuthViewModel {
        let viewModel = AuthViewModel()
        viewModel.currentStep = 5
        viewModel.fullName = ""
        viewModel.errorMessage = nil
        return viewModel
    }

    @MainActor
    static func authProfileSetupErrorViewModel() -> AuthViewModel {
        let viewModel = AuthViewModel()
        viewModel.currentStep = 5
        viewModel.fullName = "Kamola Rasulova"
        viewModel.errorMessage = "error_update_profile".localized
        return viewModel
    }

    @MainActor
    static func authProfileSetupLoadingViewModel() -> AuthViewModel {
        let viewModel = AuthViewModel()
        viewModel.currentStep = 5
        viewModel.fullName = "Kamola Rasulova"
        viewModel.isLoading = true
        viewModel.errorMessage = nil
        return viewModel
    }

    @MainActor
    static func authContactsSyncViewModel() -> AuthViewModel {
        let viewModel = AuthViewModel()
        viewModel.currentStep = 6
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
        viewModel.currentStep = 6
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
            // Seeded as data, exactly like production: the fixture now renders
            // the real localized confirmation instead of a debug-only string.
            syncStatus: .found(syncedContacts.count)
        )
        return viewModel
    }

    @MainActor
    static func contactsSyncEmptyViewModel() -> ContactsViewModel {
        let viewModel = ContactsViewModel()
        viewModel.applyDebugSnapshot(
            contacts: [],
            syncStatus: .upToDate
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
        PayFlowTargetSupport.targetDescription(for: allocation)
    }

    /// A ledger store seeded offline: the transport refuses everything, so the
    /// rig can never reach the network, and the entry list is injected as the
    /// decoded fixture the screen renders.
    @MainActor
    static func ledgerStore(kind: DebugLedgerEntryKind) -> LedgerStore {
        let tokenStore = DebugPhoneOnlyTokenStore()
        _ = tokenStore.saveToken("debug-ledger-token")
        let client = APIClient(tokenStore: tokenStore) { _ in
            throw URLError(.notConnectedToInternet)
        }
        let store = LedgerStore(apiClient: client)
        let json: String
        switch kind {
        case .open:
            json = """
            {"id":1,"counterparty_name":"Karim aka","counterparty_phone":"+998901112233",
             "direction":1,"amount_minor":50000000,"currency":"UZS","settled_minor":0,
             "due_date":"2026-09-01","note":"Do\u{2018}kon uchun","status":1,
             "created_at":"2026-08-01T09:00:00Z"}
            """
        case .partSettled:
            json = """
            {"id":1,"counterparty_name":"Karim aka","counterparty_phone":"+998901112233",
             "direction":1,"amount_minor":50000000,"currency":"UZS","settled_minor":20000000,
             "due_date":"2026-09-01","note":"Do\u{2018}kon uchun","status":1,
             "created_at":"2026-08-01T09:00:00Z"}
            """
        case .settled:
            json = """
            {"id":1,"counterparty_name":"Karim aka","direction":1,
             "amount_minor":50000000,"currency":"UZS","settled_minor":50000000,
             "status":4,"created_at":"2026-08-01T09:00:00Z"}
            """
        }
        store.adoptForDebug([decode(json) as PersonalLedgerEntry])
        return store
    }

    @MainActor
    static func phoneOnlySessionAppState() -> AppState {
        let tokenStore = DebugPhoneOnlyTokenStore()
        let client = APIClient(tokenStore: tokenStore) { request in
            // Answers the READS a phone-only session is served (the point of
            // the lane) and refuses everything else the way an offline device
            // would — never a 401, which would tear the seeded session down and
            // paint an error banner the real state never shows.
            let path = request.url?.path ?? ""
            let body: String
            if path.hasSuffix("/pairs") || path.hasSuffix("/groups") {
                body = #"{"data":[]}"#
            } else if path.hasSuffix("/me/balances") {
                body = #"{"data":{"type":1,"totals":{},"items":[]}}"#
            } else if path.hasSuffix("/me/ledger-entries") {
                body = #"{"items":[],"has_more":false,"total_count":0}"#
            } else {
                throw URLError(.notConnectedToInternet)
            }
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: nil
            )!
            return (Data(body.utf8), response)
        }
        // Every screen in the tab shell builds its own view models against
        // `.shared`, so seeding AppState alone left the lane making real
        // network calls. DEBUG-only swap; see `APIClient.shared`.
        APIClient.shared = client
        let appState = AppState(apiClient: client, tokenStore: tokenStore)
        let user: User = decode("""
        {"id":9001,"phone":"998901112233","status":1,
         "identification":{"status":1,"requires_identification":true}}
        """)
        _ = appState.login(token: "debug-phone-only-token", user: user)
        return appState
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

// MARK: - Agreement document

/// The agreement document card, rendered from a decoded fixture rather than from
/// a hand-built value.
///
/// `Agreement` is `Decodable` only, so there is nothing to construct in memory —
/// and that is the point: the fixture is the shape `BuildAgreementAction::assemble`
/// actually returns, so this state exercises the real decode path, including the
/// summary masking and the `summaryValues` projection the card lays out as rows.
private struct DebugAgreementDocumentStateView: View {
    let signed: Bool

    var body: some View {
        ZStack {
            ChatBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.large) {
                    if let agreement = Self.fixture(signed: signed) {
                        AgreementDocumentCard(
                            presentation: AgreementDocumentPresentation(
                                agreement: agreement,
                                facts: AgreementDocumentFacts(
                                    paidMinorUnitsByDebtorId: [502: signed ? 4_500_000 : 0],
                                    currencyCode: "UZS"
                                )
                            )
                        )
                    } else {
                        Text(verbatim: "Fixture failed to decode")
                            .font(.headline)
                            .foregroundStyle(AppColors.error)
                    }
                }
                .appScreenGutter(top: true)
                .padding(.bottom, AppSpacing.xxLarge)
            }
        }
    }

    private static func fixture(signed: Bool) -> Agreement? {
        let hash = "164a625537e3fbd5aee8b6b3492d987d0c1f7a3b58e94d26bb07fe5c93a1d840"
        let signatures = signed
            ? """
            {
              "creditor": {
                "user_id": 501, "name": "Alisher Karimov",
                "agreed_at": "2026-08-10T09:14:00+05:00",
                "method": "finalized_the_record",
                "document_version": null, "document_hash": null, "locale": null
              },
              "debtor": {
                "user_id": 502, "name": "Valijon Toshmatov",
                "agreed_at": "2026-08-10T10:02:00+05:00",
                "method": "accepted_the_document",
                "document_version": "2026-05-02", "locale": "uz"
              }
            }
            """
            : """
            {
              "creditor": {
                "user_id": 501, "name": "Alisher Karimov",
                "agreed_at": "2026-08-10T09:14:00+05:00",
                "method": "finalized_the_record",
                "document_version": null, "document_hash": null, "locale": null
              },
              "debtor": {
                "user_id": 502, "name": "Valijon Toshmatov",
                "agreed_at": null, "method": null,
                "document_version": null, "locale": null
              }
            }
            """

        let json = """
        {
          "source_type": 1,
          "source_type_label": "Debt",
          "source_id": 4821,
          "verification": {
            "code": "K7M39XQ2B4TF",
            "url": "https://qarz-qurs.uz/v/K7M39XQ2B4TF",
            "revoked": false
          },
          "creditor_id": 501,
          "debtor_id": 502,
          "signed": \(signed),
          "record_status": 2,
          "record_status_label": "Active",
          "agreed_at": "2026-08-10T09:14:00+05:00",
          "settled_at": null,
          "content_hash": "\(hash)",
          "document": {
            "document_type": "obligation_acceptance",
            "version": "2026-05-02",
            "title": "Qarz majburiyatini qabul qilish",
            "source_type": 1,
            "source_type_label": "Debt",
            "source_id": 4821,
            "scope_type": 1,
            "scope_id": 77,
            "participant_user_id": 502,
            "creditor_id": 501,
            "debtor_id": 502,
            "amount": "180000.00",
            "amount_minor": 18000000,
            "currency_code": "UZS",
            "due_date": "2026-09-01",
            "display_locale": "uz",
            "summary": {
              "title": "Kechki ovqat",
              "period": "Avgust 2026",
              "creditor_name": "Alisher Karimov",
              "debtor_name": "Valijon Toshmatov"
            },
            "acceptance_text": "Men ushbu majburiyat hujjatini, summani, toʻlov muddatini, tomonlarni va tafsilotlarni koʻrib chiqqanimni tasdiqlayman. Ushbu shartlar asosida qarzni qaytarish majburiyatini olaman.",
            "checkbox_label": "Hujjatni koʻrib chiqdim va ushbu majburiyatni qabul qilaman.",
            "legal_note": "Bu — ilova ichidagi oddiy majburiyat qabuli yozuvi. U dalil toʻplamini eksport qilish uchun belgilanmagan.",
            "debt": { "creator_id": 501, "recipient_id": 501, "mode": 1, "split_type": 1 },
            "content_hash": "\(hash)"
          },
          "signatures": \(signatures)
        }
        """

        // Wrapped in the `{"data": …}` envelope every endpoint returns, so the
        // fixture goes through `AgreementResponse` exactly as the live payload does.
        let envelope = Data("{\"data\":\(json)}".utf8)
        return try? JSONDecoder().decode(AgreementResponse.self, from: envelope).data
    }
}
