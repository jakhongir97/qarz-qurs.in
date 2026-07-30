# Qarz-Qurs — full Sharia debt and loan audit

_29 July 2026 · repository HEAD `4b4934e` · source and product audit, not a fatwa_

> **Verdict: HOLD any “Sharia-compliant,” “halal debt app,” or “Islamic loan app” claim.**
>
> Qarz-Qurs can become a valuable, permissible private ledger for transparent interest-free obligations. The current product has several strong foundations and no interest or late-fee engine was found. However, the current snapshot can invert who owes whom, create a reverse debt after repayment, extinguish or replace accepted debts automatically, create subunit UZS claims the client cannot display or settle consistently, and hide material cross-currency cash terms from the receiver. Those are truth, consent, and property-rights failures. They must be fixed before release to Muslim users as a Sharia-oriented product.

This review uses the Qur’an, authenticated Sunnah, established fiqh principles, International Islamic Fiqh Academy (IIFA) resolutions, and AAOIFI standards as a conservative institutional benchmark. It is a Sunni cross-madhhab product analysis. It does **not** replace an independent fatwa, Sharia board review, or Uzbek legal advice. Because Uzbekistan is predominantly Hanafi in inherited legal culture, the final board should include a qualified Hanafi jurist as well as an Islamic-finance specialist.

## 1. Executive result

| Area | Current assessment | Why |
|---|---|---|
| Interest and late monetary penalties | **Good foundation** | No interest, APR, compounding, late-fee, or penalty calculator was found in the audited source. |
| Protection against riba | **Not sufficient** | The data model does not identify whether an obligation is qard, sale debt, expense, gift, or something else, and it has no principal-only invariant or prohibited-term guard. |
| Truth of debtor and creditor | **Release blocker** | iOS sends `direction`; the backend ignores it and always makes the creator creditor. |
| Generic debt lifecycle | **Release blocker** | Default `REPAY_EXACT` first creates one obligation and, after it is paid, creates the exact reverse obligation. That is a funding workflow disguised as an ordinary debt record. |
| Expense bundles | **Release blocker** | A group member can delete accepted source obligations and generate a new net debtor-creditor schedule without every affected person accepting that final schedule. |
| Consent and evidence | **Promising but unsafe** | Explicit accept/reject and immutable hashes are strong, but the app displays localized prose while accepting the hash of different English prose. |
| Qard disbursement | **Promising but blocked by netting** | The dedicated borrow-request flow creates principal-only debt only after receipt, but immediately subjects it to automatic set-off. |
| Currency precision | **Release blocker** | Backend equal splitting can produce subunit UZS obligations while iOS treats UZS as whole-unit-only and cannot faithfully show or settle them. This is a client/server/cash-settlement mismatch, not proof that subunit UZS accounting is legally invalid. |
| Payments and currencies | **Release blocker** | The repository’s iOS and backend payment contracts disagree; cross-currency tender amount, tender currency, and rate are not shown by iOS to the receiver. |
| Hardship and humane collection | **Missing critical control** | Dates generate “overdue,” formal-notice, and evidence-package states, but no first-class hardship, respite, pause, reduction, or waiver flow was found. |
| Privacy and honor | **Mixed** | No public blacklist or score was found, but lock-screen text reveals debt activity and all active group members can inspect group debt details. |
| Death and estates | **Missing** | No deceased-account, estate representative, or estate settlement flow was found. |
| Disputes and durable evidence | **Incomplete** | A disputed cash handover safely avoids creating debt, but has no resolution lifecycle; accepted snapshots are not later retrievable, and iOS exports only open balances while labelling them activity. |
| Operative terms | **Incomplete** | General privacy/service terms do not define the Sharia-sensitive financial rules, and server-side enforcement on financial routes was not found. |
| Sharia governance | **Missing** | No board, published methodology, change-control process, or certification boundary is present. |

The honest product description today is:

> **A private money-obligation ledger with some strong evidence controls, not yet a Sharia-reviewed debt product.**

The strongest defensible future wording before certification is:

> **Designed to support transparent, interest-free debt records using Qur’anic and Prophetic ethical principles. Qarz-Qurs is not a fatwa, court, credit bureau, or Sharia certification.**

## 2. Evidence discipline

This audit separates four levels of authority:

1. **Explicit Qur’an and sound Sunnah.** These are the highest-confidence rules used here.
2. **Established juristic principles or broad agreement.** Examples include the prohibition of a stipulated lender benefit in qard.
3. **Collective contemporary standards.** IIFA and AAOIFI are important expert references, but their detailed implementation rules are not automatically consensus, and AAOIFI primarily addresses financial institutions.
4. **Conservative product judgment.** When a feature could create an invalid debt or there is meaningful scholarly disagreement, this audit recommends omission or a qualified-board gate.

AAOIFI currently lists Sharia Standard 19 on Qard as **under review** and a separate standard on debt as **in development**. The existing standard remains useful as an institutional benchmark, but the app must not present it as a new final universal debt code. See [AAOIFI’s current standards-progress page](https://aaoifi.com/standards-under-review-4/?lang=en).

The repository also contains a material “split-brain” warning: iOS comments say the included `backend/` is not the live contract, while the included backend now requires and returns fields that iOS deliberately omits. This audit therefore covers the repository snapshot. If production differs, the production API, database schema, deployed feature flags, terms, notification templates, and actual binary require a separate audit.

## 3. The categories Qarz-Qurs must not mix

“Debt” (`dayn`) is a broad result. The contract that created it determines its rules.

| Category | Meaning | Core product rule |
|---|---|---|
| **Qard** | A fungible cash or commodity loan | Return the equivalent principal only; no stipulated lender benefit. |
| **Deferred sale price** | A fixed debt caused by a real sale | A higher deferred price can be permissible if one final price and payment mode are fixed at contract formation; it is not interest added later. |
| **Expense reimbursement** | A person paid an authorized shared expense | Recover only the agreed actual share; no markup for having advanced the money. |
| **Rent, wage, or service due** | Consideration owed for a lawful lease or service | Record the actual agreed consideration and its cause. |
| **Settlement or judgment debt** | An amount fixed by mutual settlement or lawful decision | Preserve the original dispute and the basis of the replacement obligation. |
| **Gift / sadaqah / contribution** | Voluntary transfer with no right of return | Must never appear as “you owe” or in a debt balance. |
| **Amanah** | Property held in trust | It is not automatically a debt; liability depends on loss, misconduct, or breach. |
| **ʿAriyah** | A borrowed non-fungible item | The same item is ordinarily returned; this is not a cash qard. |
| **Rahn** | Collateral securing a lawful debt | It remains the owner’s property; no free creditor use, automatic forfeiture, or retention of sale surplus. |
| **Kafalah** | Guarantee | Requires a distinct accepted guarantee; adding a contact cannot make them liable. |
| **Hawalah** | Transfer of a claim or liability | Requires exact roles and required consents; it is not a discounted debt sale. |

This distinction is the most important architectural change. A generic `Debt` with a free-text title cannot safely decide what amount is lawful, which evidence is needed, whether an asset was sold, whether money moved, or whether any “extra” is prohibited.

## 4. Core Qur’anic rules and product consequences

| Source | Rule | Consequence for Qarz-Qurs |
|---|---|---|
| [Qur’an 2:275](https://quran.com/2/275) | Trade is permitted and riba is forbidden. | Do not confuse lawful sale profit with a lender’s return on qard. Capture the transaction cause. |
| [Qur’an 2:278–279](https://quran.com/2/278) | Outstanding riba must be abandoned; the creditor retains principal, neither wronging nor being wronged. | Qard requires a principal-only invariant. No interest, time increase, extension increase, mandatory benefit, or inflation uplift. |
| [Qur’an 2:280](https://quran.com/2/280) | A debtor in genuine difficulty receives respite until ease; voluntary remission is better. | “Overdue” cannot equal “wrongdoer.” Build hardship, pause, interest-free reschedule, partial plan, reduction, and waiver. |
| [Qur’an 2:282](https://quran.com/2/282) | Fixed-term debts should be recorded justly, without omission; the person bearing the right should dictate, with representation where needed, and witnesses are called. | A creditor-created entry begins as a claim. The debtor must see and accept exact parties, cause, amount, currency, and term. Support representatives and optional witnesses; do not silently alter the record. |
| [Qur’an 2:283](https://quran.com/2/283) | Trust must be honored; testimony must not be concealed; collateral is recognized. | Preserve evidence and counterparty rights. If collateral is ever added, do not implement automatic seizure. |
| [Qur’an 4:29](https://quran.com/4/29) | Wealth must not be consumed unjustly; lawful exchange rests on mutual consent. | Do not treat unilateral allegations, hidden currency terms, or algorithmic set-off as accepted property transfers. |
| [Qur’an 4:135](https://quran.com/4/135) | Stand firmly for justice and truthful testimony, even against oneself or close relations. | Direction and party identity are sacred ledger facts. A wrong debtor/creditor mapping is a release blocker. |
| [Qur’an 4:11–12](https://quran.com/4/11) | Estate distribution follows bequests and debts. | Preserve claims after death, but do not make heirs personally liable. Add a verified estate-representative workflow. |
| [Qur’an 49:6](https://quran.com/49/6) | Verify reports before harming others. | A claim must not damage balance, reputation, or escalation status before acceptance or adjudication. |
| [Qur’an 49:12](https://quran.com/49/12) | Avoid suspicion, spying, and backbiting. | No debtor shaming, contact blasting, inferred-solvency surveillance, or unnecessary group/admin disclosure. |

Qur’an 2:282 is especially relevant to software: the app is effectively the “scribe.” A scribe must record justly. That makes correctness, comprehensible consent, immutable history, and correction procedures religiously material—not merely technical quality.

## 5. Sound hadith evidence and what it means for the app

The descriptions below are paraphrases, not invented quotations.

| Evidence | Authentication note | Product implication |
|---|---|---|
| [Sahih Muslim 1598](https://sunnah.com/muslim:1598) | Sahih Muslim | The warning includes the receiver, payer, recorder, and witnesses of riba. Qarz-Qurs must not knowingly author, calculate, normalize, or enforce riba. |
| [Sahih al-Bukhari 2387](https://sunnah.com/bukhari:2387) | Sahih al-Bukhari | Intending honest repayment matters greatly. Encourage truthful promises, but never claim an algorithm knows a person’s inner intent. |
| [Sahih al-Bukhari 2400](https://sunnah.com/bukhari:2400) | Sahih al-Bukhari | Delay by a **capable/wealthy** debtor is injustice. A passed date alone does not establish capacity or sin. |
| [Sahih Muslim 1563a](https://sunnah.com/muslim:1563a) | Sahih Muslim | Respite or remission for the insolvent has immense merit. A Muslim-oriented app needs a dignified hardship path. |
| [Jamiʿ at-Tirmidhi 1306](https://sunnah.com/tirmidhi:1306) | Graded Sahih on the cited page | Giving respite or alleviating an indigent debtor is rewarded. Rescheduling must never increase principal. |
| [Sahih al-Bukhari 2391](https://sunnah.com/bukhari:2391) | Sahih al-Bukhari | Leniency and reducing the poor debtor’s burden are praised. Support explicit waiver, recorded separately from payment. |
| [Sahih Muslim 1600a](https://sunnah.com/muslim:1600a) | Sahih Muslim | The Prophet voluntarily repaid with something better. An unconditioned, unpromised extra at settlement can be permissible; the app must not suggest, score, expect, or contract for it. |
| [Sahih Muslim 1711a](https://sunnah.com/muslim:1711a) | Sahih Muslim | Mere claims are not enough to award people’s property. Distinguish claimed, accepted, disputed, evidenced, settled, and adjudicated. |
| [Sahih al-Bukhari 2508](https://sunnah.com/bukhari:2508) | Sahih al-Bukhari | The Prophet’s armor was pledged as collateral. Collateral is permissible in principle, but ownership and surplus remain protected. |
| [Sahih Muslim 1587c](https://sunnah.com/muslim:1587c) | Sahih Muslim | Currency exchange has immediacy and possession rules. A generic “confirm payment” click is not enough if actual tender currency and rate are hidden. |
| [Sahih al-Bukhari 2306](https://sunnah.com/bukhari:2306) | Sahih al-Bukhari | The holder of a right may demand it, and honorable repayment is commended. Private respectful reminders are legitimate; harassment is not. |
| [Sahih al-Bukhari 2397](https://sunnah.com/bukhari:2397) | Sahih al-Bukhari | Debt can pressure a person toward lying and broken promises. The product should reduce ambiguity and temptation, not use fear as collection marketing. |
| [Jamiʿ at-Tirmidhi 1078](https://sunnah.com/tirmidhi:1078) | Graded Hasan on the cited page | Debt after death is spiritually serious. Preserve estate evidence without terrorizing families. |
| [Sahih Muslim 1886a](https://sunnah.com/muslim:1886a) | Sahih Muslim | Even martyrdom does not erase debt. The app should support responsible estate settlement. |
| [Sahih al-Bukhari 2295](https://sunnah.com/bukhari:2295) | Sahih al-Bukhari | An express undertaking of another’s debt is recognized. A guarantor must deliberately accept a separate liability. |
| [Sunan Abi Dawud 3504](https://sunnah.com/abudawud:3504) | Commonly graded Hasan Sahih on the cited collection | A loan combined with a sale condition is prohibited. Do not make a lender benefit depend on buying, subscribing, referring, or providing another favor to that lender. |

### Popular sayings that must be handled honestly

- “Every loan that brings a benefit is riba” is a strong juristic rule **when the benefit is stipulated, expected, or customary for the lender**, but the commonly quoted Prophetic chain is described as extremely weak in [Bulugh al-Maram 7:99](https://sunnah.com/bulugh/7/99). Do not publish it as a sound hadith.
- The direct report about refusing a borrower’s gift or ride unless there was a prior custom is graded weak at [Ibn Majah 2432](https://sunnah.com/ibnmajah:2432). The product rule remains conservative because the principal-only Qur’anic rule and fiqh standards are strong; the weak narration should not be overstated.
- “No harm and no reciprocal harm” is a foundational accepted fiqh maxim, but the individual route at [Ibn Majah 2340](https://sunnah.com/ibnmajah:2340) is graded weak on that page. Cite its juristic status accurately rather than upgrading a specific chain.
- Do not use unverified sayings such as “debt is worry at night and humiliation by day” as Prophetic marketing copy.

## 6. Clean Sharia rules for a debt app

### 6.1 A qard is principal-only

For a cash qard:

```text
remaining lawful principal
= amount actually received
− confirmed repayments allocated to principal
− creditor’s confirmed waiver
```

Time must never appear on the positive side of that equation.

Reject:

- interest, APR, yield, daily accrual, or compounding;
- a fixed or percentage lender return;
- more debt for an extension or rescheduling;
- a mandatory tip, gift, favor, labor, discount, referral, reciprocal loan, or subscription benefiting the lender;
- inflation, CPI, gold, USD, commodity, or interest-index uplift on an existing nominal debt;
- “administration” charges that are really lender profit;
- a custom that makes extra repayment expected.

IIFA [Resolution 133](https://iifa-aifi.org/en/54162.html) treats an increment for delayed debt as riba and rejects compensation even for a solvent debtor’s delay. IIFA [Resolution 13](https://iifa-aifi.org/en/32245.html) limits a qard service charge to actual service expense. AAOIFI Standard 19 likewise treats a stipulated lender benefit as riba and permits an unconditioned extra only at settlement.

### 6.2 A genuine deferred sale is not a disguised qard

A real item may be sold at a fixed deferred price higher than its cash price when the parties select one price and one payment mode at formation. That does not permit:

- lending cash and calling the extra “sale profit”;
- presenting cash and deferred prices without selecting one;
- adding a time-based amount after the sale debt exists;
- increasing installments because they are late.

Qarz-Qurs should not calculate murabaha or certify a sale structure in its first Sharia-safe release. It may record a pre-existing fixed sale-price debt only after capturing the asset, sale date, selected final price, payment plan, seller, buyer, and both parties’ acceptance.

### 6.3 Claims, acceptance, correction, and evidence

- A unilateral entry is `CLAIMED`, never “confirmed debt.”
- The alleged debtor must see exact creditor, debtor, cause, original principal or price, currency, date, due arrangement, evidence, and every condition.
- Acceptance must bind the exact bytes or semantically canonical document that the person actually read in their locale.
- Rejection creates no debt.
- Partial acceptance creates only the accepted amount and preserves the disputed remainder as a claim.
- Any material amendment creates a new version and requires renewed acceptance.
- Corrections use reversal plus a new proposal. Do not silently edit or destroy history.
- App evidence is evidence, not a court judgment and not proof that the underlying contract was halal.

IIFA [Resolution 52](https://iifa-aifi.org/en/32402.html) recognizes electronic offer and acceptance while preserving rules about forgery, error, evidence, and special contracts such as currency exchange.

Witnesses are strongly relevant to documentation, but this audit does not declare them a universal validity condition for every modern debt. Support optional witnesses and authorized representatives; let the board and local law determine when they are required.

### 6.4 Due dates, capable delay, and genuine hardship

- An agreed due date and respectful private reminder are permissible.
- “Overdue” is a date fact, not a moral verdict.
- Do not infer solvency from device type, location, contacts, purchases, social media, or account activity.
- A hardship request must privately pause shame-like escalation while the parties review it.
- Permissible responses include extension with no increase, pause, smaller installments, partial waiver, or full waiver.
- Waiver is encouraged but should not be coerced.
- A deliberately delaying capable debtor may be pursued through proportionate lawful channels, but the app must not impose a monetary increase.
- Actual external legal/recovery expenses are a narrow expert-governed matter; do not add a default “collection fee.”

AAOIFI permits an institutional charity undertaking in some delinquency structures, but that is disputed contemporary ijtihad, not a safe P2P default. Qarz-Qurs should omit charity penalties. A “penalty to charity” button would still need hardship exclusions, segregation, audit, and board governance.

### 6.5 Partial payment, waiver, and settlement

- Partial payment reduces only the designated principal slice.
- The debtor should designate which debt is being paid; the creditor confirms receipt and allocation.
- A creditor may waive (`ibra’`) part or all of the balance. Record `WAIVED`, not `PAID`.
- A disputed settlement must preserve the original claim and record both parties’ accepted compromise.
- IIFA permits an unpromised bilateral early-payment reduction in defined circumstances, but this is historically disputed. The product-safe version is a manual creditor-initiated waiver, never “pay early and save 10%.”

### 6.6 Currency

- Preserve original principal and original currency immutably.
- Dashboard conversion may be shown only as an estimate, never as the legal amount owed.
- Do not lock a future conversion rate into the debt.
- Default repayment is in the original currency.
- If another currency is used, both parties must freshly agree at settlement to the exact original-currency slice discharged, actual tender amount, tender currency, contemporaneous rate, time, and immediate handover/possession.
- The exchanged slice must be fully settled; the remaining debt, if any, stays in its original currency.
- Cross-currency partial settlement, cash handover, crypto, gold, currency collapse, and hyperinflation require board review before enablement.

IIFA [Resolution 75](https://iifa-aifi.org/en/32475.html) permits other-currency settlement by agreement on the settlement day—not in advance—at that day’s rate, with no remainder in the exchanged portion. IIFA [Resolution 115](https://iifa-aifi.org/en/32605.html) rejects contractual indexation of existing debt.

### 6.7 Set-off and consolidation

Dashboard arithmetic is not legal settlement.

- Preserve each underlying debt.
- Same-currency set-off should be a proposal with both parties’ explicit acceptance.
- Confirm amount, maturity, security, disputes, third-party rights, and which source balances will close.
- Do not auto-create “payments” merely because opposite balances exist.
- Do not net a newly disbursed qard silently against an older reverse claim.
- Different-currency consolidation into a new delayed debt is not the same as spot currency settlement and carries debt-for-debt/riba risk. Disable it.

Same-currency consolidation can be considered only when both parties accept, total principal does not increase, sources remain immutable, no secured or disputed right is harmed, and the Sharia board approves the exact flow.

### 6.8 Guarantees, collateral, transfers, and debt sale

Do not implement these halfway.

- **Guarantee:** separate invitation, exact debt, cap, duration, claim order, recourse, warnings, and express guarantor acceptance. No fee for the guarantee itself beyond actual administrative expense under conservative standards.
- **Collateral:** exact asset, owner, custody, valuation, lien rank, release, enforcement, sale process, and return of surplus. No creditor’s free use and no automatic ownership.
- **Hawalah:** exact roles, face-value amount and currency, required consents, release effect, and immutable trail.
- **Debt sale:** do not build factoring, discounted cash-out, receivable trading, or debt-for-debt swaps. This area is technically complex and materially disputed.

### 6.9 Privacy, dignity, and data

- Debt information is private by default.
- Do not create public rankings, “trust scores,” badges, blacklists, or social proof based on allegations or repayment.
- Do not notify relatives, employers, contacts, or a whole group to pressure payment.
- Lock-screen notifications should be generic by default.
- Group debt details should be visible only to parties, explicitly accepted witnesses/representatives, or members who knowingly agreed to group-wide visibility.
- Admin access needs least privilege, purpose, just-in-time approval where practical, access logs, redaction, and periodic audit.
- No sale or advertising use of debt/contact data.
- Account deletion may anonymize unnecessary identity while preserving the minimum jointly authenticated evidence needed to protect the counterparty.

### 6.10 Death and estates

- Death does not make an heir personally liable.
- A verified representative acts for the estate, not as a replacement personal debtor.
- Freeze new unilateral edits after a verified death notice.
- Preserve contract versions, balances, payments, waivers, collateral, disputes, and export.
- Permit estate payment, creditor waiver, and lawful dispute.
- Do not use spiritual warnings to pressure grieving relatives.
- Uzbek succession, privacy, and probate law must govern access and enforcement.

## 7. Repository findings

Severity meanings:

- **BLOCKER:** can create, reverse, discharge, or confirm the wrong financial right.
- **HIGH:** prevents a responsible Sharia-oriented release or creates serious harm risk.
- **MEDIUM:** important control or clarity gap that must be governed before claiming completeness.

### SQ-01 — BLOCKER: “I owe them” is stored as “they owe me”

The pair form visibly asks for direction and sends it:

- `Features/Pairs/CreatePairDebtView.swift:31-65,109-126,315-328`
- `Features/Debts/CreateDebtSupport.swift:225-286`

The backend controller does not validate or read `direction`. It always assigns the actor as creditor and the other user as debtor:

- `backend/app/Http/Controllers/Api/Pairs/Debts/CreatePairDebtController.php:42-75`
- `backend/app/Domain/Debts/Actions/Pairs/CreatePairDebtAction.php:93-113`

Consequences:

- A user choosing “I owe them” can create the opposite claim.
- In `COLLECT_ONLY`, the pair flow supplies the selected counterparty as `borrower_id`, while obligation creation ignores that role and assigns the creator as creditor; some “I owe them” combinations can therefore become a self-party validation failure rather than a valid opposite-direction record.
- The wrong person is asked to accept.
- Balances, reminders, evidence, exports, and later payments inherit the false direction.
- The UI test confirms the client sends the field, but no corresponding backend direction behavior exists in the audited controller.

This violates the product meaning of just recording and directly conflicts with the truth-and-no-omission purpose of Qur’an 2:282. Disable pair debt creation until the full create/list/show/accept/pay/export direction contract is end-to-end tested.

### SQ-02 — BLOCKER: default `REPAY_EXACT` creates a reverse debt after repayment

The pair draft defaults to `repayExact`:

- `Features/Debts/CreateDebtSupport.swift:225-235`

For `REPAY_EXACT`, the backend first creates a “collection” obligation in which the participant owes the recorded borrower:

- `backend/app/Domain/Obligations/Actions/CreateObligationFromDebtAction.php:30-37,60-63`

After that first obligation is marked paid, it creates the exact reverse obligation:

- `backend/app/Domain/Obligations/Actions/CreateRepayObligationsFromDebtAction.php:20-36,74-85,127-145`

Current behavior:

```mermaid
flowchart LR
    A["User creates ordinary-looking debt"] --> B["Participant accepts"]
    B --> C["Participant is booked as owing borrower"]
    C --> D["Participant payment settles first leg"]
    D --> E["App creates equal reverse debt"]
    E --> F["Original borrower now owes participant"]
```

That can model a funding handover only if the first leg is explicitly a promise to advance cash and actual receipt is proven. It is not a correct default for “they already owe me.” In an ordinary debt record, repayment should close the right, not recreate it in reverse.

The user-facing modes are also semantically unsafe:

- `Resources/en.lproj/Localizable.strings:1151-1155`
- `backend/docs/startup-project-kit/01_PRODUCT_AND_DOMAIN.md:32-39`

Replace the generic mode selector with separate flows:

1. **Record an existing obligation:** one direction; payment closes it.
2. **Request an interest-free qard:** lender disburses, borrower confirms receipt, then borrower owes principal.
3. **Request a gift/contribution:** never enters debt balances.
4. **Record an expense reimbursement:** actual paid expense and accepted shares.

### SQ-03 — BLOCKER: automatic set-off records payments without mutual settlement consent

Pair same-currency auto-netting is enabled by default:

- `backend/app/Domain/Obligations/Actions/ApplyScopeAutoNettingAction.php:40-61`

The action totals opposite obligations and calls the normal payment allocator on both sides:

- `backend/app/Domain/Obligations/Actions/NetPairSameCurrencyObligationsAction.php:21-28,78-133,146-193`

The dedicated borrow flow calls it immediately after creating the principal obligation:

- `backend/app/Domain/BorrowRequests/Actions/CreateBorrowRequestObligationAction.php:24-54`

Thus, after real cash is handed over and the borrower confirms receipt, an older reverse balance can silently erase some or all of the new qard and be recorded as if payments occurred. The users did not accept a set-off document, and different causes, due dates, disputes, security, or estate rights are ignored.

Turn pair and group auto-netting off. Replace it with a same-currency set-off proposal that:

- preserves sources;
- shows both directions and remaining amounts;
- checks disputes, maturity, collateral, and third-party rights;
- requires both parties’ acceptance;
- records `SET_OFF`, not fictional cash payment.

### SQ-04 — BLOCKER: expense bundles replace accepted rights without acceptance of the final schedule

Any active group member can create a bundle:

- `backend/app/Domain/ExpenseBundles/Actions/CreateExpenseBundleAction.php:24-61`

Adding finalized expenses to it deletes their individual obligations when no payment allocation exists:

- `backend/app/Domain/ExpenseBundles/Actions/AddExpenseBundleItemsAction.php:153-206`

Finalization waits for decisions on the original expenses, then nets all accepted shares and creates a new set of debtor-creditor relationships:

- `backend/app/Domain/ExpenseBundles/Actions/FinalizeExpenseBundleAction.php:175-253,293-342`

No affected party accepts a hashed final bundle schedule. A person may have accepted “I owe the original payer for Expense A,” but the netting algorithm can replace that right with “I owe another member under Bundle B.” That is multilateral set-off/novation—and potentially hawalah—without fresh consent to the final parties, amounts, sources, and extinguished rights.

Disable bundle finalization. A safe replacement must:

- show every source obligation and every proposed replacement;
- preserve source evidence;
- identify every person whose debtor or creditor changes;
- require every affected party to accept the same hashed final schedule;
- make rejection leave original obligations untouched;
- exclude disputed, secured, estate, hardship, or already paid obligations;
- use only same-currency amounts unless a separately approved spot-settlement flow occurs.

### SQ-05 — BLOCKER: the iOS and backend payment contracts disagree; FX terms are hidden from the receiver

The repository backend requires `review_token` on execute:

- `backend/app/Http/Controllers/Api/Payments/ExecutePayController.php:39-54`

The iOS execute model deliberately does not encode it:

- `Models/PayRequests.swift:140-163`

The backend also stores and returns:

- `tender_amount`
- `tender_currency_code`
- `reviewed_fx_rate`

Evidence:

- `backend/database/migrations/2026_07_21_000012_add_reviewed_tender_to_cash_payment_requests.php:9-15`
- `backend/app/Domain/Payments/Actions/Core/ExecutePayCoreAction.php:170-224`
- `backend/app/Domain/Payments/Support/CashPaymentRequestFormatter.php:21-47`

The iOS model explicitly omits those fields and says they do not exist:

- `Models/PayExecutionModels.swift:366-439`
- `Features/Payments/PayFlowComponentSupport.swift:132-149`

The receiver is therefore shown only the source obligation amount/currency, not the actual cash tender and rate they are being asked to confirm. Against the included backend, execute also lacks a required token and cannot satisfy validation.

The FX provider can silently mix configured fallback rates with live/cached rates or use the fallback alone when CBU data is unavailable:

- `backend/config/currency.php:18-39`
- `backend/app/Domain/Shared/Support/CbuFxRateProvider.php:63-99,169-194`

That fallback may be useful for estimates, but it must never become an undisclosed contractual settlement rate.

This is both a technical integration blocker and a Sharia consent blocker for currency settlement. Until repaired:

- disable cross-currency payment;
- sync one generated, versioned API contract;
- bind execute to the reviewed quote;
- show both parties exact original amount discharged, actual tender amount/currency, rate source, quote time, and expiry;
- require receiver confirmation of the actual handover terms;
- keep any remainder in original currency.

### SQ-06 — HIGH: the accepted hash is not the prose the user reads

The server creates and hashes English acceptance prose:

- `backend/app/Domain/Obligations/Actions/BuildObligationAcceptanceDocumentAction.php:126-195`

The app intentionally substitutes localized acceptance, checkbox, and legal-note text while returning the unchanged server hash:

- `Models/Obligation.swift:755-792`
- `Features/Debts/DebtDetailSections.swift:172-236`

The backend’s immutable snapshot and metadata controls are strong:

- `backend/app/Domain/Obligations/Actions/RecordObligationAcceptanceSnapshotAction.php:16-65`
- `backend/app/Domain/Debts/Actions/Core/DecideDebtParticipantAction.php:98-122,141-157`

But a person can read one sentence and cryptographically accept another. Translation drift could change repayment meaning, evidence claims, or party roles without changing what the user sees.

The server should generate a versioned document in the chosen locale, or the client should render a canonical structured document whose exact semantic fields are hashed. Store locale, translation version, rendered payload, and downloadable copy. Any semantic change requires new acceptance.

### SQ-07 — HIGH: backend/client currency precision can hide part of a UZS claim

The audited backend `Money` helper universally treats one major unit as 100 stored minor units:

- `backend/app/Domain/Shared/Support/Money.php:9-57`

Equal expense splitting divides raw stored minor units and assigns a remainder one raw unit at a time:

- `backend/app/Domain/Expenses/Actions/Core/FinalizeExpenseCoreAction.php:90-130`

iOS treats UZS, ISK, JPY, KRW, and VND as zero-decimal for entry/display and uses a storage step of 100:

- `Core/CurrencySelectionSupport.swift:12-33`
- `Core/Extensions.swift:215-230`

The comments in `CurrencySelectionSupport.swift` claim matching server methods such as `Money::minorStep()` and `assertUnitIsRepresentable()`, but those methods do not exist in the audited backend helper. Therefore, an amount such as 1,000 UZS split three ways can become stored claims of 333.33, 333.33, and 333.34 UZS while the client displays whole sums and may not let a user enter the exact stored amount.

This audit originally described UZS as inherently zero-decimal. That was too broad. The current [ISO 4217 currency list maintained by SIX](https://www.six-group.com/dam/download/financial-information/data-center/iso-currrency/lists/list-one.xml) gives UZS two minor units. Uzbekistan’s Central Bank explains that low-value cash denominations were withdrawn and retail **cash** totals are rounded, while non-cash payment documents and operations are not subject to that rounding ([CBU explanation](https://cbu.uz/ru/press_center/expert-explanation/134536/?mobile=Y)). Cash denomination, accounting precision, and app display precision are different questions.

The proven defect is therefore consistency and informed settlement—not a conclusion that every fractional UZS ledger amount is unlawful. Define reviewed per-currency accounting, display, electronic-settlement, and cash-settlement precision. Show the exact stored claim, disclose any cash rounding and remainder treatment before confirmation, and test every supported currency. The amount owed and the amount a user can actually settle through the offered flow must never be silently different.

### SQ-08 — HIGH: no contract cause or principal-only guard

The debt schema stores borrower, mode, currency, title, note, dates, and split, but no contract cause, principal actually advanced, sale asset/price, fee breakdown, or Sharia classification:

- `backend/database/migrations/2026_01_24_071445_create_debts_table.php:14-54`
- `backend/database/migrations/2026_01_24_071524_create_debt_participants_table.php:14-27`

The borrow-request schema stores amount and currency but no due arrangement, qard declaration, terms version, or interest-prohibition invariant:

- `backend/database/migrations/2026_04_21_100000_create_borrow_requests_tables.php:11-61`
- `backend/app/Http/Controllers/Api/Pairs/BorrowRequests/CreatePairBorrowRequestController.php:30-44`

No interest engine was found, which is good. But a user can place “principal plus 10%” in the title/note or enter an already-increased total, and Qarz-Qurs will treat that total as an ordinary enforceable obligation.

Required:

- mandatory `obligation_kind`;
- for qard, separate `principal_received` from any non-debt metadata;
- backend invariant forbidding positive time-based mutation;
- prohibited-term review for free text;
- no interest, penalty, extension, or indexation fields;
- a separate expert-reviewed “legacy conventional debt remediation” path if the app must help users document principal while exiting an interest-bearing contract.

### SQ-09 — HIGH: cross-currency consolidation converts old debts into a new delayed debt

The consolidation preview converts each source using an FX rate and replaces the originals with one obligation in a chosen currency:

- `backend/app/Domain/ObligationConsolidations/Actions/BuildPairObligationConsolidationPreviewAction.php:76-124,146-175`
- `backend/app/Domain/ObligationConsolidations/Actions/DecidePairObligationConsolidationProposalAction.php:184-210`

The flow has meaningful strengths: debtor proposes, creditor accepts, source values and hashes are preserved, and it is feature-flagged off by default. However, converting monetary debts into a new future monetary debt is not spot settlement. It risks prohibited debt-for-debt exchange and future currency obligations even when both parties click accept.

Keep the flag off. If consolidation ships, restrict it to same-currency, no-increase replacement after board review. Do not offer cross-currency consolidation.

### SQ-10 — HIGH: no hardship, respite, or waiver state

The due-date helper automatically produces:

- “overdue” buckets;
- `formal_notice_available` after 31 days;
- `evidence_package_recommended` after 90 days.

Evidence:

- `backend/app/Domain/Obligations/Support/OverdueBucket.php:21-75`

No first-class hardship, insolvency, respite request, pause, creditor waiver, interest-free reschedule, or payment-plan workflow was found in the debt/obligation domain.

This does not make a due date haram. It makes the current escalation model incomplete and dangerous for a Muslim-oriented product: Qur’an 2:280 is not an optional “nice to have.” Formal escalation must distinguish a disputed claim, a debtor in hardship, and a capable person deliberately delaying.

### SQ-11 — HIGH: group visibility and lock-screen text reveal sensitive debt activity

Any active group member can list group debt titles, notes, dates, and status, and can open a debt to see participants, planned amounts, acceptance statuses, and obligations:

- `backend/app/Domain/Debts/Actions/Groups/ListGroupDebtsAction.php:24-65`
- `backend/app/Domain/Debts/Actions/Groups/ShowDebtAction.php:31-119`

Scope broadcasts go to all active group members:

- `backend/app/Domain/Shared/Actions/ResolveScopeRecipientUserIdsAction.php:17-29`
- `backend/app/Domain/Shared/Actions/BroadcastScopeUpdateAction.php:24-111`

Push bodies name the actor and disclose “created a debt” or “requested money”:

- `backend/app/Domain/Notifications/Actions/BuildScopePushMessageAction.php:26-57`

The pair-level “mute” setting is local `UserDefaults` only and explicitly sends nothing to the backend, so it does not suppress those server pushes:

- `Features/Pairs/PairsViewModel.swift:4-43`

Group-wide transparency can be valid when everyone knowingly participates in a shared fund or expense. It should not be the default for a private loan between selected members. Use participant-only details, an explicit “visible to whole group” choice with explanation, generic lock-screen previews by default, and a real server-enforced notification mute.

### SQ-12 — MEDIUM/HIGH: admin overdue access contains full identity and debt context

The admin overdue endpoint is permission-gated, which is positive:

- `backend/routes/admin.php:39-53`

It returns debtor and creditor names, phones, source title, amounts, and due status:

- `backend/app/Http/Controllers/Admin/Api/ListOverdueObligationsController.php:37-87,121-177`

For a neutral ledger, routine staff access to every overdue relationship needs a defined support purpose, field minimization, redaction, access logging, retention, and audit. “Admin can view” is not sufficient amanah governance.

### SQ-13 — HIGH: no death or estate workflow

The account-deletion guard protects open obligations and anonymizes rather than destroying ledger identity:

- `backend/app/Domain/Users/Actions/FinancialExitGuardAction.php:97-121,163-176`
- `backend/app/Domain/Users/Actions/DeleteAccountAction.php:27-56`

That is a strong protection of counterparties. But deletion is not death. No verified deceased status, representative authority, estate export, freeze, or heir-liability boundary was found.

Add estate handling before claiming a complete Islamic debt lifecycle.

### SQ-14 — HIGH: a creator can appoint another payer and auto-accept for them

The expense UI lets the creator nominate which participant fronted the money:

- `Features/Expenses/CreateExpenseSections.swift:152-163`

The backend then marks both the creator and the nominated payer as accepted without the nominated payer acting:

- `backend/app/Domain/Expenses/Actions/Core/CreateExpenseCoreAction.php:187-196`

That can make another person the creditor, assert that they paid, and use their supposed receivable in later bundle/netting behavior without their testimony. A creator may propose the payer, but the nominated person must confirm “I paid this amount for this expense” before any right is created in their name.

### SQ-15 — MEDIUM: expenses have participant acceptance but no receipt/evidence object

Expense participants must accept their share before an obligation is created, and the amount arithmetic is explicit:

- `backend/app/Domain/Expenses/Actions/Core/CreateExpenseCoreAction.php:42-203`

The expense and participant schemas contain no receipt, invoice, attachment, or proof reference:

- `backend/database/migrations/2026_01_18_103548_create_expenses_table.php:14-55`
- `backend/database/migrations/2026_01_18_103610_create_expense_participants_table.php:14-27`

Acceptance prevents a unilateral claim from becoming a confirmed debt, which is good. Add optional receipt/evidence and a declaration that the payer actually paid an authorized lawful expense. Distinguish gift intent and unauthorized spend.

### SQ-16 — MEDIUM: “legal evidence mode” can be mistaken for Sharia or legal validation

The acceptance document says Qarz-Qurs may produce an evidence package and correctly says it does not automatically file in court:

- `backend/app/Domain/Obligations/Actions/BuildObligationAcceptanceDocumentAction.php:145-178`

No participant-facing evidence-package generation, download, or formal-notice action was found; only overdue recommendation flags and the general activity CSV exist. Do not promise a package before its exact contents, access rules, retention, redaction, and legal limitations are implemented and reviewed.

Evidence mode proves only what the software recorded and what a user accepted. It does not prove:

- money actually moved;
- the underlying cause was lawful;
- the amount excludes riba;
- a court will admit or enforce it;
- a scholar approved it.

Rename and explain this boundary clearly. Avoid `legalization` language that sounds like automatic legal or religious validity.

### SQ-17 — HIGH: a disputed cash handover has no resolution lifecycle

The dedicated borrow-request flow correctly allows only the borrower to dispute receipt and, importantly, does not create the qard obligation after that dispute:

- `backend/app/Domain/BorrowRequests/Actions/Pairs/DisputeBorrowRequestCashReceiptAction.php:29-105`

A confirmation timeout also marks both the disbursement and request as `DISPUTED`:

- `backend/app/Domain/BorrowRequests/Actions/ExpireStaleCashHandoversAction.php:27-117`

No subsequent evidence exchange, mutual cancellation, lender withdrawal, borrower confirmation after review, partial resolution, mediator decision, or court-result workflow was found. The safe refusal to create a debt is better than a false debt, but a terminal unresolved state can strand a lender who says cash really moved and a borrower who says it did not.

Add an append-only dispute case with statements from both sides, optional receipt/witness evidence, no balance or reputation effect before resolution, private mediation, and an explicit outcome accepted by both parties or entered from a competent external decision. Qarz-Qurs must preserve the claim without pretending to adjudicate truth automatically.

### SQ-18 — MEDIUM: signers cannot reliably retrieve the exact stored document later

The show endpoints generate an acceptance document only while that actor’s participant status is pending:

- `backend/app/Http/Controllers/Api/Pairs/Debts/ShowPairDebtController.php:38-44,75-104`
- `backend/app/Domain/Debts/Actions/Groups/ShowDebtAction.php:53-59,90-118`

The decision response includes an acceptance snapshot once, and the database stores it, but no participant-facing endpoint for later retrieval of that immutable accepted snapshot was found. After acceptance, the normal show response returns no acceptance document.

A hash that the signer cannot later inspect is weak practical evidence. Give every party permanent access to the exact canonical document they accepted, its locale/version/hash, all superseding corrections, and a human-readable export. Access must remain available after settlement and through an authorized estate representative.

### SQ-19 — MEDIUM: the iOS “activity export” omits closed history despite a complete server export

The backend exposes a full CSV endpoint and streams both open and settled obligations:

- `backend/routes/api.php:139-141`
- `backend/app/Http/Controllers/Api/Activity/ExportActivityCsvController.php:20-51`
- `backend/app/Domain/ActivityExports/Actions/ExportActivityCsvAction.php:22-96,118-230`

The iOS code states that no endpoint exists and instead assembles CSV from `/me/balances`:

- `Features/Activity/ActivityViewSupport.swift:412-416`
- `Features/Activity/ActivityViewModel.swift:559-642`

That balances endpoint queries only open obligations with a remaining amount:

- `backend/app/Domain/Users/Actions/ListCurrentUserBalanceItemsAction.php:64-120`

Therefore the file labelled as the user’s “activity” can omit settled debts and past payment history. A software evidence package must not silently present a current-balance subset as a complete ledger. Connect the client to the authoritative export, label scope/date filters, include acceptance snapshots and payment/waiver/set-off events, and clearly distinguish “open balances” from “complete history.” Apply the currency-exponent fix to server CSV formatting too.

### SQ-20 — MEDIUM/HIGH: the operative terms neither govern the Sharia-sensitive flows nor appear server-enforced

The configured public terms are primarily a privacy and general-service notice. They do not define qard principal-only treatment, contract causes, claims versus accepted debts, disbursement proof, set-off, FX settlement, hardship, waiver, estate handling, dispute authority, or the limits of Sharia/legal status:

- `backend/config/legal.php:17-55`

The backend has legal-document acceptance actions, but the authenticated financial routes are grouped only under authentication, active-user, and throttling middleware. No required-terms middleware was found on debt, expense, borrow, payment, or consolidation routes:

- `backend/routes/api.php:116-141`
- `backend/app/Domain/Legal/Actions/EnsureRequiredLegalDocumentsAcceptedAction.php:11-55`

Client-side gating is not enough for an API that creates financial evidence. Before release, define separate reviewed transaction documents and enforce current-version acceptance on the server at the relevant trust boundary. General app terms must also state that Qarz-Qurs records parties’ declarations, does not independently prove cash movement or lawful cause, does not adjudicate disputes, and is not itself a fatwa, court, guarantor, lender, or collection authority.

## 8. What the current app already does well

These foundations should be preserved:

1. **No interest/penalty engine found.** Targeted source search found no interest, APR, late fee, compounding, or penalty calculation.
2. **Dedicated borrow receipt is logically strong.** The lender accepts; cash is marked handed over; the borrower confirms receipt; only then is an exact principal obligation created:
   - `backend/app/Domain/BorrowRequests/Actions/Pairs/CreatePairBorrowRequestAction.php:26-96`
   - `backend/app/Domain/BorrowRequests/Actions/Pairs/DecidePairBorrowRequestAction.php:26-101`
   - `backend/app/Domain/BorrowRequests/Actions/Pairs/ConfirmBorrowRequestCashReceiptAction.php:32-112`
   - `backend/docs/borrow-request-flow.md:3-37,96-137`
3. **The documentation honestly distinguishes identity from money movement.** `backend/docs/borrow-request-flow.md:102-129` says MyID proves who acted, not that cash moved.
4. **Claims require participant acceptance.** Rejection is supported; accepted documents are hashed and recorded with actor, time, IP, device/app, and locale metadata.
5. **Payment receipt confirmation and dispute exist.** Only the cash receiver can confirm; pending requests can expire and be disputed. Preserve this fail-safe, but add the missing resolution lifecycle described in SQ-17.
6. **Integer storage and idempotency controls exist.** These reduce duplicate and floating-point errors, but backend/client precision metadata and settlement rules still need to agree for every currency.
7. **Original obligation currencies are stored separately.** Multi-currency dashboard values are presentation conversions; the iOS Home model deliberately marks converted portfolio figures with `≈`.
8. **Account deletion protects counterparty evidence.** Open rights block deletion, and final closure anonymizes the user instead of erasing the ledger.
9. **No public debtor leaderboard, religious guilt score, debt marketplace, or automatic heir liability was found.**
10. **Privacy shield/app lock and sensitive-field encryption are positive trust controls**, though they do not replace notification and staff-access minimization.

The dedicated borrow-request flow is the best foundation for a future qard feature. Fix its auto-netting, add exact agreed terms and principal-only language, hash what both parties actually read, and keep it separate from generic debt recording.

## 9. Function-by-function Sharia disposition

| Function | Disposition | Conditions |
|---|---|---|
| Private record of an existing lawful debt | **Permissible in principle** | Correct parties/cause, claim until accepted, exact amount/currency, immutable versions, no riba. |
| Interest-free cash qard request | **Permissible in principle** | Actual disbursement proven, principal only, no lender benefit, no auto-netting, clear due arrangement and hardship path. |
| Shared expense reimbursement | **Permissible in principle** | Actual authorized expense, nominated payer confirms payment, accepted shares, evidence, no markup for advancing money. |
| Group expense bundle/net schedule | **Conditional after redesign** | Every affected party accepts the exact final schedule; sources remain preserved. Current implementation is unacceptable. |
| Gift, sadaqah, family help, community contribution | **Permissible but not debt** | Separate flow; never display “owes” or require repayment. |
| Due date | **Permissible; fiqh details differ** | Call it an agreed date; do not claim the app settles classical disagreement on legal bindingness. |
| Respectful private reminders | **Permissible** | No harassment, no shame, no hidden contacts, hardship-aware, user-controlled frequency. |
| Partial repayment | **Permissible** | Exact allocation and receiver confirmation; principal falls only by the confirmed amount. |
| Voluntary better repayment | **Potentially permissible** | Never stipulated, expected, prompted, calculated, or rewarded; safest to keep outside the debt flow. |
| Creditor waiver | **Permissible and encouraged** | Explicit amount, irreversible confirmation, label as waived—not paid. |
| Early-payment reduction | **Board-gated** | No pre-agreed formula; safest implementation is manual creditor waiver. |
| Same-currency set-off | **Conditional** | Mutual proposal, compatible rights, no riba, full audit trail. Current automatic implementation is unacceptable. |
| Cross-currency settlement | **Board-gated** | Fresh settlement-day agreement, exact tender/rate, immediate possession, converted slice fully settled. Current receiver UX is unacceptable. |
| Cross-currency consolidation into future debt | **Reject** | Disable; it is not spot settlement. |
| Evidence package/export | **Permissible support tool after correction** | Accurate, privacy-protected, source-preserving, retrievable accepted documents, complete-history scope, and no claim of automatic legal or Sharia validity. Current iOS export is incomplete. |
| Witness or representative | **Permissible and useful** | Separate role and explicit authority; no accidental liability. |
| Guarantee | **Board/legal gated** | Separate contract; no automatic contact liability; no guarantee profit under conservative rule. |
| Collateral registry | **Board/legal gated** | Ownership, custody, release, sale, surplus, and enforcement fully specified. |
| Debt transfer/hawalah | **Board gated** | Face-value roles and consents; not debt sale. |
| Debt trading, factoring, discounted cash-out | **Reject from core product** | High Sharia complexity and clear prohibited forms. |
| Public debtor scoring or shaming | **Reject** | Violates dignity, verification, proportionality, and privacy. |

## 10. Features that must never ship in the Sharia-oriented product

Hard-block these at requirements, API, database, analytics, and UI levels:

1. Interest, APR, yield, compounding, or “profit” on cash qard.
2. Any increase because payment is late.
3. Any increase in return for extension or rescheduling.
4. Automatic inflation, CPI, gold, commodity, USD, or interest-index uplift on an existing debt.
5. A locked future FX repayment rate.
6. Mandatory or expected lender tips, gifts, favors, discounts, work, referrals, reciprocal loans, or access.
7. A lender/app fee calculated from qard amount, duration, lateness, or extension.
8. A “charity penalty” in ordinary P2P qard without independent board governance; conservative decision: omit it.
9. A unilateral claim displayed in confirmed debt totals.
10. Silent edits, backdated acceptance, destroyed evidence, or an acceptance hash different from the document read.
11. Automatic set-off recorded as cash payment.
12. Unaccepted bundle/net schedules that replace original creditors, debtors, or obligations.
13. Currency sub-unit debts that the selected currency or client cannot represent and settle.
14. Cross-currency replacement debt or debt-for-debt swap.
15. Factoring, discounted receivable sale, or a debt marketplace.
16. Public overdue badges, leaderboards, trust scores, blacklists, or religious labels.
17. Contact-book, employer, relative, or whole-group pressure messages.
18. Inferred solvency or moral judgment from surveillance data.
19. Automatic guarantor status from invitation, contact, witness, or group membership.
20. Automatic collateral forfeiture, free creditor use, or retention of sale surplus.
21. Automatic personal liability for heirs.
22. “Sharia certified” marketing without an actual independent qualified governance body and scope statement.

## 11. Required redesign before a Muslim-oriented re-release

### Gate 0 — stop false financial state

1. Disable pair debt creation until direction works end to end.
2. Remove `REPAY_EXACT` from generic debt and stop automatic reverse-obligation creation.
3. Turn off pair and group automatic netting.
4. Disable expense-bundle replacement/netting until every affected party accepts the final schedule.
5. Define and enforce reviewed per-currency accounting, display, electronic-settlement, and cash-settlement precision; remove the current UZS client/server mismatch.
6. Disable cross-currency settlement and consolidation until both app and backend implement board-approved terms.
7. Resolve the iOS/backend `review_token` and tender-field contract mismatch.
8. Hash and store the exact localized/canonical document displayed.
9. Connect iOS to the authoritative complete-history export; do not label open balances as complete activity.
10. Enforce current legal-document versions on financial API routes, not only in client navigation.
11. Add integration checks covering create → accept → pay → export for both directions.

### Gate 1 — build a clean core

Use the smallest defensible set of flows:

```mermaid
flowchart TD
    Start["What happened?"] --> Q["Cash/fungible loan"]
    Start --> E["Someone paid a shared expense"]
    Start --> D["Existing lawful obligation"]
    Start --> G["Gift or contribution"]
    Q --> Q1["Request terms"]
    Q1 --> Q2["Lender accepts and disburses"]
    Q2 --> Q3["Borrower confirms receipt"]
    Q3 --> Q4["Principal-only qard becomes active"]
    E --> E1["Attach proof and proposed shares"]
    E1 --> E2["Each debtor accepts own share"]
    D --> D1["Record cause and evidence"]
    D1 --> D2["Alleged debtor accepts or disputes"]
    G --> G1["No obligation or repayment balance"]
```

Required state model:

```text
CLAIMED
→ ACCEPTED or REJECTED or PARTLY_ACCEPTED/DISPUTED
→ ACTIVE
→ PARTIALLY_PAID / HARDSHIP_REVIEW / RESPITE_AGREED
→ SETTLED or PARTLY_WAIVED or WAIVED
```

Minimum fields:

- obligation kind and lawful cause;
- creditor, debtor, creator, and any representative as separate roles;
- original principal/price, original currency, and actual receipt date;
- due arrangement and installments, if any;
- exact evidence references;
- claimed/accepted/disputed amounts separately;
- immutable document version, locale, hash, and event log;
- payment allocations, waivers, set-offs, and corrections as different event types;
- privacy scope;
- optional witness references without automatic liability.

Qard invariant:

- principal cannot grow after receipt;
- repayment, waiver, and correction are the only normal balance-reducing events;
- extension changes date, never amount;
- fees cannot enter qard principal;
- title/note cannot override the invariant.

### Gate 2 — mercy, privacy, and lifecycle

1. Add private hardship request, pause, new date/no increase, installment plan, partial waiver, and full waiver.
2. Pause formal-notice recommendations while hardship or dispute is active.
3. Make notification previews generic by default.
4. Restrict group debt detail to affected parties unless whole-group visibility is explicitly accepted.
5. Add admin redaction, purpose-based access, and audit logs.
6. Add deceased status, verified estate representative, evidence freeze/export, and no-heir-liability boundary.
7. Add optional expense receipts and evidence.
8. Add accessible authorized-representative support for a person unable to complete the contract independently.
9. Add a private, evidence-preserving dispute-resolution lifecycle with no automatic judgment or balance effect.
10. Let each party retrieve every exact accepted document and its complete version history.

### Gate 3 — governance

An independent review body should include:

- a qualified Hanafi jurist familiar with Uzbek practice;
- an Islamic-finance specialist who understands qard, dayn, sarf, set-off, guarantee, and collateral;
- Uzbek counsel for contracts, electronic signatures, privacy, consumer protection, collections, and estates;
- a security/privacy reviewer for evidence and access controls.

The board must review actual screens and backend invariants—not only a policy document. Material changes to amount logic, fees, FX, reminders, evidence, privacy, analytics, guarantee, collateral, or monetization must trigger review.

IIFA [Resolution 262 on Sharia governance](https://iifa-aifi.org/en/56070.html) supports treating governance as policies, independent supervision, and audit rather than a one-time marketing label.

## 12. Monetization boundary

The safest model is a transparent fixed subscription for genuine software service, independent of:

- amount borrowed;
- loan duration;
- days overdue;
- extension;
- amount collected;
- lender return.

Important distinctions:

- A lender charging the borrower for qard service is conservatively limited to documented actual direct expense, not profit or general overhead.
- A neutral software subscription can be a service fee if it is genuinely for software and does not become a condition benefiting the lender.
- AAOIFI’s juʿalah rules can permit a creditor to pay a collector a success-based fee from the creditor’s recovery. That is separate from adding the fee to the debtor’s balance. Qarz-Qurs should not introduce collection success fees without board and legal review.
- No fee may increase the debtor’s qard principal.
- Do not make “free loan if you buy premium from the lender” or any loan-plus-sale condition.

## 13. Genuine disagreements that must not be hidden

| Question | Honest position |
|---|---|
| Is an agreed qard due date religiously binding? | Classical positions differ. Maliki law and contemporary AAOIFI accept binding terms; much classical Hanafi/Shafiʿi/Hanbali discussion treats maturity differently. Record the agreed date but do not claim the app resolves the fiqh dispute. |
| Can a creditor promise an early-payment discount? | IIFA permits an unpromised bilateral reduction in defined circumstances; historical disagreement exists. Use manual waiver, not a formula. |
| Can a debtor promise a charity payment for culpable delay? | Some institutional standards permit it with controls; it is disputed and not a safe P2P default. Omit. |
| What happens in hyperinflation or currency collapse? | Modern resolutions permit limited negotiated or judicial solutions in extreme cases; thresholds and valuation remain sensitive. No automatic indexation. Escalate to board/mediation. |
| Can different-currency partial payment occur? | It may be structured around a fully settled converted slice with spot conditions, but the product implementation needs specialist approval. Default to same currency. |
| Can actual recovery costs be charged? | Narrowly recognized in some standards for culpable solvent delay, especially legal expense; never automatic, percentage-based, or profit. Require expert/legal process. |
| Are witnesses required for validity? | Documentation and witnesses are Qur’anically emphasized; exact validity/evidentiary rules vary by transaction and jurisdiction. Support them without making careless universal claims. |
| Can existing interest-bearing debt be recorded? | Recording evidence for defense or a principal-only exit plan differs from authoring/enforcing riba. Build no generic riba template; get a specific scholarly/legal remediation design. |

## 14. Release acceptance tests

No Sharia-oriented release should pass until all are demonstrably true:

- [ ] “I owe them” and “they owe me” produce the correct absolute debtor and creditor everywhere.
- [ ] Paying an ordinary debt cannot create a reverse debt.
- [ ] A qard is created only after confirmed disbursement/receipt.
- [ ] Qard remaining principal can never increase because of time, delay, extension, FX, or fees.
- [ ] Gift/contribution never enters debt totals.
- [ ] Unaccepted and disputed claims never enter confirmed balances or reputation.
- [ ] Every signer reads the exact canonical document they hash.
- [ ] A material edit invalidates old acceptance and requires a new version.
- [ ] Every party can later retrieve the exact accepted document, locale/version, hash, and superseding history.
- [ ] No automatic set-off allocates fictional payments.
- [ ] Bundling cannot replace any person’s accepted right without their acceptance of the final schedule.
- [ ] Every stored amount is displayed accurately and can be settled through a disclosed reviewed precision/rounding rule; no client hides a stored subunit.
- [ ] Same-currency set-off requires both parties and preserves sources.
- [ ] Cross-currency payment is either disabled or passes a board-approved dual-confirmation/spot-possession flow.
- [ ] Cross-currency consolidation is unavailable.
- [ ] Hardship pauses escalation and can produce a no-increase extension.
- [ ] Waiver is distinct from payment.
- [ ] Lock-screen text is private by default.
- [ ] Group debt details are limited to authorized viewers.
- [ ] Admin financial access is minimized and audited.
- [ ] Account deletion preserves necessary counterparty evidence while anonymizing excess data.
- [ ] Death does not create heir liability; an estate workflow exists.
- [ ] A cash-handover dispute remains outside confirmed balances and has an evidence, mediation, and external-decision lifecycle.
- [ ] “Complete activity” export includes settled as well as open obligations and distinguishes payments, waivers, corrections, and set-offs.
- [ ] Current required transaction terms are enforced on the financial API, and their limits are accurately disclosed.
- [ ] No interest, penalty, lender-benefit, debt-trading, or public-shaming path exists in UI, API, imports, admin tools, or experiments.
- [ ] Production binary, production API, production database, feature flags, terms, fees, analytics, and notification templates match the reviewed system.
- [ ] Independent Sharia and Uzbek legal reviewers sign the precise reviewed version and scope.

## 15. Primary reference set

### Qur’an

- [2:275 — trade and riba](https://quran.com/2/275)
- [2:278 — abandon outstanding riba](https://quran.com/2/278)
- [2:279 — principal without injustice](https://quran.com/2/279)
- [2:280 — hardship, respite, and remission](https://quran.com/2/280)
- [2:282 — debt writing, just scribe, debtor’s statement, witnesses](https://quran.com/2/282)
- [2:283 — trust, testimony, and collateral](https://quran.com/2/283)
- [4:11–12 — debts before estate distribution](https://quran.com/4/11)
- [4:29 — wealth and mutual consent](https://quran.com/4/29)
- [4:135 — justice and testimony](https://quran.com/4/135)
- [49:6 — verification before harm](https://quran.com/49/6)
- [49:12 — suspicion, spying, and backbiting](https://quran.com/49/12)

### Hadith

- [Muslim 1598 — riba receiver, payer, recorder, and witnesses](https://sunnah.com/muslim:1598)
- [Bukhari 2387 — intention to repay](https://sunnah.com/bukhari:2387)
- [Bukhari 2400 — capable debtor’s delay](https://sunnah.com/bukhari:2400)
- [Muslim 1563a — respite or remission for insolvency](https://sunnah.com/muslim:1563a)
- [Tirmidhi 1306 — reward for respite/alleviation](https://sunnah.com/tirmidhi:1306)
- [Bukhari 2391 — leniency and reduction](https://sunnah.com/bukhari:2391)
- [Muslim 1600a — voluntary better repayment](https://sunnah.com/muslim:1600a)
- [Muslim 1711a — claims require proof](https://sunnah.com/muslim:1711a)
- [Bukhari 2508 — collateral](https://sunnah.com/bukhari:2508)
- [Muslim 1587c — currency exchange](https://sunnah.com/muslim:1587c)
- [Bukhari 2295 — express guarantee of deceased debt](https://sunnah.com/bukhari:2295)
- [Tirmidhi 1078 — seriousness of unsettled debt after death](https://sunnah.com/tirmidhi:1078)
- [Muslim 1886a — debt is not erased by martyrdom](https://sunnah.com/muslim:1886a)

### Contemporary institutional references

- [AAOIFI Sharia Standards index](https://aaoifi.com/shariah-standards-3/?lang=en)
- [AAOIFI English standards volume](https://aaoifi.com/download/24233/)
- [AAOIFI Standard 59 — Sale of Debt](https://aaoifi.com/wp-content/uploads/2025/05/AAOIFI-SS.-59-Sale-of-Debt-Eng..pdf)
- [AAOIFI standards under review/development](https://aaoifi.com/standards-under-review-4/?lang=en)
- [IIFA Resolution 13 — qard service fee and actual expense](https://iifa-aifi.org/en/32245.html)
- [IIFA Resolution 52 — contracts by modern communication](https://iifa-aifi.org/en/32402.html)
- [IIFA Resolution 64 — debt instruments and early settlement reduction](https://iifa-aifi.org/en/32442.html)
- [IIFA Resolution 75 — settlement in another currency](https://iifa-aifi.org/en/32475.html)
- [IIFA Resolution 91 — Sharia-compliant arbitration](https://iifa-aifi.org/en/32526.html)
- [IIFA Resolution 101 — sale of debt](https://iifa-aifi.org/en/32562.html)
- [IIFA Resolution 109 — penalty clauses](https://iifa-aifi.org/en/32587.html)
- [IIFA Resolution 115 — inflation and currency value](https://iifa-aifi.org/en/32605.html)
- [IIFA Resolution 133 — arrears and late-debt increments](https://iifa-aifi.org/en/54162.html)
- [IIFA Resolution 158 — sale of debts](https://iifa-aifi.org/en/32934.html)
- [IIFA Resolution 186 — insolvency and recovery costs](https://iifa-aifi.org/en/33028.html)
- [IIFA Resolution 218 — insolvency and bankruptcy](https://iifa-aifi.org/en/6250.html)
- [IIFA Resolution 230 — electronic and smart contracts](https://iifa-aifi.org/en/33146.html)
- [IIFA Resolution 231 — hyperinflation](https://iifa-aifi.org/en/33149.html)
- [IIFA Resolution 248 — debt rescheduling](https://iifa-aifi.org/en/49710.html)
- [IIFA Resolution 262 — Sharia governance](https://iifa-aifi.org/en/56070.html)
- [ISO 4217 current currency list — UZS minor units](https://www.six-group.com/dam/download/financial-information/data-center/iso-currrency/lists/list-one.xml)
- [Central Bank of Uzbekistan — cash-denomination withdrawal and cash rounding](https://cbu.uz/ru/press_center/expert-explanation/134536/?mobile=Y)

## Final judgment

Qarz-Qurs is not condemned by its purpose. Recording rights accurately, preventing denial, encouraging repayment, protecting the weak, and helping people forgive can all serve Sharia.

But a debt app carries a heavier duty than an ordinary notes app. If it writes the wrong debtor, creates a debt in reverse, hides the actual currency handed over, or erases rights through silent netting, it becomes an unjust scribe. Strong encryption and beautiful evidence cannot make false testimony true.

The right direction is clear:

1. make every financial fact true;
2. separate qard from sale, expense, gift, and other causes;
3. enforce principal-only qard in code;
4. require exact mutual consent;
5. make mercy and hardship part of the core lifecycle;
6. protect privacy and estates;
7. submit the real production system to independent Hanafi/Islamic-finance and Uzbek legal review.

After those changes, Qarz-Qurs can honestly become not merely “an app without interest,” but a tool designed to protect both sides from injustice.
