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

    static func applyParseResult(
        _ parseResult: Result<ChatIntent, ChatIntentError>,
        pendingIntent: inout ChatIntent?,
        showIntentSheet: inout Bool,
        intentError: inout String?
    ) {
        switch parseResult {
        case .success(let intent):
            pendingIntent = intent
            showIntentSheet = true
        case .failure(let error):
            intentError = error.localizedDescription
        }
    }

    static func parseAndPresentDraftIntent(
        draftMessage: String,
        defaultCounterpartyName: String?,
        members: [GroupMember]?,
        currentUserName: String?,
        dismissKeyboard: () -> Void,
        pendingIntent: inout ChatIntent?,
        showIntentSheet: inout Bool,
        intentError: inout String?
    ) {
        guard let parseResult = parseDraftIntent(
            draftMessage: draftMessage,
            defaultCounterpartyName: defaultCounterpartyName,
            members: members,
            currentUserName: currentUserName
        ) else {
            return
        }

        dismissKeyboard()
        applyParseResult(
            parseResult,
            pendingIntent: &pendingIntent,
            showIntentSheet: &showIntentSheet,
            intentError: &intentError
        )
    }

    static func beginSubmission(
        pendingIntent: ChatIntent?,
        isSubmittingIntent: inout Bool
    ) -> ChatIntent? {
        guard let intent = pendingIntent else { return nil }
        isSubmittingIntent = true
        return intent
    }

    @discardableResult
    static func completeSubmission(
        _ outcome: ChatIntentSubmitOutcome,
        draftMessage: inout String,
        pendingIntent: inout ChatIntent?,
        showIntentSheet: inout Bool,
        intentError: inout String?,
        isSubmittingIntent: inout Bool
    ) -> Bool {
        isSubmittingIntent = false
        return applySubmissionOutcome(
            outcome,
            draftMessage: &draftMessage,
            pendingIntent: &pendingIntent,
            showIntentSheet: &showIntentSheet,
            intentError: &intentError
        )
    }

    @discardableResult
    static func completeSubmission(
        _ outcome: ChatIntentSubmitOutcome,
        draftMessage: inout String,
        pendingIntent: inout ChatIntent?,
        showIntentSheet: inout Bool,
        intentError: inout String?,
        isSubmittingIntent: inout Bool,
        refreshOnSuccess: () -> Void
    ) -> Bool {
        let shouldRefresh = completeSubmission(
            outcome,
            draftMessage: &draftMessage,
            pendingIntent: &pendingIntent,
            showIntentSheet: &showIntentSheet,
            intentError: &intentError,
            isSubmittingIntent: &isSubmittingIntent
        )
        if shouldRefresh {
            refreshOnSuccess()
        }
        return shouldRefresh
    }

    @MainActor
    @discardableResult
    static func submitIntent(
        pendingIntent: ChatIntent?,
        isSubmittingIntent: inout Bool,
        executeSubmission: @escaping (ChatIntent) async -> ChatIntentSubmitOutcome,
        applyOutcome: @escaping @MainActor (ChatIntentSubmitOutcome) -> Void
    ) -> Task<Void, Never>? {
        guard let intent = beginSubmission(
            pendingIntent: pendingIntent,
            isSubmittingIntent: &isSubmittingIntent
        ) else {
            return nil
        }

        return Task {
            let outcome = await executeSubmission(intent)
            await MainActor.run {
                applyOutcome(outcome)
            }
        }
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
