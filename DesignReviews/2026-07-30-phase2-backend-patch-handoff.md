# Phase 2 — backend patch handoff (`~/Desktop/wepay`)

Target: `wepay` branch `dev` at `7d7e9f7`. Every line reference below was read at that revision.

**Why this is a doc and not a set of commits.** This machine has no PHP, no `composer`, no
`vendor/`, no `.env` and no Docker. `php artisan test` cannot run, so nothing here could be
compiled, executed or tested. Per the brief's own instruction ("produce a precise patch-level
handoff doc per item instead, with file, line, and the exact change"), these are written to be
applied by someone who can run the suite. **None of them has been executed.**

Two of the nine Phase 2 items **do not reproduce**. They are documented as refutations with the
evidence, not as patches. Details in §A and §H.

---

## §A — `DIR-REV` [P0]: refuted as stated

**The brief's claim.** "`recipient_id` **is** the borrower. The group path honours that
(`CreateDebtAction.php:39`). The pair path inverts it."

**What the code says.** Both paths put the **creditor** in `recipient_id`, and that is the
documented contract:

| Path | Line | Value assigned to `recipient_id` |
|---|---|---|
| Group | `app/Domain/Debts/Actions/Groups/CreateDebtAction.php:39` | `$data['creditor_id']` |
| Pair | `app/Domain/Debts/Actions/Pairs/CreatePairDebtAction.php:90` | `$creditorId` |

`app/Domain/Obligations/Actions/CreateObligationFromDebtAction.php:59-61` states the model:

> `recipient_id` is the single counterparty of every participant: the user who receives money in
> the collect phase. COLLECT_ONLY stops there; REPAY_EXACT later reverses into recipient →
> participant.

`AllocateObligationPaymentCoreAction.php:457` agrees in its own comment — "Collection obligation
shape: participant (debtor) -> recipient (creditor)" — and `:490` — "Repay obligation: recipient
becomes debtor, participant becomes creditor."

`tests/Feature/Debts/PairDebtDirectionTest.php:81-84` is an **existing passing test** asserting
`recipient_id = $partner->id` for `direction=i_owe_them`, i.e. recipient = creditor.

**Conclusion.** The reverse leg is a deliberate two-phase design (collect, then return), not an
inverted slot, and the two paths agree. **Do not invert the pair role mapping.** Doing so would
flip the debtor/creditor roles of every existing COLLECT_ONLY debt — which is the overwhelming
majority — and break the green test above.

**What was actually wrong, and is now fixed.** `DIR-1`: the *client* defaulted both create-debt
drafts to `REPAY_EXACT`, and `mode` is required server-side with no default, so ordinary loans
persisted on a mode whose documented behaviour is to reverse. Fixed in `Qarz-Qurs` at `2b371ab`
(both drafts default `COLLECT_ONLY`; `debt_dir_repay_exact_stage_note` now renders on both
creation forms when `REPAY_EXACT` is chosen).

**Residual server-side work — this part is real.** `REV-N2`: the signed acceptance document never
discloses the reverse leg. See §I.

---

## §B — `BUNDLE-N1` + `BUNDLE-N3` [P0/P1]: confirmed

Three independent defects in one method, `app/Domain/ExpenseBundles/Actions/AddExpenseBundleItemsAction.php`.

**Verified facts:**
- `supersedePerExpenseObligations($group, $expenses)` is called at **`:126`**, inside the *attach*
  path — not at finalize.
- The delete at **`:238`** is `Obligation::query()->whereIn('id', $obligationIds)->delete();`.
  `app/Domain/Obligations/Models/Obligation.php` does **not** import or use `SoftDeletes`
  (imports at `:14-18` are `Collection`, `Model`, `BelongsTo`, `HasMany`, `Carbon`). The delete is
  permanent.
- The guard at **`:215-230`** queries `ObligationPaymentAllocation` only. A pending cash
  reservation is a `cash_payment_request_allocations` row, **not** an
  `obligation_payment_allocations` row, so it does not trip this guard.
- `database/migrations/2026_05_02_000003_create_cash_payment_requests_tables.php:47` declares
  `$table->foreignId('obligation_id')->constrained('obligations')->cascadeOnDelete();`. Deleting
  the obligation at `:238` therefore **silently deletes the pending cash reservation**.
- `routes/api.php:206-222` exposes create, list, show, finalize, obligations and items. There is
  **no detach, delete or un-finalize route**.

**Consequence.** Attaching an expense to a bundle destroys already-ACCEPTED obligations with no
recovery, and voids a pending cash handover — the cash is in the receiver's hand, can never be
recorded, and finalize re-bills the payer.

### B1 — extend the guard to pending cash reservations

In `supersedePerExpenseObligations`, immediately after the existing
`expense_bundle.expense_obligations_already_paid` block (after `:230`), insert:

```php
$reservedRequest = DB::table('cash_payment_request_allocations as a')
    ->join('cash_payment_requests as r', 'r.id', '=', 'a.cash_payment_request_id')
    ->whereIn('a.obligation_id', $obligationIds)
    ->whereIn('r.status', [
        CashPaymentRequestStatusEnum::PENDING->value,
        CashPaymentRequestStatusEnum::DISPUTED->value,
    ])
    ->select('a.obligation_id')
    ->first();

if ($reservedRequest !== null) {
    $reservedExpenseId = (int) $obligations
        ->first(static fn (Obligation $row): bool => (int) $row->id === (int) $reservedRequest->obligation_id)
        ?->source_id;

    throw new DomainException(
        message: 'Expense '.$reservedExpenseId.' has an unresolved cash payment request against its '
            .'obligations and cannot be moved into a bundle.',
        status: 409,
        codeKey: 'expense_bundle.expense_has_active_cash_reservation'
    );
}
```

Add `use App\Domain\Payments\Enums\CashPaymentRequestStatusEnum;` and
`use Illuminate\Support\Facades\DB;` if absent.

`DISPUTED` is included deliberately — see §F (`NET-8`), which is the same class of hole.

**Client-side counterpart:** map `expense_bundle.expense_has_active_cash_reservation` in
`Core/ErrorMessageResolver.swift`'s `localizationKey(forServerCode:)`. Without it the 409 falls
through to the generic sentence.

### B2 — supersede instead of hard-deleting

Preferred: add `SoftDeletes` to `Obligation` and a `superseded_at` / `superseded_by_bundle_id`
pair, so the acceptance snapshot survives and a detach can restore it. Replace `:238` with a
status transition to a new `ObligationStatusEnum::SUPERSEDED` case rather than a `delete()`.

Minimum viable alternative if the schema change is deferred: keep the hard delete but move the
call, per B3, so it happens only at the instant the net set replaces it.

### B3 — move the supersede out of attach

Delete the `$this->supersedePerExpenseObligations($group, $expenses);` call at `:126` and invoke it
inside `FinalizeExpenseBundleAction` in the same transaction that mints the net obligations. A
bundle draft that is never finalized must not erase anything.

### B4 — add a detach route

`routes/api.php`, beside `:221`:

```php
Route::delete('/expense-bundles/{bundle}/items/{expense}', RemoveExpenseBundleItemController::class)
    ->name('groups.expense-bundles.items.destroy');
```

Refuse with 409 once the bundle is finalized unless B2's snapshot exists.

### B5 — feature tests

1. Attach an expense whose obligation carries a `PENDING` cash request → assert 409
   `expense_bundle.expense_has_active_cash_reservation`, and assert the
   `cash_payment_request_allocations` row still exists.
2. Attach an expense with ACCEPTED obligations, never finalize → assert the obligations are still
   discoverable and balances unchanged.
3. Attach then detach → assert the original per-expense obligations are back with their original
   acceptance state.

---

## §C — `CRIT-01` [P0]: confirmed

**Verified facts:**
- The command exists: `routes/console.php:10`,
  `borrow-requests:expire-stale-cash-handovers {--hours=}`, delegating to
  `ExpireStaleCashHandoversAction`.
- It is **never scheduled**. `bootstrap/app.php` contains no `withSchedule`. `app/Console/Kernel.php`
  does not exist. A repo-wide grep for `->daily()`, `->hourly()` and `->everyMinute()` across
  `app/`, `bootstrap/` and `routes/` returns **nothing**. There is no scheduler registration
  anywhere in the codebase.
- `DISPUTED` is written at `ExpireStaleCashHandoversAction.php:77` and
  `DisputeBorrowRequestCashReceiptAction.php:76`, and appears as a **from**-state nowhere. It is
  absorbing.
- `BorrowRequestStatusEnum::FAILED_RETRYABLE` (=5) appears only at
  `StartPairBorrowRequestDisbursementAction.php:60`, inside the *allowed-from* list — it is never
  **written**. `BorrowRequestStatusEnum::CANCELLED` (=8) is never written either; the only
  `CANCELLED` write is `BorrowRequestDisbursementStatusEnum::CANCELLED` at
  `CancelPairBorrowRequestDisbursementAction.php:84`, a different enum.

### C1 — schedule the reaper

`bootstrap/app.php`, add to the application builder chain:

```php
->withSchedule(function (Schedule $schedule): void {
    $schedule->command('borrow-requests:expire-stale-cash-handovers')
        ->hourly()
        ->withoutOverlapping()
        ->onOneServer();
})
```

with `use Illuminate\Console\Scheduling\Schedule;`. Then ensure the deploy runs
`php artisan schedule:work` (or a `* * * * * php artisan schedule:run` crontab entry) — **the code
change alone does not make it run.**

### C2 — make `DISPUTED` recoverable

Add a resolution action with `DISPUTED` as a valid from-state, transitioning to `FUNDED` (receiver
confirms after all) or `APPROVED_AWAITING_DISBURSEMENT` (lender retries). Without it the reaper
turns a stuck handover into a permanently stuck one.

### C3 — remove the two dead enum values from the client

`FAILED_RETRYABLE` and `CANCELLED` are never written, but the client renders strings for both.
Client-side task; tracked in Phase 3.

### C4 — stop displaying an unenforced deadline

The client shows a 24h deadline from its own config
(`borrow_requests.cash_handover_timeout_hours`) while nothing enforces it. Until C1 ships the
client must not state a deadline. Client-side task.

### C5 — feature test

Create → approve → mark cash handed over → travel 25h → run the command → assert `DISPUTED`, then
assert the C2 resolution path returns the request to a live state.

---

## §D — `NEW-PAY-A` / `NET-N5` [P1/P2]: confirmed

**Verified facts:**
- `expires_at` on `cash_payment_requests` is declared in the model only:
  `CashPaymentRequest.php:38` (property doc), `:66` (fillable), `:84` (datetime cast). It is read
  back at `CashPaymentRequestFormatter.php:40`.
- It is **never written**. Every `expires_at` write in `app/` targets `phone_otp_challenges`
  (`RequestPhoneOtpAction.php:36`, `VerifyPhoneOtpAction.php:71`).
- `CashPaymentRequestStatusEnum::EXPIRED` (=5) is **never assigned**. Its only non-enum reference
  is a label mapping at `ExecutePayCoreAction.php:418`.

**Consequence.** Because netting and pay both reserve on `PENDING`, one abandoned request reserves
its obligation forever and every further `POST /pay` for it returns `payment.no_open_obligations`.

### D1 — write `expires_at` at creation

In `ExecutePayCoreAction`, at the cash-request creation site (`:297-309`), add to the attribute
array:

```php
'expires_at' => now()->addMinutes((int) config('payments.cash_requests.expires_minutes', 1440)),
```

Add `payments.cash_requests.expires_minutes => env('PAYMENTS_CASH_REQUEST_EXPIRES_MINUTES', 1440)`
to `config/payments.php`.

### D2 — sweep to `EXPIRED`

New command `payments:expire-stale-cash-requests`, registered in `routes/console.php`, delegating
to a new `ExpireStaleCashPaymentRequestsAction` that, per request, inside a transaction with
`lockForUpdate()`: re-checks `status === PENDING` and `expires_at < now()`, sets `EXPIRED`, and
deletes the `cash_payment_request_allocations` rows so the reservation is released. Schedule it in
the same `withSchedule` block as C1.

### D3 — distinct 409 code meanwhile

Until D1/D2 ship, give the "reserved by a pending cash request" refusal its own code —
`payment.amount_reserved_by_pending_cash` instead of the generic
`payment.no_open_obligations` — so the client can say something true. Requires a client mapping in
`ErrorMessageResolver`.

### D4 — feature test

Create a cash request → assert `expires_at` is populated → travel past it → run the sweep → assert
`EXPIRED`, allocations gone, and a fresh `POST /pay` for the same obligation now succeeds.

---

## §E — `F-API-03` / `PAY-1` [P1/P2]: confirmed

**Verified fact.** `GET /me/cash-payment-requests` does not exist. `routes/api.php` carries only
`:334` confirm, `:336` cancel, `:338` dispute — all per-request. It is the only one of the client's
75 paths with no server implementation.

**Consequence.** A **group-scope** receiver has no way at all to confirm cash. A pair-scope
receiver works only by accident, because the pair-history payload happens to carry the row.

### E1 — the route

`routes/api.php`, inside the `auth:sanctum` group:

```php
Route::get('/me/cash-payment-requests', ListCurrentUserCashPaymentRequestsController::class)
    ->name('me.cash-payment-requests.index');
```

### E2 — the controller

`app/Http/Controllers/Api/Users/ListCurrentUserCashPaymentRequestsController.php`. Select
`cash_payment_requests` where `payer_id = $userId OR receiver_id = $userId`, default to the
unresolved statuses (`PENDING`, `DISPUTED`) with an optional `status` filter, order
`created_at DESC`, paginate on `per_page` (the client requests **100** —
`ActivityViewModel.swift:350`), and format each row through the existing
`CashPaymentRequestFormatter` so the shape matches what `POST /pay` already echoes.

The response must carry a `pagination` object with `current_page`, `per_page`, `last_page`,
`total`, `from`, `to`, `has_more_pages` — the client's `FlexibleListPayload` reads exactly those
and its paging loop depends on `has_more_pages`.

### E3 — client counterpart

Once shipped, flip `Features/Activity/ActivityViewSupport.swift:355` back from `.localOnly` to
`.serverListed` and update `CashPaymentRecoveryTests.swift` accordingly. Currently `.localOnly`
(landed at `2efb68a`).

### E4 — feature test

As a group-scope receiver with one `PENDING` request, assert the row is listed and confirmable;
assert a third party sees neither.

---

## §F — `NET-4` [P1] and `NET-8` [P2]: confirmed

**Verified facts:**
- `is_netting` **exists**: added by `database/migrations/2026_07_27_200000_add_is_netting_to_obligation_payments_table.php:30`
  (`boolean`, default `false`), written at `AllocateObligationPaymentCoreAction.php:191`, and
  correctly filtered at `AllocateObligationPaymentCoreAction.php:543`.
- `app/Domain/Users/Actions/ListCurrentUserBalanceItemsAction.php:51-53` builds
  `$paidSubquery` from `obligation_payment_allocations` with **no join to `obligation_payments`**
  and therefore **no `is_netting` predicate**.

**Consequence.** A partly-netted obligation reports the offset amount as "paid" — money that never
moved. The client, which has no set-off concept, renders it as "Paid" on a debt nobody paid.

### F1 — add the predicate

Replace `:51-53` with:

```php
$paidSubquery = DB::table('obligation_payment_allocations as opa')
    ->join('obligation_payments as op', 'op.id', '=', 'opa.payment_id')
    ->selectRaw('opa.obligation_id, COALESCE(SUM(opa.amount), 0) as paid_minor')
    ->selectRaw('COALESCE(SUM(CASE WHEN op.is_netting THEN opa.amount ELSE 0 END), 0) as netted_minor')
    ->where('op.is_netting', false)
    ->groupBy('opa.obligation_id');
```

Note the join column is `payment_id` — that is the name used at
`AllocateObligationPaymentCoreAction.php:540`.

### F2 — expose the flag

Add `netted_minor` (or a `has_netting` boolean) to each balance row so the client can name an
offset as an offset rather than as a payment. Client-side rendering is a Phase 3 task and depends
on this field existing.

### F3 — `NET-8`: treat `DISPUTED` as blocking

`NetPairSameCurrencyObligationsAction.php:222` reserves against `PENDING` only, so a disputed cash
payment stops reserving its obligation — making a disputed claim eligible for auto-netting and for
bundling (which deletes it, per §B). Include `DISPUTED` in the reservation query. B1 above already
includes `DISPUTED` on the bundle side.

### F4 — do NOT "fix" the reverse-claim exclusion

The money-minting variant of this charge is **refuted**: the real backend already excludes netted
amounts from the reverse claim at `AllocateObligationPaymentCoreAction.php:513-527` (the
`nettedAmountFor` helper at `:536-544` is what feeds it). Leave that alone.

### F5 — feature test

Two opposing same-currency obligations, partly netted → assert the balance row reports
`paid_minor` excluding the netted amount and `netted_minor` carrying it.

---

## §G — `NEW-MON-B` [P1]: confirmed, and broader than the brief states

**Verified fact.** `app/Domain/Shared/Support/Money.php:132-135`:

```php
if ($currency instanceof CurrencyCodeEnum) {
    self::assertUnitIsRepresentable($fraction, $currency);
}
```

The representability assertion is reachable **only** when a currency is passed.

**Call-site audit** (`grep -rn "toMinor(" app/`, excluding the definition and `toMinorSigned`):

| Passes currency — assertion runs | |
|---|---|
| `app/Http/Requests/Api/Debts/CreateDebtRequest.php` | `:106`, `:116` |
| `app/Domain/Shared/Support/Money.php:85` | `normalizeDecimal` forwards its `$currency` |

| **Omits currency — assertion skipped** | |
|---|---|
| `app/Http/Controllers/Api/Payments/PreviewPayController.php` | `:66` |
| `app/Http/Controllers/Api/Payments/ExecutePayController.php` | `:59` |
| `app/Http/Controllers/Api/Pairs/Payments/PreviewPairPayController.php` | `:43` |
| `app/Http/Controllers/Api/Pairs/Payments/ExecutePairPayController.php` | `:50` |
| `app/Http/Controllers/Api/Groups/Payments/PreviewGroupPayController.php` | `:43` |
| `app/Http/Controllers/Api/Groups/Payments/ExecuteGroupPayController.php` | `:50` |
| `app/Http/Controllers/Api/Pairs/Expenses/CreatePairExpenseController.php` | `:68`, `:77` |
| `app/Http/Controllers/Api/Groups/Expenses/CreateExpenseController.php` | `:110`, `:132` |
| `app/Domain/Debts/Actions/Pairs/CreatePairDebtAction.php` | `:68` |
| `app/Domain/BorrowRequests/Actions/CreateBorrowRequestObligationAction.php` | `:37` |
| `app/Domain/BorrowRequests/Actions/Pairs/CreatePairBorrowRequestAction.php` | `:42` |
| `app/Domain/Obligations/Actions/BuildObligationAcceptanceDocumentAction.php` | `:92` |

**Correction to the brief.** It states "debts and borrow requests pass it". Only the *group* debt
path does, via `CreateDebtRequest`. The **pair debt action** (`:68`) and **both borrow-request
sites** omit it. The pair debt *controller* is nevertheless protected, because
`CreatePairDebtController.php:78` calls `Money::normalizeDecimal($validated['amount'], $currencyCode)`,
which forwards the currency through `Money.php:85` — so the pair debt rail validates at the
controller, not the action. The borrow-request sites have no such upstream guard.

**Consequence.** UZS tiyin is accepted on expenses, payments and borrow requests, and rejected on
group debts, for the identical amount.

### G1 — thread the currency into every site above

The resolved currency is already in scope at each one — the brief names
`CreatePairExpenseController.php:83`, `CreateExpenseController.php:102-105` and
`PreparePayAmountAction.php:52-55` for the pay rail. Pass it as the second argument.

For the pay rail prefer re-validating inside `PreparePayAmountAction` rather than in four separate
controllers, so preview and execute cannot diverge.

### G2 — feature test

Per rail (group expense, pair expense, group pay, pair pay, borrow request): post
`amount = "1.50"` with `currency_code = UZS` → assert 422 `amount.sub_unit_not_allowed` (the code
the client already maps at `ErrorMessageResolver.swift:476`). Same amount with `USD` → 201/200.

---

## §H — `CRIT-03` [P1]: refuted

**The brief's claim.** "Account deletion blocks on open obligations but not on a `PENDING` cash
request where the deleting user is the **receiver**, so a borrower can delete their way out of
confirming cash they have already received."

**What the code says.** `app/Domain/Users/Actions/FinancialExitGuardAction.php:157-171`:

```php
private function hasPendingCashPayments(int $userId, ?ScopeTypeEnum $scopeType, ?int $scopeId): bool
{
    return DB::table('cash_payment_requests')
        ->where('status', CashPaymentRequestStatusEnum::PENDING->value)
        ->where(static function (Builder $query) use ($userId): void {
            $query->where('payer_id', $userId)
                ->orWhere('receiver_id', $userId);      // <-- receiver IS covered
        })
        ...
        ->exists();
}
```

Reached from `assertUserCanDeleteAccount` (`:39`) → `hasPendingFinancialApprovals` (`:49`) →
`hasPendingCashPayments` (`:81`), and `DeleteAccountAction.php:31` calls
`assertUserCanDeleteAccount` as the first statement inside its transaction.

**Conclusion.** Both roles already block deletion. No patch required.

**One genuine gap remains, narrower than the finding.** The guard covers `PENDING` only, so a
`DISPUTED` cash request does not block deletion. Add `CashPaymentRequestStatusEnum::DISPUTED` to
the `whereIn` at `:163` — the same one-line class of fix as §F3. Feature test: as receiver of a
`DISPUTED` request, `DELETE /me` → assert 409.

---

## §I — `CRIT-02` [P1] and `REV-N2` [P1]: confirmed

### I1 — `CRIT-02`: assert the push driver at boot

**Verified fact.** `config/push.php:14` — `'driver' => env('PUSH_DRIVER', 'null')`. The default is
the string `'null'`, and the cash-confirmation flow depends entirely on that push.

In a service provider's `boot()`, guard production only:

```php
if ($this->app->environment('production') && config('push.driver') === 'null') {
    throw new RuntimeException(
        'PUSH_DRIVER is unset. Cash-confirmation notifications would be silently dropped.'
    );
}
```

Do not throw in `testing` or `local` — `phpunit.xml` sets `BROADCAST_CONNECTION=null` deliberately.

Pair this with §E: the list route gives the flow a pull fallback that does not depend on delivery,
which is the durable fix. The boot assertion only makes the misconfiguration loud.

### I2 — `REV-N2`: disclose the reverse leg in the acceptance document

**This is the real, un-refuted half of `DIR-REV`.**
`app/Domain/Obligations/Actions/BuildObligationAcceptanceDocumentAction.php:144` builds the signed
acceptance payload and never states, in any language, that `mode = REPAY_EXACT` means the same
amount comes back the other way. The client decodes `document.debt.mode` and never renders it.

Add a mode-conditional sentence to the acceptance payload for `mode = 2`, and surface
`document.debt.mode` on the client's acceptance card. The client already ships the sentence in all
three languages as `debt_dir_repay_exact_stage_note` (`en:1367`, `ru:1153`, `uz:1369`) — as of
`2b371ab` it renders on both creation forms; the acceptance card is the remaining surface.

Note `:92` in this same file is also on the §G omit-list.

---

## Summary

| Item | Severity | Status |
|---|---|---|
| `DIR-REV` | P0 | **Refuted as stated** (§A). Harmful half was `DIR-1`, fixed client-side at `2b371ab`. Residual = `REV-N2` (§I2). |
| `BUNDLE-N1` | P0 | Confirmed — patch §B1 (+§B2-B4) |
| `CRIT-01` | P0 | Confirmed — patch §C1-C4 |
| `BUNDLE-N3` | P1 | Confirmed — patch §B3 |
| `NEW-PAY-A` | P1 | Confirmed — patch §D1-D3 |
| `F-API-03`/`PAY-1` | P1/P2 | Confirmed — patch §E1-E2 |
| `NET-4` | P1 | Confirmed — patch §F1-F2 |
| `NEW-MON-B` | P1 | Confirmed, **broader than stated** — patch §G1 |
| `CRIT-02` | P1 | Confirmed — patch §I1 |
| `CRIT-03` | P1 | **Refuted** (§H). Narrower residual: add `DISPUTED` to the guard. |
| `NET-8` | P2 | Confirmed — patch §F3 |
| `NET-N5` | P2 | Same defect as `NEW-PAY-A` — patch §D1-D2 |
| `REV-N2` | P1 | Confirmed — patch §I2 |

**Not applied, not tested.** Every patch above needs `php artisan test` green plus the named
feature test before it can be called done.
