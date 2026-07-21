# Product And Domain Model

## Goal
Qarz-Qurs helps members track and settle money obligations in:
- Pair scope (1:1)
- Group scope (many members)

## Core entities
- `Debt`
  - Starts `DRAFT`
  - Finalize -> `ACTIVE`
  - Payments happen while `ACTIVE`
  - Auto `SETTLED` based on mode logic
  - Optional `period` metadata can describe the debt period/term
  - Optional `due_date` drives overdue buckets and legal evidence readiness when provided
- `Expense`
  - Starts `DRAFT`
  - Finalize -> `ACTIVE`
  - Auto `SETTLED` when all related obligations are settled
  - Optional `period` metadata can describe the expense period/term
  - Optional `due_date` drives overdue buckets and legal evidence readiness when provided
- `ExpenseBundle` (group only)
  - Collects multiple expenses
  - Finalization creates final obligations
  - Auto `SETTLED` when all bundle obligations are settled
- `Obligation`
  - Canonical ledger line (`debtor -> creditor`, currency, amount)
  - Status: `OPEN` / `SETTLED`
- `ObligationPayment` + `ObligationPaymentAllocation`
  - Actual payment records and distribution to obligations

## Debt rules
- `mode = COLLECT_ONLY`
  - Members pay borrower/creator direction only
  - Settled when collection side fully paid
- `mode = REPAY_EXACT`
  - Collection phase first
  - Reverse obligations created (borrower repays each member)
  - Settled only after both phases complete
- `split_type`
  - `EQUAL`: equal shares
  - `CUSTOM`: explicit participant shares
- `period`
  - Optional nullable string (`max:255`)
  - Accepted when creating group or pair debts
  - Returned on debt create/list/show/finalize responses
- `due_date`
  - Optional nullable date (`YYYY-MM-DD`)
  - Accepted when creating group or pair debts
  - Returned with overdue metadata
- `legalization_requested`
  - Group debts always store `true`
  - Pair debts are optional by default; the dashboard flag `obligations.legalization.pair_required` or `OBLIGATIONS_PAIR_LEGALIZATION_REQUIRED=true` makes this required

## Expense rules
- `period`
  - Optional nullable string (`max:255`)
  - Accepted when creating group or pair expenses
  - Returned on expense create/list/show/finalize/close responses
- `due_date`
  - Optional nullable date (`YYYY-MM-DD`)
  - Accepted when creating group or pair expenses
  - Returned with overdue metadata
- `legalization_requested`
  - Group expenses always store `true`
  - Pair expenses are optional by default; the dashboard flag `obligations.legalization.pair_required` or `OBLIGATIONS_PAIR_LEGALIZATION_REQUIRED=true` makes this required

## Scope behavior
- Pair
  - Opposite obligations in same currency are auto-netted
- Group
  - Optional reciprocal same-currency auto-netting (feature-flagged)
  - Netting applies only to opposite directions between the same 2 users

## Balance concepts
- `pay`: user currently owes
- `receive`: user currently should receive
- Stored in `user_balance_totals` (not in `users`), grouped by currency and type
- Display totals in default currency are converted views
