import Foundation
import LocalAuthentication
import SwiftUI

@MainActor
final class AppLockManager: ObservableObject {
    static let shared = AppLockManager()

    @Published private(set) var isLocked = false
    @Published private(set) var isAuthenticating = false
    @Published private(set) var errorMessage: String?
    /// True when the device's enrolled biometrics changed since the lock was last satisfied
    /// (a face/fingerprint was added or removed). Surfaced so the UI can warn the user.
    @Published private(set) var biometricStateChanged = false

    private var didPrepareAtLaunch = false
    private var activeAuthenticationID: UUID?
    private var activeContext: LAContext?
    private(set) var requiresManualRetry = false
    private let domainStateDefaultsKey = "applock_biometric_domain_state"

    init() {}

    func shouldProtectAuthenticatedContent(
        isLoggedIn: Bool,
        isFaceIDEnabled: Bool
    ) -> Bool {
        Self.shouldProtectAuthenticatedContent(
            isLoggedIn: isLoggedIn,
            isFaceIDEnabled: isFaceIDEnabled,
            didPrepareAtLaunch: didPrepareAtLaunch,
            isLocked: isLocked
        )
    }

    nonisolated static func shouldProtectAuthenticatedContent(
        isLoggedIn: Bool,
        isFaceIDEnabled: Bool,
        didPrepareAtLaunch: Bool,
        isLocked: Bool
    ) -> Bool {
        isLoggedIn && isFaceIDEnabled && (!didPrepareAtLaunch || isLocked)
    }

    func prepareAtLaunch(isLoggedIn: Bool, isFaceIDEnabled: Bool) {
        guard !didPrepareAtLaunch else { return }

        if isLoggedIn, isFaceIDEnabled {
            isLocked = true
            requiresManualRetry = false
        } else {
            clearLockState()
        }
        didPrepareAtLaunch = true
    }

    func handleScenePhaseChange(
        _ phase: ScenePhase,
        isLoggedIn: Bool,
        isFaceIDEnabled: Bool
    ) {
        guard isLoggedIn, isFaceIDEnabled else {
            return
        }

        if phase == .inactive || phase == .background {
            isLocked = true
            if !isAuthenticating {
                requiresManualRetry = false
                errorMessage = nil
            }
        }
    }

    func handleSessionChange(
        isLoggedIn: Bool,
        isFaceIDEnabled: Bool
    ) {
        guard isLoggedIn, isFaceIDEnabled else {
            clearLockState()
            return
        }

        // A fresh sign-in already proves user presence. Preserve an existing lock,
        // but wait until the next background transition before locking a new session.
    }

    func handleFaceIDPreferenceChange(
        isFaceIDEnabled: Bool,
        isLoggedIn: Bool
    ) {
        guard isLoggedIn else {
            clearLockState()
            return
        }

        if isFaceIDEnabled {
            // The lock engages immediately — deferring it to the next background
            // transition would leave the switch reading ON over an unprotected
            // foreground — but the system biometric prompt does NOT fire on this
            // path. `requiresManualRetry` is what `triggerUnlockIfNeeded` reads to
            // decide whether to prompt automatically, so setting it here means the
            // user who just flipped the switch inside Settings is shown the lock
            // screen with its Unlock button rather than ambushed by a Face ID sheet
            // they did not ask for — and a reflexive Cancel no longer latches an
            // error on a screen they reached by touching a preference. Nothing is
            // skipped: unlocking still requires a full policy evaluation.
            isLocked = true
            requiresManualRetry = true
            errorMessage = nil
        } else {
            clearLockState()
        }
    }

    func authenticateIfNeeded() async {
        guard isLocked else { return }
        guard !isAuthenticating else { return }

        isAuthenticating = true
        errorMessage = nil

        let context = LAContext()
        context.localizedFallbackTitle = "unlock_use_passcode".localized
        let authenticationID = UUID()
        activeAuthenticationID = authenticationID
        activeContext = context

        var policyError: NSError?
        let canEvaluate = context.canEvaluatePolicy(
            .deviceOwnerAuthentication,
            error: &policyError
        )

        guard canEvaluate else {
            requiresManualRetry = true
            finishAuthentication(authenticationID)
            isLocked = true
            errorMessage = "unlock_unavailable".localized
            return
        }

        // canEvaluatePolicy populates evaluatedPolicyDomainState. If it differs from the
        // baseline captured at the last successful unlock, the enrolled biometric set changed.
        let currentDomainState = context.evaluatedPolicyDomainState
        if let baseline = UserDefaults.standard.data(forKey: domainStateDefaultsKey),
           let current = currentDomainState,
           baseline != current {
            biometricStateChanged = true
        }

        do {
            let isAuthenticated = try await evaluate(
                context: context,
                reason: "unlock_required_reason".localized
            )
            guard activeAuthenticationID == authenticationID else { return }
            finishAuthentication(authenticationID)

            if isAuthenticated {
                isLocked = false
                errorMessage = nil
                requiresManualRetry = false
                // Re-baseline to the enrollment that just satisfied the lock.
                if let current = currentDomainState {
                    UserDefaults.standard.set(current, forKey: domainStateDefaultsKey)
                }
                biometricStateChanged = false
            } else {
                isLocked = true
                errorMessage = "unlock_failed".localized
                requiresManualRetry = true
                // A failed unlock was visual-only; give it the same error buzz every
                // other refused outcome in the app carries. (No success haptic — the
                // biometric system UI already acknowledges a successful unlock.)
                AppHaptics.error()
            }
        } catch {
            guard activeAuthenticationID == authenticationID else { return }
            requiresManualRetry = true
            finishAuthentication(authenticationID)
            isLocked = true
            errorMessage = readableMessage(for: error)
            AppHaptics.error()
        }
    }

    private func clearLockState() {
        activeContext?.invalidate()
        activeContext = nil
        activeAuthenticationID = nil
        isLocked = false
        isAuthenticating = false
        errorMessage = nil
        requiresManualRetry = false
        biometricStateChanged = false
    }

    private func finishAuthentication(_ authenticationID: UUID) {
        guard activeAuthenticationID == authenticationID else { return }
        activeContext = nil
        activeAuthenticationID = nil
        isAuthenticating = false
    }

    private func evaluate(
        context: LAContext,
        reason: String
    ) async throws -> Bool {
        try await withCheckedThrowingContinuation { continuation in
            context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { success, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                continuation.resume(returning: success)
            }
        }
    }

    private func readableMessage(for error: Error) -> String {
        guard let authError = error as? LAError else {
            return "unlock_failed".localized
        }

        switch authError.code {
        case .userCancel, .appCancel, .systemCancel:
            return "unlock_cancelled".localized
        case .biometryLockout:
            return "unlock_biometry_locked".localized
        default:
            return "unlock_failed".localized
        }
    }
}
