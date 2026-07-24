import Foundation

enum ErrorMessageResolver {
    /// Shown when an action fails but the underlying error carries no
    /// user-readable message; failure must never be silent.
    static var fallbackMessage: String {
        "unknown_error_message".localized
    }

    static func readableMessage(for error: Error) -> String {
        if let apiError = error as? APIError, let description = apiError.errorDescription {
            return readableServerMessage(description)
        }
        return readableServerMessage(error.localizedDescription)
    }

    private static func readableServerMessage(_ message: String) -> String {
        // Match against the full message: the trailing machine code is what
        // identifies the case. It is stripped only from the raw passthrough
        // at the bottom, so users never read "… [payment.review_expired]".
        let normalized = message.lowercased()
        // Transport diction ("Request failed with status 500") is developer
        // text; users get the plain-language fallback instead.
        if normalized.hasPrefix("request failed with status") {
            return fallbackMessage
        }
        if normalized.contains("auth.otp_rate_limited") {
            return "auth_otp_rate_limited".localized
        }
        if normalized.contains("auth.otp_cooldown") {
            return "auth_otp_cooldown".localized
        }
        if normalized.contains("auth.otp_attempts_exhausted") {
            return "auth_otp_attempts_exhausted".localized
        }
        if normalized.contains("auth.otp_delivery_failed") {
            return "auth_otp_delivery_failed".localized
        }
        if normalized.contains("identity.disabled") || normalized.contains("identity.myid.not_configured") {
            return "auth_identity_unavailable".localized
        }
        if normalized.contains("identity.myid.request_failed") {
            return "auth_myid_session_failed".localized
        }
        if normalized.contains("identity.verification.session_binding_invalid") ||
            normalized.contains("identity.verification.session_mismatch") ||
            normalized.contains("identity.verification.not_found") {
            return "auth_myid_verification_expired".localized
        }
        if normalized.contains("user.delete_has_unresolved_borrow_activity") {
            return "account_delete_unresolved_borrow_activity".localized
        }
        if normalized.contains("payment.review_") {
            return "payment_review_again".localized
        }
        // Unmapped server text passes through, minus any machine-code suffix.
        var passthrough = message
        if let codeRange = passthrough.range(of: #" \[[A-Za-z0-9_.]+\]$"#, options: .regularExpression) {
            passthrough.removeSubrange(codeRange)
        }
        return passthrough
    }
}
