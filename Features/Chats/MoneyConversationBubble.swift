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

    var body: some View {
        Button {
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
        } label: {
            MoneyChatBubble(presentation: presentation)
        }
        .buttonStyle(.plain)
    }
}

struct MoneyChatNavigationBubble<Destination: View>: View {
    let presentation: MoneyChatItemPresentation
    let destination: Destination

    var body: some View {
        NavigationLink(destination: destination) {
            MoneyChatBubble(presentation: presentation)
        }
        .buttonStyle(.plain)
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
        isOutgoing: Bool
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
    }

    init(presentation: MoneyChatItemPresentation) {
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
            isOutgoing: presentation.isOutgoing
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
                colors: bubbleColors
            )
            .frame(
                maxWidth: MoneyChatBubbleSupport.bubbleMaxWidth(
                    screenWidth: UIScreen.main.bounds.width
                ),
                alignment: .leading
            )
        }
        .frame(maxWidth: .infinity, alignment: isOutgoing ? .trailing : .leading)
    }
}
