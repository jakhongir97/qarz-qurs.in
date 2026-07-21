# Currency And Scope Netting

## Currency model
- Debt/Expense/Obligation has source currency (`currency_code`)
- Ledger amounts are stored in minor units
- API responses are decimal formatted
- Display totals can be converted to default currency (`CURRENCY_DEFAULT_CODE`)
- FX source: CBU rates + fallback config

## Payment currency behavior
- User may pay in a currency different from obligation currency
- Preview computes conversion and allocation
- Execute writes allocations in obligation/source currency

## Mixed currency rules
- No cross-currency arithmetic inside obligations
- No implicit merge of USD and UZS into one source amount
- Conversion is explicit through preview/execute flow

## Auto-netting (implemented)
- Pair scope: enabled by default (`OBLIGATIONS_PAIR_AUTO_NET_ENABLED=true`)
- Group scope: optional (`OBLIGATIONS_GROUP_AUTO_NET_ENABLED=true` to enable)
- Same currency only
- Reciprocal directions only (`A->B` with `B->A`)

Example (USD):
- A owes B `400`
- B owes A `500`
- Result after netting:
  - A owes B `0`
  - B owes A `100`

Cross-currency example:
- A owes B `300 USD`
- B owes A `500 UZS`
- No netting (different currencies)

## Why this design
- Keeps ledger auditable and explicit
- Prevents hidden FX mistakes
- Lets UI show both exact-by-currency and converted totals
