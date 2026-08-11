import SwiftUI
import UIKit

struct MoneyChatInteractiveBubble<Request, ItemID>: View {
    let presentation: MoneyChatItemPresentation
    let finalizeId: ItemID
    let performFinalize: (ItemID) async -> Bool
    let finalizeErrorMessage: () -> String?
    let refreshOnSuccess: () async -> Void
    let targetedPayRequest: Request
    /// §3 Duplicate — the thread decides whether this card's record can be
    /// duplicated (it needs the FULL model, which only the construction site
    /// holds) and hands down the ready-made action.
    var onDuplicate: (() -> Void)? = nil
    @Binding var pendingRequest: Request?
    @Binding var selectedSummary: ChatSummaryItem?
    @Environment(\.moneyChatInlinePay) private var inlinePay
    @EnvironmentObject private var appState: AppState
    @State private var reportTarget: ReportContentTarget?
    /// The viewer's blocked set, OBSERVED rather than read once, for the reason
    /// PairHistoryItemCard gives: a plain `ModerationStore.shared.isBlocked`
    /// call in a computed property declares no dependency, so the bubble would
    /// go on offering Block for the person it just hid.
    @ObservedObject private var moderation = ModerationStore.shared
    /// Published by the thread this bubble is rendered inside, so a report
    /// raised from a group conversation is tagged `group` and not `pair`.
    @Environment(\.moneyChatReportContext) private var reportContext
    @State private var blockCandidateId: Int?
    @State private var blockErrorMessage: String?

    /// What a long-press on this card would report.
    ///
    /// Recovered from `presentation.id` (`"debt-18"` / `"expense-18"` /
    /// `"bundle-18"`) rather than threaded down as a numeric id, which would
    /// mean a new argument at every construction site of every presentation.
    private var reportContentTarget: ReportContentTarget? {
        ReportContentTarget(
            moneyChatItemID: presentation.id,
            // The MASKED title, like every other verb on this card. It used to
            // be the raw one, and the failure had a script: block the author,
            // then long-press the same not-yet-refetched bubble and tap Report
            // — and the sheet reprinted the blocked author's words back at the
            // person who had just asked never to see them. Decode-time masking
            // cannot reach a presentation built before the tap; this can.
            context: reportContext,
            subject: maskedPresentation.title
        )
    }

    /// The author this bubble's Block verb targets, when that is somebody other
    /// than the reader and they are not blocked already.
    ///
    /// Sourced from `presentation.authorId` — the record's `creator_id` — and
    /// never from `presentation.participantTags`: the tags are the people a
    /// record is SPLIT BETWEEN, not the person who authored it, the group
    /// factories exclude the author from them and the pair ones leave them
    /// empty. A tag-derived Block would be absent in a pair thread and would
    /// block the wrong person in a group.
    ///
    /// The verb has to live here and not only on the pair timeline row, the
    /// counterparty profile sheet and Profile → Blocked users: a group member
    /// harassed through expense titles by somebody they share no 1:1 pair with
    /// has THIS bubble as the only surface that names the author at all.
    private var blockableAuthorId: Int? {
        // `> 0` belt-and-braces: the factories already convert the decoder's
        // `?? 0` unknown-author sentinel to nil, and 0 must never arm a verb
        // that names a real person and posts `user_id: 0`.
        guard let authorId = presentation.authorId, authorId > 0,
              authorId != appState.currentUser?.id else { return nil }
        guard !moderation.isBlocked(authorId) else { return nil }
        return authorId
    }

    /// The card's words as they must render NOW: re-masked against the
    /// observed blocked set, because decode-time masking cannot reach a
    /// presentation built before the tap — and this card's own Block dialog
    /// just promised the hide happens instantly.
    private var maskedPresentation: MoneyChatItemPresentation {
        presentation.maskingAuthoredTitle(
            isAuthorBlocked: moderation.isBlocked(presentation.authorId)
        )
    }

    /// A proof-grade receipt for the Share action: both names, amount, the exact
    /// date+time, and the confirmation status, instead of the old bare
    /// "title · amount". The sharer's own name resolves the "you" sentinel.
    /// Built from the MASKED presentation: sharing is the one verb that copies
    /// the words somewhere a refetch can never repair.
    private var shareReceipt: String {
        MoneyChatFormatSupport.shareReceipt(
            for: maskedPresentation,
            currentUserName: appState.currentUser?.fullName
        )
    }

    /// The request this card would pay, when the surrounding thread has
    /// published a way to raise PayFlow directly.
    private var inlinePayRequest: MoneyChatTargetedPayRequest? {
        guard presentation.canPay, presentation.payTitle != nil else { return nil }
        return targetedPayRequest as? MoneyChatTargetedPayRequest
    }

    var body: some View {
        card
            // Attached out here rather than on either branch: the two branches
            // are the same card with and without an inline Pay control, and a
            // sheet declared twice would be torn down and rebuilt whenever the
            // thread gains or loses that affordance mid-scroll.
            .sheet(item: $reportTarget) { target in
                ReportContentSheet(target: target)
            }
            .moneyChatBlockFlow(
                authorName: presentation.sender,
                candidateId: $blockCandidateId,
                errorMessage: $blockErrorMessage
            )
    }

    @ViewBuilder
    private var card: some View {
        if let inlinePay, let inlinePayRequest, let payTitle = presentation.payTitle {
            // The card's Pay control settles in one tap. The card itself is no
            // longer a Button — a Button cannot host another one — so the body
            // carries the open-details tap and states its actions explicitly
            // for VoiceOver.
            MoneyChatBubble(
                presentation: maskedPresentation,
                payAction: { inlinePay(inlinePayRequest) }
            )
            .contentShape(Rectangle())
            .onTapGesture(perform: openSummary)
            // Long-press lifts the card and offers its verbs — Pay in place, open
            // details, copy or share the amount — so the common actions no longer
            // cost a sheet round-trip.
            .appMoneyContextMenu(
                onPay: { inlinePay(inlinePayRequest) },
                payTitle: payTitle,
                onDetails: openSummary,
                onDuplicate: onDuplicate,
                copyAmount: presentation.amount,
                shareText: shareReceipt,
                onReport: reportContentTarget.map { target in { reportTarget = target } },
                onBlock: blockableAuthorId.map { authorId in { blockCandidateId = authorId } }
            )
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityHint("chat_item_details_hint".localized)
            .accessibilityAction { openSummary() }
            .accessibilityAction(named: Text(payTitle)) {
                inlinePay(inlinePayRequest)
            }
        } else {
            Button(action: openSummary) {
                MoneyChatBubble(presentation: maskedPresentation)
            }
            .buttonStyle(.plain)
            .appMoneyContextMenu(
                onDetails: openSummary,
                onDuplicate: onDuplicate,
                copyAmount: presentation.amount,
                shareText: shareReceipt,
                onReport: reportContentTarget.map { target in { reportTarget = target } },
                onBlock: blockableAuthorId.map { authorId in { blockCandidateId = authorId } }
            )
            // The card is a plain-styled Button, so VoiceOver otherwise reads
            // the concatenated content and stops — never revealing that the
            // finalize and pay actions live one activation away.
            .accessibilityHint("chat_item_details_hint".localized)
        }
    }

    private func openSummary() {
        selectedSummary = MoneyChatPresentationSupport.interactiveSummary(
            presentation: maskedPresentation,
            finalizeId: finalizeId,
            performFinalize: performFinalize,
            finalizeErrorMessage: finalizeErrorMessage,
            refreshOnSuccess: refreshOnSuccess,
            targetedPayRequest: targetedPayRequest,
            pendingRequest: $pendingRequest,
            selectedSummary: $selectedSummary
        )
    }
}

struct MoneyChatNavigationBubble<Destination: View>: View {
    let presentation: MoneyChatItemPresentation
    let destination: Destination
    @EnvironmentObject private var appState: AppState
    /// Observed for the same reason as on the interactive bubble above.
    @ObservedObject private var moderation = ModerationStore.shared
    /// Same source as the interactive bubble's — see there.
    @Environment(\.moneyChatReportContext) private var reportContext
    @State private var reportTarget: ReportContentTarget?
    @State private var blockCandidateId: Int?
    @State private var blockErrorMessage: String?

    /// Expense-bundle cards render through here, and a bundle carries a
    /// user-authored `title` and `note` like any other record — so without this
    /// it was the one UGC surface in the app with no flag path at all. Nothing
    /// else on this bubble needed a long-press menu, which is exactly why it was
    /// missed.
    private var reportContentTarget: ReportContentTarget? {
        ReportContentTarget(
            moneyChatItemID: presentation.id,
            // Masked, not raw — the report sheet must not reprint a hidden
            // sentence back at the reader.
            // Bundles only exist in groups, so this is always `.group` in
            // practice — but it is read from the thread rather than asserted,
            // for the same reason the interactive bubble reads it.
            context: reportContext,
            subject: maskedPresentation.title
        )
    }

    /// Same source and same guards as the interactive bubble's — bundle cards
    /// render only in group threads, where this long-press is the one place the
    /// bundle's author can be blocked from.
    private var blockableAuthorId: Int? {
        guard let authorId = presentation.authorId, authorId > 0,
              authorId != appState.currentUser?.id else { return nil }
        guard !moderation.isBlocked(authorId) else { return nil }
        return authorId
    }

    /// Re-masked at render, for the interactive bubble's reason: the Block this
    /// card offers promises an instant hide, and decode-time masking cannot
    /// reach a value decoded before the tap.
    private var maskedPresentation: MoneyChatItemPresentation {
        presentation.maskingAuthoredTitle(
            isAuthorBlocked: moderation.isBlocked(presentation.authorId)
        )
    }

    var body: some View {
        NavigationLink(destination: destination) {
            MoneyChatBubble(presentation: maskedPresentation)
        }
        .buttonStyle(.plain)
        .appMoneyContextMenu(
            onReport: reportContentTarget.map { target in { reportTarget = target } },
            onBlock: blockableAuthorId.map { authorId in { blockCandidateId = authorId } }
        )
        .sheet(item: $reportTarget) { target in
            ReportContentSheet(target: target)
        }
        .moneyChatBlockFlow(
            authorName: presentation.sender,
            candidateId: $blockCandidateId,
            errorMessage: $blockErrorMessage
        )
        .accessibilityHint("chat_item_details_hint".localized)
    }
}

private extension View {
    /// The block confirmation and its failure alert, shared by both bubble
    /// kinds — the same words, dialog shape and store call as
    /// PairHistoryItemCard, so blocking from a group bubble reads identically
    /// to blocking from the pair timeline.
    func moneyChatBlockFlow(
        authorName: String?,
        candidateId: Binding<Int?>,
        errorMessage: Binding<String?>
    ) -> some View {
        confirmationDialog(
            candidateId.wrappedValue.map { _ in
                String(
                    format: "block_user_confirm_title".localized,
                    MoneyChatFormatSupport.cleanedName(authorName) ?? "user_default_name".localized
                )
            } ?? "",
            isPresented: Binding(
                get: { candidateId.wrappedValue != nil },
                set: { if !$0 { candidateId.wrappedValue = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let userId = candidateId.wrappedValue {
                Button("block_user_action".localized, role: .destructive) {
                    candidateId.wrappedValue = nil
                    Task {
                        // The outcome is read, not discarded. `block` rolls the
                        // optimistic id back out on failure, so swallowing the
                        // result would un-hide the content with nothing on
                        // screen to say the block never happened.
                        if case .failed(let message) = await ModerationStore.shared.block(userId: userId) {
                            errorMessage.wrappedValue = message
                        }
                    }
                }
            }
            Button("cancel".localized, role: .cancel) { candidateId.wrappedValue = nil }
        } message: {
            // The four facts the server states in the block response, said
            // before the tap rather than after it. The last one is the one a
            // debt ledger has to make explicitly: the money does not move.
            Text(BlockedUserEffectsCopy.message(for: nil))
        }
        .alert(
            "block_user_failed_title".localized,
            isPresented: Binding(
                get: { errorMessage.wrappedValue != nil },
                set: { if !$0 { errorMessage.wrappedValue = nil } }
            )
        ) {
            Button("button_ok".localized, role: .cancel) { errorMessage.wrappedValue = nil }
        } message: {
            Text(errorMessage.wrappedValue ?? "")
        }
    }
}

struct MoneyChatBubble: View {
    @Environment(\.colorScheme) private var colorScheme

    let senderLabel: String?
    let avatarText: String?
    let title: String
    let amount: String
    let detail: MoneyChatDetail?
    let meta: String?
    let status: String?
    let badge: String?
    let cardType: MoneyChatCardType?
    let cardStatus: MoneyChatCardStatus?
    let participantTags: [MoneyChatParticipantTag]
    let compactParticipantTags: [MoneyChatParticipantTag]
    let timestamp: String?
    let isOutgoing: Bool
    /// Non-nil only when this card is still payable; the card then carries a
    /// visible settle affordance instead of looking like inert content.
    let payTitle: String?
    /// Set when that affordance can settle in place. Without it the affordance
    /// stays a label and the whole card leads to Pay the long way.
    let payAction: (() -> Void)?

    private var resolvedStyle: MoneyChatBubbleResolvedStyle {
        MoneyChatBubbleSupport.resolvedStyle(
            cardType: cardType,
            badge: badge,
            cardStatus: cardStatus,
            status: status
        )
    }

    private var participantLayout: MoneyChatBubbleParticipantLayout {
        MoneyChatBubbleSupport.participantLayout(tags: participantTags)
    }

    private var compactParticipantLayout: MoneyChatBubbleParticipantLayout {
        MoneyChatBubbleSupport.compactParticipantLayout(tags: compactParticipantTags)
    }

    private var bubbleColors: MoneyChatBubbleColors {
        MoneyChatBubbleColors(
            colorScheme: colorScheme,
            palette: ChatPalette(colorScheme: colorScheme),
            style: resolvedStyle
        )
    }

    init(
        senderLabel: String?,
        avatarText: String?,
        title: String,
        amount: String,
        detail: MoneyChatDetail?,
        meta: String?,
        status: String?,
        badge: String?,
        cardType: MoneyChatCardType? = nil,
        cardStatus: MoneyChatCardStatus? = nil,
        participantTags: [MoneyChatParticipantTag] = [],
        compactParticipantTags: [MoneyChatParticipantTag] = [],
        timestamp: String?,
        isOutgoing: Bool,
        payTitle: String? = nil,
        payAction: (() -> Void)? = nil
    ) {
        self.senderLabel = senderLabel
        self.avatarText = avatarText
        self.title = title
        self.amount = amount
        self.detail = detail
        self.meta = meta
        self.status = status
        self.badge = badge
        self.cardType = cardType
        self.cardStatus = cardStatus
        self.participantTags = participantTags
        self.compactParticipantTags = compactParticipantTags
        self.timestamp = timestamp
        self.isOutgoing = isOutgoing
        self.payTitle = payTitle
        self.payAction = payAction
    }

    init(
        presentation: MoneyChatItemPresentation,
        payAction: (() -> Void)? = nil
    ) {
        self.init(
            senderLabel: presentation.senderLabel,
            avatarText: presentation.avatarText,
            title: presentation.title,
            amount: presentation.amount,
            detail: presentation.detail,
            meta: presentation.meta,
            status: presentation.status,
            badge: presentation.badge,
            cardType: presentation.cardType,
            cardStatus: presentation.cardStatus,
            participantTags: presentation.participantTags,
            timestamp: presentation.timestamp,
            isOutgoing: presentation.isOutgoing,
            payTitle: presentation.canPay ? presentation.payTitle : nil,
            payAction: presentation.canPay ? payAction : nil
        )
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: AppSpacing.small) {
            if !isOutgoing {
                MoneyChatBubbleAvatar(
                    avatarText: avatarText,
                    senderLabel: senderLabel,
                    isOutgoing: isOutgoing,
                    colors: bubbleColors
                )
            }

            MoneyChatBubbleCard(
                senderLabel: senderLabel,
                title: title,
                amount: amount,
                detail: detail,
                meta: meta,
                status: status,
                badge: badge,
                participantLayout: participantLayout,
                compactParticipantLayout: compactParticipantLayout,
                timestamp: timestamp,
                isOutgoing: isOutgoing,
                colors: bubbleColors,
                payTitle: payTitle,
                payAction: payAction
            )
            .frame(
                maxWidth: MoneyChatBubbleSupport.bubbleMaxWidth(
                    screenWidth: AppLayoutMetrics.windowWidth
                ),
                alignment: .leading
            )
        }
        .frame(maxWidth: .infinity, alignment: isOutgoing ? .trailing : .leading)
        // Baked into the component so every thread animates inserts the same
        // way: a new card slides in from its own side and fades, and only fades
        // on removal. Call sites that append inside a withAnimation get the
        // motion for free; a plain reload without animation stays still.
        .transition(
            .asymmetric(
                insertion: .move(edge: isOutgoing ? .trailing : .leading)
                    .combined(with: .opacity),
                removal: .opacity
            )
        )
    }
}
