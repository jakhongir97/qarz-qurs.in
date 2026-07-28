import Foundation
import LocalAuthentication
import SwiftUI
import UIKit

@MainActor
final class AppLockManager: ObservableObject {
    static let shared = AppLockManager()

    @Published private var lockState: LockState = .unlocked
    @Published private(set) var errorMessage: String?
    /// True when the device's enrolled biometrics changed since the lock was last satisfied
    /// (a face/fingerprint was added or removed). Surfaced so the UI can warn the user.
    @Published private(set) var biometricStateChanged = false

    private var didPrepareAtLaunch = false
    private var activeContext: LAContext?
    private let domainStateDefaultsKey = "applock_biometric_domain_state"

    private enum LockState {
        case unlocked
        case locked(authenticationPending: Bool, systemRetryAvailable: Bool)
        case authenticating(id: UUID, systemRetryAvailable: Bool)
    }

    init() {}

    var isLocked: Bool {
        if case .unlocked = lockState {
            return false
        }
        return true
    }

    var isAuthenticating: Bool {
        if case .authenticating = lockState {
            return true
        }
        return false
    }

    var hasPendingAuthentication: Bool {
        if case .locked(authenticationPending: true, systemRetryAvailable: _) = lockState {
            return true
        }
        return false
    }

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
            lockState = .locked(
                authenticationPending: true,
                systemRetryAvailable: true
            )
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
            clearLockState()
            return
        }

        // `.inactive` is still foreground: Face ID, Control Center, calls, and
        // permission prompts all pass through it. Only a real background transition
        // starts a new lock cycle.
        guard phase == .background else { return }

        invalidateActiveAuthentication()
        lockState = .locked(
            authenticationPending: true,
            systemRetryAvailable: true
        )
        errorMessage = nil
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
            // Enabling the preference locks immediately, but waits for the explicit
            // Unlock tap instead of presenting Face ID over the settings interaction.
            invalidateActiveAuthentication()
            lockState = .locked(
                authenticationPending: false,
                systemRetryAvailable: true
            )
            errorMessage = nil
        } else {
            clearLockState()
        }
    }

    /// Keeps a tap made during foreground activation instead of silently dropping it.
    /// The root consumes the request as soon as UIKit reports an interactive app.
    func requestManualAuthentication() {
        guard case .locked = lockState else { return }
        lockState = .locked(
            authenticationPending: true,
            systemRetryAvailable: true
        )
    }

    func authenticateIfRequested(
        isApplicationActive: @MainActor () -> Bool = {
            UIApplication.shared.applicationState == .active
        }
    ) async {
        // This check and the transition to `.authenticating` intentionally happen
        // together on the main actor. A request queued while backgrounding must stay
        // pending for the next activation instead of being consumed off-screen.
        guard isApplicationActive() else { return }
        guard case let .locked(
            authenticationPending: true,
            systemRetryAvailable: systemRetryAvailable
        ) = lockState else {
            return
        }

        errorMessage = nil

        let context = LAContext()
        context.localizedFallbackTitle = "unlock_use_passcode".localized
        let authenticationID = UUID()
        activeContext = context
        lockState = .authenticating(
            id: authenticationID,
            systemRetryAvailable: systemRetryAvailable
        )

        var policyError: NSError?
        let canEvaluate = context.canEvaluatePolicy(
            .deviceOwnerAuthentication,
            error: &policyError
        )

        guard canEvaluate else {
            guard finishAuthentication(authenticationID) != nil else { return }
            lockState = .locked(
                authenticationPending: false,
                systemRetryAvailable: true
            )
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
            let isAuthenticated = try await context.evaluatePolicy(
                .deviceOwnerAuthentication,
                localizedReason: "unlock_required_reason".localized
            )
            guard finishAuthentication(authenticationID) != nil else { return }

            if isAuthenticated {
                lockState = .unlocked
                errorMessage = nil
                // Re-baseline to the enrollment that just satisfied the lock.
                if let current = currentDomainState {
                    UserDefaults.standard.set(current, forKey: domainStateDefaultsKey)
                }
                biometricStateChanged = false
            } else {
                lockState = .locked(
                    authenticationPending: false,
                    systemRetryAvailable: true
                )
                errorMessage = "unlock_failed".localized
                // A failed unlock was visual-only; give it the same error buzz every
                // other refused outcome in the app carries. (No success haptic — the
                // biometric system UI already acknowledges a successful unlock.)
                AppHaptics.error()
            }
        } catch {
            guard let retryAvailable = finishAuthentication(authenticationID) else { return }

            // Cancellation already has native system feedback. Leaving the calm lock
            // screen and its retry action is clearer than adding a red error and buzz.
            if isSystemCancellation(error) {
                lockState = .locked(
                    authenticationPending: retryAvailable,
                    systemRetryAvailable: false
                )
                errorMessage = nil

                // `didBecomeActive` can race ahead of LocalAuthentication's callback.
                // Spend the single retry here if UIKit is already active; a second
                // system cancellation stops on the manual-retry screen.
                if retryAvailable, isApplicationActive() {
                    await authenticateIfRequested(isApplicationActive: isApplicationActive)
                }
                return
            }

            lockState = .locked(
                authenticationPending: false,
                systemRetryAvailable: true
            )
            guard !isUserCancellation(error) else {
                errorMessage = nil
                return
            }

            errorMessage = readableMessage(for: error)
            AppHaptics.error()
        }
    }

    private func clearLockState() {
        invalidateActiveAuthentication()
        lockState = .unlocked
        errorMessage = nil
        biometricStateChanged = false
    }

    private func invalidateActiveAuthentication() {
        activeContext?.invalidate()
        activeContext = nil
    }

    @discardableResult
    private func finishAuthentication(_ authenticationID: UUID) -> Bool? {
        guard case let .authenticating(
            id: activeID,
            systemRetryAvailable: systemRetryAvailable
        ) = lockState,
              activeID == authenticationID else {
            return nil
        }
        activeContext = nil
        return systemRetryAvailable
    }

    private func isUserCancellation(_ error: Error) -> Bool {
        guard let authError = error as? LAError else { return false }
        return authError.code == .userCancel
    }

    private func isSystemCancellation(_ error: Error) -> Bool {
        guard let authError = error as? LAError else { return false }
        return authError.code == .appCancel || authError.code == .systemCancel
    }

    private func readableMessage(for error: Error) -> String {
        guard let authError = error as? LAError else {
            return "unlock_failed".localized
        }

        switch authError.code {
        case .biometryLockout:
            return "unlock_biometry_locked".localized
        default:
            return "unlock_failed".localized
        }
    }
}
