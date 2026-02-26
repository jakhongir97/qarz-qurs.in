import Foundation

enum MoneyChatIntentSupport {
    static func parseDraftIntent(
        draftMessage: String,
        defaultCounterpartyName: String?,
        members: [GroupMember]?,
        currentUserName: String?
    ) -> Result<ChatIntent, ChatIntentError>? {
        let trimmed = draftMessage.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return ChatIntentParser.parse(
            trimmed,
            defaultCounterpartyName: defaultCounterpartyName,
            members: members,
            currentUserName: currentUserName
        )
    }

    @discardableResult
    static func applySubmissionOutcome(
        _ outcome: ChatIntentSubmitOutcome,
        draftMessage: inout String,
        pendingIntent: inout ChatIntent?,
        showIntentSheet: inout Bool,
        intentError: inout String?
    ) -> Bool {
        switch outcome {
        case .success:
            draftMessage = ""
            pendingIntent = nil
            showIntentSheet = false
            return true
        case .failure(let message):
            intentError = message
            return false
        }
    }
}
