# Qarz-Qurs Business Flows v1 (Policy Locked)

Last updated: 2026-03-04
Status: Locked for MVP execution
Canonical Figma file: [Qarz-Qurs iOS - Current UI + MVP Flows](https://www.figma.com/design/CF85InWV23pOtIaHM4EcRF)

## Flow lock summary
The following decisions are now final for MVP:
- Multi-currency contexts are supported. FX rate is provider-locked at payment time and persisted on payment records.
- Finalized expense/debt items are immutable. Corrections happen only via adjustment entries.
- Group governance is owner-controlled for membership/settings.
- Settlement supports both strategies: `simplified` and `pairwise`.
- Payment rails in MVP: Apple Pay, redirect intent, direct execution, and offline cash recording.
- Thread model is finance timeline + contextual comments (no full free-chat scope in MVP).
- Invite accept auto-opens joined context (pair/group) deterministically.
- Active debt cancel requires reason and is allowed only for creator or owner.
- Activity export is in MVP (`CSV` and `PDF`).

## Level-0 business flow
```mermaid
flowchart LR
  A["Launch"] --> B["OTP auth"]
  B --> C{"Invite token present?"}
  C -->|"Yes"| D["Accept invite"]
  C -->|"No"| E["Home"]
  D --> E

  E --> F{"Create obligation"}
  F -->|"Expense"| G["Draft -> Finalize"]
  F -->|"Debt"| H["Draft -> Active"]
  F -->|"Bundle"| I["Create -> Add items"]

  G --> J["Timeline + balances updated"]
  H --> J
  I --> J

  J --> K{"Settle"}
  K -->|"full/partial"| L["Payment"]
  L --> M["Settled/remaining updated"]
  M --> N["Activity + reconciliation + export"]
```

## Lifecycle state machines
### Expense lifecycle
```mermaid
stateDiagram-v2
  [*] --> Draft
  Draft --> Finalized: finalize
  Draft --> [*]: discard
  Finalized --> Finalized: partial payment
  Finalized --> Settled: remaining == 0
  Settled --> Closed: close
  Closed --> [*]
```

### Debt lifecycle
```mermaid
stateDiagram-v2
  [*] --> Draft
  Draft --> Active: confirm
  Draft --> [*]: discard
  Active --> Active: partial payment
  Active --> Settled: remaining == 0
  Active --> Cancelled: creator/owner + reason
  Settled --> [*]
  Cancelled --> [*]
```

### Payment lifecycle
```mermaid
stateDiagram-v2
  [*] --> Initiated
  Initiated --> Processing
  Processing --> Succeeded
  Processing --> Failed
  Processing --> Pending
  Pending --> Succeeded
  Pending --> Failed
  Failed --> Initiated: retry
  Succeeded --> [*]
```

## Locked product and finance policies
### 1) Currency and FX
- Context keeps a declared currency baseline.
- Cross-currency settlement displays quote and lock window.
- Executed payments persist `fx_provider`, `fx_rate`, `quoted_at`, `executed_at`.

### 2) Immutability and corrections
- `draft` records are editable.
- `finalized`/`active` records are not directly editable.
- Any correction must create an adjustment entry linked to original record ID.

### 3) Governance and permissions
- Group owner controls member management and mutable group settings.
- Members can create obligations unless product flags restrict this later.
- Unauthorized actions must return explicit reason and UI must show deterministic fallback.

### 4) Settlement strategy
- Preview/execute supports `settlement_strategy = simplified | pairwise`.
- Strategy affects payment plan shape, never aggregate totals.

### 5) Payment channels
- `apple_pay`
- `local_redirect`
- `direct`
- `cash_offline` (ledger-only record with payer/payee and allocations)

### 6) Thread model
- Timeline includes obligation cards, payment receipts, and contextual comments.
- Free-form chat is not a separate MVP product area.

### 7) Invite behavior
- `POST /invites/accept` returns navigation context.
- Client auto-opens joined context immediately after acceptance.

### 8) Debt cancellation
- Available only when debt is active.
- Caller must be creator or group owner.
- Request must include `reason_code`; optional `reason_note`.

### 9) Activity and exports
- Activity feed is immutable audit trail.
- Exports in MVP:
  - `GET /activity/export.csv`
  - `GET /activity/export.pdf`
- Filters: `context_type`, `context_id`, `date_from`, `date_to`.

## API contract lock
### Required request/response changes
- `POST /invites/accept` -> returns `context_type`, `context_id`.
- `POST /pay/preview` accepts optional `settlement_strategy`.
- `POST /pay` accepts optional `settlement_strategy` and `payment_channel`.
- `POST /groups/{groupId}/debts/{debtId}/cancel` with reason payload.
- `POST /pairs/{pairId}/debts/{debtId}/cancel` with reason payload.
- Offline/cash pay request uses `payment_channel = cash_offline` and explicit allocations.

## Analytics schema lock
Add/require these dimensions on payment and related events:
- `settlement_strategy`
- `payment_channel`
- `fx_provider`
- `fx_rate`
- `fx_locked`
- `debt_cancel_reason_present`
- `export_format`

## Acceptance scenarios (must pass)
- Onboarding success, OTP failure, retry.
- Invite accept in logged-out and logged-in sessions.
- Pair and group create/finalize/settle loops (full + partial).
- Bundle create/add/settle/close.
- Strategy switch (`simplified`, `pairwise`) preserves totals.
- Finalized records immutable; adjustment flow works.
- Debt cancellation permissions enforced.
- Apple Pay/redirect/direct/cash-offline success paths.
- Pending payment timeout and safe reconciliation.
- Activity export and reconciliation explainability.
- Accessibility checks: 44pt targets, Dynamic Type, VoiceOver labels, non-color cues.

## Flow lock changelog
| Date | Decision | Owners |
|---|---|---|
| 2026-03-04 | MVP flow/policy lock approved and moved to implementation baseline | Product, Design, iOS Engineering, Backend Engineering |
