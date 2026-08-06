import SwiftUI
import UIKit

struct MoneyChatInteractiveBubble<Request, ItemID>: View {
    let presentation: MoneyChatItemPresentation
    let finalizeId: ItemID
    let performFinalize: (ItemID) async -> Bool
    let finalizeErrorMessage: () -> String?
    let refreshOnSuccess: () async -> Void
    let targetedPayRequest: Request
    @Binding var pendingRequest: Request?
    @Binding var selectedSummary: ChatSummaryItem?
    @Environment(\.moneyChatInlinePay) private var inlinePay
    @EnvironmentObject private var appState: AppState
    @State private var reportTarget: ReportContentTarget?

    /// What a long-press on this card would report.
    ///
    /// Recovered from `presentation.id` (`"debt-18"` / `"expense-18"` /
    /// `"bundle-18"`) rather than threaded down as a numeric id, which would
    /// mean a new argument at every construction site of every presentation.
    private var reportContentTarget: ReportContentTarget? {
        ReportContentTarget(
            moneyChatItemID: presentation.id,
            subject: presentation.title
        )
    }

    // There is deliberately NO Block verb on this bubble.
    //
    // The obvious source for one is `presentation.participantTags`, and it is
    // the wrong source: the tags are the people a record is SPLIT BETWEEN, not
    // the person who authored it. `MoneyChatParticipantCollectionSupport` builds
    // them from the participant roster, the pair-chat factories do not populate
    // them at all, and the group ones exclude the author — so a tag-derived
    // Block would be absent in a pair thread and would block the wrong person in
    // a group.
    //
    // Blocking is reachable from three places where the target IS explicit: the
    // pair timeline row (which carries `item.authorId`), the counterparty
    // profile sheet, and Profile → Blocked users. Guideline 1.2 asks for a block
    // mechanism, not for one on every surface — and a verb that blocks somebody
    // other than the person you long-pressed is worse than no verb.

    /// A proof-grade receipt for the Share action: both names, amount, the exact
    /// date+time, and the confirmation status, instead of the old bare
    /// "title · amount". The sharer's own name resolves the "you" sentinel.
    private var shareReceipt: String {
        MoneyChatFormatSupport.shareReceipt(
            for: presentation,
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
    }

    @ViewBuilder
    private var card: some View {
        if let inlinePay, let inlinePayRequest, let payTitle = presentation.payTitle {
            // The card's Pay control settles in one tap. The card itself is no
            // longer a Button — a Button cannot host another one — so the body
            // carries the open-details tap and states its actions explicitly
            // for VoiceOver.
            MoneyChatBubble(
                presentation: presentation,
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
                copyAmount: presentation.amount,
                shareText: shareReceipt,
                onReport: reportContentTarget.map { target in { reportTarget = target } }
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
                MoneyChatBubble(presentation: presentation)
            }
            .buttonStyle(.plain)
            .appMoneyContextMenu(
                onDetails: openSummary,
                copyAmount: presentation.amount,
                shareText: shareReceipt,
                onReport: reportContentTarget.map { target in { reportTarget = target } }
            )
            // The card is a plain-styled Button, so VoiceOver otherwise reads
            // the concatenated content and stops — never revealing that the
            // finalize and pay actions live one activation away.
            .accessibilityHint("chat_item_details_hint".localized)
        }
    }

    private func openSummary() {
        selectedSummary = MoneyChatPresentationSupport.interactiveSummary(
            presentation: presentation,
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
    @State private var reportTarget: ReportContentTarget?

    /// Expense-bundle cards render through here, and a bundle carries a
    /// user-authored `title` and `note` like any other record — so without this
    /// it was the one UGC surface in the app with no flag path at all. Nothing
    /// else on this bubble needed a long-press menu, which is exactly why it was
    /// missed.
    private var reportContentTarget: ReportContentTarget? {
        ReportContentTarget(
            moneyChatItemID: presentation.id,
            subject: presentation.title
        )
    }

    var body: some View {
        NavigationLink(destination: destination) {
            MoneyChatBubble(presentation: presentation)
        }
        .buttonStyle(.plain)
        .appMoneyContextMenu(
            onReport: reportContentTarget.map { target in { reportTarget = target } }
        )
        .sheet(item: $reportTarget) { target in
            ReportContentSheet(target: target)
        }
        .accessibilityHint("chat_item_details_hint".localized)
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
