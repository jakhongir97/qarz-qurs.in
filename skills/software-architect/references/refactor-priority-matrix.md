# Refactor Priority Matrix

Use this matrix to pick work that improves reliability fastest.

## P0 (Do immediately)

- Revenue/ledger correctness risk (money math, payment execution, idempotency)
- Auth/session/security boundary weakness
- Crash-prone runtime hotspots

## P1 (Do next)

- Repeated business logic across multiple features
- Oversized files mixing concerns (UI + parsing + networking decisions)
- Unstable integration points without focused tests
- Group/pair feature pairs with parallel but diverging logic paths

## P2 (Schedule)

- Naming consistency, layout cleanup, low-risk modularization
- View composition readability improvements

## P3 (Backlog)

- Cosmetic refactors with no measurable reliability or delivery gain

## Qarz-Qurs-Specific Refactor Queue

Use this queue when scores are close:

1. Split chat mega-views:
- `Features/Groups/GroupDetailChatView.swift`
- `Features/Pairs/PairChatView.swift`

2. Split model decode hotspots:
- `Models/Financials.swift`
- `Models/MeBalanceModels.swift`

3. Normalize duplicated orchestration:
- `Features/Groups/GroupDetailViewModel.swift`
- `Features/Pairs/PairDetailViewModel.swift`
- `Features/Groups/GroupsViewModel.swift`
- `Features/Pairs/PairsViewModel.swift`

4. Harden pay flow boundaries:
- `Features/Payments/PayFlowView.swift`
- `Features/Payments/PayViewModel.swift`

## Scoring Heuristic

Score each candidate 1-5:
- Impact (stability, correctness, delivery speed)
- Frequency (how often this code path is touched/executed)
- Risk reduction (how much future breakage is prevented)

Prioritize by: `impact + frequency + risk reduction`.
