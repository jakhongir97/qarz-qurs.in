# QA End-To-End Checklist

## Baseline
- `./vendor/bin/sail artisan migrate:fresh --seed`
- `./vendor/bin/sail artisan test`
- Import and run `postman/Qarz-Qurs_All_Flows.postman_collection.json`

## Auth / identity cases
- Create MyID auth session
- Complete MyID auth successfully and receive token
- Re-auth an already linked MyID user without creating a duplicate user
- Link a seeded phone user to MyID on first verification
- Fail MyID auth and verify no token is issued

## Debt cases
- Pair + Group
- `COLLECT_ONLY` and `REPAY_EXACT`
- `EQUAL` and `CUSTOM`
- Optional `period` accepted on create, returned when provided, and `null` when omitted
- Optional `due_date` accepted on create and reflected in overdue metadata when provided
- Pair legalization required mode rejects `legalization_requested=false`
- Pair legalization optional mode stores `false` when omitted and `true` when requested
- Create -> Finalize -> Pay -> Settle transitions

## Expense cases
- Pair + Group
- `EQUAL` and `CUSTOM`
- Optional `period` accepted on create, returned when provided, and `null` when omitted
- Optional `due_date` accepted on create and reflected in overdue metadata when provided
- Pair legalization required mode rejects `legalization_requested=false`
- Pair legalization optional mode stores `false` when omitted and `true` when requested
- Create -> Finalize -> Pay -> Settle

## Bundle cases
- Group only
- Multiple expenses in one bundle
- Mixed currencies
- Finalize bundle -> pay obligations -> settle

## Payments cases
- Preview all/target
- Execute all/target
- Cash payment request confirmation, cancellation, and dispute

## Pair netting cases
- Same-currency opposite obligations net automatically
- Cross-currency opposite obligations do not net

## Group netting cases (when enabled)
- Set `OBLIGATIONS_GROUP_AUTO_NET_ENABLED=true`
- Same-currency opposite obligations between two members net automatically
- Cross-currency opposite obligations do not net

## Balance API checks
- `/api/me`
- `/api/me/balances?type=pay|receive`
- Verify `/api/me` includes `identification.status`, `identification.provider`, `identification.pinfl`, `identification.requires_identification`
- Verify `/api/me` has `balance.selected_currency_code`
- Verify `/api/me` has `balance.totals_by_view_currency.UZS` and `.USD`
- Verify `/api/me` has `balance.balances_by_currency` with `UZS` and `USD`
- Verify `/api/me/balances` has type-scoped `data.totals.totals_by_view_currency` and `data.totals.balances_by_currency`
- Verify `/api/me/balances` has global `data.totals.global_totals_by_view_currency` and `data.totals.global_balances_by_currency`
- Verify negative `balance` appears when current user owes
- Verify positive `balance` appears when current user should receive
- Pair due/snapshot after each major action

## List pagination checks
- `/api/groups?per_page=...`
- `/api/pairs?per_page=...`
- Verify response has `data` + `pagination`
- Verify response does not include `links` or page URL fields

## Pass criteria
- Status transitions are correct
- No overpayment allowed
- Money formats returned as decimal strings
- No blocking failures when optional integrations are disabled
