
import Foundation
import Swift
import Combine

protocol SessionTokenStore: AnyObject {
    var isLoggedIn: Bool { get }
    func saveToken(_ token: String)
    func getToken() -> String?
    func clearToken()
}

extension TokenManager: SessionTokenStore {}

protocol PushNotificationControlling: AnyObject {
    func handleSessionActivated()
    func handleSessionWillEnd() async
}

extension PushNotificationManager: PushNotificationControlling {}

protocol RealtimeControlling: AnyObject {
    @MainActor
    func start(userId: Int, token: String)

    @MainActor
    func stop()
}

extension RealtimeService: RealtimeControlling {}

class AppState: ObservableObject {
    @Published var isLoggedIn: Bool = false
    @Published var isOnboardingComplete: Bool = false
    @Published var currentUser: User?
    @Published var isLaunchHeroActive: Bool = false
    @Published var shouldShowContactsSyncReminder: Bool = false

    private let apiClient: APIClient
    private let tokenStore: SessionTokenStore
    private let pushManager: PushNotificationControlling
    private let realtimeService: RealtimeControlling
    private let defaults: UserDefaults

    private let onboardingCompleteKey = "onboarding_completed"
    private let onboardingStepKey = "auth_onboarding_step"
    private let contactsSyncSkippedKey = "contacts_sync_skipped"
    private let contactsSyncRemindAtKey = "contacts_sync_remind_at"
    private let meRefreshThrottleSeconds: TimeInterval = 6
    private var isFetchingMe = false
    private var lastMeRefreshAt: Date?
    
    @MainActor
    init(
        apiClient: APIClient = .shared,
        tokenStore: SessionTokenStore = TokenManager.shared,
        pushManager: PushNotificationControlling = PushNotificationManager.shared,
        realtimeService: RealtimeControlling? = nil,
        defaults: UserDefaults = .standard
    ) {
        self.apiClient = apiClient
        self.tokenStore = tokenStore
        self.pushManager = pushManager
        self.realtimeService = realtimeService ?? RealtimeService.shared
        self.defaults = defaults
        self.isLoggedIn = tokenStore.isLoggedIn

        // Migration: existing logged-in users were already onboarded before this flag existed.
        if defaults.object(forKey: onboardingCompleteKey) == nil {
            defaults.set(isLoggedIn, forKey: onboardingCompleteKey)
        }
        self.isOnboardingComplete = defaults.bool(forKey: onboardingCompleteKey)
        refreshContactsSyncReminder()

        if isLoggedIn {
            fetchMe(force: true)
        }
    }
    
    func login(token: String, user: User) {
        tokenStore.saveToken(token)
        startRealtime(for: user, token: token)
        pushManager.handleSessionActivated()
        Task { @MainActor in
            self.resetSessionScopedCaches()
            self.currentUser = user
            self.isLoggedIn = true
            self.setOnboardingComplete(true)
            self.clearOnboardingProgress()
            self.refreshContactsSyncReminder()
        }
    }

    func markOnboardingIncomplete(resumeStep: Int) {
        setOnboardingComplete(false)
        defaults.set(max(resumeStep, 1), forKey: onboardingStepKey)
        Analytics.track("auth_onboarding_incomplete", properties: ["resume_step": "\(max(resumeStep, 1))"])
    }

    func markOnboardingStep(_ step: Int) {
        defaults.set(max(step, 1), forKey: onboardingStepKey)
        Analytics.track("auth_onboarding_step", properties: ["step": "\(max(step, 1))"])
    }
    
    func logout() async {
        await pushManager.handleSessionWillEnd()
        await stopRealtime()

        do {
            try await apiClient.requestVoid(.logout, method: "POST")
        } catch {
            print("Logout API failed: \(error)")
        }
        
        tokenStore.clearToken()
        await MainActor.run {
            self.resetSessionScopedCaches()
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
            let response: APIResponse<User> = try await apiClient.request(.updateName, method: "PUT", body: body)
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
            await pushManager.handleSessionWillEnd()
            try await apiClient.requestVoid(.deleteAccount, method: "DELETE")
            await stopRealtime()
            tokenStore.clearToken()
            await MainActor.run {
                self.resetSessionScopedCaches()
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
            try await apiClient.requestVoid(.acceptInvite, method: "POST", body: body)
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
                let user: User = try await apiClient.request(.me)
                await MainActor.run {
                    self.currentUser = user
                    self.lastMeRefreshAt = Date()
                }
                startRealtime(for: user)
                pushManager.handleSessionActivated()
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

    func setContactsSyncStatus(synced: Bool) {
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
        defaults.set(remindAt, forKey: contactsSyncRemindAtKey)
        refreshContactsSyncReminder()
        Analytics.track("contacts_sync_snoozed", properties: ["days": "\(max(days, 1))"])
    }

    func refreshContactsSyncReminder() {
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
        defaults.set(false, forKey: contactsSyncSkippedKey)
        defaults.removeObject(forKey: contactsSyncRemindAtKey)
        shouldShowContactsSyncReminder = false
    }

    @MainActor
    private func resetSessionScopedCaches() {
        GroupsViewModel.clearCache()
        PairsViewModel.clearCache()
    }

    private func setOnboardingComplete(_ value: Bool) {
        defaults.set(value, forKey: onboardingCompleteKey)
        isOnboardingComplete = value
    }

    private func clearOnboardingProgress() {
        defaults.removeObject(forKey: onboardingStepKey)
    }

    private func startRealtime(for user: User, token explicitToken: String? = nil) {
        let resolvedToken = (explicitToken ?? tokenStore.getToken())?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let token = resolvedToken, !token.isEmpty else {
            return
        }

        Task { @MainActor in
            realtimeService.start(userId: user.id, token: token)
        }
    }

    private func stopRealtime() async {
        await MainActor.run {
            realtimeService.stop()
        }
    }
}
