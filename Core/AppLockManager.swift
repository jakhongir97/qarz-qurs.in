import Foundation
import LocalAuthentication
import SwiftUI

@MainActor
final class AppLockManager: ObservableObject {
    static let shared = AppLockManager()

    @Published private(set) var isLocked = false
    @Published private(set) var isAuthenticating = false
    @Published private(set) var errorMessage: String?

    private var didPrepareAtLaunch = false
    private var activeAuthenticationID: UUID?
    private var activeContext: LAContext?
    private(set) var requiresManualRetry = false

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
            isLocked = true
            requiresManualRetry = false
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
            } else {
                isLocked = true
                errorMessage = "unlock_failed".localized
                requiresManualRetry = true
            }
        } catch {
            guard activeAuthenticationID == authenticationID else { return }
            requiresManualRetry = true
            finishAuthentication(authenticationID)
            isLocked = true
            errorMessage = readableMessage(for: error)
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
