
import Foundation
import Swift
import Combine

class AppState: ObservableObject {
    @Published var isLoggedIn: Bool = false
    @Published var isOnboardingComplete: Bool = false
    @Published var currentUser: User?
    @Published var isLaunchHeroActive: Bool = false
    @Published var shouldShowContactsSyncReminder: Bool = false

    private let onboardingCompleteKey = "onboarding_completed"
    private let onboardingStepKey = "auth_onboarding_step"
    private let contactsSyncSkippedKey = "contacts_sync_skipped"
    private let contactsSyncRemindAtKey = "contacts_sync_remind_at"
    private let supportedCurrencyCodesKey = "supported_currency_codes"
    private let meRefreshThrottleSeconds: TimeInterval = 6
    private var isFetchingMe = false
    private var lastMeRefreshAt: Date?
    
    init() {
        let defaults = UserDefaults.standard
        self.isLoggedIn = TokenManager.shared.isLoggedIn

        // Migration: existing logged-in users were already onboarded before this flag existed.
        if defaults.object(forKey: onboardingCompleteKey) == nil {
            defaults.set(isLoggedIn, forKey: onboardingCompleteKey)
        }
        self.isOnboardingComplete = defaults.bool(forKey: onboardingCompleteKey)
        refreshContactsSyncReminder()

        if isLoggedIn {
            fetchMe(force: true)
            Task { await refreshSupportedCurrencyCodes() }
        }
    }
    
    func login(token: String, user: User) {
        TokenManager.shared.saveToken(token)
        startRealtime(for: user, token: token)
        DispatchQueue.main.async {
            self.currentUser = user
            self.isLoggedIn = true
            self.setOnboardingComplete(true)
            self.clearOnboardingProgress()
            self.refreshContactsSyncReminder()
        }
        Task { await refreshSupportedCurrencyCodes() }
    }

    func markOnboardingIncomplete(resumeStep: Int) {
        setOnboardingComplete(false)
        UserDefaults.standard.set(max(resumeStep, 1), forKey: onboardingStepKey)
        Analytics.track("auth_onboarding_incomplete", properties: ["resume_step": "\(max(resumeStep, 1))"])
    }

    func markOnboardingStep(_ step: Int) {
        UserDefaults.standard.set(max(step, 1), forKey: onboardingStepKey)
        Analytics.track("auth_onboarding_step", properties: ["step": "\(max(step, 1))"])
    }
    
    func logout() async {
        await stopRealtime()

        do {
            try await APIClient.shared.requestVoid(.logout, method: "POST")
        } catch {
            print("Logout API failed: \(error)")
        }
        
        TokenManager.shared.clearToken()
        await MainActor.run {
            self.currentUser = nil
            self.isLoggedIn = false
            self.setOnboardingComplete(false)
            self.clearOnboardingProgress()
            self.clearContactsSyncReminder()
            self.isFetchingMe = false
            self.lastMeRefreshAt = nil
        }
    }
    
    func updateName(firstName: String, lastName: String) async -> Bool {
        do {
            let body = ["first_name": firstName, "last_name": lastName]
            let response: APIResponse<User> = try await APIClient.shared.request(.updateName, method: "PUT", body: body)
            await MainActor.run {
                self.currentUser = response.data
            }
            return true
        } catch {
            print("Failed to update name: \(error)")
            return false
        }
    }
    
    func deleteAccount() async -> Bool {
        do {
            try await APIClient.shared.requestVoid(.deleteAccount, method: "DELETE")
            await stopRealtime()
            TokenManager.shared.clearToken()
            await MainActor.run {
                self.currentUser = nil
                self.isLoggedIn = false
                self.setOnboardingComplete(false)
                self.clearOnboardingProgress()
                self.clearContactsSyncReminder()
                self.isFetchingMe = false
                self.lastMeRefreshAt = nil
            }
            return true
        } catch {
            print("Failed to delete account: \(error)")
            return false
        }
    }
    
    func acceptInvite(token: String) async -> Bool {
        do {
            let body = ["token": token]
            try await APIClient.shared.requestVoid(.acceptInvite, method: "POST", body: body)
            return true
        } catch {
            print("Failed to accept invite: \(error)")
            return false
        }
    }
    
    func fetchMe(force: Bool = false) {
        if isFetchingMe {
            return
        }

        if !force,
           let lastRefresh = lastMeRefreshAt,
           Date().timeIntervalSince(lastRefresh) < meRefreshThrottleSeconds {
            return
        }

        isFetchingMe = true
        Task {
            defer { self.isFetchingMe = false }

            do {
                let user: User = try await APIClient.shared.request(.me)
                await MainActor.run {
                    self.currentUser = user
                    self.lastMeRefreshAt = Date()
                }
                startRealtime(for: user)
            } catch {
                print("Failed to fetch user: \(error)")
                // If unauthorized, token might be invalid
                if case APIError.unauthorized = error {
                    Task {
                        await logout()
                    }
                }
            }
        }
    }

    func refreshSupportedCurrencyCodes() async {
        do {
            let response: AppEnumsResponse = try await APIClient.shared.request(.enums)
            let codes = response.currencyCodes
            guard !codes.isEmpty else { return }
            UserDefaults.standard.set(codes.joined(separator: ","), forKey: supportedCurrencyCodesKey)
        } catch {
            // Non-blocking bootstrap helper.
            print("Failed to refresh currency codes: \(error)")
        }
    }

    func setContactsSyncStatus(synced: Bool) {
        let defaults = UserDefaults.standard
        if synced {
            defaults.set(false, forKey: contactsSyncSkippedKey)
            defaults.removeObject(forKey: contactsSyncRemindAtKey)
        } else {
            defaults.set(true, forKey: contactsSyncSkippedKey)
            let remindAt = Date().addingTimeInterval(2 * 24 * 60 * 60)
            defaults.set(remindAt, forKey: contactsSyncRemindAtKey)
        }
        refreshContactsSyncReminder()
        Analytics.track("contacts_sync_status", properties: ["synced": synced ? "true" : "false"])
    }

    func snoozeContactsSyncReminder(days: Int = 7) {
        let remindAt = Date().addingTimeInterval(TimeInterval(days) * 24 * 60 * 60)
        UserDefaults.standard.set(remindAt, forKey: contactsSyncRemindAtKey)
        refreshContactsSyncReminder()
        Analytics.track("contacts_sync_snoozed", properties: ["days": "\(max(days, 1))"])
    }

    func refreshContactsSyncReminder() {
        let defaults = UserDefaults.standard
        guard isLoggedIn, isOnboardingComplete else {
            shouldShowContactsSyncReminder = false
            return
        }

        let skipped = defaults.bool(forKey: contactsSyncSkippedKey)
        guard skipped else {
            shouldShowContactsSyncReminder = false
            return
        }

        if let remindAt = defaults.object(forKey: contactsSyncRemindAtKey) as? Date,
           Date() < remindAt {
            shouldShowContactsSyncReminder = false
            return
        }

        shouldShowContactsSyncReminder = true
    }

    private func clearContactsSyncReminder() {
        let defaults = UserDefaults.standard
        defaults.set(false, forKey: contactsSyncSkippedKey)
        defaults.removeObject(forKey: contactsSyncRemindAtKey)
        shouldShowContactsSyncReminder = false
    }

    private func setOnboardingComplete(_ value: Bool) {
        UserDefaults.standard.set(value, forKey: onboardingCompleteKey)
        isOnboardingComplete = value
    }

    private func clearOnboardingProgress() {
        UserDefaults.standard.removeObject(forKey: onboardingStepKey)
    }

    private func startRealtime(for user: User, token explicitToken: String? = nil) {
        let resolvedToken = (explicitToken ?? TokenManager.shared.getToken())?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let token = resolvedToken, !token.isEmpty else {
            return
        }

        Task { @MainActor in
            RealtimeService.shared.start(userId: user.id, token: token)
        }
    }

    private func stopRealtime() async {
        await MainActor.run {
            RealtimeService.shared.stop()
        }
    }
}
