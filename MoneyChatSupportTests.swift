import Foundation
import SwiftUI
import Testing
@testable import Qarz_Qurs

@Suite("Money Chat Support")
struct MoneyChatSupportTests {
    @Test("cleaned name and initials normalize user labels")
    func testCleanedNameAndInitials() {
        #expect(MoneyChatFormatSupport.cleanedName("  Ali Valiyev  ") == "Ali Valiyev")
        #expect(MoneyChatFormatSupport.cleanedName("   ") == nil)
        #expect(MoneyChatFormatSupport.initials(from: "Ali Valiyev") == "AV")
        #expect(MoneyChatFormatSupport.initials(from: "Ali") == "A")
    }

    @Test("pair display name resolves other participant and cached other payload")
    func testPairDisplayNameResolution() throws {
        let pairWithOther = try decodePair(
            [
                "id": 1,
                "other": [
                    "id": 11,
                    "full_name": "  Nodira Saidova  "
                ]
            ]
        )
        #expect(
            MoneyChatFormatSupport.pairDisplayName(pairWithOther, currentUserId: 99) == "Nodira Saidova"
        )

        let pairWithUsers = try decodePair(
            [
                "id": 2,
                "users": [
                    [
                        "id": 10,
                        "full_name": "Ali Valiyev"
                    ],
                    [
                        "id": 12,
                        "full_name": "Madina Ismoilova"
                    ]
                ]
            ]
        )
        #expect(
            MoneyChatFormatSupport.pairDisplayName(pairWithUsers, currentUserId: 10) == "Madina Ismoilova"
        )
    }

    @Test("pair decoding falls back to nested obligations balances")
    func testPairDecodingWithNestedObligations() throws {
        let pair = try decodePair(
            [
                "id": 3,
                "current_user_obligations": [
                    "takes": 2_500,
                    "owes": 1_000,
                    "takes_by_currency": [
                        "usd": 2_500
                    ],
                    "owes_by_currency": [
                        "eur": 1_000
                    ]
                ]
            ]
        )

        #expect(pair.currentUserTakesSum == 2_500)
        #expect(pair.currentUserOwesSum == 1_000)
        #expect(pair.currentUserTakesByCurrency?["USD"] == 2_500)
        #expect(pair.currentUserOwesByCurrency?["EUR"] == 1_000)
    }

    @Test("currency display sort prioritizes USD then UZS")
    func testCurrencyDisplaySort() {
        let sorted = ["EUR", "UZS", "USD", "AED"].sorted(by: CurrencyDisplaySupport.codeSort)
        #expect(sorted == ["USD", "UZS", "AED", "EUR"])
    }

    @Test("chat list pair row item uses display name and mixed-currency summary")
    func testChatsListPairRowItemSummary() throws {
        let pair = try decodePair(
            [
                "id": 44,
                "other": [
                    "id": 9,
                    "full_name": "  Nodira Saidova  "
                ],
                "current_user_takes_by_currency": [
                    "usd": 220_000
                ],
                "current_user_owes_by_currency": [
                    "uzs": 150_000_000
                ]
            ]
        )

        let item = ChatsListSupport.makePairRowItem(
            pair,
            currentUserId: 1,
            cachedBalance: nil
        )

        let oweText = String(
            format: "you_owe".localized,
            MoneyCodec.currencyString(fromMinorUnits: 150_000_000, code: "UZS")
        )
        let getText = String(
            format: "you_get_format".localized,
            MoneyCodec.currencyString(fromMinorUnits: 220_000, code: "USD")
        )

        #expect(item.id == "pair-44")
        #expect(item.destination == .pair(44))
        #expect(item.avatar == "NS")
        #expect(item.title == "Nodira Saidova")
        #expect(item.subtitle == "\(oweText) • \(getText)")
        #expect(item.typeLabel == "type_pair".localized)
    }

    @Test("chat list group row item falls back to cached balance summary")
    func testChatsListGroupRowItemCachedBalanceFallback() throws {
        let group = try decodeGroup(
            [
                "id": 12,
                "title": "Trip Crew",
                "description": "Weekend plan",
                "status": GroupStatus.active.rawValue,
                "owner_id": 4
            ]
        )

        let item = ChatsListSupport.makeGroupRowItem(
            group,
            cachedBalance: (owes: 500, gets: 2_500)
        )

        #expect(item.id == "group-12")
        #expect(item.destination == .group(12))
        #expect(item.avatar == "TC")
        #expect(item.title == "Trip Crew")
        #expect(
            item.subtitle == String(
                format: "you_get_format".localized,
                MoneyCodec.currencyString(fromMinorUnits: 2_000)
            )
        )
        #expect(item.typeLabel == "type_group".localized)
    }

    @Test("chat list unsettled count uses currency maps and cached balance fallbacks")
    func testChatsListUnsettledCount() throws {
        let unsettledPair = try decodePair(
            [
                "id": 101,
                "current_user_takes_by_currency": [
                    "usd": 50_000
                ]
            ]
        )
        let settledPair = try decodePair(
            [
                "id": 102,
                "current_user_owes_sum": 700,
                "current_user_takes_sum": 700
            ]
        )
        let unsettledGroup = try decodeGroup(
            [
                "id": 201,
                "title": "Trip",
                "status": GroupStatus.active.rawValue,
                "owner_id": 2
            ]
        )
        let settledGroup = try decodeGroup(
            [
                "id": 202,
                "title": "Food",
                "status": GroupStatus.active.rawValue,
                "owner_id": 2
            ]
        )

        let count = ChatsListSupport.unsettledChatCount(
            pairs: [unsettledPair, settledPair],
            groups: [unsettledGroup, settledGroup],
            pairBalances: [:],
            groupBalances: [
                201: (owes: 400, gets: 1_100),
                202: (owes: 600, gets: 600)
            ]
        )

        #expect(count == 2)
    }

    @Test("chat item sorter uses createdAt and keeps nil dates at start")
    func testSortedByCreatedAtAscending() {
        struct Item {
            let id: String
            let createdAt: String?
        }

        let items: [Item] = [
            Item(id: "b", createdAt: "2025-01-02T12:00:00Z"),
            Item(id: "a", createdAt: nil),
            Item(id: "c", createdAt: "2025-01-01T12:00:00Z")
        ]
        let sorted = MoneyChatFormatSupport.sortedByCreatedAtAscending(items) { $0.createdAt }
        #expect(sorted.map(\.id) == ["a", "c", "b"])
    }

    @Test("common presentation intent binding falls back to empty intent and writes through")
    func testCommonPresentationIntentBinding() {
        var pendingIntent: ChatIntent?
        let pendingBinding = Binding<ChatIntent?>(
            get: { pendingIntent },
            set: { pendingIntent = $0 }
        )

        let binding = MoneyChatCommonPresentationSupport.intentBinding(pendingBinding)
        #expect(binding.wrappedValue.amount == 0)
        #expect(binding.wrappedValue.currency == "UZS")

        var updated = ChatIntent.empty
        updated.type = .expense
        updated.amount = 42_500
        updated.currency = "USD"
        binding.wrappedValue = updated

        #expect(pendingIntent?.type == .expense)
        #expect(pendingIntent?.amount == 42_500)
        #expect(pendingIntent?.currency == "USD")
    }

    @Test("common presentation error binding clears optional on dismiss")
    func testCommonPresentationErrorAlertBinding() {
        var intentError: String? = "Something went wrong"
        let errorBinding = Binding<String?>(
            get: { intentError },
            set: { intentError = $0 }
        )

        let alertBinding = MoneyChatCommonPresentationSupport.errorAlertBinding(errorBinding)
        #expect(alertBinding.wrappedValue)

        alertBinding.wrappedValue = false
        #expect(intentError == nil)
        #expect(!alertBinding.wrappedValue)
    }

    @Test("timeline item exposes shared metadata and sort order")
    func testTimelineItemMetadataAndSort() throws {
        let expense = try decodeExpense(
            [
                "id": 31,
                "creator_id": 7,
                "created_at": "2025-01-02T12:00:00Z"
            ]
        )
        let debt = try decodeDebt(
            [
                "id": 32,
                "creator_id": 8,
                "borrower_id": 8,
                "created_at": "2025-01-01T12:00:00Z"
            ]
        )
        let bundle = try decodeBundle(
            [
                "id": 33,
                "group_id": 1,
                "creator_id": 9,
                "title": "Trip",
                "status": BundleStatus.draft.rawValue,
                "created_at": "2025-01-03T12:00:00Z"
            ]
        )

        let items: [MoneyChatTimelineItem] = [
            .bundle(bundle),
            .expense(expense),
            .debt(debt)
        ]
        let sorted = MoneyChatFormatSupport.sortedByCreatedAtAscending(items) { $0.createdAt }

        #expect(items.map(\.id) == ["bundle-33", "expense-31", "debt-32"])
        #expect(items.map(\.creatorId) == [9, 7, 8])
        #expect(sorted.map(\.id) == ["debt-32", "expense-31", "bundle-33"])

        let helperSorted = MoneyChatFormatSupport.timelineItems(
            expenses: [expense],
            debts: [debt],
            bundles: [bundle]
        )
        #expect(helperSorted.map(\.id) == ["debt-32", "expense-31", "bundle-33"])
    }

    @Test("item presentation helper centralizes expense summary and bubble state")
    func testExpenseItemPresentationSupport() throws {
        let expense = try decodeExpense(
            [
                "id": 41,
                "creator_id": 7,
                "title": "Dinner",
                "status": ExpenseStatus.draft.rawValue,
                "currency_code": "usd",
                "created_at": "2025-01-02T12:00:00Z"
            ]
        )
        let detail = MoneyChatDetail(text: "You are owed", tone: .positive)
        let presentation = MoneyChatPresentationSupport.expensePresentation(
            expense: expense,
            currentUserId: 7,
            displayAmount: 2_500,
            currencyCode: "usd",
            detail: detail,
            meta: "Split equally",
            sender: "you".localized,
            senderLabel: nil,
            avatarText: "YO",
            hasPayableAmount: true,
            typeTitle: "type_expense".localized,
            badgeTitle: "badge_expense".localized,
            finalizeTitle: "finalize_expense".localized,
            payTitle: "pay_this_expense".localized,
            todayLocalizationKey: "today",
            yesterdayLocalizationKey: "yesterday"
        )
        let summary = ChatSummaryItem(presentation: presentation, onFinalize: nil, onPay: nil)
        let bubble = MoneyChatBubble(presentation: presentation)

        #expect(presentation.id == "expense-41")
        #expect(presentation.amount == MoneyCodec.currencyString(fromMinorUnits: 2_500, code: "USD"))
        #expect(presentation.canFinalize == true)
        #expect(presentation.canPay == false)
        #expect(presentation.sender == "you".localized)
        #expect(presentation.avatarText == "YO")
        #expect(presentation.timestamp == MoneyChatFormatSupport.timeLabel(
            expense.createdAt,
            todayLocalizationKey: "today",
            yesterdayLocalizationKey: "yesterday"
        ))
        #expect(summary.type == "type_expense".localized)
        #expect(summary.canFinalize == true)
        #expect(summary.canPay == false)
        #expect(summary.detail == "You are owed")
        #expect(bubble.title == "Dinner")
        #expect(bubble.badge == "badge_expense".localized)
    }

    @Test("item presentation helper centralizes debt and bundle state")
    func testDebtAndBundleItemPresentationSupport() throws {
        let debt = try decodeDebt(
            [
                "id": 42,
                "creator_id": 8,
                "borrower_id": 8,
                "title": "Hotel",
                "status": DebtStatus.active.rawValue,
                "currency_code": "UZS",
                "created_at": "2025-01-03T12:00:00Z"
            ]
        )
        let bundle = try decodeBundle(
            [
                "id": 43,
                "group_id": 1,
                "creator_id": 8,
                "title": "Trip",
                "status": BundleStatus.finalized.rawValue,
                "created_at": "2025-01-04T12:00:00Z"
            ]
        )
        let tags = [
            MoneyChatParticipantTag(id: 8, name: "Madina", isCurrentUser: false),
            MoneyChatParticipantTag(id: 9, name: "Ali", isCurrentUser: true)
        ]

        let debtPresentation = MoneyChatPresentationSupport.debtPresentation(
            debt: debt,
            currentUserId: 9,
            displayAmount: 3_600,
            currencyCode: "UZS",
            detail: nil,
            meta: "Flexible",
            sender: "Madina",
            senderLabel: "MADINA",
            avatarText: "M",
            participantTags: tags,
            hasPayableAmount: true,
            typeTitle: "type_debt".localized,
            badgeTitle: "badge_debt".localized,
            finalizeTitle: "title_finalize_debt".localized,
            payTitle: "title_pay_debt".localized,
            todayLocalizationKey: "time_today",
            yesterdayLocalizationKey: "time_yesterday"
        )
        let bundlePresentation = MoneyChatPresentationSupport.bundlePresentation(
            bundle: bundle,
            currentUserId: 9,
            amount: "3 items",
            meta: "Planned total",
            sender: "Madina",
            senderLabel: "MADINA",
            avatarText: "M",
            participantTags: tags,
            typeTitle: "type_bundle".localized,
            badgeTitle: "badge_bundle".localized,
            todayLocalizationKey: "time_today",
            yesterdayLocalizationKey: "time_yesterday"
        )
        let debtBubble = MoneyChatBubble(presentation: debtPresentation)

        #expect(debtPresentation.id == "debt-42")
        #expect(debtPresentation.canFinalize == false)
        #expect(debtPresentation.canPay == true)
        #expect(debtPresentation.senderLabel == "MADINA")
        #expect(debtPresentation.participantTags == tags)
        #expect(debtPresentation.amount == MoneyCodec.currencyString(fromMinorUnits: 3_600, code: "UZS"))
        #expect(bundlePresentation.id == "bundle-43")
        #expect(bundlePresentation.type == "type_bundle".localized)
        #expect(bundlePresentation.canFinalize == false)
        #expect(bundlePresentation.canPay == false)
        #expect(bundlePresentation.amount == "3 items")
        #expect(bundlePresentation.badge == "badge_bundle".localized)
        #expect(debtBubble.senderLabel == "MADINA")
        #expect(debtBubble.participantTags == tags)
    }

    @Test("interactive summary helper gates finalize and pay actions from presentation state")
    func testInteractiveSummarySupport() async {
        let enabledPresentation = MoneyChatItemPresentation(
            id: "expense-55",
            type: "Expense",
            title: "Dinner",
            amount: "$25.00",
            status: "DRAFT",
            canFinalize: true,
            finalizeTitle: "Finalize",
            finalizedStatusText: "FINALIZED",
            canPay: false,
            payTitle: "Pay",
            detail: MoneyChatDetail(text: "You are owed", tone: .positive),
            meta: "Split equally",
            sender: "you",
            senderLabel: nil,
            avatarText: "YO",
            participantTags: [],
            timestamp: "Today",
            isOutgoing: true,
            badge: "EXPENSE",
            cardType: .expense,
            cardStatus: .draft
        )
        var finalizeCallCount = 0
        var payCallCount = 0

        let enabledSummary = MoneyChatPresentationSupport.interactiveSummary(
            presentation: enabledPresentation,
            finalize: {
                finalizeCallCount += 1
                return true
            },
            pay: {
                payCallCount += 1
            }
        )

        #expect(enabledSummary.canFinalize == true)
        #expect(enabledSummary.onFinalize != nil)
        #expect(enabledSummary.canPay == false)
        #expect(enabledSummary.onPay == nil)
        let finalizeSuccess = await enabledSummary.onFinalize?()
        #expect(finalizeSuccess == true)
        #expect(finalizeCallCount == 1)
        enabledSummary.onPay?()
        #expect(payCallCount == 0)

        let payEnabledPresentation = MoneyChatItemPresentation(
            id: "debt-56",
            type: "Debt",
            title: "Hotel",
            amount: "$18.00",
            status: "ACTIVE",
            canFinalize: false,
            finalizeTitle: "Finalize",
            finalizedStatusText: "ACTIVE",
            canPay: true,
            payTitle: "Pay",
            detail: nil,
            meta: "Flexible",
            sender: "Ali",
            senderLabel: "ALI",
            avatarText: "A",
            participantTags: [],
            timestamp: "Yesterday",
            isOutgoing: false,
            badge: "DEBT",
            cardType: .debt,
            cardStatus: .active
        )

        let paySummary = MoneyChatPresentationSupport.interactiveSummary(
            presentation: payEnabledPresentation,
            finalize: {
                finalizeCallCount += 10
                return false
            },
            pay: {
                payCallCount += 1
            }
        )

        #expect(paySummary.canFinalize == false)
        #expect(paySummary.onFinalize == nil)
        #expect(paySummary.canPay == true)
        #expect(paySummary.onPay != nil)
        paySummary.onPay?()
        #expect(payCallCount == 1)
        #expect(finalizeCallCount == 1)
    }

    @Test("interactive summary finalize helper refreshes only after successful finalization")
    func testInteractiveSummaryFinalizeRefreshSupport() async {
        let presentation = MoneyChatItemPresentation(
            id: "expense-57",
            type: "Expense",
            title: "Dinner",
            amount: "$25.00",
            status: "DRAFT",
            canFinalize: true,
            finalizeTitle: "Finalize",
            finalizedStatusText: "FINALIZED",
            canPay: false,
            payTitle: "Pay",
            detail: nil,
            meta: nil,
            sender: "you",
            senderLabel: nil,
            avatarText: "YO",
            participantTags: [],
            timestamp: "Today",
            isOutgoing: true,
            badge: "EXPENSE",
            cardType: .expense,
            cardStatus: .draft
        )
        var events: [String] = []

        let successSummary = MoneyChatPresentationSupport.interactiveSummary(
            presentation: presentation,
            performFinalize: {
                events.append("finalize-success")
                return true
            },
            refreshOnSuccess: {
                events.append("refresh-success")
            },
            pay: {
                events.append("pay-success")
            }
        )
        let success = await successSummary.onFinalize?()

        #expect(success == true)
        #expect(events == ["finalize-success", "refresh-success"])

        events.removeAll()

        let failureSummary = MoneyChatPresentationSupport.interactiveSummary(
            presentation: presentation,
            performFinalize: {
                events.append("finalize-failure")
                return false
            },
            refreshOnSuccess: {
                events.append("refresh-failure")
            },
            pay: {
                events.append("pay-failure")
            }
        )
        let failure = await failureSummary.onFinalize?()

        #expect(failure == false)
        #expect(events == ["finalize-failure"])
    }

    @Test("interactive summary pay helper queues targeted pay request and clears selection")
    func testInteractiveSummaryPaySelectionSupport() {
        let presentation = MoneyChatItemPresentation(
            id: "debt-58",
            type: "Debt",
            title: "Hotel",
            amount: "$18.00",
            status: "ACTIVE",
            canFinalize: false,
            finalizeTitle: "Finalize",
            finalizedStatusText: "ACTIVE",
            canPay: true,
            payTitle: "Pay",
            detail: nil,
            meta: "Flexible",
            sender: "Ali",
            senderLabel: "ALI",
            avatarText: "A",
            participantTags: [],
            timestamp: "Today",
            isOutgoing: false,
            badge: "DEBT",
            cardType: .debt,
            cardStatus: .active
        )
        var pendingRequestState: String?
        var selectedSummaryState: ChatSummaryItem? = ChatSummaryItem(
            presentation: presentation,
            onFinalize: nil,
            onPay: nil
        )

        let summary = MoneyChatPresentationSupport.interactiveSummary(
            presentation: presentation,
            performFinalize: {
                #expect(Bool(false))
                return false
            },
            refreshOnSuccess: {},
            targetedPayRequest: "request-58",
            pendingRequest: Binding(
                get: { pendingRequestState },
                set: { pendingRequestState = $0 }
            ),
            selectedSummary: Binding(
                get: { selectedSummaryState },
                set: { selectedSummaryState = $0 }
            )
        )

        #expect(pendingRequestState == nil)
        #expect(selectedSummaryState != nil)
        summary.onPay?()
        #expect(pendingRequestState == "request-58")
        #expect(selectedSummaryState == nil)
    }

    @Test("interactive summary id-based finalize helper forwards item id and refreshes on success")
    func testInteractiveSummaryFinalizeIdSupport() async {
        let presentation = MoneyChatItemPresentation(
            id: "expense-59",
            type: "Expense",
            title: "Dinner",
            amount: "$25.00",
            status: "DRAFT",
            canFinalize: true,
            finalizeTitle: "Finalize",
            finalizedStatusText: "FINALIZED",
            canPay: false,
            payTitle: "Pay",
            detail: nil,
            meta: nil,
            sender: "you",
            senderLabel: nil,
            avatarText: "YO",
            participantTags: [],
            timestamp: "Today",
            isOutgoing: true,
            badge: "EXPENSE",
            cardType: .expense,
            cardStatus: .draft
        )
        var receivedIds: [Int] = []
        var events: [String] = []

        let summary = MoneyChatPresentationSupport.interactiveSummary(
            presentation: presentation,
            finalizeId: 59,
            performFinalize: { id in
                receivedIds.append(id)
                events.append("finalize")
                return true
            },
            refreshOnSuccess: {
                events.append("refresh")
            },
            pay: {
                events.append("pay")
            }
        )
        let success = await summary.onFinalize?()

        #expect(success == true)
        #expect(receivedIds == [59])
        #expect(events == ["finalize", "refresh"])
    }

    @Test("pending targeted pay helper promotes only unblocked requests")
    func testPresentPendingTargetedPayIfNeeded() {
        var pendingRequest: String? = "request-1"
        var activeRequest: String?

        MoneyChatPresentationSupport.presentPendingTargetedPayIfNeeded(
            pendingRequest: &pendingRequest,
            activeRequest: &activeRequest,
            blockers: [false, false]
        )

        #expect(pendingRequest == nil)
        #expect(activeRequest == "request-1")
    }

    @Test("pending targeted pay helper keeps pending when blocked or active")
    func testPresentPendingTargetedPayIfNeededBlocked() {
        var blockedPending: String? = "request-2"
        var blockedActive: String?

        MoneyChatPresentationSupport.presentPendingTargetedPayIfNeeded(
            pendingRequest: &blockedPending,
            activeRequest: &blockedActive,
            blockers: [false, true]
        )

        #expect(blockedPending == "request-2")
        #expect(blockedActive == nil)

        var activePending: String? = "request-3"
        var activeRequest: String? = "existing"

        MoneyChatPresentationSupport.presentPendingTargetedPayIfNeeded(
            pendingRequest: &activePending,
            activeRequest: &activeRequest,
            blockers: [false]
        )

        #expect(activePending == "request-3")
        #expect(activeRequest == "existing")
    }

    @Test("balance helpers compute net display and summary text")
    func testBalanceHelpers() {
        let net = MoneyChatBalanceSupport.netByCurrency(
            takesByCurrency: ["USD": 1_500, "UZS": 0],
            owesByCurrency: ["USD": 500, "EUR": 200]
        )
        #expect(net == ["USD": 1_000, "EUR": -200])

        #expect(MoneyChatBalanceSupport.displayNetMinor(netAmount: 9_999, netByCurrency: net) == 9_999)
        #expect(
            MoneyChatBalanceSupport.displayNetMinor(
                netAmount: 9_999,
                netByCurrency: ["USD": 1_000]
            ) == 1_000
        )

        let summary = MoneyChatBalanceSupport.byCurrencySummaryText(netByCurrency: net)
        let usd = MoneyCodec.currencyString(fromMinorUnits: 1_000, code: "USD")
        let eur = MoneyCodec.currencyString(fromMinorUnits: 200, code: "EUR")
        #expect(summary == "+\(usd) • -\(eur)")
    }

    @Test("currency resolution and context helpers normalize values")
    func testCurrencyResolutionAndContextHelpers() {
        #expect(
            MoneyChatBalanceSupport.uniqueCurrencyCode(from: ["usd", nil, "USD"]) == "USD"
        )
        #expect(
            MoneyChatBalanceSupport.uniqueCurrencyCode(from: ["USD", "EUR"]) == nil
        )

        #expect(MoneyChatContextSupport.tone(for: 10) == .positive)
        #expect(MoneyChatContextSupport.tone(for: -10) == .caution)
        #expect(MoneyChatContextSupport.tone(for: 0) == .neutral)

        #expect(MoneyChatContextSupport.iconName(for: 10) == "arrow.down.right.circle.fill")
        #expect(MoneyChatContextSupport.iconName(for: -10) == "arrow.up.right.circle.fill")
        #expect(MoneyChatContextSupport.iconName(for: 0) == "checkmark.seal.fill")
    }

    @Test("pair context snapshot combines open item and by-currency copy")
    func testPairContextSnapshot() {
        let snapshot = MoneyChatContextSupport.snapshot(
            copyStyle: .pair,
            netAmount: 9_999,
            netByCurrency: ["USD": 1_000, "EUR": -200],
            summaryCurrencyCode: nil,
            openItemCount: 3
        )

        #expect(snapshot.displayNetMinor == 9_999)
        #expect(snapshot.title == "you_are_owed".localized.replacingOccurrences(of: "%@", with: ""))
        #expect(
            snapshot.subtitle == """
            \(String(format: "chat_open_items_count".localized, 3))
            +\(MoneyCodec.currencyString(fromMinorUnits: 1_000, code: "USD")) • -\(MoneyCodec.currencyString(fromMinorUnits: 200, code: "EUR"))
            """
        )
        #expect(snapshot.value == MoneyCodec.currencyString(fromMinorUnits: 9_999, code: "UZS"))
        #expect(snapshot.tone == .positive)
        #expect(snapshot.icon == "arrow.down.right.circle.fill")
    }

    @Test("group context snapshot prefers single-currency display and settled copy")
    func testGroupContextSnapshot() {
        let positiveSnapshot = MoneyChatContextSupport.snapshot(
            copyStyle: .group,
            netAmount: 9_999,
            netByCurrency: ["USD": -2_500],
            summaryCurrencyCode: "USD",
            openItemCount: 4
        )

        #expect(positiveSnapshot.displayNetMinor == -2_500)
        #expect(positiveSnapshot.title == "label_you_owe_group".localized)
        #expect(positiveSnapshot.subtitle == String(format: "subtitle_open_items".localized, 4))
        #expect(positiveSnapshot.value == MoneyCodec.currencyString(fromMinorUnits: 2_500, code: "USD"))
        #expect(positiveSnapshot.tone == .caution)
        #expect(positiveSnapshot.icon == "arrow.up.right.circle.fill")

        let settledSnapshot = MoneyChatContextSupport.snapshot(
            copyStyle: .group,
            netAmount: 0,
            netByCurrency: [:],
            summaryCurrencyCode: nil,
            openItemCount: 0
        )

        #expect(settledSnapshot.title == "label_group_settled".localized)
        #expect(settledSnapshot.subtitle == "subtitle_no_pending".localized)
        #expect(settledSnapshot.value == "label_settled".localized)
        #expect(settledSnapshot.tone == .neutral)
        #expect(settledSnapshot.icon == "checkmark.seal.fill")
    }

    @Test("context metrics helper resolves net amount, currency, and open item counts")
    func testContextMetricsSupport() {
        #expect(MoneyChatContextMetricsSupport.netAmount(takes: 1_500, owes: 400) == 1_100)
        #expect(MoneyChatContextMetricsSupport.netAmount(takes: -50, owes: 400) == -400)

        let uniqueCurrency = MoneyChatContextMetricsSupport.summaryCurrencyCode(
            takesByCurrency: ["usd": 100],
            owesByCurrency: ["USD": 50],
            fallbackCurrencyCode: "UZS"
        )
        #expect(uniqueCurrency == "USD")

        let fallbackCurrency = MoneyChatContextMetricsSupport.summaryCurrencyCode(
            takesByCurrency: [:],
            owesByCurrency: [:],
            fallbackCurrencyCode: " uzs "
        )
        #expect(fallbackCurrency == "UZS")

        let mixedCurrency = MoneyChatContextMetricsSupport.summaryCurrencyCode(
            takesByCurrency: ["USD": 100],
            owesByCurrency: ["EUR": 50],
            fallbackCurrencyCode: "UZS"
        )
        #expect(mixedCurrency == nil)

        #expect(
            MoneyChatContextMetricsSupport.openItemCount(
                openExpenses: 2,
                openDebts: 3,
                openBundles: 4
            ) == 9
        )
    }

    @Test("context metrics helper resolves fallback source currencies and collection counts")
    func testContextCollectionMetricsSupport() throws {
        #expect(
            MoneyChatContextMetricsSupport.netByCurrency(
                takesByCurrency: ["USD": 800],
                owesByCurrency: ["USD": 300, "EUR": 100]
            ) == ["USD": 500, "EUR": -100]
        )

        let fallbackSourceCurrency = MoneyChatContextMetricsSupport.summaryCurrencyCode(
            takesByCurrency: ["USD": 100],
            owesByCurrency: ["EUR": 50],
            fallbackCurrencyCode: nil,
            fallbackSourceCodes: ["uzs", nil, "UZS"]
        )
        #expect(fallbackSourceCurrency == "UZS")

        let expenses = try [
            decodeExpense([
                "id": 201,
                "creator_id": 1,
                "status": ExpenseStatus.draft.rawValue
            ]),
            decodeExpense([
                "id": 202,
                "creator_id": 1,
                "status": ExpenseStatus.finalized.rawValue
            ]),
            decodeExpense([
                "id": 203,
                "creator_id": 1,
                "status": ExpenseStatus.settled.rawValue
            ])
        ]
        #expect(MoneyChatContextMetricsSupport.openExpenseCount(expenses) == 2)

        let debts = try [
            decodeDebt([
                "id": 211,
                "borrower_id": 1,
                "status": DebtStatus.draft.rawValue
            ]),
            decodeDebt([
                "id": 212,
                "borrower_id": 1,
                "status": DebtStatus.active.rawValue
            ]),
            decodeDebt([
                "id": 213,
                "borrower_id": 1,
                "status": DebtStatus.settled.rawValue
            ])
        ]
        #expect(MoneyChatContextMetricsSupport.openDebtCount(debts) == 2)

        let bundles = try [
            decodeBundle([
                "id": 221,
                "group_id": 1,
                "creator_id": 1,
                "title": "Draft Bundle",
                "status": BundleStatus.draft.rawValue,
                "created_at": "2025-01-01T00:00:00Z"
            ]),
            decodeBundle([
                "id": 222,
                "group_id": 1,
                "creator_id": 1,
                "title": "Finalized Bundle",
                "status": BundleStatus.finalized.rawValue,
                "created_at": "2025-01-01T00:00:00Z"
            ]),
            decodeBundle([
                "id": 223,
                "group_id": 1,
                "creator_id": 1,
                "title": "Settled Bundle",
                "status": BundleStatus.settled.rawValue,
                "created_at": "2025-01-01T00:00:00Z"
            ])
        ]
        #expect(MoneyChatContextMetricsSupport.openBundleCount(bundles) == 2)
    }

    @Test("debt net amount fallback policy respects participant membership")
    func testDebtNetAmountFallbackPolicy() throws {
        let debt = try decodeDebt(
            [
                "id": 21,
                "borrower_id": 1,
                "participants": [
                    [
                        "user_id": 2,
                        "planned_amount": "12.00",
                        "status": 1
                    ]
                ]
            ]
        )

        let memberNet = MoneyChatPaymentSupport.debtNetAmountWithoutObligations(
            debt: debt,
            userId: 2,
            totalAmount: 5_000,
            allowNonParticipantFallback: false
        )
        #expect(memberNet == -1_200)

        let nonMemberPairNet = MoneyChatPaymentSupport.debtNetAmountWithoutObligations(
            debt: debt,
            userId: 3,
            totalAmount: 5_000,
            allowNonParticipantFallback: true
        )
        #expect(nonMemberPairNet == -5_000)

        let nonMemberGroupNet = MoneyChatPaymentSupport.debtNetAmountWithoutObligations(
            debt: debt,
            userId: 3,
            totalAmount: 5_000,
            allowNonParticipantFallback: false
        )
        #expect(nonMemberGroupNet == nil)
    }

    @Test("detail line uses localized templates with computed currency values")
    func testDetailLineUsesLocalization() {
        let config = MoneyChatDetailTextConfig(
            positiveFormatKey: "you_are_owed",
            negativeFormatKey: "you_owe",
            settledKey: "settled"
        )

        let positive = MoneyChatDetailSupport.detailLine(for: 2_500, currencyCode: "USD", textConfig: config)
        #expect(positive.tone == .positive)
        #expect(
            positive.text == String(
                format: "you_are_owed".localized,
                MoneyCodec.currencyString(fromMinorUnits: 2_500, code: "USD")
            )
        )

        let negative = MoneyChatDetailSupport.detailLine(for: -700, currencyCode: "USD", textConfig: config)
        #expect(negative.tone == .negative)
        #expect(
            negative.text == String(
                format: "you_owe".localized,
                MoneyCodec.currencyString(fromMinorUnits: 700, code: "USD")
            )
        )

        let settled = MoneyChatDetailSupport.detailLine(for: 0, currencyCode: "USD", textConfig: config)
        #expect(settled.tone == .neutral)
        #expect(settled.text == "settled".localized)
    }

    @Test("draft-aware detail line returns draft text before net evaluation")
    func testDraftAwareDetailLine() {
        let config = MoneyChatDetailTextConfig(
            positiveFormatKey: "you_are_owed",
            negativeFormatKey: "you_owe",
            settledKey: "settled"
        )

        let draft = MoneyChatDetailSupport.draftAwareDetailLine(
            isDraft: true,
            draftTextKey: "finalize_to_calculate",
            netAmount: nil,
            currencyCode: "USD",
            textConfig: config
        )
        #expect(draft?.tone == .neutral)
        #expect(draft?.text == "finalize_to_calculate".localized)

        let nonDraft = MoneyChatDetailSupport.draftAwareDetailLine(
            isDraft: false,
            draftTextKey: "finalize_to_calculate",
            netAmount: 500,
            currencyCode: "USD",
            textConfig: config
        )
        #expect(nonDraft?.tone == .positive)
    }

    @Test("contextual detail copy switches between pair and group strings")
    func testContextualDetailCopy() {
        let pairDraft = MoneyChatDetailSupport.contextualDetailLine(
            isDraft: true,
            netAmount: nil,
            currencyCode: "USD",
            copyStyle: .pair
        )
        #expect(pairDraft?.text == "finalize_to_calculate".localized)

        let groupSettled = MoneyChatDetailSupport.contextualDetailLine(
            isDraft: false,
            netAmount: 0,
            currencyCode: "USD",
            copyStyle: .group
        )
        #expect(groupSettled?.text == "label_settled".localized)
    }

    @Test("deduplicated tags keep first occurrence per user id")
    func testDeduplicatedParticipantTags() {
        let tags = [
            MoneyChatParticipantTag(id: 1, name: "Ali", isCurrentUser: false),
            MoneyChatParticipantTag(id: 1, name: "Ali Duplicate", isCurrentUser: false),
            MoneyChatParticipantTag(id: 2, name: "Madina", isCurrentUser: false)
        ]

        let deduplicated = MoneyChatFormatSupport.deduplicatedParticipantTags(tags)
        #expect(deduplicated.count == 2)
        #expect(deduplicated[0].name == "Ali")
        #expect(deduplicated[1].id == 2)
    }

    @Test("participant helper resolves names, deduplicates, and filters creator")
    func testParticipantSupportHelpers() {
        let resolved = MoneyChatParticipantSupport.participantTag(
            userId: 5,
            preferredName: "  Nodira  ",
            currentUserId: 8,
            fallbackName: { "User \($0)" }
        )
        #expect(resolved.name == "Nodira")
        #expect(resolved.isCurrentUser == false)

        let tags = MoneyChatParticipantSupport.participantTags(
            fromUserIds: [8, 8, 9],
            currentUserId: 8,
            fallbackName: { "User \($0)" }
        )
        #expect(tags.map(\.id) == [8, 9])
        #expect(tags.first?.isCurrentUser == true)

        let filtered = MoneyChatParticipantSupport.creatorFilteredTags(tags, creatorId: 8)
        #expect(filtered.map(\.id) == [9])

        let creatorOnly = MoneyChatParticipantSupport.creatorFilteredTags(
            [MoneyChatParticipantTag(id: 8, name: "Creator", isCurrentUser: true)],
            creatorId: 8
        )
        #expect(creatorOnly.map(\.id) == [8])

        #expect(MoneyChatParticipantSupport.uniqueUserIds([8, 9, 8, 7, 9]) == [8, 9, 7])
    }

    @Test("participant helper resolves pair and group preferred names")
    func testPreferredNameHelpers() throws {
        let pair = try decodePair(
            [
                "id": 5,
                "other": [
                    "id": 11,
                    "full_name": "  Nodira Saidova  "
                ],
                "users": [
                    [
                        "id": 10,
                        "full_name": "Ali Valiyev"
                    ],
                    [
                        "id": 11,
                        "full_name": "Nodira Saidova"
                    ]
                ]
            ]
        )
        let members = try decodeGroupMembers(
            [
                [
                    "user_id": 21,
                    "full_name": "  Madina Ismoilova  "
                ]
            ]
        )

        #expect(MoneyChatParticipantSupport.preferredName(for: 11, pair: pair) == "Nodira Saidova")
        #expect(MoneyChatParticipantSupport.preferredName(for: 10, pair: pair) == "Ali Valiyev")
        #expect(MoneyChatParticipantSupport.preferredName(for: 99, pair: pair) == nil)
        #expect(MoneyChatParticipantSupport.preferredName(for: 21, members: members) == "Madina Ismoilova")
    }

    @Test("participant helper builds pair and member display labels")
    func testParticipantDisplayLabelHelpers() throws {
        let pair = try decodePair(
            [
                "id": 6,
                "other": [
                    "id": 11,
                    "full_name": "Nodira Saidova"
                ]
            ]
        )
        let members = try decodeGroupMembers(
            [
                [
                    "user_id": 21,
                    "full_name": "  Madina Ismoilova  "
                ]
            ]
        )

        #expect(
            MoneyChatParticipantSupport.pairDisplayName(
                for: 10,
                currentUserId: 10,
                pair: pair,
                fallbackCounterpartyName: "Ignored",
                currentUserLabel: "label_you_lowercase".localized,
                fallbackFormat: "user_id_format".localized
            ) == "label_you_lowercase".localized
        )
        #expect(
            MoneyChatParticipantSupport.pairDisplayName(
                for: 11,
                currentUserId: 10,
                pair: pair,
                fallbackCounterpartyName: "Fallback Counterparty",
                currentUserLabel: "label_you_lowercase".localized,
                fallbackFormat: "user_id_format".localized
            ) == "Nodira Saidova"
        )
        #expect(
            MoneyChatParticipantSupport.pairDisplayName(
                for: 13,
                currentUserId: 10,
                pair: nil,
                fallbackCounterpartyName: "Fallback Counterparty",
                currentUserLabel: "label_you_lowercase".localized,
                fallbackFormat: "user_id_format".localized
            ) == "Fallback Counterparty"
        )
        #expect(
            MoneyChatParticipantSupport.pairDisplayName(
                for: 13,
                currentUserId: nil,
                pair: nil,
                fallbackCounterpartyName: nil,
                currentUserLabel: "label_you_lowercase".localized,
                fallbackFormat: "user_id_format".localized
            ) == String(format: "user_id_format".localized, 13)
        )

        #expect(
            MoneyChatParticipantSupport.memberDisplayName(
                for: 21,
                currentUserId: 99,
                members: members,
                currentUserLabel: "label_you_lowercase".localized,
                fallbackFormat: "label_member_id".localized
            ) == "Madina Ismoilova"
        )
        #expect(
            MoneyChatParticipantSupport.memberDisplayName(
                for: 99,
                currentUserId: 99,
                members: members,
                currentUserLabel: "label_you_caps".localized,
                fallbackFormat: "label_member_caps".localized,
                transformPreferredName: { $0.uppercased() }
            ) == "label_you_caps".localized
        )
        #expect(
            MoneyChatParticipantSupport.memberDisplayName(
                for: 44,
                currentUserId: nil,
                members: members,
                currentUserLabel: "label_you_caps".localized,
                fallbackFormat: "label_member_caps".localized,
                transformPreferredName: { $0.uppercased() }
            ) == String(format: "label_member_caps".localized, 44)
        )
    }

    @Test("participant helper resolves display labels and avatar text")
    func testIdentityResolutionHelpers() {
        let currentUserDisplay = MoneyChatParticipantSupport.resolvedDisplayName(
            isCurrentUser: true,
            preferredName: "Ignored",
            currentUserLabel: "you".localized
        ) {
            "Fallback"
        }
        #expect(currentUserDisplay == "you".localized)

        let uppercaseMemberDisplay = MoneyChatParticipantSupport.resolvedDisplayName(
            isCurrentUser: false,
            preferredName: "  Nodira Saidova  ",
            currentUserLabel: "you".localized,
            transformPreferredName: { $0.uppercased() }
        ) {
            "Fallback"
        }
        #expect(uppercaseMemberDisplay == "NODIRA SAIDOVA")

        let fallbackDisplay = MoneyChatParticipantSupport.resolvedDisplayName(
            isCurrentUser: false,
            preferredName: nil,
            currentUserLabel: "you".localized
        ) {
            "Fallback"
        }
        #expect(fallbackDisplay == "Fallback")

        let currentUserAvatar = MoneyChatParticipantSupport.avatarText(
            isCurrentUser: true,
            preferredName: nil,
            currentUserName: "Ali Valiyev",
            currentUserFallback: "you".localized
        )
        #expect(currentUserAvatar == "AV")

        let memberAvatar = MoneyChatParticipantSupport.avatarText(
            isCurrentUser: false,
            preferredName: "Madina Ismoilova",
            currentUserName: nil,
            currentUserFallback: "you".localized
        )
        #expect(memberAvatar == "MI")

        let fallbackAvatar = MoneyChatParticipantSupport.avatarText(
            isCurrentUser: false,
            preferredName: nil,
            currentUserName: nil,
            currentUserFallback: "you".localized
        )
        #expect(fallbackAvatar == "?")
    }

    @Test("participant helper builds expense tags and participant ids with fallback policies")
    func testExpenseParticipantHelpers() throws {
        let pairExpense = try decodeExpense(
            [
                "id": 61,
                "creator_id": 9,
                "participants": [
                    [
                        "user_id": 9,
                        "full_name": "Creator"
                    ],
                    [
                        "user_id": 12,
                        "full_name": "  Laylo  "
                    ]
                ]
            ]
        )

        let pairTags = MoneyChatParticipantSupport.expenseParticipantTags(
            expense: pairExpense,
            currentUserId: 12,
            fallbackName: { "User \($0)" },
            fallbackUserIds: [9, 12],
            excludeCreatorIfPossible: false
        )
        #expect(pairTags.map(\.id) == [9, 12])
        #expect(pairTags.last?.name == "Laylo")
        #expect(pairTags.last?.isCurrentUser == true)

        let groupExpense = try decodeExpense(
            [
                "id": 62,
                "creator_id": 9,
                "obligations": [
                    [
                        "id": 1,
                        "creditor_id": 9,
                        "debtor_id": 14,
                        "amount": 2_000
                    ]
                ]
            ]
        )

        let groupTags = MoneyChatParticipantSupport.expenseParticipantTags(
            expense: groupExpense,
            currentUserId: nil,
            fallbackName: { "User \($0)" },
            excludeCreatorIfPossible: true
        )
        #expect(groupTags.map(\.id) == [14])

        let fallbackExpense = try decodeExpense(
            [
                "id": 63,
                "creator_id": 7
            ]
        )
        let fallbackTags = MoneyChatParticipantSupport.expenseParticipantTags(
            expense: fallbackExpense,
            currentUserId: 4,
            fallbackName: { "User \($0)" },
            fallbackUserIds: [7, 4],
            excludeCreatorIfPossible: false
        )
        #expect(fallbackTags.map(\.id) == [7, 4])

        let expenseWithOverrides = try decodeExpense(
            [
                "id": 64,
                "creator_id": 5,
                "participants": [
                    [
                        "user_id": 11
                    ]
                ],
                "obligations": [
                    [
                        "id": 2,
                        "creditor_id": 5,
                        "debtor_id": 13,
                        "amount": 1_000
                    ]
                ]
            ]
        )
        #expect(
            MoneyChatParticipantSupport.expenseParticipantUserIds(
                expense: expenseWithOverrides,
                overrideUserIds: [11, 17]
            ) == [11, 17, 5]
        )
    }

    @Test("participant helper builds debt and bundle tags with creator filtering")
    func testDebtAndBundleParticipantHelpers() throws {
        let debt = try decodeDebt(
            [
                "id": 71,
                "creator_id": 2,
                "borrower_id": 4,
                "participants": [
                    [
                        "user_id": 2,
                        "full_name": "Creator",
                        "status": ParticipantStatus.accepted.rawValue
                    ],
                    [
                        "user_id": 8,
                        "full_name": "  Lender  ",
                        "status": ParticipantStatus.accepted.rawValue
                    ]
                ]
            ]
        )

        let debtTags = MoneyChatParticipantSupport.debtParticipantTags(
            debt: debt,
            currentUserId: 4,
            fallbackName: { "User \($0)" },
            excludeCreatorIfPossible: true
        )
        #expect(debtTags.map(\.id) == [4, 8])
        #expect(debtTags.first?.isCurrentUser == true)
        #expect(debtTags.last?.name == "Lender")

        let bundle = try decodeBundle(
            [
                "id": 81,
                "group_id": 1,
                "creator_id": 2,
                "title": "Trip",
                "status": BundleStatus.draft.rawValue,
                "created_at": "2025-01-01T00:00:00Z",
                "expenses": [
                    [
                        "id": 1,
                        "scope_id": 1,
                        "creator_id": 2,
                        "title": "Taxi",
                        "planned_amount": 4_000,
                        "participants": [
                            [
                                "user_id": 2,
                                "full_name": "Creator"
                            ],
                            [
                                "user_id": 6,
                                "full_name": "Ali"
                            ]
                        ]
                    ],
                    [
                        "id": 2,
                        "scope_id": 1,
                        "creator_id": 2,
                        "title": "Food",
                        "planned_amount": 6_000,
                        "participants": [
                            [
                                "user_id": 6,
                                "full_name": "Ali"
                            ],
                            [
                                "user_id": 7,
                                "full_name": "Madina"
                            ]
                        ]
                    ]
                ]
            ]
        )

        let bundleTags = MoneyChatParticipantSupport.bundleParticipantTags(
            bundle: bundle,
            currentUserId: nil,
            fallbackName: { "User \($0)" }
        )
        #expect(bundleTags.map(\.id) == [6, 7])
        #expect(bundleTags.map(\.name) == ["Ali", "Madina"])
    }

    @Test("bundle helper resolves amount text, currency, meta, and finalize rules")
    func testBundleSupportHelpers() throws {
        let waitingBundle = try decodeBundle(
            [
                "id": 82,
                "group_id": 1,
                "creator_id": 2,
                "title": "Trip",
                "status": BundleStatus.draft.rawValue,
                "created_at": "2025-01-01T00:00:00Z",
                "summary": [
                    "expenses_count": 2,
                    "total_planned_amount": 9_000,
                    "total_paid": 0,
                    "currency_code": "usd"
                ]
            ]
        )

        #expect(
            MoneyChatBundleSupport.amountText(waitingBundle)
                == String(format: "meta_items_count".localized, 2)
        )
        #expect(MoneyChatBundleSupport.currencyCode(waitingBundle) == "USD")
        #expect(
            MoneyChatBundleSupport.meta(waitingBundle, currentUserId: 9)
                == [
                    String(
                        format: "meta_planned".localized,
                        MoneyCodec.currencyString(fromMinorUnits: 9_000, code: "USD")
                    ),
                    "meta_waiting_finalize".localized
                ].joined(separator: " | ")
        )
        #expect(MoneyChatBundleSupport.canFinalize(waitingBundle, currentUserId: 9) == false)

        let creatorDraftBundle = try decodeBundle(
            [
                "id": 83,
                "group_id": 1,
                "creator_id": 2,
                "title": "Trip",
                "status": BundleStatus.draft.rawValue,
                "created_at": "2025-01-01T00:00:00Z",
                "expenses": [
                    [
                        "id": 1,
                        "scope_id": 1,
                        "creator_id": 2,
                        "title": "Taxi",
                        "planned_amount": 4_000,
                        "status": ExpenseStatus.finalized.rawValue,
                        "currency_code": "uzs"
                    ],
                    [
                        "id": 2,
                        "scope_id": 1,
                        "creator_id": 2,
                        "title": "Food",
                        "planned_amount": 3_000,
                        "status": ExpenseStatus.draft.rawValue,
                        "currency_code": "uzs"
                    ]
                ]
            ]
        )

        #expect(MoneyChatBundleSupport.currencyCode(creatorDraftBundle) == "UZS")
        #expect(MoneyChatBundleSupport.canFinalize(creatorDraftBundle, currentUserId: 2) == false)
        #expect(
            MoneyChatBundleSupport.meta(creatorDraftBundle, currentUserId: 2)
                == "meta_finalize_expenses_first".localized
        )

        let readyBundle = try decodeBundle(
            [
                "id": 84,
                "group_id": 1,
                "creator_id": 2,
                "title": "Trip",
                "status": BundleStatus.draft.rawValue,
                "created_at": "2025-01-01T00:00:00Z",
                "summary": [
                    "expenses_count": 3,
                    "total_planned_amount": 12_000,
                    "total_paid": 0
                ]
            ]
        )

        #expect(MoneyChatBundleSupport.canFinalize(readyBundle, currentUserId: 2) == true)
    }

    @Test("draft parse helper skips empty messages and parses non-empty input")
    func testDraftParseHelper() {
        let emptyResult = MoneyChatIntentSupport.parseDraftIntent(
            draftMessage: "   ",
            defaultCounterpartyName: nil,
            members: nil,
            currentUserName: nil
        )
        #expect(emptyResult == nil)

        let parsedResult = MoneyChatIntentSupport.parseDraftIntent(
            draftMessage: "qarz 1000",
            defaultCounterpartyName: "Ali",
            members: nil,
            currentUserName: "Me"
        )
        switch parsedResult {
        case .success(let intent)?:
            #expect(intent.type == .debt)
            #expect(intent.counterpartyName == "Ali")
        default:
            #expect(Bool(false))
        }
    }

    @Test("parse result helper updates pending intent and errors without extra side effects")
    func testParseResultHelper() {
        var pendingIntent: ChatIntent?
        var showIntentSheet = false
        var intentError: String? = "existing-error"

        var parsedIntent = ChatIntent.empty
        parsedIntent.title = "Taxi"
        MoneyChatIntentSupport.applyParseResult(
            .success(parsedIntent),
            pendingIntent: &pendingIntent,
            showIntentSheet: &showIntentSheet,
            intentError: &intentError
        )
        #expect(pendingIntent?.title == "Taxi")
        #expect(showIntentSheet == true)
        #expect(intentError == "existing-error")

        pendingIntent = nil
        showIntentSheet = false
        intentError = nil
        MoneyChatIntentSupport.applyParseResult(
            .failure(.missingAmount),
            pendingIntent: &pendingIntent,
            showIntentSheet: &showIntentSheet,
            intentError: &intentError
        )
        #expect(pendingIntent == nil)
        #expect(showIntentSheet == false)
        #expect(intentError == ChatIntentError.missingAmount.localizedDescription)
    }

    @Test("parse and present helper dismisses keyboard and applies parsed state")
    func testParseAndPresentDraftIntent() {
        var pendingIntent: ChatIntent?
        var showIntentSheet = false
        var intentError: String?
        var dismissKeyboardCallCount = 0

        MoneyChatIntentSupport.parseAndPresentDraftIntent(
            draftMessage: "qarz 1000",
            defaultCounterpartyName: "Ali",
            members: nil,
            currentUserName: "Me",
            dismissKeyboard: { dismissKeyboardCallCount += 1 },
            pendingIntent: &pendingIntent,
            showIntentSheet: &showIntentSheet,
            intentError: &intentError
        )

        #expect(dismissKeyboardCallCount == 1)
        #expect(pendingIntent?.type == .debt)
        #expect(pendingIntent?.counterpartyName == "Ali")
        #expect(showIntentSheet == true)
        #expect(intentError == nil)
    }

    @Test("submission lifecycle helper starts and completes submission state")
    func testSubmissionLifecycleHelper() {
        var pendingIntent: ChatIntent? = .empty
        var isSubmittingIntent = false

        let intentToSubmit = MoneyChatIntentSupport.beginSubmission(
            pendingIntent: pendingIntent,
            isSubmittingIntent: &isSubmittingIntent
        )
        #expect(intentToSubmit != nil)
        #expect(isSubmittingIntent == true)

        var draft = "hello"
        var showIntentSheet = true
        var intentError: String?
        let shouldRefresh = MoneyChatIntentSupport.completeSubmission(
            .success,
            draftMessage: &draft,
            pendingIntent: &pendingIntent,
            showIntentSheet: &showIntentSheet,
            intentError: &intentError,
            isSubmittingIntent: &isSubmittingIntent
        )
        #expect(shouldRefresh == true)
        #expect(isSubmittingIntent == false)
        #expect(draft.isEmpty)
        #expect(pendingIntent == nil)
        #expect(showIntentSheet == false)
        #expect(intentError == nil)

        pendingIntent = .empty
        isSubmittingIntent = true
        draft = "next"
        showIntentSheet = true
        let failureShouldRefresh = MoneyChatIntentSupport.completeSubmission(
            .failure("failed"),
            draftMessage: &draft,
            pendingIntent: &pendingIntent,
            showIntentSheet: &showIntentSheet,
            intentError: &intentError,
            isSubmittingIntent: &isSubmittingIntent
        )
        #expect(failureShouldRefresh == false)
        #expect(isSubmittingIntent == false)
        #expect(draft == "next")
        #expect(pendingIntent != nil)
        #expect(showIntentSheet == true)
        #expect(intentError == "failed")
    }

    @Test("submission lifecycle helper triggers refresh callback only on success")
    func testSubmissionLifecycleRefreshHelper() {
        var draft = "hello"
        var pendingIntent: ChatIntent? = .empty
        var showIntentSheet = true
        var intentError: String?
        var isSubmittingIntent = true
        var refreshCount = 0

        let successShouldRefresh = MoneyChatIntentSupport.completeSubmission(
            .success,
            draftMessage: &draft,
            pendingIntent: &pendingIntent,
            showIntentSheet: &showIntentSheet,
            intentError: &intentError,
            isSubmittingIntent: &isSubmittingIntent,
            refreshOnSuccess: { refreshCount += 1 }
        )
        #expect(successShouldRefresh == true)
        #expect(refreshCount == 1)

        draft = "next"
        pendingIntent = .empty
        showIntentSheet = true
        intentError = nil
        isSubmittingIntent = true

        let failureShouldRefresh = MoneyChatIntentSupport.completeSubmission(
            .failure("failed"),
            draftMessage: &draft,
            pendingIntent: &pendingIntent,
            showIntentSheet: &showIntentSheet,
            intentError: &intentError,
            isSubmittingIntent: &isSubmittingIntent,
            refreshOnSuccess: { refreshCount += 1 }
        )
        #expect(failureShouldRefresh == false)
        #expect(refreshCount == 1)
    }

    @MainActor
    @Test("submit intent helper returns a task and routes outcome to apply closure")
    func testSubmitIntentHelper() async {
        var pendingIntent = ChatIntent.empty
        pendingIntent.title = "Loan"

        let pendingIntentState: ChatIntent? = pendingIntent
        var isSubmittingIntent = false
        var appliedOutcome: ChatIntentSubmitOutcome?

        let task = MoneyChatIntentSupport.submitIntent(
            pendingIntent: pendingIntentState,
            isSubmittingIntent: &isSubmittingIntent
        ) { intent in
            #expect(intent.title == "Loan")
            return .failure("failed")
        } applyOutcome: { outcome in
            appliedOutcome = outcome
        }

        #expect(task != nil)
        #expect(isSubmittingIntent == true)

        await task?.value

        #expect(appliedOutcome == .failure("failed"))
        #expect(pendingIntentState?.title == "Loan")
        #expect(isSubmittingIntent == true)
    }

    @Test("submission outcome helper applies success and failure state changes")
    func testSubmissionOutcomeHelper() {
        var draft = "hello"
        var pendingIntent: ChatIntent? = .empty
        var showIntentSheet = true
        var intentError: String?

        let success = MoneyChatIntentSupport.applySubmissionOutcome(
            .success,
            draftMessage: &draft,
            pendingIntent: &pendingIntent,
            showIntentSheet: &showIntentSheet,
            intentError: &intentError
        )
        #expect(success == true)
        #expect(draft.isEmpty)
        #expect(pendingIntent == nil)
        #expect(showIntentSheet == false)
        #expect(intentError == nil)

        pendingIntent = .empty
        showIntentSheet = true
        draft = "next"
        let failure = MoneyChatIntentSupport.applySubmissionOutcome(
            .failure("failed"),
            draftMessage: &draft,
            pendingIntent: &pendingIntent,
            showIntentSheet: &showIntentSheet,
            intentError: &intentError
        )
        #expect(failure == false)
        #expect(draft == "next")
        #expect(pendingIntent != nil)
        #expect(showIntentSheet == true)
        #expect(intentError == "failed")
    }

    @Test("workflow helper consumes initial push route only once")
    func testWorkflowInitialPushRouteConsumption() throws {
        let route = PushNotificationRoute(
            context: .pair(9),
            eventType: "expense.created",
            entity: PushNotificationEntity(rawType: "expense", id: 41)
        )
        var didConsumeInitialPushRoute = false
        var appliedRoutes: [PushNotificationRoute] = []

        let firstApplied = MoneyChatWorkflowSupport.applyInitialPushRouteIfNeeded(
            didConsumeInitialPushRoute: &didConsumeInitialPushRoute,
            initialPushRoute: route
        ) { appliedRoutes.append($0) }

        let secondApplied = MoneyChatWorkflowSupport.applyInitialPushRouteIfNeeded(
            didConsumeInitialPushRoute: &didConsumeInitialPushRoute,
            initialPushRoute: route
        ) { appliedRoutes.append($0) }

        #expect(firstApplied == true)
        #expect(secondApplied == false)
        #expect(didConsumeInitialPushRoute == true)
        #expect(appliedRoutes == [route])
    }

    @Test("workflow helper consumes matching pending push navigation and ignores other scopes")
    func testWorkflowPendingPushNavigationConsumption() throws {
        let matchingRoute = PushNotificationRoute(
            context: .group(7),
            eventType: "expense_bundle.created",
            entity: PushNotificationEntity(rawType: "expense_bundle", id: 18)
        )
        let matchingNavigation = PendingChatNavigation(id: UUID(), route: matchingRoute)

        var consumedIds: [UUID] = []
        var appliedRoutes: [PushNotificationRoute] = []

        let ignored = MoneyChatWorkflowSupport.handlePendingPushNavigation(
            pendingChatNavigation: matchingNavigation,
            expectedContext: .pair(7),
            consumePendingNavigation: { consumedIds.append($0) }
        ) { appliedRoutes.append($0) }

        let handled = MoneyChatWorkflowSupport.handlePendingPushNavigation(
            pendingChatNavigation: matchingNavigation,
            expectedContext: .group(7),
            consumePendingNavigation: { consumedIds.append($0) }
        ) { appliedRoutes.append($0) }

        #expect(ignored == false)
        #expect(handled == true)
        #expect(consumedIds == [matchingNavigation.id])
        #expect(appliedRoutes == [matchingRoute])
    }

    @Test("workflow helper maps push route into navigation target and refresh")
    func testWorkflowApplyPushRoute() throws {
        let route = PushNotificationRoute(
            context: .group(21),
            eventType: "debt.updated",
            entity: PushNotificationEntity(rawType: "debt", id: 88)
        )
        var navigationTarget: String?
        var refreshCount = 0

        let handled = MoneyChatWorkflowSupport.applyPushRoute(
            route,
            expectedContext: .group(21),
            resolveNavigationTarget: { entityKind, entityId in
                switch entityKind {
                case .debt:
                    return "debt-\(entityId)"
                default:
                    return nil
                }
            },
            navigate: { navigationTarget = $0 },
            refresh: { refreshCount += 1 }
        )

        #expect(handled == true)
        #expect(navigationTarget == "debt-88")
        #expect(refreshCount == 1)
    }

    @Test("workflow helper refreshes without navigation when route lacks navigable entity")
    func testWorkflowApplyPushRouteRefreshOnly() throws {
        let route = PushNotificationRoute(
            context: .pair(5),
            eventType: "payment.created",
            entity: PushNotificationEntity(rawType: "payment", id: 32)
        )
        var navigationTarget: String?
        var refreshCount = 0

        let handled = MoneyChatWorkflowSupport.applyPushRoute(
            route,
            expectedContext: .pair(5),
            resolveNavigationTarget: { _, _ in nil },
            navigate: { navigationTarget = $0 },
            refresh: { refreshCount += 1 }
        )

        #expect(handled == true)
        #expect(navigationTarget == nil)
        #expect(refreshCount == 1)
    }

    @Test("navigation binding mirrors target presence and clears on dismiss")
    func testDetailNavigationBinding() {
        var target: String? = "expense-12"
        let binding = MoneyChatNavigationSupport.detailNavigationBinding(
            target: Binding(
                get: { target },
                set: { target = $0 }
            )
        )

        #expect(binding.wrappedValue == true)
        binding.wrappedValue = false
        #expect(target == nil)
        #expect(binding.wrappedValue == false)
    }

    @Test("created bundle dismiss refreshes and promotes pending bundle detail")
    func testCreatedBundleDismissPromotion() {
        var pendingCreatedBundleId: Int? = 42
        var createdBundleDetailId: Int?
        var showCreatedBundleDetail = false
        var refreshCount = 0

        let promotedId = MoneyChatNavigationSupport.handleCreatedBundleDismiss(
            pendingCreatedBundleId: &pendingCreatedBundleId,
            createdBundleDetailId: &createdBundleDetailId,
            showCreatedBundleDetail: &showCreatedBundleDetail,
            refresh: { refreshCount += 1 }
        )

        #expect(promotedId == 42)
        #expect(refreshCount == 1)
        #expect(pendingCreatedBundleId == nil)
        #expect(createdBundleDetailId == 42)
        #expect(showCreatedBundleDetail == true)
    }

    @Test("created bundle detail id clears only after navigation dismiss")
    func testCreatedBundleDetailClearing() {
        var createdBundleDetailId: Int? = 77
        MoneyChatNavigationSupport.clearCreatedBundleDetailIfNeeded(
            isPresented: true,
            createdBundleDetailId: &createdBundleDetailId
        )
        #expect(createdBundleDetailId == 77)

        MoneyChatNavigationSupport.clearCreatedBundleDetailIfNeeded(
            isPresented: false,
            createdBundleDetailId: &createdBundleDetailId
        )
        #expect(createdBundleDetailId == nil)
    }

    @Test("workflow submission helper refreshes only after success")
    func testWorkflowSubmissionCompletion() {
        var draft = "hello"
        var pendingIntent: ChatIntent? = .empty
        var showIntentSheet = true
        var intentError: String?
        var isSubmittingIntent = true
        var refreshCount = 0

        let success = MoneyChatWorkflowSupport.completeIntentSubmission(
            .success,
            draftMessage: &draft,
            pendingIntent: &pendingIntent,
            showIntentSheet: &showIntentSheet,
            intentError: &intentError,
            isSubmittingIntent: &isSubmittingIntent,
            refreshOnSuccess: { refreshCount += 1 }
        )

        #expect(success == true)
        #expect(refreshCount == 1)
        #expect(draft.isEmpty)
        #expect(pendingIntent == nil)
        #expect(showIntentSheet == false)
        #expect(isSubmittingIntent == false)

        draft = "again"
        pendingIntent = .empty
        showIntentSheet = true
        isSubmittingIntent = true

        let failure = MoneyChatWorkflowSupport.completeIntentSubmission(
            .failure("failed"),
            draftMessage: &draft,
            pendingIntent: &pendingIntent,
            showIntentSheet: &showIntentSheet,
            intentError: &intentError,
            isSubmittingIntent: &isSubmittingIntent,
            refreshOnSuccess: { refreshCount += 1 }
        )

        #expect(failure == false)
        #expect(refreshCount == 1)
        #expect(draft == "again")
        #expect(pendingIntent != nil)
        #expect(showIntentSheet == true)
        #expect(intentError == "failed")
        #expect(isSubmittingIntent == false)
    }

    @Test("refresh helper runs content and target refresh closures")
    func testRefreshContentAndPayTargets() async {
        actor Probe {
            var values: [String] = []
            func append(_ value: String) { values.append(value) }
            func snapshot() -> [String] { values }
        }

        let probe = Probe()
        await MoneyChatPresentationSupport.refreshContentAndPayTargets(
            fetchContent: { await probe.append("content") },
            fetchTargetOptions: { await probe.append("targets") }
        )
        let snapshot = await probe.snapshot().sorted()
        #expect(snapshot == ["content", "targets"])
    }

    @Test("keyboard helpers read duration and visibility from notifications")
    func testKeyboardHelpers() {
        let visibleNotification = Notification(
            name: UIResponder.keyboardWillShowNotification,
            object: nil,
            userInfo: [
                UIResponder.keyboardAnimationDurationUserInfoKey: NSNumber(value: 0.4),
                UIResponder.keyboardFrameEndUserInfoKey: CGRect(
                    x: 0,
                    y: UIScreen.main.bounds.height - 120,
                    width: 320,
                    height: 120
                )
            ]
        )

        #expect(
            MoneyChatPresentationSupport.keyboardAnimationDuration(from: visibleNotification) == 0.4
        )
        #expect(
            MoneyChatPresentationSupport.isKeyboardVisibleFromFrame(visibleNotification)
        )

        let hiddenNotification = Notification(
            name: UIResponder.keyboardWillHideNotification,
            object: nil,
            userInfo: [
                UIResponder.keyboardFrameEndUserInfoKey: CGRect(
                    x: 0,
                    y: UIScreen.main.bounds.height,
                    width: 320,
                    height: 120
                )
            ]
        )

        #expect(
            MoneyChatPresentationSupport.keyboardAnimationDuration(from: hiddenNotification) == 0.25
        )
        #expect(
            !MoneyChatPresentationSupport.isKeyboardVisibleFromFrame(hiddenNotification)
        )
    }

    @Test("time label maps current date to localized today key")
    func testTimeLabelToday() {
        let now = ISO8601DateFormatter().string(from: Date())
        let label = MoneyChatFormatSupport.timeLabel(
            now,
            todayLocalizationKey: "today",
            yesterdayLocalizationKey: "yesterday"
        )
        #expect(label == "today".localized)
    }

    @Test("time label parses current date with fractional seconds")
    func testTimeLabelTodayWithFractionalSeconds() {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let now = formatter.string(from: Date())
        let label = MoneyChatFormatSupport.timeLabel(
            now,
            todayLocalizationKey: "today",
            yesterdayLocalizationKey: "yesterday"
        )
        #expect(label == "today".localized)
    }

    @Test("chat item sorter supports createdAt with fractional seconds")
    func testSortedByCreatedAtAscendingWithFractionalSeconds() {
        struct Item {
            let id: String
            let createdAt: String?
        }

        let items: [Item] = [
            Item(id: "b", createdAt: "2025-01-01T12:00:00.500Z"),
            Item(id: "a", createdAt: "2025-01-01T12:00:00Z")
        ]
        let sorted = MoneyChatFormatSupport.sortedByCreatedAtAscending(items) { $0.createdAt }
        #expect(sorted.map(\.id) == ["a", "b"])
    }

    @Test("target remaining amount returns only positive values")
    func testTargetRemainingAmount() {
        let options = [
            PayTargetOption(
                sourceType: .expense,
                sourceId: 11,
                title: "Taxi",
                subtitle: nil,
                remainingAmount: 8_500,
                createdAt: nil
            ),
            PayTargetOption(
                sourceType: .debt,
                sourceId: 3,
                title: "Loan",
                subtitle: nil,
                remainingAmount: 0,
                createdAt: nil
            )
        ]

        #expect(
            MoneyChatPaymentSupport.targetRemainingAmount(
                options: options,
                sourceType: .expense,
                sourceId: 11
            ) == 8_500
        )
        #expect(
            MoneyChatPaymentSupport.targetRemainingAmount(
                options: options,
                sourceType: .debt,
                sourceId: 3
            ) == nil
        )
    }

    @Test("targeted pay request helper carries default amount and currency")
    func testTargetedPayRequestHelper() {
        let request = MoneyChatPaymentSupport.targetedPayRequest(
            sourceType: .expense,
            sourceId: 42,
            defaultAmount: 9_900,
            currencyCode: "USD"
        )

        #expect(request.target == PayTarget(sourceType: .expense, sourceId: 42))
        #expect(request.defaultAmount == 9_900)
        #expect(request.defaultPayCurrencyCode == "USD")
        #expect(request.defaultSourceCurrencyCode == "USD")
    }

    @Test("typed targeted pay request helpers derive source and currency")
    func testTypedTargetedPayRequestHelpers() throws {
        let expense = try decodeExpense(
            [
                "id": 18,
                "creator_id": 2,
                "currency_code": "usd"
            ]
        )
        let debt = try decodeDebt(
            [
                "id": 27,
                "borrower_id": 3,
                "currency_code": "uzs"
            ]
        )

        let expenseRequest = MoneyChatPaymentSupport.targetedPayRequest(for: expense, defaultAmount: 1_500)
        #expect(expenseRequest.target == PayTarget(sourceType: .expense, sourceId: 18))
        #expect(expenseRequest.defaultPayCurrencyCode == "USD")

        let debtRequest = MoneyChatPaymentSupport.targetedPayRequest(for: debt, defaultAmount: 2_200)
        #expect(debtRequest.target == PayTarget(sourceType: .debt, sourceId: 27))
        #expect(debtRequest.defaultSourceCurrencyCode == "UZS")
    }

    @Test("display amount, currency, and targeted pay defaults helpers keep fallback semantics")
    func testDisplayCurrencyAndTargetedPayDefaultsHelpers() throws {
        let expense = try decodeExpense(
            [
                "id": 55,
                "creator_id": 1,
                "planned_amount": 7_000,
                "total_paid": 8_500,
                "obligations": [
                    [
                        "id": 1,
                        "creditor_id": 1,
                        "debtor_id": 2,
                        "currency_code": "usd",
                        "amount": 8_500
                    ]
                ]
            ]
        )
        let debt = try decodeDebt(
            [
                "id": 66,
                "borrower_id": 3,
                "per_member_amount": "12.50",
                "participants": [
                    [
                        "user_id": 3,
                        "status": 1
                    ],
                    [
                        "user_id": 9,
                        "status": 1
                    ]
                ],
                "obligations": [
                    [
                        "id": 1,
                        "creditor_id": 8,
                        "debtor_id": 3,
                        "currency_code": "eur",
                        "amount": 2_500
                    ]
                ]
            ]
        )

        let defaults = MoneyChatPaymentSupport.targetedPayDefaults(
            sourceType: .expense,
            sourceId: 55,
            defaultAmount: 8_500,
            currencyCode: "USD"
        )

        #expect(MoneyChatPaymentSupport.expenseDisplayAmount(expense) == 8_500)
        #expect(MoneyChatPaymentSupport.debtDisplayAmount(debt, fallbackAmount: 900) == 2_500)
        #expect(MoneyChatPaymentSupport.expenseCurrencyCode(expense) == "USD")
        #expect(MoneyChatPaymentSupport.debtCurrencyCode(debt) == "EUR")
        #expect(defaults.target == PayTarget(sourceType: .expense, sourceId: 55))
        #expect(defaults.defaultPayCurrencyCode == "USD")
        #expect(defaults.defaultSourceCurrencyCode == "USD")
    }

    @Test("obligation math resolves currency and net amount")
    func testObligationMath() throws {
        let obligations = try decodeObligations(
            [
                [
                    "id": 1,
                    "creditor_id": 8,
                    "debtor_id": 3,
                    "currency_code": "usd",
                    "amount": 1_000
                ],
                [
                    "id": 2,
                    "creditor_id": 3,
                    "debtor_id": 8,
                    "currency_code": "USD",
                    "amount": 400
                ]
            ]
        )

        #expect(MoneyChatPaymentSupport.currencyCode(from: obligations) == "USD")
        #expect(MoneyChatPaymentSupport.netAmount(from: obligations, userId: 8) == 600)
        #expect(MoneyChatPaymentSupport.netAmount(from: obligations, userId: 99) == nil)
        #expect(MoneyChatPaymentSupport.participantUserIds(from: obligations) == [3, 8, 8, 3])
    }

    @Test("payable amount helpers prefer target remaining and repay exact fallback")
    func testPayableAmountHelpers() throws {
        let expense = try decodeExpense(["id": 15, "creator_id": 1, "planned_amount": 5_000])
        let debt = try decodeDebt(["id": 21, "borrower_id": 1, "mode": DebtMode.repayExact.rawValue])
        let options = [
            PayTargetOption(
                sourceType: .expense,
                sourceId: 15,
                title: "Dinner",
                subtitle: nil,
                remainingAmount: 2_500,
                createdAt: nil
            )
        ]

        let expensePayable = MoneyChatPaymentSupport.payableAmountForExpense(
            expense: expense,
            currentUserId: 1,
            targetOptions: options,
            displayAmount: 5_000,
            shareAmount: 1_000
        )
        #expect(expensePayable == 2_500)

        let debtPayable = MoneyChatPaymentSupport.payableAmountForDebt(
            debt: debt,
            currentUserId: 1,
            targetOptions: [],
            totalAmount: 4_200,
            allowNonParticipantFallback: true
        )
        #expect(debtPayable == 4_200)
    }

    @Test("expense detail and meta helpers reuse shared copy styles")
    func testExpenseDetailAndMetaHelpers() throws {
        let expense = try decodeExpense(
            [
                "id": 44,
                "creator_id": 9,
                "planned_amount": 6_000,
                "currency_code": "usd",
                "status": ExpenseStatus.finalized.rawValue,
                "split_type": SplitType.equal.rawValue
            ]
        )

        let detail = MoneyChatPaymentSupport.expenseDetail(
            expense: expense,
            currentUserId: 4,
            displayAmount: 6_000,
            shareAmount: 3_000,
            copyStyle: .pair
        )
        #expect(
            detail?.text == String(
                format: "you_owe".localized,
                MoneyCodec.currencyString(fromMinorUnits: 3_000, code: "USD")
            )
        )

        let meta = MoneyChatPaymentSupport.expenseMeta(
            splitType: .equal,
            participantCount: 1,
            copyStyle: .group
        )
        #expect(meta == String(format: "meta_people_count".localized, SplitType.equal.title, 2))
    }

    @Test("expense and debt net helpers keep fallback semantics")
    func testExpenseAndDebtNetHelpers() throws {
        let expense = try decodeExpense(
            [
                "id": 33,
                "creator_id": 7,
                "planned_amount": 4_000
            ]
        )
        #expect(
            MoneyChatPaymentSupport.expenseNetAmount(
                expense: expense,
                userId: 7,
                displayAmount: 4_000,
                shareAmount: 1_000
            ) == 3_000
        )

        let debtWithObligations = try decodeDebt(
            [
                "id": 91,
                "borrower_id": 7,
                "obligations": [
                    [
                        "id": 1,
                        "creditor_id": 7,
                        "debtor_id": 10,
                        "amount": 2_000
                    ]
                ]
            ]
        )
        #expect(
            MoneyChatPaymentSupport.debtNetAmount(
                debt: debtWithObligations,
                userId: 7,
                totalAmount: 999,
                allowNonParticipantFallback: false
            ) == 2_000
        )

        let debtWithoutObligations = try decodeDebt(
            [
                "id": 92,
                "borrower_id": 7
            ]
        )
        #expect(
            MoneyChatPaymentSupport.debtNetAmount(
                debt: debtWithoutObligations,
                userId: 11,
                totalAmount: 3_500,
                allowNonParticipantFallback: true
            ) == -3_500
        )
    }

    @Test("expense share helpers keep pair and group fallback rules")
    func testExpenseShareHelpers() throws {
        let expenseWithParticipants = try decodeExpense(
            [
                "id": 93,
                "creator_id": 1,
                "planned_amount": 6_000,
                "participants": [
                    [
                        "user_id": 1,
                        "share_amount": 4_000
                    ],
                    [
                        "user_id": 2
                    ]
                ]
            ]
        )

        #expect(
            MoneyChatPaymentSupport.pairExpenseShareAmount(
                expense: expenseWithParticipants,
                userId: 1,
                displayAmount: 6_000
            ) == 4_000
        )
        #expect(
            MoneyChatPaymentSupport.pairExpenseShareAmount(
                expense: expenseWithParticipants,
                userId: 9,
                displayAmount: 6_000
            ) == 3_000
        )
        #expect(
            MoneyChatPaymentSupport.groupExpenseShareAmount(
                expense: expenseWithParticipants,
                userId: 2,
                displayAmount: 6_000,
                participantUserIds: [1, 2, 7]
            ) == 2_000
        )
        #expect(
            MoneyChatPaymentSupport.groupExpenseShareAmount(
                expense: expenseWithParticipants,
                userId: 9,
                displayAmount: 6_000,
                participantUserIds: [1, 2, 7]
            ) == nil
        )

        let fallbackExpense = try decodeExpense(
            [
                "id": 94,
                "creator_id": 5,
                "planned_amount": 5_000
            ]
        )

        #expect(
            MoneyChatPaymentSupport.pairExpenseShareAmount(
                expense: fallbackExpense,
                userId: 5,
                displayAmount: 5_000
            ) == 2_500
        )
        #expect(
            MoneyChatPaymentSupport.groupExpenseShareAmount(
                expense: fallbackExpense,
                userId: 5,
                displayAmount: 5_000,
                participantUserIds: [5]
            ) == 2_500
        )
        #expect(
            MoneyChatPaymentSupport.groupExpenseShareAmount(
                expense: fallbackExpense,
                userId: 8,
                displayAmount: 5_000,
                participantUserIds: [5]
            ) == nil
        )
    }

    private func decodeExpense(_ payload: [String: Any]) throws -> Expense {
        let data = try JSONSerialization.data(withJSONObject: payload)
        return try JSONDecoder().decode(Expense.self, from: data)
    }

    private func decodeDebt(_ payload: [String: Any]) throws -> Debt {
        let data = try JSONSerialization.data(withJSONObject: payload)
        return try JSONDecoder().decode(Debt.self, from: data)
    }

    private func decodePair(_ payload: [String: Any]) throws -> Pair {
        let data = try JSONSerialization.data(withJSONObject: payload)
        return try JSONDecoder().decode(Pair.self, from: data)
    }

    private func decodeGroup(_ payload: [String: Any]) throws -> AppGroup {
        let data = try JSONSerialization.data(withJSONObject: payload)
        return try JSONDecoder().decode(AppGroup.self, from: data)
    }

    private func decodeBundle(_ payload: [String: Any]) throws -> ExpenseBundle {
        let data = try JSONSerialization.data(withJSONObject: payload)
        return try JSONDecoder().decode(ExpenseBundle.self, from: data)
    }

    private func decodeGroupMembers(_ payload: [[String: Any]]) throws -> [GroupMember] {
        let data = try JSONSerialization.data(withJSONObject: payload)
        return try JSONDecoder().decode([GroupMember].self, from: data)
    }

    private func decodeObligations(_ payload: [[String: Any]]) throws -> [ObligationSnapshot] {
        let data = try JSONSerialization.data(withJSONObject: payload)
        return try JSONDecoder().decode([ObligationSnapshot].self, from: data)
    }
}
