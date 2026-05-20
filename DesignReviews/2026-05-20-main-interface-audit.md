# Main Interface Design Audit

Date: 2026-05-20

Screenshot board: `DesignScreenshots/2026-05-20-ui-state-catalog/index.html`
Current design board: `DesignScreenshots/2026-05-20-current-ui-state-catalog/index.html`
Final post-pass board: `DesignScreenshots/2026-05-20-final-ui-state-catalog/index.html`

Follow-up screenshot sets:

- Home pass: `DesignScreenshots/2026-05-20-home-phase2/`
- Chats pass: `DesignScreenshots/2026-05-20-chats-phase3/`
- Thread pass: `DesignScreenshots/2026-05-20-thread-phase4/`
- Group, sheet, and payment pass: `DesignScreenshots/2026-05-20-group-pay-sheet-phase5/`

Primary screenshots reviewed:

- `073-home-default.png`
- `074-home-empty.png`
- `077-home-modal.png`
- `079-chats-default.png`
- `080-chats-empty.png`
- `022-pay-review.png`
- `024-pay-external-pending.png`
- `083-group-detail-default.png`
- `087-group-detail-pending.png`
- `088-chat-thread.png`
- `089-chat-keyboard.png`
- `090-chat-modal.png`
- `092-chat-empty-thread.png`
- `093-group-chat-thread.png`

## Design Target

The app should feel like a modern financial messenger: clean, fast, calm, dense enough for daily use, and visually consistent across dashboard, chat list, transaction threads, sheets, and empty states.

The Yandex-inspired direction should mean:

- Flat, bright surfaces with low visual noise.
- Confident but compact typography.
- Simple recognizable SF Symbol icons.
- Fewer decorative gradients and heavy shadows.
- Strong primary actions, but only where the user is truly making a decision.
- Repeated layouts that behave like a system, not one-off cards.

## Global Problems

### P0: There is no strict component scale yet

The current interface uses similar parts, but they are not governed by one scale. Radii, shadows, icon containers, card heights, chips, and type sizes vary screen by screen.

Affected files:

- `Core/DesignSystem.swift`
- `Features/Home/HomeViewSections.swift`
- `Features/Chats/MoneyConversationFlowComponents.swift`
- `Features/Chats/MoneyConversationBubbleSections.swift`
- `Features/Chats/MoneyConversationComposer.swift`
- `Features/Chats/MoneyChatScreenScaffold.swift`

Required decision:

- Radius scale: `12`, `16`, `20`, `24` only.
- Shadow scale: either none, subtle, or overlay-modal. No per-card custom shadow.
- Icon container scale: `32`, `40`, `44`, `56` only.
- Section spacing: `12`, `16`, `20`, `24` only.
- Main text scale: avoid 9pt all-caps metadata except for tiny status labels.

### P0: Top spacing is too tall across main screens

Home, Chats, and thread screens all start with large empty top zones. This creates a premium feeling at first, but the app is a daily finance tool, so the first viewport should expose more useful content.

Required decision:

- Home top content should begin closer to the navigation area.
- Chats title should be smaller or integrated into a compact header.
- Thread context card should not sit under a large blurred/empty nav area.

### P0: Main cards are still too large

The design is clean, but the components are oversized. Home hero, Home bento cards, chat list rows, group detail stat cards, and chat transaction bubbles all occupy more vertical space than their information value needs.

Required decision:

- Use large cards only for primary summary/decision surfaces.
- Use compact rows for lists.
- Use transaction bubbles as timeline entries, not full dashboard cards.

### P1: Visual language changes between screens

Home looks like a dashboard. Chats looks like a large list UI. Chat thread looks like a timeline with floating blurred header. Modal sheets look like a different app.

Required decision:

- Keep one surface language for all main screens.
- Sheets can be calmer, but should reuse the same card radius, field rows, and CTA style.

### P1: All-caps and letter spacing are overused

All-caps labels appear in chips, timelines, badges, and sheet sections. This makes the UI feel loud even though the palette is minimal.

Required decision:

- Keep all-caps only for short status pills like `Open`, `Settled`, `Owner`.
- Use normal sentence/title case for section labels, step titles, and field labels.

## Home Audit

Screenshots:

- `073-home-default.png`
- `074-home-empty.png`
- `077-home-modal.png`

Current strengths:

- The screen has a clear job: balance, people, receive/pay, recent activity.
- The new flat palette is moving in the right direction.
- Receive/pay colors are immediately understandable.

Issues:

- The top safe-area and toolbar area consumes too much vertical space.
- The total balance card is still visually dominant for a value that may often be zero or negative.
- Contact cards truncate names and compete with the bento cards.
- Receive/pay bento cards are large but have only two data points.
- Recent activity rows are closer to the right density, but the `Pay Now` button is heavy.
- Empty state still shows bento cards even when no data exists, which makes empty home look busy.

Redesign checklist:

- Reduce Home top padding and make toolbar icons visually lighter.
- Convert the hero into a compact balance module with optional expanded state.
- Replace direct-message contact cards with a lighter horizontal avatar rail or compact row chips.
- Reduce bento card height and make receive/pay a segmented summary row if space is tight.
- Make `Pay Now` a trailing compact action or small primary row button, not a full-width black block inside every activity card.
- In empty Home, prioritize one clear action: start chat or sync contacts. Secondary summary cards should be visually muted.

File targets:

- `Features/Home/HomeView.swift`
- `Features/Home/HomeViewSections.swift`
- `Features/Home/BalanceOverviewCard.swift`
- `Features/Home/BalanceListRowSections.swift`

## Chats Audit

Screenshots:

- `079-chats-default.png`
- `080-chats-empty.png`
- `081-chats-error.png`
- `082-chats-loading.png`

Current strengths:

- Direct and group chats are clearly separated.
- Amount status is visible at scan speed.
- Empty state has useful primary actions.

Issues:

- The large `Chats` title and top spacer push useful list content down.
- Chat overview card repeats what the list already tells the user.
- Chat rows are too tall for a repeated list.
- Status pills use heavy borders and all-caps spacing.
- Avatars are monochrome grey and visually flat compared with Home contacts.
- The plus button floats visually but does not explain the two creation paths.

Redesign checklist:

- Replace the large title region with a compact header: `Chats`, summary count, plus menu.
- Convert the overview card into a slim summary/filter strip or remove it.
- Reduce chat row height by tightening avatar size, vertical padding, and status pill.
- Use semantic but restrained avatar colors matching Home contact accents.
- Make pair/group labels quieter and amount labels the main scan target.
- Empty state should use one shared `EmptyStateCard` component with compact primary action.

File targets:

- `Features/Chats/ChatsView.swift`
- `Features/Chats/ChatsViewSections.swift`
- `Features/Chats/MoneyConversationFlowComponents.swift`

## Chat Thread Audit

Screenshots:

- `088-chat-thread.png`
- `089-chat-keyboard.png`
- `090-chat-modal.png`
- `092-chat-empty-thread.png`
- `093-group-chat-thread.png`
- `096-group-chat-keyboard.png`
- `097-group-chat-modal.png`

Current strengths:

- The thread concept is strong: financial events as conversation objects.
- Composer is understandable.
- Direct and group threads share enough structure to become one polished system.

Issues:

- The top context card becomes blurred/partly hidden behind the nav area and feels unstable.
- The step timeline is visually too loud and uses tiny all-caps labels.
- Transaction bubbles are too card-like and large for a chat timeline.
- Amounts inside bubbles are visually dominant even when status/context matters more.
- The composer is tall and the disabled send button looks like a grey primary control.
- Empty thread card is too large and too centered for a chat app.
- Modals use different field row density and large nav pills.

Redesign checklist:

- Make the thread header fixed, compact, and readable: avatar, name, net amount, one secondary line.
- Replace the step timeline with a compact segmented progress row or inline status chip.
- Redesign transaction bubbles as compact event cards with a consistent max width and less padding.
- Separate message bubbles from financial event cards visually.
- Make composer height closer to native chat input: compact plus, text field, send button.
- Disabled send should be low-contrast icon-only, active send should be primary.
- Empty thread should show a small prompt plus quick actions: `Debt`, `Expense`, `Note`.
- Modal review sheet should use the same row/card scale as PayFlow and creation forms.

File targets:

- `Features/Chats/MoneyChatScreenScaffold.swift`
- `Features/Chats/MoneyConversationComposer.swift`
- `Features/Chats/MoneyConversationBubble.swift`
- `Features/Chats/MoneyConversationBubbleSections.swift`
- `Features/Chats/MoneyConversationFlowComponents.swift`
- `Features/Pairs/PairChatView.swift`
- `Features/Pairs/PairChatSections.swift`
- `Features/Groups/GroupDetailChatView.swift`
- `Features/Groups/GroupDetailChatSections.swift`
- `Features/Chats/ChatIntentSheet.swift`
- `Features/Chats/ChatIntentSheetSections.swift`

## Group Detail Audit

Screenshot:

- `083-group-detail-default.png`

Current strengths:

- Group identity and member list are easy to understand.
- Stats are clear.

Issues:

- Stats cards are too large for single numbers.
- Overview card is useful but looks unrelated to the stats grid.
- Member rows are too tall and repeat a lot of visual chrome.
- Profile screen starts too low for a details screen.

Redesign checklist:

- Convert stats into a compact 2x2 metric grid with lower card height.
- Merge overview with metrics or give it a clearer hierarchy.
- Reduce member row height and use consistent avatar/icon treatment from Chats.
- Bring the first content block closer to the nav title.

File targets:

- `Features/Groups/GroupDetailView.swift`
- `Features/Groups/GroupDetailSections.swift`

## Modal And Sheet Audit

Screenshots:

- `077-home-modal.png`
- `090-chat-modal.png`
- `097-group-chat-modal.png`

Issues:

- Modal sheets use bigger typography and controls than main screens.
- The top sheet nav buttons look like oversized floating pills.
- Form rows have too much vertical space.
- Review/action sheets do not share one field-row component.

Redesign checklist:

- Create one sheet scaffold for financial review/edit flows.
- Use compact nav actions: text buttons or 44pt icon/text controls, not giant capsules.
- Reuse one `AppFormRow` for label/value, picker, text field, and read-only summary rows.
- Bottom CTAs should be fixed, compact, and visually consistent with PayFlow.

File targets:

- `Features/Payments/PayFlowSections.swift`
- `Features/Payments/PayFlowInputCards.swift`
- `Features/Chats/ChatIntentSheet.swift`
- `Features/Chats/ChatIntentSheetSections.swift`
- `Features/Chats/MoneyConversationSummarySheet.swift`

## Component Work Before More Screen Tweaks

Build or formalize these shared pieces first:

- `AppSurface`: shared card background, border, and shadow behavior.
- `AppSectionHeader`: consistent title + optional action.
- `AppIconBadge`: consistent icon/avatar container.
- `AppStatusPill`: quiet status labels without excessive letter spacing.
- `AppListRow`: repeated row baseline for chats, contacts, members, balances.
- `AppEmptyState`: compact empty/loading/error state pattern.
- `AppBottomCTA`: fixed bottom action bar for create/pay flows.
- `FinancialEventCard`: compact card for debt, expense, bundle, payment events inside chat threads.

## Implementation Order

### Phase 1: Token cleanup

Status: implemented.

Files:

- `Core/DesignSystem.swift`

Tasks:

- Add explicit radius, spacing, shadow, and icon-size constants.
- Change `chatCardStyle` and `liquidCardStyle` to use the new scale.
- Add reusable `AppSurface`/`AppStatusPill` style helpers.

### Phase 2: Home density pass

Status: implemented first pass.

Files:

- `Features/Home/HomeView.swift`
- `Features/Home/HomeViewSections.swift`

Tasks:

- Reduce hero height.
- Redesign contact rail.
- Tighten bento and activity rows.
- Simplify empty state.

### Phase 3: Chats list pass

Status: implemented first pass.

Files:

- `Features/Chats/ChatsView.swift`
- `Features/Chats/ChatsViewSections.swift`
- `Features/Chats/MoneyConversationFlowComponents.swift`

Tasks:

- Compact title/header.
- Remove or slim overview card.
- Redesign chat rows using shared `AppListRow`.
- Normalize pair/group/status pills.

### Phase 4: Thread pass

Status: implemented first pass.

Files:

- `Features/Chats/MoneyChatScreenScaffold.swift`
- `Features/Chats/MoneyConversationComposer.swift`
- `Features/Chats/MoneyConversationBubbleSections.swift`
- `Features/Pairs/PairChatSections.swift`
- `Features/Groups/GroupDetailChatSections.swift`

Tasks:

- Stabilize thread header.
- Redesign timeline/status row.
- Compact event bubbles.
- Simplify composer.
- Improve empty thread quick actions.

### Phase 4.5: Group detail pass

Status: implemented first pass.

Files:

- `Features/Groups/GroupDetailSections.swift`
- `Features/Groups/GroupDetailSupport.swift`

Tasks:

- Compact profile header, stat grid, overview, and member rows.
- Replace heavy per-row card styling with shared surfaces and quiet status pills.
- Normalize member role text to title case.

### Phase 5: Sheet pass

Status: implemented first pass.

Files:

- `Features/Chats/ChatIntentSheet.swift`
- `Features/Chats/ChatIntentSheetSections.swift`
- `Features/Payments/PayFlowSections.swift`
- `Features/Payments/PayFlowInputCards.swift`
- `Features/Payments/PayFlowReviewCards.swift`
- `Features/Payments/PayFlowActionComponents.swift`

Tasks:

- Unify modal scaffold.
- Standardize form rows.
- Make bottom CTAs consistent.

## Verification

- Build: `xcodebuild -project Qarz-Qurs.xcodeproj -scheme Qarz-Qurs -configuration Debug -destination 'generic/platform=iOS Simulator' build` succeeded.
- Focused board: 17 screenshots captured in `DesignScreenshots/2026-05-20-group-pay-sheet-phase5/`.
- Final board: 97 screenshots captured in `DesignScreenshots/2026-05-20-final-ui-state-catalog/`.
- Spot checks: Home, Chats, Group Detail, and Pay Review screenshots were visually reviewed after capture.

## Definition Of Done

For each phase:

- Regenerate `DesignScreenshots/2026-05-20-final-ui-state-catalog`.
- Compare default, empty, loading, error, keyboard, modal, and pending screenshots.
- No text truncation in first viewport.
- No view should depend on a one-off radius or shadow unless justified.
- Main screens should expose more real content above the fold than the current screenshots.
