# ⚠️ Suspected money-direction mismatch — 1:1 pair debt (2026-07-25)

**Status:** documented for team adjudication. **No code changed.** This is a financial-correctness
concern spanning iOS copy and a two-phase backend model; it needs a definitive call on the intended
direction before anyone edits either side.

## The mismatch

Creating a debt inside a 1:1 pair chat, the **iOS UI promises one direction and the backend records the opposite.**

### iOS says: the creator OWES the partner
`Features/Pairs/CreatePairDebtView.swift` states the direction in words before submit
(`Label("pair_debt_direction".localized, …)`), and the string is:

```
"pair_debt_direction" = "You will owe your partner this amount.";   // Resources/en.lproj/Localizable.strings:1056
"debt_direction_borrow" = "You will owe %@";                        // :1035
"debt_direction_lend"   = "%@ will owe you";                        // :1036
```
`CreatePairDebtView` also documents the partner as *"the lender who must accept this debt"* (line 5–6),
i.e. **creator = borrower/debtor, partner = lender/creditor.**

### Backend records: the creator is OWED
`app/Http/Controllers/Api/Pairs/Debts/CreatePairDebtController.php`:
```php
$creditorId = $actorId;                     // creator
$debtorId   = $pair->otherUserId($actorId); // partner
```
`app/Domain/Debts/Actions/Pairs/CreatePairDebtAction.php` then does `borrowerId: $creditorId`
(so `Debt.borrower_id = actorId`) with the partner as the `DebtParticipant`.

The default pair mode is `REPAY_EXACT`. `app/Domain/Obligations/Actions/CreateObligationFromDebtAction.php`:
```php
// Doc comment:
//  - REPAY_EXACT: participant owes borrower (collect phase)
//  - Repay obligations (borrower owes participants) MUST be created in a separate action later.
$creditorId = match ($debt->mode) {
    DebtModeEnum::REPAY_EXACT => (int) $debt->borrower_id, // = the CREATOR
    …
};
// each participant (the partner) becomes the debtor
```

So the **first obligation materialized is `partner owes creator`** (creditor = creator), with the
"creator owes partner" repay leg deferred to a later, separate action.

### Net effect
A user who reads *"You will owe your partner 100 000"* and taps create ends up with a ledger whose
first obligation reads **"partner owes you 100 000"** — reversed from what they were told.

## Why it isn't a one-line fix
The direction is genuinely ambiguous about which side is the source of truth:
- If the **backend** is intended (creator is owed) → the **iOS copy is wrong**
  (`pair_debt_direction` / `debt_direction_borrow` / `debt_direction_lend` and the "lender/borrower"
  framing should be flipped). iOS-only change, no money logic.
- If the **iOS intent** is correct (creator owes) → the **controller assignment or the default mode
  is the bug** (backend change).

This also intersects a previously-noted problem area: the `REPAY_EXACT` **repay leg not being created**
on consolidation (money-loss risk). The two-phase REPAY_EXACT model should be validated end-to-end
(collect leg + repay leg + what the balance list actually renders) before deciding.

## Recommendation
1. Product/backend owner confirms the intended direction for a pair debt created from the "You will owe
   your partner" screen.
2. Trace `REPAY_EXACT` end-to-end (collect obligation, deferred repay leg, consolidation) to confirm the
   net user-facing balance matches intent.
3. Apply the fix on the **one** side that is wrong (iOS copy, or backend assignment/mode) — not both.

_Found during the 2026-07-25 Apple-native UI/UX adaptation pass while verifying Tier-C correctness before
any behavior change._
