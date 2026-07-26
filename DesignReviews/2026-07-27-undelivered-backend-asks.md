# Undelivered backend asks — rescued from `Qarz-Qurs/backend/` before deletion

**Why this file exists.** `Qarz-Qurs/backend/` is a hand-authored contract spec, not a copy of any real
backend state: its content is wepay `f58e907` (2026-05-04) plus 109 files edited and never upstreamed.
It is slated for deletion (it is the documented root cause of B5, B15, M1, M3 and M32 in
`2026-07-27-backend-ios-contract-sync-audit.md` — every one written by someone reading it in good faith).

Of the five mobile-only controllers it invents, **three shipped** — `RequestPhoneOtpController`,
`VerifyPhoneOtpController`, `GetPairHistoryController`. **Two never did.** Their designs below are the
only information in those 560 files that exists nowhere else. Everything else in the folder is either
stale or already live in `~/Desktop/wepay@dev`.

Both are real product gaps today, not nice-to-haves. Hand these to the backend team as-specified.

---

## 1. `GET /me/cash-payment-requests` — unblocks audit finding **B4** (high)

**Why it matters.** `PaymentMethodEnum` has exactly one case, `CASH`, so **100% of group pays** create a
cash payment request. The live backend registers only `confirm` / `cancel` / `dispute` on
`/cash-payment-requests/{id}` (`wepay routes/api.php:334-339`) — there is **no read route at all**, and
`GetPairHistoryAction` is `->where('scope_type', PAIR)`, so group-scope cash requests are unreachable by
any endpoint. The receiver is never told the request id (the `cash_payment.requested` broadcast passes
`entityId: null`), so they can neither confirm nor dispute; the payer's in-memory copy dies on relaunch,
so they cannot cancel. The row stays PENDING forever while `PreviewPayCoreAction` keeps subtracting it —
the user is told "no open obligations" about a debt the app still shows them as owing.

**Spec as designed** (`app/Http/Controllers/Api/Payments/CashPaymentRequests/ListCashPaymentRequestsController.php`):

```php
final class ListCashPaymentRequestsController extends Controller
{
    public function __invoke(Request $request, ListUserCashPaymentRequestsAction $action): JsonResponse
    {
        $validated = $request->validate([
            'per_page' => ['sometimes', 'integer', 'min:1', 'max:100'],
        ]);

        $requests = $action->execute(
            userId: (int) $request->user()->getKey(),
            perPage: (int) ($validated['per_page'] ?? 20),
        );

        return response()->json(PaginatorResponse::format($requests));
    }
}
```

Route: `Route::get('/me/cash-payment-requests', ListCashPaymentRequestsController::class)->name('auth.me.cash-payment-requests');`

**Amend the original design before building** — the audit found the spec alone is not sufficient:

- Scope it to payer **OR** receiver. The original `ListUserCashPaymentRequestsAction` takes a single
  `userId`; the receiver is the party who must confirm, so both sides must see the row.
- Set `expires_at` in `ExecutePayCoreAction::createCashRequests` — it is never set today, so
  `CashPaymentRequestStatusEnum::EXPIRED` is unreachable.
- Add a sweep command **and register it via `withSchedule`** — `bootstrap/app.php` currently has no
  schedule block at all, so a command alone would never run.
- Filter expired rows out of the pending-cash subquery in `PreviewPayCoreAction` (belt and braces).
- Put real request ids in the `cash_payment.requested` broadcast payload.

**Client follow-up once live:** flip `ActivityCashRequestInboxAvailability.current` from `.localOnly` to
`.serverListed` and re-add an `APIEndpoints.Path` case (deliberately removed — see the comment at
`Core/APIEndpoints.swift:132`, which already says to do exactly this).

---

## 2. `GET /activity/export.csv` — currently worked around on device

**Why it matters.** Lower priority than B4: the client now builds the CSV locally, so there is no user-
facing breakage. But the on-device export is limited to what the device has paged in, and it stamps
`Date()` for every row because `/me/balances` items carry no `created_at` (audit M6) — so the exported
timestamps are fabricated. A server-side export is the only way to get a complete, truthful file.

**Spec as designed** (`app/Http/Controllers/Api/Activity/ExportActivityCsvController.php`):

```php
$rules = [
    'context_type' => ['nullable', 'required_with:context_id', 'string', Rule::in(['pair', 'group', 'bundle'])],
    'context_id'   => ['nullable', 'required_with:context_type', 'integer', 'min:1'],
    'date_from'    => ['nullable', 'date_format:Y-m-d'],
    'date_to'      => ['nullable', 'date_format:Y-m-d'],
];
if ($request->filled('date_from')) {
    $rules['date_to'][] = 'after_or_equal:date_from';
}

$validated = $request->validate($rules);
$this->action->ensureContextIsAccessible($userId, $validated);

return response()->streamDownload(
    fn () => $this->action->execute($userId, $validated),
    'qarz-qurs-activity-'.now()->format('Ymd-His').'.csv',
    [
        'Content-Type'           => 'text/csv; charset=UTF-8',
        'Cache-Control'          => 'private, no-store',
        'X-Content-Type-Options' => 'nosniff',
    ],
);
```

Route: `Route::get('/activity/export.csv', ExportActivityCsvController::class)->name('activity.export.csv');`
Supporting domain: `app/Domain/ActivityExports/` (present only in the snapshot).

Note the design already includes `ensureContextIsAccessible` — an explicit authorization check on the
requested context. Keep it; it is the only thing standing between this route and an IDOR on other
people's ledgers.

**Client follow-up once live:** the on-device CSV builder should stay as the offline path. Whichever
wins, keep the existing BOM header and formula-cell neutralisation — `AuditFixesTests` covers both
(`testExportCSVCarriesBOMHeaderAndWireFormatAmounts`, `testExportCSVQuotesSeparatorsAndNeutralisesFormulaCells`).

---

## Also worth knowing before the folder goes

The snapshot additionally invents things the live backend does **not** have, which is precisely why it
must not be treated as a wishlist to implement wholesale:

- `contact_invites` table + `AcceptInviteAction` writing reciprocal `ContactLink`s (audit B15 — iOS was
  built against this and reports a false "Invite accepted successfully").
- `cash_payment_requests.reviewed_tender` columns (`tender_amount`, `tender_currency_code`,
  `reviewed_fx_rate`) — audit M32; iOS decoded them for months against a table that has no such columns.
- A `SyncContactsController` with `'phones' => [..., 'max:500']` — audit M1; the live validator has no cap,
  and `ContactPhoneNormalization.maximumSyncPhoneCount = 500` exists solely because of this file.

Decide each on its merits. Do not port them because they are written down.
