# Qarz-Qurs Architecture Refactor Roadmap

Last updated: 2026-02-26

## System Flow (Current)

1. App bootstrap:
- `App/Qarz-QursApp.swift` initializes preferences, push, lock flow, and root routing.

2. Session orchestration:
- `App/AppState.swift` owns auth session state, onboarding completion state, realtime start/stop, and push lifecycle hooks.

3. Main product surfaces:
- Home: `Features/Home/HomeView.swift` + `Features/Home/HomeViewModel.swift`
- Chats: `Features/Chats/ChatsView.swift` + group/pair chat detail screens
- Activity: `Features/Activity/ActivityView.swift` + `ActivityViewModel`
- Profile: `Features/Profile/ProfileView.swift` and related settings/tools.

4. Core money flows:
- Expenses and debts: `Features/Expenses/ExpensesViewModel.swift`, `Features/Debts/DebtsViewModel.swift`
- Group/pair detail data aggregation: `Features/Groups/GroupDetailViewModel.swift`, `Features/Pairs/PairDetailViewModel.swift`
- Pay orchestration: `Features/Payments/PayViewModel.swift`, `Features/Payments/PayFlowView.swift`

5. Data foundations:
- Transport and endpoints: `Core/APIClient.swift`, `Core/APIEndpoints.swift`
- Realtime event ingestion: `Core/RealtimeService.swift`, `Core/RealtimeScopeObserver.swift`
- Decode-heavy model layer: `Models/Financials.swift`, `Models/MeBalanceModels.swift`, `Models/Payments.swift`

## Current Findings (Ordered by Severity)

1. P0: Chat screens are oversized and still contain duplicated orchestration/business helpers.
- `Features/Groups/GroupDetailChatView.swift` (~1000 lines)
- `Features/Pairs/PairChatView.swift` (~800 lines)
- Risk: higher regression probability in payment, status, and participant logic due to parallel edits.

2. P0: Decode hotspots combine too many contracts in single files.
- `Models/Financials.swift` (~740 lines)
- `Models/MeBalanceModels.swift` (~610 lines)
- Risk: contract drift and decode regressions are hard to isolate.

3. P1: Group/pair detail view models duplicate realtime refresh and paginated loading patterns.
- `Features/Groups/GroupDetailViewModel.swift`
- `Features/Pairs/PairDetailViewModel.swift`
- Risk: behavior divergence between group and pair surfaces over time.

4. P1: Group/pair list view models duplicate caching and pagination orchestration.
- `Features/Groups/GroupsViewModel.swift`
- `Features/Pairs/PairsViewModel.swift`
- Risk: cache-policy drift and inconsistent stale-data behavior.

5. P1: Pay flow UI and orchestration are tightly coupled across large files.
- `Features/Payments/PayFlowView.swift`
- `Features/Payments/PayFlowComponents.swift`
- `Features/Payments/PayViewModel.swift`
- Risk: feature work in pay UX can accidentally alter execution/idempotency behavior.

## Completed Hardening So Far

1. Shared currency map decoding and flexible list payload parsing centralized in models.
2. Shared chat support expanded for:
- chronological chat item sorting,
- net-by-currency and display-net calculation,
- context tone/icon mapping.
3. Pair/group chat views migrated to shared helpers for those concerns.
4. New regression tests added for money chat shared support behavior.

## Next Refactor Slices

### Slice 1 (Now): Extract pair/group chat orchestration layer

Scope:
- `Features/Pairs/PairChatView.swift`
- `Features/Groups/GroupDetailChatView.swift`
- `Features/Chats/MoneyChatSupport.swift`

Actions:
- Move duplicated intent submission + targeted pay presentation + participant/meta helper logic into focused chat support units.
- Keep view files declarative and presentation-first.

Risk controls:
- Extend `MoneyChatSupportTests.swift` for extracted helper behavior.
- Keep existing UI strings/labels unchanged.
- Full suite run after migration.

### Slice 2 (Now): Split financial decode mega-file by bounded context

Scope:
- `Models/Financials.swift`
- new model files in `Models/` for expense/debt/obligation payload concerns.

Actions:
- Keep shared decode helpers centralized.
- Move concrete model types into separate files grouped by domain.

Risk controls:
- Preserve `Codable` keys and fallback decode behavior exactly.
- Add or update tests in `FinancialsModelTests.swift`.

### Slice 3 (Next): Unify group/pair detail refresh orchestration

Scope:
- `Features/Groups/GroupDetailViewModel.swift`
- `Features/Pairs/PairDetailViewModel.swift`
- shared support in `Core/` or `Features/Chats/` for refresh planning primitives.

Actions:
- Extract shared realtime refresh decision and queued-refresh lifecycle.
- Keep scope-specific API endpoints in each feature.

Risk controls:
- Expand realtime plan tests (`RealtimeRefreshBehaviorTests.swift`, existing group/pair VM tests).
- Verify no refresh fan-out regressions.

### Slice 4 (Next): Normalize list caches for groups/pairs

Scope:
- `Features/Groups/GroupsViewModel.swift`
- `Features/Pairs/PairsViewModel.swift`
- `Core/SessionScopedValueCache.swift`

Actions:
- Extract common cache bootstrap/validity/fetch pattern.
- Keep pair/group specific payload mapping separate.

Risk controls:
- Keep existing cache-scoping tests green (`GroupsAndPairsViewModelNetworkTests.swift`).
- Verify force-refresh bypass behavior.

### Slice 5 (Later): Separate pay domain from pay UI composition

Scope:
- `Features/Payments/PayViewModel.swift`
- `Features/Payments/PayFlowView.swift`
- `Features/Payments/PayFlowComponents.swift`

Actions:
- Isolate pay state machine / request-building / idempotency into dedicated domain support.
- Keep view as a renderer over explicit state.

Risk controls:
- Keep endpoint-routing/idempotency tests as gating checks (`PaymentsFlowTests.swift`, `PayViewModelNetworkTests.swift`).
- Validate external intent polling semantics remain unchanged.

## Do Now / Do Later

Do now:
1. Slice 1 (chat orchestration extraction)
2. Slice 2 (financial decode split)

Do later:
1. Slice 3 (group/pair detail refresh unification)
2. Slice 4 (group/pair cache unification)
3. Slice 5 (pay domain/UI split)
