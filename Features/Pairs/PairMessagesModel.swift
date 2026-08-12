import SwiftUI

/// The 1:1 thread's text half (§9, backend §7). Per-thread, like the detail
/// view models — messages belong to one pair.
///
/// Availability follows the house pattern: the first list load that meets a
/// 404 latches the feature off for this session and the composer never
/// renders. A block between the parties disables the composer server-side with
/// 422 `moderation.user_blocked` — the same code, the same status, the
/// existing contract — and the client mirrors it with the standing blocked
/// affordance rather than minting new copy.
@MainActor
final class PairMessagesModel: ObservableObject {

    /// An optimistic outgoing message: on screen the moment Send is tapped,
    /// wearing its state until the server answers. The Idempotency-Key is
    /// minted per message (not per attempt), so Retry replays one write.
    struct OutgoingMessage: Identifiable, Hashable {
        enum State: Hashable {
            case sending
            case failed(message: String)
        }

        let id: String
        let body: String
        let createdAt: Date
        var state: State
    }

    @Published private(set) var messages: [PairMessage] = []
    @Published private(set) var outgoing: [OutgoingMessage] = []
    @Published private(set) var isUnavailable = false
    @Published private(set) var hasLoaded = false
    /// Older words exist beyond the newest page; the timeline offers to load
    /// them rather than presenting the newest 50 as everything ever said.
    @Published private(set) var hasOlder = false
    @Published private(set) var isLoadingOlder = false
    /// The parties are blocked in one direction or the other: the composer
    /// renders disabled with the standing blocked copy.
    @Published private(set) var isBlockedByModeration = false

    /// The server's per-message cap (backend §7). The composer enforces it
    /// visibly; `send` keeps the guard as defense.
    static let maxMessageLength = 1000

    /// Set by the view once the session user is known. Optimistic-twin dedupe
    /// requires it: without knowing which fetched messages are MINE, removing
    /// an in-flight bubble on a body match would let the counterparty's
    /// identical text (or my own last week's "ok") delete a live send.
    var currentUserId: Int?

    private let pairId: Int
    private let apiClient: APIClient
    private let idempotencyStore: CashLoanIdempotencyStore
    private let pageSize = 50
    /// The thread's own realtime subscription, held here rather than on the
    /// screen's money view model because that one refreshes the LEDGER: a
    /// message push reached it, was planned as a full reload, and reloaded
    /// everything except the words. Owning the observer beside the words is
    /// what makes "a message arrived" and "reload the messages" the same event.
    private var realtimeObserver: RealtimeScopeObserver?
    /// Same job as `PairDetailViewModel`'s gate: a burst of messages is one
    /// refetch, not one per push, and a second event during a fetch queues
    /// instead of racing it.
    private let realtimeGate = RealtimeRefreshGate()

    init(
        pairId: Int,
        apiClient: APIClient = .shared,
        idempotencyStore: CashLoanIdempotencyStore = .shared,
        realtimeRefreshDebounceNanoseconds: UInt64 = 300_000_000
    ) {
        self.pairId = pairId
        self.apiClient = apiClient
        self.idempotencyStore = idempotencyStore
        self.realtimeObserver = RealtimeScopeObserver(
            scopeType: .pair,
            scopeId: pairId,
            debounceNanoseconds: realtimeRefreshDebounceNanoseconds
        ) { [weak self] event in
            await self?.handleRealtimeEvent(event)
        }
    }

    deinit {
        realtimeObserver = nil
    }

    /// §14.4, the absolute one: a push or a broadcast is a REFRESH TRIGGER and
    /// nothing else. The body is refetched from `GET /pairs/{pair}/messages` —
    /// the event's own `payload` is never rendered, which also means a message
    /// masked for a blocked author is masked here too, at decode, exactly as it
    /// would have been on a cold load.
    private func handleRealtimeEvent(_ event: ScopeUpdatedEvent) async {
        guard RealtimeRefreshSupport.isPairMessageEntity(event.entityType) else { return }
        // Nothing to catch up on before the first load has answered, and a
        // thread the server does not serve (404-latched) must not be re-probed
        // by every push that mentions it.
        guard hasLoaded, !isUnavailable else { return }

        await realtimeGate.run(onStart: {}, onFinish: {}) {
            await self.loadInitial(force: true)
        }
    }

    /// The composer waits for the probe to ANSWER, not merely to fail to refuse.
    ///
    /// `isUnavailable` starts false and the list load runs from `.task`, so
    /// gating on it alone painted a working composer on entry and took it away a
    /// round-trip later — and against today's prod, where the messages routes do
    /// not exist, that window was the only time it was ever on screen. Anything
    /// typed and sent inside it became a `.failed` bubble stranded under a
    /// composer that had just vanished. `hasLoaded` is set only by a 200 or by
    /// the 404 that latches the feature off, so this is a positive signal.
    var composerIsAvailable: Bool {
        hasLoaded && !isUnavailable
    }

    func loadInitial(force: Bool = false) async {
        guard force || !hasLoaded else { return }
        do {
            let page: PairMessagesPage = try await apiClient.request(
                .pairMessages(pairId: pairId, limit: pageSize)
            )
            let wasRefresh = hasLoaded
            let previouslyKnownIds = Set(messages.map(\.id))
            // The words get the treatment the money half already has
            // (`PairDetailViewModel.refreshedHistoryItems(page:preserving:)`):
            // a refresh returns the newest page, and replacing the array with it
            // threw away every older page the reader had loaded — on `.onAppear`,
            // on foregrounding, on pull-to-refresh and after every cash action.
            // Rows strictly older than the fresh page are kept verbatim.
            //
            // Kept only when the fresh page still OVERLAPS what is held. There
            // is no promise that the two ranges touch: more than a page can land
            // between two refreshes, and concatenating across that gap splices
            // `[8, 9] + [60, 61]` with everything between silently missing and
            // no way back to it — `loadOlder` pages off `messages.first`, the
            // GLOBALLY oldest id, so `before_id` can never address a hole in the
            // middle, and the line below freezes the affordance in exactly that
            // case. With no overlap this falls back to taking the fresh page
            // whole, which is contiguous and can page backwards again.
            let refreshed = page.items.sorted { $0.id < $1.id }
            let preservedOlder = refreshed.first.map { first in
                messages.contains { $0.id >= first.id }
                    ? messages.filter { $0.id < first.id }
                    : []
            } ?? []
            messages = preservedOlder + refreshed
            hasLoaded = true
            isUnavailable = false
            // ...and the affordance must not be reset by that: with an older tail
            // preserved, this page's `has_more` describes rows we already hold.
            let refreshedHasOlder = page.hasMore || page.items.count >= pageSize
            hasOlder = preservedOlder.isEmpty ? refreshedHasOlder : hasOlder
            // Confirmed messages replace their optimistic twins — but ONLY a
            // message that is (a) newly appeared since the last load and
            // (b) authored by me can be a twin. Matching on body alone would
            // let last week's identical "ok", or the counterparty's concurrent
            // same text, delete an in-flight send whose later failure would
            // then be silently swallowed (no row left to mark `.failed`).
            //
            // Counted, not a set: two in-flight sends of the SAME body are two
            // messages, and one of them landing must retire ONE bubble. A set
            // retired both, leaving the second send's failure with no row to
            // mark `.failed` — no error, no Retry, nothing on screen.
            if wasRefresh, let currentUserId {
                let confirmedBodies = messages
                    .filter { !previouslyKnownIds.contains($0.id) && $0.senderId == currentUserId }
                    .compactMap(\.body)
                outgoing = Self.retainedOutgoing(outgoing, confirmedBodies: confirmedBodies)
            }
        } catch {
            if case APIError.serverError(let payload) = error, payload.status == 404 {
                isUnavailable = true
                hasLoaded = true
                // The feature is withdrawn, so nothing in flight can ever land:
                // a POST to the same missing resource answers the same 404.
                // Leaving the bubbles would leave Retry and Discard behind on a
                // timeline whose composer is gone. Their keys are spent with
                // them — a key nobody can replay is just a stale entry.
                for message in outgoing {
                    idempotencyStore.clear(for: intent(for: message.id))
                }
                outgoing.removeAll()
            }
            // Other failures: the thread's money content is the screen's job;
            // a failed message load stays quiet and retries on next entry.
        }
    }

    /// The optimistic bubbles a freshly loaded page has NOT confirmed.
    ///
    /// One landed body retires one bubble, not every bubble carrying that body:
    /// two in-flight sends of the same text are two messages, and set membership
    /// removed both — so the second send's later failure had no row left to mark
    /// `.failed`, leaving no error, no Retry and nothing on screen. `filter`
    /// visits in order, exactly once each, so the OLDEST duplicate goes first.
    ///
    /// `static` so the counting rule can be asserted without a live pair and a
    /// network, the way `PairDetailViewModel.commitOutcome` is.
    static func retainedOutgoing(
        _ outgoing: [OutgoingMessage],
        confirmedBodies: [String]
    ) -> [OutgoingMessage] {
        var remainingByBody: [String: Int] = [:]
        for body in confirmedBodies {
            remainingByBody[body, default: 0] += 1
        }
        return outgoing.filter { candidate in
            guard candidate.state == .sending,
                  let remaining = remainingByBody[candidate.body],
                  remaining > 0 else {
                return true
            }
            remainingByBody[candidate.body] = remaining - 1
            return false
        }
    }

    /// §9: one page of older words, keyset off the oldest loaded id. Words in
    /// a money thread are evidence; the newest 50 must not pose as all of it.
    func loadOlder() async {
        guard hasOlder, !isLoadingOlder, let oldestId = messages.first?.id else { return }
        isLoadingOlder = true
        defer { isLoadingOlder = false }
        do {
            let page: PairMessagesPage = try await apiClient.request(
                .pairMessages(pairId: pairId, limit: pageSize, beforeId: oldestId)
            )
            let known = Set(messages.map(\.id))
            let older = page.items.filter { !known.contains($0.id) }.sorted { $0.id < $1.id }
            messages.insert(contentsOf: older, at: 0)
            // A server that ignores `before_id` returns the same newest page —
            // zero fresh rows — and the affordance must stop offering.
            hasOlder = (page.hasMore || page.items.count >= pageSize) && !older.isEmpty
        } catch {
            // Quiet, like the initial load: the button stays and retries.
        }
    }

    /// Optimistic: the bubble appears immediately; the write follows. One
    /// message = one intent = one Idempotency-Key, so a retry after a timeout
    /// replays instead of double-sending.
    func send(body: String) async {
        let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= Self.maxMessageLength else { return }

        let localId = UUID().uuidString
        outgoing.append(OutgoingMessage(
            id: localId,
            body: trimmed,
            createdAt: Date(),
            state: .sending
        ))
        await deliver(localId: localId)
    }

    func retry(outgoingId: String) async {
        guard let index = outgoing.firstIndex(where: { $0.id == outgoingId }) else { return }
        outgoing[index].state = .sending
        await deliver(localId: outgoingId)
    }

    /// Returns the words that were in the bubble, so the caller can put them
    /// back in the composer.
    ///
    /// Discard used to be a destroy: one mis-tap on an 11pt word next to Retry
    /// and the typed message was gone with no undo — and in uz the label reads
    /// as "cancel", i.e. the destructive control was the one that looked safe.
    /// Handing the body back makes the mis-tap cost a re-tap instead of the
    /// message. The key is still spent: the restored draft is a new intent and
    /// must not replay the old one.
    @discardableResult
    func discard(outgoingId: String) -> String? {
        let body = outgoing.first { $0.id == outgoingId }?.body
        outgoing.removeAll { $0.id == outgoingId }
        idempotencyStore.clear(for: intent(for: outgoingId))
        return body
    }

    func reset() {
        messages = []
        outgoing = []
        hasLoaded = false
        hasOlder = false
        isUnavailable = false
        isBlockedByModeration = false
    }

    private func intent(for localId: String) -> String {
        "pair-message|v1|\(pairId)|\(localId)"
    }

    private func deliver(localId: String) async {
        guard let index = outgoing.firstIndex(where: { $0.id == localId }) else { return }
        let body = outgoing[index].body
        let intent = intent(for: localId)

        do {
            let response: APIResponse<PairMessage> = try await apiClient.request(
                .sendPairMessage(pairId: pairId),
                method: "POST",
                body: ["body": body],
                headers: [APIClientHeaders.idempotencyKey: idempotencyStore.key(for: intent)]
            )
            idempotencyStore.clear(for: intent)
            outgoing.removeAll { $0.id == localId }
            if !messages.contains(where: { $0.id == response.data.id }) {
                messages.append(response.data)
            }
            isBlockedByModeration = false
        } catch {
            var failureMessage = ErrorMessageResolver.visibleMessage(for: error)
                ?? ErrorMessageResolver.fallbackMessage
            if case APIError.serverError(let payload) = error {
                if payload.status == 404 {
                    isUnavailable = true
                }
                // The content filter refuses `body` with a 422 whose top-level
                // code is the generic `validation_error`
                // (`SendPairMessageController.php:24`, `NotObjectionable`), and
                // the resolver has no `body` field name to enrich it with — so
                // the writer was told to "check the details" of a one-field
                // composer. Every other composer already says this sentence via
                // `objectionableFields(in:)`; the thread is the last one that
                // did not. Read before the block arm so a block, which disables
                // the composer outright, still has the last word.
                if ErrorMessageResolver.objectionableFields(in: error).contains("body") {
                    failureMessage = "moderation_field_refused".localized
                }
                if payload.code == "moderation.user_blocked" {
                    // The existing contract: a block disables the composer.
                    isBlockedByModeration = true
                    failureMessage = "chat_blocked_composer".localized
                }
                // Terminal refusals spend the key (the cash-loan discipline);
                // network failures keep it so Retry replays.
                switch payload.status {
                case 403, 404, 409, 422:
                    idempotencyStore.clear(for: intent)
                default:
                    break
                }
            }
            if let failedIndex = outgoing.firstIndex(where: { $0.id == localId }) {
                outgoing[failedIndex].state = .failed(message: failureMessage)
            }
        }
    }
}

/// The words half of `PairTimelineBlockedText` (`PairChatSections.swift:736`),
/// kept beside the bubble that prints it.
///
/// A message body is masked exactly once, inside `PairMessage.init(from:)`
/// (`Models/PairMessage.swift:34-38`), so a row decoded BEFORE the block keeps
/// the words it was decoded with — the same hole the money cards have, on the
/// same screen, and messages are the rows that carry Report. The sweep
/// (`PairChatView.handleModerationChange` → `loadInitial(force: true)`) cannot
/// be the whole answer, for the two reasons that enum already gives: the
/// refresh above deliberately carries every page older than the fresh one over
/// VERBATIM, so a reader who has paged back would refetch and still be reading
/// the slur; and the refetch can simply fail, while `ModerationStore.block`
/// unions the id in before it awaits anything.
///
/// The derivation is the decoder's, asked again: the sender is the author and
/// the row's own `content_hidden` is the second signal. Nothing here can undo a
/// mask — an unblock stays the sweep's job, since no render rule can restore
/// text a decoder already replaced with the placeholder.
extension PairTimelineBlockedText {
    static func messageBody(of message: PairMessage) -> String {
        BlockedContentMasking.maskAuthored(
            message.body,
            authorId: message.senderId,
            serverFlagged: message.contentHidden
        ) ?? ""
    }
}

/// One text bubble. Mine trail, theirs lead; theirs carry Report (messages are
/// UGC) and both carry Copy. Money bubbles keep their own richer card — the
/// two kinds share the TIMELINE, which is the honest half of "one renderer
/// path" available without rebuilding the money card this release.
struct PairMessageBubble: View {
    let message: PairMessage
    let isMine: Bool
    let onReport: (() -> Void)?
    /// The viewer's blocked set, OBSERVED rather than read once — the same
    /// subscription `PairHistoryItemCard` takes (`PairChatSections.swift:878`).
    /// The property wrapper is the whole of it: the re-mask below reads the
    /// lock-guarded registry mirror, and without a declared dependency on the
    /// published original SwiftUI has no reason to re-run this body when the set
    /// moves.
    @ObservedObject private var moderation = ModerationStore.shared
    @Environment(\.colorScheme) private var colorScheme

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    /// This bubble's body, re-masked on every render — see
    /// `PairTimelineBlockedText.messageBody(of:)` above.
    private var maskedBody: String {
        PairTimelineBlockedText.messageBody(of: message)
    }

    var body: some View {
        HStack {
            if isMine { Spacer(minLength: 48) }

            VStack(alignment: isMine ? .trailing : .leading, spacing: 2) {
                Text(maskedBody)
                    .font(.body)
                    .foregroundStyle(isMine ? AppColors.onPrimary : .primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, AppSpacing.medium)
                    .padding(.vertical, AppSpacing.small)
                    .background(
                        isMine ? AppColors.primary : palette.surfaceAlt,
                        in: RoundedRectangle(cornerRadius: AppRadius.small)
                    )

                // The thread's own time grammar, the one the money cards beside
                // these bubbles already use ("Bugun 17:23"). It used to be
                // `AppDateFormat.receipt`, which is built for a settlement
                // proof and spells out month, day, clock AND zone — so twenty
                // messages sent minutes apart carried twenty "12 avg 17:23
                // GMT+5" captions.
                if let timestamp = MoneyChatFormatSupport.timeLabel(
                    message.createdAt,
                    todayLocalizationKey: "today",
                    yesterdayLocalizationKey: "yesterday"
                ) {
                    Text(timestamp)
                        .font(.caption2)
                        .foregroundStyle(palette.textSecondary)
                }
            }
            .contextMenu {
                Button {
                    // The masked body, not the raw one: Copy survives a block,
                    // so the raw string would otherwise walk out of the app on
                    // the very row the reader just hid.
                    UIPasteboard.general.string = maskedBody
                    AppHaptics.selection()
                } label: {
                    Label("copy_action".localized, systemImage: "doc.on.doc")
                }
                if let onReport {
                    Button {
                        AppHaptics.selection()
                        onReport()
                    } label: {
                        Label("report_action".localized, systemImage: "flag")
                    }
                }
            }

            if !isMine { Spacer(minLength: 48) }
        }
        .accessibilityElement(children: .combine)
    }
}

/// An optimistic outgoing bubble wearing its delivery state; a failure offers
/// Retry and Discard where the bubble is.
struct PairOutgoingMessageBubble: View {
    let message: PairMessagesModel.OutgoingMessage
    let onRetry: () -> Void
    let onDiscard: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    var body: some View {
        HStack {
            Spacer(minLength: 48)

            VStack(alignment: .trailing, spacing: 2) {
                Text(message.body)
                    .font(.body)
                    .foregroundStyle(AppColors.onPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, AppSpacing.medium)
                    .padding(.vertical, AppSpacing.small)
                    .background(
                        AppColors.primary.opacity(message.state == .sending ? 0.6 : 0.8),
                        in: RoundedRectangle(cornerRadius: AppRadius.small)
                    )

                switch message.state {
                case .sending:
                    Text("chat_message_sending".localized)
                        .font(.caption2)
                        .foregroundStyle(palette.textSecondary)
                case .failed:
                    // Two 11pt words ten points apart is not a choice a thumb
                    // can make: a miss on Retry landed on Discard, and in uz
                    // the discarding one ("Bekor qilish") is the one that reads
                    // as "cancel this prompt". Each control now carries a real
                    // 44pt target, and the status keeps its own line so they
                    // can — the bubble column is only (width − 48), which two
                    // bordered buttons could not have shared with it.
                    Text("chat_message_failed".localized)
                        .font(.caption2)
                        .foregroundStyle(palette.textSecondary)
                    HStack(spacing: AppSpacing.medium) {
                        Button("retry".localized, action: onRetry)
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(AppColors.primary)
                            .appMinimumHitTarget(AppIconSize.medium)
                        Button("chat_message_discard".localized, action: onDiscard)
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(palette.textSecondary)
                            .appMinimumHitTarget(AppIconSize.medium)
                    }
                }
            }
        }
        // A failed bubble carries two controls, and merging them into one
        // element leaves VoiceOver with a blob plus a rotor menu instead of two
        // labelled buttons. A sending one has nothing to reach into, so it
        // still reads as a single sentence.
        .accessibilityElement(children: isFailed ? .contain : .combine)
    }

    private var isFailed: Bool {
        if case .failed = message.state { return true }
        return false
    }
}

/// The composer row: hidden until the server has the routes, disabled with the
/// standing blocked copy when moderation says so.
struct PairMessageComposer: View {
    @Binding var draft: String
    let isBlocked: Bool
    let onSend: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    private var trimmedLength: Int {
        draft.trimmingCharacters(in: .whitespacesAndNewlines).count
    }

    /// Over the server's cap the send button disables and the counter says
    /// why. `send`'s internal guard would otherwise refuse SILENTLY — after
    /// the composer had already cleared the draft.
    private var isOverLimit: Bool {
        trimmedLength > PairMessagesModel.maxMessageLength
    }

    private var canSend: Bool {
        !isBlocked && trimmedLength > 0 && !isOverLimit
    }

    var body: some View {
        VStack(alignment: .trailing, spacing: 2) {
            HStack(spacing: AppSpacing.small) {
                TextField(
                    (isBlocked ? "chat_blocked_composer" : "chat_composer_prompt").localized,
                    text: $draft,
                    axis: .vertical
                )
                .lineLimit(1...4)
                .disabled(isBlocked)
                .padding(.horizontal, AppSpacing.medium)
                .padding(.vertical, AppSpacing.small)
                .appSurface(cornerRadius: AppRadius.medium, shadow: .none)

                // The helper goes on the LABEL so the Button's frame grows with
                // it; `.contentShape` on the Button reshaped a hit region that
                // was still only the glyph's ~26pt box. 44 rather than the
                // helper's 48 default: 48 is taller than the one-line field
                // beside it and would visibly inflate the composer row. This
                // arrow is the ONLY way to send — the field is `axis: .vertical`
                // so Return inserts a newline — which makes its size
                // load-bearing rather than cosmetic.
                Button(action: onSend) {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.title2)
                        .foregroundStyle(canSend ? AppColors.primary : AppColors.textSecondary)
                        .appMinimumHitTarget(AppIconSize.medium)
                }
                .disabled(!canSend)
                .accessibilityLabel("chat_send_message".localized)
            }

            if isOverLimit {
                Text(String(
                    format: "chat_message_too_long".localized,
                    trimmedLength,
                    PairMessagesModel.maxMessageLength
                ))
                .font(.caption2)
                .foregroundStyle(AppColors.error)
            }
        }
    }
}

/// §9's interleave: money events and text messages share ONE timeline, merged
/// by moment. History arrives oldest-first (the section already reverses it);
/// messages sort by id. A row missing its date sorts to the top rather than
/// vanishing.
enum PairThreadTimelineEntry: Identifiable {
    case history(PairHistoryItem)
    case message(PairMessage)

    var id: String {
        switch self {
        case .history(let item): return "h-\(item.stableId)"
        case .message(let message): return "m-\(message.id)"
        }
    }

    var sortDate: Date {
        switch self {
        case .history(let item): return DateParser.parse(item.eventAt) ?? .distantPast
        case .message(let message): return DateParser.parse(message.createdAt) ?? .distantPast
        }
    }

    static func merge(
        historyOldestFirst: [PairHistoryItem],
        messages: [PairMessage]
    ) -> [PairThreadTimelineEntry] {
        let entries = historyOldestFirst.map(PairThreadTimelineEntry.history)
            + messages.map(PairThreadTimelineEntry.message)
        // Stable across equal dates: history before messages at the same tick,
        // which keeps a money event above the words it prompted.
        return entries.sorted { $0.sortDate < $1.sortDate }
    }
}
