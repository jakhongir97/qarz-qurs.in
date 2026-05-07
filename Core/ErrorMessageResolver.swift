import Foundation

enum ErrorMessageResolver {
    static func readableMessage(for error: Error) -> String {
        if let apiError = error as? APIError, let description = apiError.errorDescription {
            return readableServerMessage(description)
        }
        return readableServerMessage(error.localizedDescription)
    }

    private static func readableServerMessage(_ message: String) -> String {
        let normalized = message.lowercased()
        if normalized.contains("identity.disabled") {
            return "Identity verification is disabled on this server. Enable MyID on the backend and try again."
        }
        if normalized.contains("identity.myid.request_failed") {
            return "Unable to create a MyID session. Check the dev backend MyID credentials, environment, base URL, and outbound connectivity."
        }
        return message
    }
}
