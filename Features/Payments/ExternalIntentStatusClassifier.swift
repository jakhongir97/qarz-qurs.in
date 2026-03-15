import Foundation

enum ExternalIntentStatusClassifier {
    private static let succeededStatuses: Set<String> = [
        "succeeded",
        "success",
        "completed",
        "paid",
        "settled"
    ]

    private static let terminalStatuses: Set<String> = [
        "succeeded",
        "success",
        "completed",
        "paid",
        "settled",
        "failed",
        "canceled",
        "cancelled",
        "expired"
    ]

    static func isTerminal(_ rawStatus: String?) -> Bool {
        guard let rawStatus else { return false }
        let normalized = rawStatus
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        guard !normalized.isEmpty else { return false }
        return terminalStatuses.contains(normalized)
    }

    static func isSucceeded(_ rawStatus: String?) -> Bool {
        guard let rawStatus else { return false }
        let normalized = rawStatus
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        guard !normalized.isEmpty else { return false }
        return succeededStatuses.contains(normalized)
    }
}
