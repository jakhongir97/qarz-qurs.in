import SwiftUI

struct RequestOTPView: View {
    @StateObject private var viewModel = AuthViewModel()
    @EnvironmentObject var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack {
            ZStack {
                if viewModel.currentStep == 1 {
                    Step1PhoneView(viewModel: viewModel)
                        .transition(.authSlide(viewModel.navDirection, reduceMotion: reduceMotion))
                } else if viewModel.currentStep == 2 {
                    VerifyOTPView(viewModel: viewModel)
                        .transition(.authSlide(viewModel.navDirection, reduceMotion: reduceMotion))
                } else if viewModel.currentStep == 3 {
                    ProfileSetupView(viewModel: viewModel)
                        .transition(.authSlide(viewModel.navDirection, reduceMotion: reduceMotion))
                } else {
                    Step4ContactsSyncView(viewModel: viewModel)
                        .transition(.authSlide(viewModel.navDirection, reduceMotion: reduceMotion))
                }
            }
            .animation(.snappy(duration: 0.32, extraBounce: 0), value: viewModel.currentStep)
            .toolbar(.hidden, for: .navigationBar)
            .onAppear {
                viewModel.bootstrap(appState: appState)
            }
            .onChange(of: appState.isLoggedIn) { _ in
                viewModel.bootstrap(appState: appState)
            }
        }
    }
}

// MARK: - Step 1: Phone Input

struct Step1PhoneView: View {
    @ObservedObject var viewModel: AuthViewModel
    @FocusState private var isPhoneFieldFocused: Bool

    private var phoneBinding: Binding<String> {
        Binding(
            get: { viewModel.formattedPhone },
            set: { viewModel.setPhoneDigits(from: $0) }
        )
    }

    var body: some View {
        AuthScaffold(step: 1, totalSteps: 4, showBackButton: false, onBack: nil) { metrics in
            VStack(alignment: .leading, spacing: metrics.sectionSpacing) {
                AuthHeroBadge(icon: "phone.fill", metrics: metrics)

                AuthTitleBlock(
                    title: "enter_phone".localized,
                    subtitle: "secure_code_message".localized,
                    metrics: metrics
                )

                AuthCard(metrics: metrics) {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 6) {
                            AuthFieldLabel("region".localized)
                            Text("+998")
                                .font(.system(size: 19, weight: .semibold, design: .rounded))
                                .foregroundStyle(OnboardingColors.textPrimary)
                                .monospacedDigit()
                        }
                        .frame(width: 88, alignment: .leading)

                        Rectangle()
                            .fill(OnboardingColors.cardFocus)
                            .frame(width: 1)
                            .frame(maxHeight: .infinity)

                        VStack(alignment: .leading, spacing: 6) {
                            AuthFieldLabel("phone_number".localized)
                            TextField(
                                "",
                                text: phoneBinding,
                                prompt: Text("00 000 00 00").foregroundColor(OnboardingColors.textSecondary.opacity(0.55))
                            )
                                .font(.system(size: 20, weight: .semibold, design: .rounded))
                                .foregroundStyle(OnboardingColors.textPrimary)
                                .monospacedDigit()
                                .lineLimit(1)
                                .keyboardType(.numberPad)
                                .textContentType(.telephoneNumber)
                                .focused($isPhoneFieldFocused)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(height: metrics.fieldHeight)
                }
                .onTapGesture {
                    isPhoneFieldFocused = true
                }

                AuthErrorText(viewModel.errorMessage)
            }
            .onAppear {
                DispatchQueue.main.async {
                    isPhoneFieldFocused = true
                }
            }
        } bottom: { metrics in
            AuthPrimaryButton(
                title: "send_code".localized,
                isLoading: viewModel.isLoading,
                isEnabled: viewModel.phone.count >= 9,
                metrics: metrics
            ) {
                Task { await viewModel.requestOTP() }
            }
        }
        .keyboardToolbar()
    }
}

// MARK: - Step 2: Verify OTP

struct VerifyOTPView: View {
    @ObservedObject var viewModel: AuthViewModel
    @EnvironmentObject var appState: AppState
    @FocusState private var isOTPFieldFocused: Bool

    private var otpBinding: Binding<String> {
        Binding(
            get: { viewModel.otpCode },
            set: { viewModel.setOTPCode(from: $0) }
        )
    }

    var body: some View {
        AuthScaffold(step: 2, totalSteps: 4, showBackButton: true, onBack: { viewModel.goBack() }) { metrics in
            VStack(alignment: .leading, spacing: metrics.sectionSpacing) {
                AuthHeroBadge(icon: "lock.shield.fill", metrics: metrics)

                AuthTitleBlock(
                    title: "verify_phone".localized,
                    subtitle: String(format: "enter_code_sent_to".localized, "+998 \(viewModel.formattedPhone)"),
                    metrics: metrics
                )

                ZStack {
                    OTPRow(code: viewModel.otpCode, metrics: metrics)

                    TextField("", text: otpBinding)
                        .keyboardType(.numberPad)
                        .textContentType(.oneTimeCode)
                        .focused($isOTPFieldFocused)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .foregroundStyle(.clear)
                        .accentColor(.clear)
                        .frame(maxWidth: .infinity, minHeight: metrics.otpBoxHeight)
                        .opacity(0.02)
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    isOTPFieldFocused = true
                }

                AuthErrorText(viewModel.errorMessage)
            }
            .onAppear {
                DispatchQueue.main.async {
                    isOTPFieldFocused = true
                }
            }
        } bottom: { metrics in
            VStack(spacing: metrics.bottomSpacing) {
                AuthSecondaryButton(title: "resend_code".localized, metrics: metrics) {
                    Task { await viewModel.requestOTP() }
                }

                AuthPrimaryButton(
                    title: "verify".localized,
                    isLoading: viewModel.isLoading,
                    isEnabled: viewModel.otpCode.count == 6,
                    metrics: metrics
                ) {
                    Task { await viewModel.verifyOTP(appState: appState) }
                }
            }
        }
        .keyboardToolbar()
    }
}

// MARK: - Step 3: Profile Setup

struct ProfileSetupView: View {
    @ObservedObject var viewModel: AuthViewModel
    @EnvironmentObject var appState: AppState
    @FocusState private var isNameFocused: Bool
    var shouldFetchCurrentUser = true
    var autoFocusNameField = false

    var body: some View {
        AuthScaffold(step: 3, totalSteps: 4, showBackButton: true, onBack: { viewModel.goBack() }) { metrics in
            VStack(alignment: .leading, spacing: metrics.sectionSpacing) {
                AuthHeroBadge(icon: "person.crop.circle.badge.plus", metrics: metrics)

                AuthTitleBlock(
                    title: "set_name".localized,
                    subtitle: "name_visible_message".localized,
                    metrics: metrics
                )

                AuthCard(metrics: metrics) {
                    VStack(alignment: .leading, spacing: 8) {
                        AuthFieldLabel("full_name".localized)

                        TextField(
                            "",
                            text: $viewModel.fullName,
                            prompt: Text("enter_full_name".localized).foregroundColor(OnboardingColors.textSecondary)
                        )
                        .font(.system(size: 19, weight: .semibold, design: .rounded))
                        .foregroundStyle(OnboardingColors.textPrimary)
                        .tint(OnboardingColors.textPrimary)
                        .textInputAutocapitalization(.words)
                        .textContentType(.name)
                        .submitLabel(.done)
                        .focused($isNameFocused)
                    }
                }

                AuthErrorText(viewModel.errorMessage)
            }
            .onAppear {
                if shouldFetchCurrentUser {
                    Task { await viewModel.fetchCurrentUser() }
                }
                if autoFocusNameField {
                    DispatchQueue.main.async {
                        isNameFocused = true
                    }
                }
            }
            .onTapGesture { isNameFocused = false }
        } bottom: { metrics in
            VStack(spacing: metrics.bottomSpacing) {
                AuthPrimaryButton(
                    title: "continue".localized,
                    isLoading: viewModel.isLoading,
                    isEnabled: !viewModel.fullName.isEmpty,
                    metrics: metrics
                ) {
                    Task { await viewModel.updateProfile(appState: appState) }
                }

                AuthSecondaryButton(title: "skip_for_now".localized, metrics: metrics) {
                    Task { await viewModel.skipProfileSetup(appState: appState) }
                }
            }
        }
        .keyboardToolbar()
    }
}

// MARK: - Step 4: Contact Sync

struct Step4ContactsSyncView: View {
    @ObservedObject var viewModel: AuthViewModel
    @EnvironmentObject var appState: AppState
    @StateObject private var contactsViewModel: ContactsViewModel
    @State private var loadedExistingContacts = false
    @State private var didSyncContacts = false
    private let shouldLoadExistingContacts: Bool

    init(
        viewModel: AuthViewModel,
        contactsViewModel: ContactsViewModel? = nil,
        shouldLoadExistingContacts: Bool = true,
        didSyncContacts: Bool = false
    ) {
        self.viewModel = viewModel
        _contactsViewModel = StateObject(wrappedValue: contactsViewModel ?? ContactsViewModel())
        self.shouldLoadExistingContacts = shouldLoadExistingContacts
        _didSyncContacts = State(initialValue: didSyncContacts)
    }

    var body: some View {
        AuthScaffold(step: 4, totalSteps: 4, showBackButton: true, onBack: { viewModel.goBack() }) { metrics in
            VStack(alignment: .leading, spacing: metrics.sectionSpacing) {
                AuthHeroBadge(icon: "person.2.fill", metrics: metrics)

                AuthTitleBlock(
                    title: "sync_contacts".localized,
                    subtitle: "find_friends_message".localized,
                    metrics: metrics
                )

                AuthCard(metrics: metrics) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("contact_sync_info".localized)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(OnboardingColors.textSecondary)

                        if !contactsViewModel.contacts.isEmpty {
                            let count = contactsViewModel.contacts.count
                            // let suffix = count == 1 ? "" : "s" // Logic handled by string format if needed, or simple count
                            Text(String(format: "synced_contacts_count".localized, count))
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(OnboardingColors.textPrimary)
                        }

                        if let message = contactsViewModel.syncStatusMessage {
                            Text(message) // Status messages might come from logic, ensure they are localized there too or here
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(OnboardingColors.textSecondary)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("synced_contacts".localized)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(OnboardingColors.textPrimary)

                    if contactsViewModel.contacts.isEmpty && !contactsViewModel.isLoading {
                        Text("no_synced_contacts".localized)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(OnboardingColors.textSecondary)
                    } else {
                        ForEach(contactsViewModel.contacts) { contact in
                            AuthSyncedContactRow(contact: contact)
                        }
                    }
                }

                if contactsViewModel.isLoading {
                    ProgressView()
                        .tint(OnboardingColors.textPrimary)
                }

                AuthErrorText(contactsViewModel.errorMessage)
                AuthErrorText(viewModel.errorMessage)
            }
            .task {
                guard shouldLoadExistingContacts else { return }
                if !loadedExistingContacts {
                    loadedExistingContacts = true
                    await contactsViewModel.fetchContacts()
                    didSyncContacts = !contactsViewModel.contacts.isEmpty
                }
            }
        } bottom: { metrics in
            VStack(spacing: metrics.bottomSpacing) {
                AuthSecondaryButton(
                    title: contactsViewModel.isLoading ? "syncing".localized : "contacts_sync_button".localized,
                    metrics: metrics
                ) {
                    Task {
                        let success = await contactsViewModel.syncDeviceContacts()
                        if success {
                            didSyncContacts = true
                            Analytics.track("auth_contacts_synced")
                        }
                    }
                }
                .disabled(contactsViewModel.isLoading || viewModel.isLoading)

                AuthPrimaryButton(
                    title: "continue".localized,
                    isLoading: viewModel.isLoading,
                    isEnabled: true,
                    metrics: metrics
                ) {
                    Task { await viewModel.completeAuth(appState: appState, didSyncContacts: didSyncContacts) }
                }
            }
        }
    }
}

// MARK: - Components

private struct AuthSyncedContactRow: View {
    let contact: Contact
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(palette.surfaceAlt)
                    .frame(width: 44, height: 44)
                Text(initials)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.primary)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(displayName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Text(contact.phone)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
            }

            Spacer()

            Image(systemName: "bubble.left.and.bubble.right.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.primary)
        }
        .padding(12)
        .chatCardStyle(cornerRadius: 16)
    }

    private var displayName: String {
        let name = [contact.firstName, contact.lastName].compactMap { $0 }.joined(separator: " ")
        return name.isEmpty ? "contact_default_name".localized : name
    }

    private var initials: String {
        let words = displayName.split(separator: " ")
        if let first = words.first?.first {
            if words.count > 1, let second = words.last?.first {
                return "\(first)\(second)".uppercased()
            }
            return String(first).uppercased()
        }
        return "?"
    }
}

private struct AuthHeroBadge: View {
    let icon: String
    let metrics: AuthMetrics

    var body: some View {
        HStack {
            ZStack {
                Circle()
                    .fill(OnboardingColors.card)
                    .frame(width: metrics.isCompactHeight ? 64 : 74, height: metrics.isCompactHeight ? 64 : 74)
                    .overlay(
                        Circle()
                            .stroke(OnboardingColors.cardFocus, lineWidth: 1)
                    )

                Image(systemName: icon)
                    .font(.system(size: metrics.isCompactHeight ? 24 : 28, weight: .semibold))
                    .foregroundStyle(OnboardingColors.textPrimary)
            }
            Spacer()
        }
    }
}

private struct AuthTitleBlock: View {
    let title: String
    let subtitle: String
    let metrics: AuthMetrics

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: metrics.titleSize, weight: .heavy, design: .rounded))
                .foregroundStyle(OnboardingColors.textPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.85)

            Text(subtitle)
                .font(.system(size: metrics.subtitleSize, weight: .medium))
                .foregroundStyle(OnboardingColors.textSecondary)
                .lineSpacing(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct AuthFieldLabel: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .bold))
            .tracking(1.6)
            .foregroundStyle(OnboardingColors.textTertiary)
    }
}

private struct AuthCard<Content: View>: View {
    let metrics: AuthMetrics
    let content: Content

    init(metrics: AuthMetrics, @ViewBuilder content: () -> Content) {
        self.metrics = metrics
        self.content = content()
    }

    var body: some View {
        content
            .padding(.horizontal, metrics.cardPaddingHorizontal)
            .padding(.vertical, metrics.cardPaddingVertical)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(OnboardingColors.card)
            .clipShape(RoundedRectangle(cornerRadius: metrics.cardRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: metrics.cardRadius, style: .continuous)
                    .stroke(OnboardingColors.cardFocus, lineWidth: 1)
            )
    }
}

private struct OTPRow: View {
    let code: String
    let metrics: AuthMetrics

    var body: some View {
        HStack(spacing: 10) {
            ForEach(0..<6, id: \.self) { index in
                ZStack {
                    RoundedRectangle(cornerRadius: metrics.cardRadius, style: .continuous)
                        .fill(OnboardingColors.card)
                        .frame(height: metrics.otpBoxHeight)
                        .overlay(
                            RoundedRectangle(cornerRadius: metrics.cardRadius, style: .continuous)
                                .stroke(OnboardingColors.cardFocus, lineWidth: 1)
                        )

                    if index < code.count {
                        let digit = String(Array(code)[index])
                        Text(digit)
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundStyle(OnboardingColors.textPrimary)
                            .monospacedDigit()
                    } else {
                        Text("•")
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                            .foregroundStyle(OnboardingColors.textTertiary.opacity(0.42))
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

private struct AuthErrorText: View {
    let message: String?

    init(_ message: String?) {
        self.message = message
    }

    var body: some View {
        if let message, !message.isEmpty {
            Text(message)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(OnboardingColors.error)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 2)
        }
    }
}
