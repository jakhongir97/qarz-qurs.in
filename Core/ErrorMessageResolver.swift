import Foundation

enum ErrorMessageResolver {
    /// Shown when an action fails but the underlying error carries no
    /// user-readable message; failure must never be silent.
    static var fallbackMessage: String {
        "unknown_error_message".localized
    }

    static func readableMessage(for error: Error) -> String {
        if let transport = transportMessage(for: error) {
            return transport
        }
        if let apiError = error as? APIError {
            switch apiError {
            case .invalidURL, .noData, .decodingError, .invalidResponse:
                // Developer diction ("Invalid request URL.", "Failed to decode
                // server response.", "Unknown response") is not user copy; all
                // four are the same "something went wrong, try again" state to
                // the person.
                return fallbackMessage
            case .serverError, .unauthorized, .staleSession:
                break
            }
        }
        if let apiError = error as? APIError, let description = apiError.errorDescription {
            return readableServerMessage(description)
        }
        return readableServerMessage(error.localizedDescription)
    }

    /// Transport failures arrive as raw `URLError`s, whose `localizedDescription`
    /// is Foundation prose in the DEVICE language — wrong for an app with its own
    /// language switcher, and it never names "offline" as a designed state.
    private static func transportMessage(for error: Error) -> String? {
        guard let urlError = error as? URLError else { return nil }
        switch urlError.code {
        case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff:
            return "error_offline".localized
        case .timedOut:
            return "error_timed_out".localized
        case .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed, .secureConnectionFailed:
            return "error_server_unreachable".localized
        case .cancelled:
            // Callers decide whether a cancelled request is worth surfacing.
            return nil
        default:
            return fallbackMessage
        }
    }

    private static func readableServerMessage(_ message: String) -> String {
        // Match against the full message: the trailing machine code (e.g.
        // "… [payment.review_expired]") is what identifies each known case below.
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
        // Anything past the known codes is unmapped server prose. Even with the
        // Accept-Language header we now send, a given deployment may still answer in
        // a language the user did not choose, and echoing that foreign sentence reads
        // worse than one clean localized line. So unmapped prose resolves to the
        // localized generic fallback rather than the raw server text. Known codes are
        // all handled above and are unaffected.
        return fallbackMessage
    }
}
