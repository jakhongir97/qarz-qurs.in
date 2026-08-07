import Foundation
import Combine

/// Who the viewer has blocked, and the two commands that change that.
///
/// Split out of `AppState` because it owns state two very different callers need:
/// the UI, which is main-actor and wants `@Published`, and the model decoders,
/// which are neither. This class serves the first; it mirrors every change into
/// `BlockedContentMasking.Registry`, which serves the second.
///
/// That split is not optional. Masking runs inside `Decodable` initialisers, off
/// the main actor, so it cannot read a `@MainActor` property — and it has to run
/// there, because the alternative is masking at the ~100 places a user-authored
/// string reaches a `Text` (`MoneyChatPresentationSupport.itemPresentation` is
/// only one of them, and is itself `nonisolated`).
///
/// The set is persisted per user. Handoff §13.8.1 lists four surfaces where the
/// server still returns a blocked user's text unmasked, so the client is doing
/// real masking work rather than decorating a server decision; if that work only
/// began once `GET /me/blocks` came back, every relaunch would render one frame
/// of exactly the content the user blocked.
@MainActor
final class ModerationStore: ObservableObject {
    static let shared = ModerationStore()

    /// The masking source of truth. Written optimistically on block, before the
    /// request leaves, so the decision is in place on the frame of the tap
    /// rather than one round trip later.
    ///
    /// "In place" is not the same as "on screen", and the difference is worth
    /// stating because Apple's wording for this precaution is that a block
    /// "should remove it from the user's feed **instantly**". Masking runs at
    /// DECODE (`Models/Moderation.swift:300-310`), so this write only governs
    /// rows decoded after it; a row already on screen keeps the text it was
    /// decoded with. A screen is instant only if it also **observes** this
    /// property and re-decides at render. Two do: the pair thread
    /// (`PairChatSections.PairTimelineBlockedText`, plus a refetch) and
    /// `PairUserInfoView`. Everywhere else a visible row updates at that
    /// screen's next fetch.
    @Published private(set) var blockedUserIds: Set<Int> = []
    /// The rows behind the Profile → Blocked users screen. Only populated by a
    /// real fetch; `blockedUserIds` can be non-empty while this is empty (a
    /// relaunch before the first refresh), which is why masking reads the set
    /// and never this.
    @Published private(set) var blocks: [UserBlock] = []
    @Published private(set) var isLoadingBlocks = false
    @Published private(set) var blocksErrorMessage: String?

    /// The report picker. Server-owned (handoff §13.7) with a compile-time
    /// fallback, because a Report button that opens an empty sheet is the same
    /// failure as no Report button at all.
    @Published private(set) var reportReasons: ReportReasonsPayload = .offlineFallback
    @Published private(set) var hasLoadedReportReasons = false

    private let apiClient: APIClient
    private let defaults: UserDefaults
    private static let blockedIdsKeyPrefix = "moderation_blocked_user_ids_v1_"
    private var currentUserId: Int?

    /// Every outstanding `POST /me/blocks` for one user, collapsed into one record.
    ///
    /// `block` used to decide its rollback from a `wasBlocked` flag read before the
    /// optimistic union and consumed two awaits later. Being `@MainActor` makes the
    /// read and the union atomic with respect to each other, which is what made the
    /// original claim look wrong — but it says nothing about the gap that matters,
    /// the one spanning the request. Two taps on the same person: tap 2 reads
    /// `wasBlocked == true` and is harmless, while tap 1 is holding `false` from
    /// before tap 2 existed. If tap 1's request stalls and fails (no custom timeout
    /// — `APIClient.swift:43` — so up to 60s) after tap 2 has returned 201, tap 1
    /// rolls the id back out of the set, the registry and UserDefaults while the
    /// server holds the block. Nothing heals it: the POST that succeeded reports
    /// success, and `AppState.refreshModerationBlocksIfVerified` is once per session.
    /// The retry that creates the overlap is ordinary, not exotic — the bubble's
    /// Block shows no spinner, so a first tap looks like nothing happened.
    private struct BlockAttempt {
        /// The session the attempt was issued in. Compared on completion for the
        /// same reason `refreshBlocks` compares it: an answer that arrives after a
        /// sign-out belongs to somebody else.
        let session: Int?
        /// Taps still waiting on the server. Only the last one may roll back.
        var outstanding: Int
        /// Whether the id was already blocked before the FIRST of them — the
        /// question `wasBlocked` was trying to answer.
        let wasBlockedBefore: Bool
        /// Set by any attempt the server accepted. One 201 among several failures
        /// still means the block exists, so nobody may undo it.
        var didSucceed: Bool
    }

    private var blockAttempts: [Int: BlockAttempt] = [:]

    /// Ids blocked optimistically while a `GET /me/blocks` was already in flight.
    ///
    /// That GET answers with a body that predates the block, and `refreshBlocks`
    /// applies the body wholesale — so without this the launch-time refresh erases
    /// a block the server has just accepted, silently and permanently (it survives
    /// relaunch, because the erase is persisted). Recorded here so the apply can
    /// union instead of replace.
    private var idsBlockedDuringRefresh: Set<Int> = []
    /// The mirror image of `idsBlockedDuringRefresh`: unblocks taken while a
    /// `GET /me/blocks` is in flight. The stale body still carries those ids,
    /// and applying it without this record would re-block — and re-persist —
    /// the person the user just restored.
    private var idsUnblockedDuringRefresh: Set<Int> = []

    init(apiClient: APIClient = .shared, defaults: UserDefaults = .standard) {
        self.apiClient = apiClient
        self.defaults = defaults
    }

    // MARK: - Session lifecycle

    /// Binds the store to a signed-in user and restores their persisted set.
    ///
    /// Called with the id rather than reading a global so a session change can
    /// never leave one account masking against another account's blocks —
    /// swapping users mid-process is what the id comparison below guards.
    func activate(userId: Int) {
        guard currentUserId != userId else { return }
        currentUserId = userId
        blocks = []
        blocksErrorMessage = nil
        hasLoadedReportReasons = false
        reportReasons = .offlineFallback
        // Bookkeeping from the departing session, dropped rather than carried: a
        // request still in flight for the previous account must not be able to
        // reach into this one's set when it finally answers.
        blockAttempts.removeAll()
        idsBlockedDuringRefresh.removeAll()
        idsUnblockedDuringRefresh.removeAll()
        // Through `applyBlockedIds`, NOT by assigning `blockedUserIds`. Every
        // mask reads `BlockedContentMasking.Registry`, and only this method
        // mirrors into it — a direct write here left the registry empty for the
        // whole of launch, so the persisted set restored a value nothing
        // consulted and the first frame rendered exactly the text it was
        // supposed to hide.
        applyBlockedIds(restoredBlockedIds(for: userId))
    }

    /// Clears everything on sign-out. The persisted set is deliberately left on
    /// disk: it is keyed by user id, and the same person signing back in should
    /// not see a blocked counterparty's text again while the first fetch runs.
    func reset() {
        // Nil FIRST, so `applyBlockedIds` skips the persist and the departing
        // account's set survives on disk for their next sign-in — while the
        // in-memory registry is still cleared, which is the part that must not
        // outlive the session. Clearing the registry is not optional: it is
        // process-wide, so a stale set would have the next account masking
        // against the previous account's blocked ids.
        currentUserId = nil
        applyBlockedIds([])
        blocks = []
        blocksErrorMessage = nil
        isLoadingBlocks = false
        hasLoadedReportReasons = false
        reportReasons = .offlineFallback
        blockAttempts.removeAll()
        idsBlockedDuringRefresh.removeAll()
        idsUnblockedDuringRefresh.removeAll()
    }

    // MARK: - Reads

    func isBlocked(_ userId: Int?) -> Bool {
        guard let userId else { return false }
        return blockedUserIds.contains(userId)
    }

    /// `GET /me/blocks`. Plain `auth:sanctum` since wepay `94a45d0` (the 1.2
    /// safety controls are deliberately the least gated routes in the API), so
    /// any live session may fire this — phone-only included.
    func refreshBlocks() async {
        guard let requestUserId = currentUserId, !isLoadingBlocks else { return }
        isLoadingBlocks = true
        blocksErrorMessage = nil
        // The window opens here and closes when this call leaves, so anything
        // recorded in it belongs to THIS request and to no other.
        idsBlockedDuringRefresh.removeAll()
        idsUnblockedDuringRefresh.removeAll()
        defer {
            isLoadingBlocks = false
            idsBlockedDuringRefresh.removeAll()
            idsUnblockedDuringRefresh.removeAll()
        }

        do {
            let response: BlockListResponse = try await apiClient.request(.blocks)
            // A sign-out or an account switch while this was in flight makes the
            // answer someone else's. Applying it would write one account's
            // blocked ids into another's registry AND persist them under the new
            // id — the exact cross-account bleed `activate` guards against.
            guard currentUserId == requestUserId else { return }

            let serverIds = Set(response.data.map(\.userId))
            // Unioned, not replaced. This body was built before any block taken
            // while it was in flight, so replacing with it un-hides a person the
            // server has just agreed to hide — and persists that, so it survives
            // relaunch. `APIClient.joinInFlightGET` coalesces identical GETs, so
            // re-asking would only be handed the same stale body; the repair has
            // to happen at the write.
            //
            // Outstanding POSTs count too: a block whose POST was already out
            // when THIS refresh started recorded nothing in
            // `idsBlockedDuringRefresh` (that window had not opened), yet its
            // optimistic id is on screen doing the hiding — dropping it here
            // would flash the text back until the POST's own refresh lands.
            // `finishBlockAttempt` still rolls the id back out if that POST
            // ultimately fails.
            let outstandingBlockIds = Set(
                blockAttempts
                    .filter { $0.value.session == requestUserId && $0.value.outstanding > 0 }
                    .keys
            )
            // And the mirror rule: an unblock taken during this window beats the
            // stale body, or the person the user just restored comes back as
            // blocked — persisted, so it would survive relaunch.
            applyBlockedIds(
                serverIds
                    .union(idsBlockedDuringRefresh)
                    .union(outstandingBlockIds)
                    .subtracting(idsUnblockedDuringRefresh)
            )
            // The rows behind Profile → Blocked users get the same treatment, for
            // the same reason: a row this response predates is a person the list
            // would otherwise not offer Unblock for — and a row for somebody just
            // unblocked is a control that would resurrect the block.
            let pendingRows = blocks.filter {
                idsBlockedDuringRefresh.contains($0.userId) && !serverIds.contains($0.userId)
            }
            blocks = response.data.filter { !idsUnblockedDuringRefresh.contains($0.userId) }
                + pendingRows
        } catch {
            // The persisted set stays exactly as it was. A failed refresh must
            // never un-hide anything.
            blocksErrorMessage = ErrorMessageResolver.visibleMessage(for: error)
        }
    }

    func loadReportReasonsIfNeeded() async {
        guard !hasLoadedReportReasons else { return }
        do {
            let response: APIResponse<ReportReasonsPayload> = try await apiClient.request(.reportReasons)
            reportReasons = response.data.reasons.isEmpty ? .offlineFallback : response.data
            hasLoadedReportReasons = true
        } catch {
            // Keep the fallback picker and let the user file the report anyway.
            // The server revalidates `reason` regardless.
        }
    }

    // MARK: - Commands

    /// Blocks a user, suppressing their words and telling the server after.
    ///
    /// The optimistic order is deliberate and is the whole point of the local
    /// set: the tap that hides a slur must hide it on this frame, not one round
    /// trip later. A refusal rolls the id back out, so the two can never
    /// disagree for longer than that trip.
    ///
    /// What this method cannot do on its own is repaint a row that was decoded
    /// **before** the tap: decode-time masking does not reach backwards, and no
    /// write here can make it. The screens that offer Block owe that half themselves,
    /// by observing `blockedUserIds`: the pair thread re-masks its rows at
    /// render and re-fetches the thread
    /// (`PairChatView.handleModerationChange`), and `PairUserInfoView` flips its
    /// verb. Any new surface that grows a Block button owes the same wiring —
    /// publishing here is necessary and is not sufficient.
    @discardableResult
    func block(userId: Int, reason: String? = nil) async -> ModerationOutcome {
        let session = currentUserId
        beginBlockAttempt(userId: userId, session: session)
        applyBlockedIds(blockedUserIds.union([userId]))
        if isLoadingBlocks {
            // A `GET /me/blocks` is already out, and its body predates this tap.
            idsBlockedDuringRefresh.insert(userId)
        }
        // A re-block inside the same refresh window supersedes any unblock taken
        // there — the two records must stay disjoint so the LAST action wins.
        idsUnblockedDuringRefresh.remove(userId)

        var body: [String: Any] = ["user_id": userId]
        if let reason, !reason.isEmpty { body["reason"] = reason }

        do {
            let response: APIResponse<UserBlock> = try await apiClient.request(
                .createBlock,
                method: "POST",
                body: body
            )
            // Recorded BEFORE the refresh is awaited, so a sibling attempt that
            // fails while that refresh runs can still see that one of them won.
            finishBlockAttempt(userId: userId, session: session, succeeded: true)
            // Refreshed rather than appended: `POST` is idempotent server-side,
            // so a second block must not produce a second row in the list.
            await refreshBlocks()
            // …except when the refresh never ran. It self-guards on
            // `isLoadingBlocks`, so a launch-time GET still in flight swallows
            // this one whole, and Profile → Blocked users would then offer no
            // Unblock for somebody the server just blocked — a control the user
            // cannot reach is the finding this screen exists to avoid. Appended
            // only when absent, which keeps the idempotence promise above.
            if currentUserId == session, !blocks.contains(where: { $0.userId == userId }) {
                blocks.append(response.data)
            }
            return .blocked(response.data)
        } catch {
            finishBlockAttempt(userId: userId, session: session, succeeded: false)
            return .failed(ErrorMessageResolver.readableMessage(for: error))
        }
    }

    private func beginBlockAttempt(userId: Int, session: Int?) {
        if var attempt = blockAttempts[userId], attempt.session == session {
            attempt.outstanding += 1
            blockAttempts[userId] = attempt
        } else {
            blockAttempts[userId] = BlockAttempt(
                session: session,
                outstanding: 1,
                wasBlockedBefore: blockedUserIds.contains(userId),
                didSucceed: false
            )
        }
    }

    /// Rolls the optimistic id back out — but only when every question the
    /// pre-await flag could not answer says it is safe to.
    private func finishBlockAttempt(userId: Int, session: Int?, succeeded: Bool) {
        guard var attempt = blockAttempts[userId], attempt.session == session else {
            // `activate`/`reset` cleared the record, i.e. the session ended under
            // this request. Whatever set is live now belongs to someone else.
            return
        }
        if succeeded { attempt.didSucceed = true }
        attempt.outstanding -= 1
        guard attempt.outstanding <= 0 else {
            // Somebody else is still waiting on this user. They decide, not us —
            // undoing the id now would un-hide it under a request still running.
            blockAttempts[userId] = attempt
            return
        }
        blockAttempts.removeValue(forKey: userId)

        guard !attempt.didSucceed,       // one of us succeeded; the block is real
              !attempt.wasBlockedBefore, // it was already hidden before any of us
              currentUserId == session   // the session moved; not our set to edit
        else { return }
        applyBlockedIds(blockedUserIds.subtracting([userId]))
        idsBlockedDuringRefresh.remove(userId)
    }

    /// Unblocks a user.
    ///
    /// Not optimistic, unlike `block`. Removing the id before the server agrees
    /// would put a blocked user's text back on screen on the strength of a
    /// request that may still fail — the asymmetry is intentional, since the two
    /// errors are not equally bad.
    @discardableResult
    func unblock(userId: Int) async -> ModerationOutcome {
        do {
            try await apiClient.requestVoid(.deleteBlock(userId: userId), method: "DELETE")
            applyBlockedIds(blockedUserIds.subtracting([userId]))
            blocks.removeAll { $0.userId == userId }
            // Forget the pending record too, or the in-flight `GET /me/blocks`
            // would union this id straight back in when it lands and re-hide
            // somebody the user has just restored — and record the unblock, so
            // that same stale body (built before the DELETE) cannot re-apply the
            // id it still carries.
            idsBlockedDuringRefresh.remove(userId)
            if isLoadingBlocks {
                idsUnblockedDuringRefresh.insert(userId)
            }
            return .unblocked
        } catch {
            // `404 moderation.block_not_found` means the row is already gone;
            // the local set is the thing that is stale, so converge on the
            // server rather than reporting an error the user cannot act on.
            if ErrorMessageResolver.serverCode(for: error) == "moderation.block_not_found" {
                applyBlockedIds(blockedUserIds.subtracting([userId]))
                blocks.removeAll { $0.userId == userId }
                idsBlockedDuringRefresh.remove(userId)
                if isLoadingBlocks {
                    idsUnblockedDuringRefresh.insert(userId)
                }
                return .unblocked
            }
            return .failed(ErrorMessageResolver.readableMessage(for: error))
        }
    }

    /// `POST /reports`. `details` is required when the reason is `other`, which
    /// the sheet enforces from `details_required_for` rather than from a literal.
    func submitReport(
        reportableType: ReportableType,
        reportableId: Int,
        reason: String,
        details: String?,
        context: ReportContext
    ) async -> ReportSubmissionOutcome {
        var body: [String: Any] = [
            "reportable_type": reportableType.rawValue,
            "reportable_id": reportableId,
            "reason": reason,
            "context": context.rawValue
        ]
        let trimmedDetails = details?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let trimmedDetails, !trimmedDetails.isEmpty {
            // `ComposerTextClamp`, not `prefix`. Laravel's `max:2000` is
            // `mb_strlen`, i.e. code points; `String.prefix` counts grapheme
            // clusters. 401 family emoji are 401 Characters and 2005 scalars, so
            // `prefix(2000)` was a no-op on the one input that needs the cut and
            // the report came back 422 — under a footer promising 2000
            // characters, and with `details` absent from
            // `APIErrorPayload.fieldNameLocalizationKey`, so the message named no
            // field at all.
            body["details"] = ComposerTextClamp.clamped(
                trimmedDetails,
                to: ModerationFieldLimits.reportDetails
            )
        }

        do {
            let response: APIResponse<ContentReportReceipt> = try await apiClient.request(
                .reports,
                method: "POST",
                body: body
            )
            return .submitted(response.data)
        } catch {
            // "You already reported this" is a success from the user's point of
            // view — the item is in the queue. Showing it as an error invites a
            // second, pointless submission (handoff §13.7).
            if ErrorMessageResolver.serverCode(for: error) == "moderation.report_already_submitted" {
                return .alreadyReported
            }
            // `moderation.report_rate_limited` covers two caps — handoff §13.7
            // states them as "10/hour per user, 10/min per IP" — and BOTH now
            // measure the wait. §0.0 ask 3 records the `moderation-reports`
            // limiter as fixed alongside `auth-otp`, and §2.1 puts it plainly:
            // "Every 429 in the API now carries `Retry-After` and a `retry_after`
            // body field, including … `moderation.report_rate_limited`."
            //
            // So `seconds(from:)` is expected to answer here rather than to be nil.
            // `nil` is still handled — the sheet then shows the message with no
            // countdown and leaves Submit live (`ReportContentSheet.submit`) — but
            // it is now the degraded path, not the ordinary one for the hourly cap.
            //
            // Only a 429 is asked at all. `retry_after` is meaningless on a 422
            // or a 403, and attaching it there would put "try again in 0:00" on a
            // refusal that retrying can never clear.
            let isThrottled = ErrorMessageResolver.serverCode(for: error) == "moderation.report_rate_limited"
            return .failed(
                ErrorMessageResolver.readableMessage(for: error),
                retryAfter: isThrottled ? AuthRetryAdvice.seconds(from: error) : nil
            )
        }
    }

    // MARK: - Persistence

    private func applyBlockedIds(_ ids: Set<Int>) {
        // Mirrored into the thread-safe registry FIRST — which is what this
        // comment always claimed and what the assignment order used to
        // contradict. Two readers depend on it: model decoders, which read it
        // off the main actor and must not decode a response already in flight
        // against the previous set; and the pair thread, whose cards subscribe
        // to `blockedUserIds` and then re-run the mask against the registry
        // (`PairTimelineBlockedText`). Publishing before mirroring means the
        // rebuild those subscribers are about to be scheduled for is aimed at a
        // registry that has not moved yet.
        BlockedContentMasking.Registry.replace(with: ids)
        blockedUserIds = ids
        guard let currentUserId else { return }
        defaults.set(Array(ids).sorted(), forKey: Self.blockedIdsKey(for: currentUserId))
    }

    private func restoredBlockedIds(for userId: Int) -> Set<Int> {
        let stored = defaults.array(forKey: Self.blockedIdsKey(for: userId)) as? [Int] ?? []
        return Set(stored)
    }

    private static func blockedIdsKey(for userId: Int) -> String {
        "\(blockedIdsKeyPrefix)\(userId)"
    }
}

/// `GET /me/blocks` answers `{ "data": [...], "total": n }` — the `GET /contacts`
/// shape, not the length-aware paginator (`ListUserBlocksController.php`).
private struct BlockListResponse: Decodable {
    let data: [UserBlock]
    let total: Int?
}

enum ModerationOutcome {
    case blocked(UserBlock)
    case unblocked
    case failed(String)
}

enum ReportSubmissionOutcome {
    case submitted(ContentReportReceipt)
    /// `409 moderation.report_already_submitted`.
    case alreadyReported
    case failed(String, retryAfter: TimeInterval?)
}

enum ModerationFieldLimits {
    /// `StoreContentReportController.php` validates `details` as `max:2000`.
    static let reportDetails = 2000
    /// `reason` on a block is `max:64` — it is a short tag, not a note.
    static let blockReason = 64
}
