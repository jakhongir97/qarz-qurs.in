import Foundation

enum ErrorMessageResolver {
    static func readableMessage(for error: Error) -> String {
        if let apiError = error as? APIError, let description = apiError.errorDescription {
            return description
        }
        return error.localizedDescription
    }
}
