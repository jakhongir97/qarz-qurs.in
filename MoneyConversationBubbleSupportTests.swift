import Testing
@testable import Qarz_Qurs

@Suite("Money Conversation Bubble Support")
struct MoneyConversationBubbleSupportTests {
    @Test("resolved bubble type falls back from localized badge copy")
    func testResolvedCardTypeFallback() {
        #expect(
            MoneyChatBubbleSupport.resolvedCardType(
                cardType: nil,
                badge: "Xarajat"
            ) == .expense
        )
        #expect(
            MoneyChatBubbleSupport.resolvedCardType(
                cardType: nil,
                badge: "Qarz"
            ) == .debt
        )
        #expect(
            MoneyChatBubbleSupport.resolvedCardType(
                cardType: nil,
                badge: "Bundle"
            ) == .bundle
        )
    }

    @Test("resolved bubble status parses localized labels and preserves explicit values")
    func testResolvedCardStatus() {
        #expect(
            MoneyChatBubbleSupport.resolvedCardStatus(
                cardStatus: nil,
                status: "Bekor qilingan"
            ) == .cancelled
        )
        #expect(
            MoneyChatBubbleSupport.resolvedCardStatus(
                cardStatus: .finalized,
                status: "Draft"
            ) == .finalized
        )
    }

    @Test("resolved style drives dominant tones and accent amount usage")
    func testResolvedStyle() {
        let draftStyle = MoneyChatBubbleSupport.resolvedStyle(
            cardType: .expense,
            badge: nil,
            cardStatus: .draft,
            status: nil
        )
        let activeDebtStyle = MoneyChatBubbleSupport.resolvedStyle(
            cardType: .debt,
            badge: nil,
            cardStatus: .active,
            status: nil
        )

        #expect(draftStyle.dominantTone == .draft)
        #expect(draftStyle.usesAccentAmount == true)
        #expect(activeDebtStyle.dominantTone == .debt)
        #expect(activeDebtStyle.badgeTone == .debt)
        #expect(activeDebtStyle.statusTone == .debt)
        #expect(activeDebtStyle.usesAccentAmount == false)
    }

    @Test("participant layouts cap visible tags and report hidden counts")
    func testParticipantLayouts() {
        let tags = [
            MoneyChatParticipantTag(id: 1, name: "Ali", isCurrentUser: false),
            MoneyChatParticipantTag(id: 2, name: "Vali", isCurrentUser: false),
            MoneyChatParticipantTag(id: 3, name: "Madina", isCurrentUser: false),
            MoneyChatParticipantTag(id: 4, name: "Nodira", isCurrentUser: true)
        ]

        let layout = MoneyChatBubbleSupport.participantLayout(tags: tags)
        let compactLayout = MoneyChatBubbleSupport.compactParticipantLayout(tags: tags, limit: 2)

        #expect(layout.visibleTags.map(\.id) == [1, 2, 3])
        #expect(layout.hiddenCount == 1)
        #expect(compactLayout.visibleTags.map(\.id) == [1, 2])
        #expect(compactLayout.hiddenCount == 2)
        #expect(
            MoneyChatBubbleSupport.participantLabel(
                MoneyChatParticipantTag(id: 4, name: "Nodira", isCurrentUser: true)
            ) == "label_you_lowercase".localized
        )
    }

    @Test("avatar label prefers explicit avatar then sender initials then direction fallback")
    func testAvatarLabelFallback() {
        #expect(
            MoneyChatBubbleSupport.avatarLabel(
                avatarText: "MK",
                senderLabel: "Madina Karimova",
                isOutgoing: false
            ) == "MK"
        )
        #expect(
            MoneyChatBubbleSupport.avatarLabel(
                avatarText: nil,
                senderLabel: "Madina Karimova",
                isOutgoing: false
            ) == "MK"
        )
        #expect(
            MoneyChatBubbleSupport.avatarLabel(
                avatarText: nil,
                senderLabel: nil,
                isOutgoing: true
            ) == "ME"
        )
        #expect(
            MoneyChatBubbleSupport.avatarLabel(
                avatarText: nil,
                senderLabel: nil,
                isOutgoing: false
            ) == "?"
        )
    }
}
