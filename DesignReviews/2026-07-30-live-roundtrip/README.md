# Phase 0.2 — round-trip results

**No live HTTP call was made.** No bearer token was available at the time of writing, and
authenticating would have required driving the OTP flow with the user's phone number. Every answer
below is **static verification against `~/Desktop/wepay` `dev` @ `7d7e9f7`** — the authoritative
server contract — not an observed production response.

Findings resolved this way are marked accordingly in their commit bodies. Findings that a live call
would settle differently are flagged below.

| Question | Static answer | Evidence | Confidence |
|---|---|---|---|
| `GET /contacts` — is `is_verified` in the payload? | **No.** | `ListContactsController.php:19-24` maps exactly `id`, `first_name`, `last_name`, `phone`. `grep -rn is_verified app/ routes/ database/` → **zero hits**. | High. The field is absent from the entire backend, not merely from one mapper. |
| `GET /me/cash-payment-requests` — 404 or 200? | **404.** Route does not exist. | `routes/api.php` carries only `:334` confirm, `:336` cancel, `:338` dispute — all per-request. No listing route on any path. | High. |
| `POST /groups/{id}/debts` — accepts `creditor_id`? | **Yes**, and it is required. It is *not* a borrower id. | `CreateDebtAction.php:39`: `$recipientId = (int) $data['creditor_id'];` → stored as `recipient_id`. | High. |
| `GET /enums` — which feature flags are emitted? | Needs a live call to enumerate exhaustively. | Controller is `app/Http/Controllers/Api/Enums/GetEnumsController.php`. `NET-N4` claims the consolidation flag is absent from this payload. | **Low — unresolved.** |
| `OBLIGATIONS_PAIR_AUTO_NET_ENABLED` in production | Default **`true`**. | `config/obligations.php:9` — `env('OBLIGATIONS_PAIR_AUTO_NET_ENABLED', true)`. `.env.example:75` sets `true`. | Medium. The production `.env` was not read; only the default and the example. |
| `OBLIGATION_CONSOLIDATION_ENABLED` in production | Default **`false`**. | `config/obligations.php:20` — `filter_var(env(...), FILTER_VALIDATE_BOOL)` defaulting `false`. `.env.example:77` sets `false`. | Medium, same caveat. Consistent with the brief's hard rule 6: the client's hard-coded `false` is correct. |
| `POST /pay/preview` and `POST /pay` — field-by-field capture | **Not captured.** Requires a live call. | — | **Unresolved.** |

## What this changed

- **`CON-03` (P0)** — was *plausible*, now effectively **confirmed**. `is_verified` does not exist
  server-side, so the client's `?? false` disabled every Friends row and made creating a 1:1 money
  chat impossible app-wide. Fixed at `e6de123`.
- **`REL-01` (P1)** — was *confirmed*, and the direction of the fix is settled: the route is absent,
  so `.localOnly` is correct rather than its opposite. Fixed at `2efb68a`.

## Still unresolved without a live call

These stay **provisional**. A live round-trip is the only thing that settles them:

- `NET-N4` — whether `/enums` emits the consolidation capability.
- `PAY-5`, `PAY-3`, `NF-DS-04` — the exact `POST /pay` and `/pay/preview` response shapes
  (`fx_rate`, `pay_currency_code`, `total_allocated_pay_amount`, whether `source_title` is present
  on allocation rows).
- `REL-02` — whether the review account's `/me` carries `requires_identification`.
- The production values of both feature flags, as opposed to their config defaults.

## To complete this properly

With a bearer token in `$TOKEN`:

```bash
D=DesignReviews/2026-07-30-live-roundtrip
for p in contacts me/cash-payment-requests enums me me/balances; do
  curl -sS -w '\n<<HTTP %{http_code}>>\n' -H "Authorization: Bearer $TOKEN" \
    -H 'Accept: application/json' "https://qarz-qurs.uz/api/$p" \
    > "$D/$(echo $p | tr / -).json"
done
```

`POST /pay/preview` and `POST /pay` need a real obligation id and must be run against a
throwaway account — they move money.
