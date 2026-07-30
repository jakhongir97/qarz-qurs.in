# Qarz-Qurs — final combined product, user-risk, and Sharia audit

_29 July 2026 · repository HEAD `4b4934e` · iOS build 1.0.0 (45)_

> **FINAL VERDICT: NO-GO**
>
> Do not publicly release the audited build, run an external beta using real financial obligations, or market Qarz-Qurs as “Sharia-compliant,” “halal debt,” or an “Islamic loan app.”
>
> Internal sandbox testing with fictional, reversible data may continue. A narrow private, consent-based, principal-only obligation ledger remains a plausible product hypothesis, but market viability is unvalidated. The current implementation is not reliable enough to protect financial rights or support a Sharia claim.

> **Evidence honesty**
>
> The 222 personas were simulated. They are not real users, testimonials, retention evidence, or proof of cultural acceptance. The Sharia conclusions are a source-based product audit, not a fatwa or certification. The code findings apply to the audited repository snapshot; production must be separately verified if it differs.

## 1. What this final audit combines

This report reconciles:

1. [The 222-person synthetic longitudinal pre-mortem](./2026-07-29-222-user-longitudinal-simulation.md), covering 222 fictional composites and 6,660 modeled user-days.
2. [The full Sharia debt and loan audit](./2026-07-29-full-sharia-debt-loan-audit.md), covering Qur’an, authenticated Sunnah, fiqh/institutional standards, and 20 code-backed product findings.

Both source reports reviewed the same repository commit. This report supersedes conclusions in either source when later, stronger evidence exposes a conflict.

### Evidence order

| Level | Meaning | How it is used |
|---|---|---|
| **E4 — live/physical** | Deployed response or physical-device reproduction | Strongest product evidence, but only for the exact tested environment. |
| **E3 — runtime** | Automated integration/system reproduction | Demonstrates executable behavior in the tested stack. |
| **E2 — static** | Source, schema, configuration, or API-contract evidence | Proves a code path or missing control; not automatically a production incident. |
| **E1 — simulated** | Fictional persona/model output | Generates and prioritizes hypotheses; never establishes prevalence or desirability. |
| **E0 — unverified** | Assertion, undocumented production difference, or missing evidence | Must not support a release claim. |

Sharia authority is also separated:

- **N3:** explicit Qur’an or sound Sunnah.
- **N2:** established juristic principle or collective institutional standard.
- **N1:** conservative product-risk decision where implementation or scholarly disagreement remains.

No average rating can cancel an E2/E3/E4 financial-truth failure or an N3/N2 prohibition.

## 2. One release decision

| Proposed activity | Decision at `4b4934e` | Reason |
|---|---|---|
| Internal engineering with fictional data | **GO with controls** | Useful for reproducing and fixing the defects; do not create real rights. |
| Staff/device smoke involving token symbolic amounts | **HOLD until P0 code fixes** | Current flows can record the wrong right, reverse a debt, or hide settlement terms. |
| External TestFlight beta with real debts | **NO-GO** | Correctness, recoverability, consent, evidence, and study-capture gates fail. |
| General public release | **NO-GO** | Core property-rights and lifecycle defects remain. |
| “Interest-free ledger” wording | **HOLD** | No interest engine was found, but the app does not yet enforce a principal-only qard model. |
| “Sharia-compliant,” “halal,” or “Islamic loan” wording | **NO-GO** | No independent qualified approval, reviewed scope, or compliant implementation exists. |
| Future narrowly scoped private obligation ledger | **Plausible, not validated** | The purpose can be permissible when truth, consent, principal-only treatment, mercy, and privacy are enforced; real demand remains unproven. |

The combined status is **RED / HOLD**, not a blended star score. Sharia safety and financial correctness are hard gates, not preference dimensions that can be averaged against attractive screens.

## 3. The decisive reconciliation: visible success versus hidden financial state

The synthetic simulation evaluated plausible user interaction with visible screens. The source audit then examined what the backend can actually record. Several optimistic simulation assumptions do not survive that deeper inspection.

| Simulation-level conclusion | Deeper code/Sharia evidence | Final conclusion |
|---|---|---|
| Debt direction is explicit and the older inversion criticism is stale. | The UI sends direction, but the audited pair controller ignores it and always assigns the creator as creditor (`SQ-01`). | **UI correction only. Backend financial direction remains a P0 blocker.** |
| UZS entry and rounding were substantially remediated. | iOS treats UZS as whole-unit-only, while the backend can split/store subunit UZS that iOS cannot faithfully show or settle (`SQ-07`). The [current ISO 4217 list](https://www.six-group.com/dam/download/financial-information/data-center/iso-currrency/lists/list-one.xml) gives UZS two minor units, while the [Central Bank distinguishes cash rounding from non-cash amounts](https://cbu.uz/ru/press_center/expert-explanation/134536/?mobile=Y). The defect is inconsistent accounting/display/cash-settlement precision—not proof that subunit UZS is inherently invalid. | **Client/server settlement precision remains inconsistent.** |
| Two-sided cash confirmation is a strong trust flow; the inbox route now exists. | Route existence does not prove the lifecycle. iOS omits a required payment review token and tender/FX fields; cash disputes can become terminal (`SQ-05`, `SQ-17`). | **The principle is good; the executable contract and recovery path are not proven.** |
| Bundles and split previews cover connected social groups well. | Bundle finalization can delete accepted source obligations and create a new net schedule without every affected party accepting it (`SQ-04`). | **Preview usability does not validate the resulting financial rights.** |
| Acceptance, localization, and legal states increase trust. | A user can read localized prose while accepting the hash of different English prose; the accepted snapshot is not later retrievable (`SQ-06`, `SQ-18`). | **Trust-oriented UX increases the harm of inaccurate consent evidence.** |
| Mute/archive was remediated. | Pair mute is device-local and is not consulted by server push delivery; debt activity can still appear in notifications (`SQ-11`). | **Archive is local organization; mute is not a real notification mute.** |
| Multi-currency balances keep currencies distinct. | Display separation is good, but payment UX hides actual tender terms and cross-currency consolidation can create a new delayed currency debt (`SQ-05`, `SQ-09`). | **Presentation is not compliant settlement. Keep risky FX paths disabled.** |
| The production export endpoint is absent and a fallback is used. | The backend has a more authoritative endpoint that includes open and settled obligations, while iOS incorrectly exports only open balances (`SQ-19`). The server export is still not a complete evidence package with every acceptance/waiver/correction event. | **Same user harm, different remedy: use the server history as the base and complete the evidence model.** |
| Legal states support confidence. | The source simulation reported live legal-version drift; the Sharia audit found incomplete transaction terms and no financial-route enforcement (`SQ-20`). | **Legal copy and server trust boundaries both require correction.** |

Consequently:

- The synthetic mean of **3.04/5** is not validation of the current ledger.
- A modeled “task completed” may have completed in the UI while creating the wrong backend state.
- The **175/222 modeled “would trust the ledger”** result is especially unsafe as a release signal because most critical failures are invisible to the modeled person.
- The simulation should be rerun only after the financial model changes, because several of its assumptions are now known to be false.

## 4. What the 222-person simulation actually says

All numbers in this section are fictional model outputs, not human measurements.

### Headline model results

| Metric | Synthetic result | Proposed real-beta threshold | Result |
|---|---:|---:|---|
| Primary assigned task completed unaided | 85/222 (38.3%) | ≥202/222 | **Fail** |
| New installers reaching first value by day 7 | 86/101 (85.1%) | ≥86/101 | Meets exact threshold |
| Returned during days 2–7 | 206/222 (92.8%) | ≥157/222 | Pass |
| Relevant use during days 24–30 | 105/222 (47.3%) | ≥127/222 | **Fail** |
| Final/exit stars | Mean 3.04; median 3 | Mean ≥3.8; median ≥4 | **Fail** |
| 1–2-star profiles | 75/222 (33.8%) | ≤30/222 | **Fail** |
| Ledger trust “Yes” | 175/222 (78.8%) | ≥167/222 | Model pass, not real trust |
| Continue intent | 84 Yes / 73 Maybe / 65 No | Descriptive | Weak/mixed |
| Needed help at least once | 151/222 (68.0%) | Descriptive | High friction |
| Modeled dropout | 133/222 (59.9%) | Descriptive | High modeled loss |
| Subgroups with median below 3 | 5 | 0 | **Fail** |

The final star distribution—22 one-star, 53 two-star, 63 three-star, 62 four-star, and 22 five-star profiles—recalculates to 3.0405. Trust and continuation totals also reconcile from the 222 profile blocks.

### Method limitations

- The 222 identities reuse **44 narrative archetypes**. New names and random seeds do not make them independent human evidence.
- Stars, trust, recommendation, and continuation derive from overlapping modeled signals; they are not independent corroborating measures.
- The model hard-codes assumptions for MyID, network loss, cash recovery, dropout, and reopening.
- A larger synthetic sample reduces seed noise but cannot reduce model bias.
- No confidence interval, p-value, population prevalence, retention forecast, accessibility claim, cultural claim, or testimonial is valid.
- The Markdown contains 222 profile summaries; the 6,660 daily rows live in the separate workbook and are not reproduced in that report.
- The reported `NET-01` offline-queue exposure has an arithmetic discrepancy: the headline table says **85 profiles**, while direct profile issue tags reconstruct **83**. Treat the precise count as unresolved until the generator/workbook is reconciled.
- The half-completion in `1446.5/2029` attempts requires a published scoring rubric before reuse.
- “Pre-registered target” should be called a **threshold fixed before the real beta** unless a timestamped protocol exists.

### Provisional product-fit hypotheses

| Scenario family | Synthetic stars | D30 relevant use | Interpretation after Sharia audit |
|---|---:|---:|---|
| Family and relative loans | 4.00 | 86% | Strongest initial use-case hypothesis, but only after principal-only and hardship controls. |
| Proof, privacy, and conflict | 3.71 | 76% | Evidence is valuable, but current consent/export/privacy defects directly threaten this promise. |
| Power, accessibility, and high-frequency | 3.85 | 65% | Efficient for some connected users; real device/accessibility evidence is still missing. |
| Students and campus expenses | 3.45 | 70% | Promising for accepted shared expenses and small qard, with safe invite/offline drafts. |
| Micro-retail daftar credit | 2.00 | 25% | Poor fit without private draft counterparties, import, recurrence, and offline reliability. |
| Workplace loans and collections | 2.00 | 15% | Poor direction/role fit and heightened coercion/privacy risk. |
| Mahalla, to‘y, and community collections | 1.60 | 10% | Current debt model is conceptually wrong for gifts, pledges, dues, and pooled funds. |

The recommended initial scope is therefore narrow: **private connected family/friend obligations and accepted shared expenses**, after the ledger is corrected. Do not claim the current app covers every daftar, workplace, migrant, charity, or community-fund use case.

### Modeled breadth of the largest adoption problems

Counts overlap and must not be added.

| Finding from the synthetic study | Modeled profiles exposed | Safe combined interpretation |
|---|---:|---|
| Cash recovery after relaunch/device change unproven | 99/222 | Prove the lifecycle after reconciling the payment contract. |
| Registered/verified counterparty required | 138/222 | Permit a private draft/claim, not an unverified confirmed debt. |
| Offline mutation queue absent | 85 reported; 83 profile tags | Use encrypted offline drafts with explicit unsynced state; reconcile source count. |
| Recurring/repeat/template flow absent | 65/222 | Templates create drafts/proposals only, never automatic debt. |
| Invite does not redeem into a relationship | 60/222 | Add direct consented redemption without requiring phonebook upload. |
| Creditor “received”/collect-all action absent | 58/222 | Record actual receipt and allocations; never infer or auto-net payment. |
| MyID gates core financial actions | 54/222 | Identity proof can protect contracting, but needs accessible alternatives and cannot prove cash movement. |
| CSV/Excel import absent | 23/222 | Imported rows remain private claims until each counterparty accepts. |
| Debtor reminder/nudge absent | 23/222 | Build only after hardship, privacy, frequency, and dispute controls. |

## 5. Sharia baseline for the product

The following rules control the product even when no simulated profile notices them.

| Rule | Primary basis | Product requirement |
|---|---|---|
| Trade is permitted and riba is forbidden. | [Qur’an 2:275](https://quran.com/2/275) | Distinguish qard from a genuine sale, expense, gift, rent, settlement, and other causes. |
| A creditor retains principal without wronging or being wronged. | [Qur’an 2:278–279](https://quran.com/2/279) | Qard principal cannot grow because of time, lateness, extension, fees, or indexation. |
| The recorder of riba is included in the warning. | [Sahih Muslim 1598](https://sunnah.com/muslim:1598) | The app must not author, calculate, normalize, or enforce riba. |
| Fixed-term debt is recorded justly without omission. | [Qur’an 2:282](https://quran.com/2/282) | Exact parties, cause, amount, currency, term, document, and consent are religiously material. |
| Wealth cannot be taken unjustly; consent matters. | [Qur’an 4:29](https://quran.com/4/29) | No unilateral confirmed claims, hidden tender terms, or unaccepted replacement obligations. |
| Genuine hardship receives respite; remission is better. | [Qur’an 2:280](https://quran.com/2/280), [Muslim 1563a](https://sunnah.com/muslim:1563a) | “Overdue” cannot equal sinful or solvent. Add hardship, no-increase respite, plans, and waiver. |
| Delay by a capable debtor is injustice. | [Bukhari 2400](https://sunnah.com/bukhari:2400) | Respectful lawful demand is valid, but capability requires evidence and due process. |
| Claims require proof. | [Muslim 1711a](https://sunnah.com/muslim:1711a) | Distinguish claimed, accepted, disputed, evidenced, settled, and adjudicated states. |
| Currency exchange has possession/immediacy rules. | [Muslim 1587c](https://sunnah.com/muslim:1587c), [IIFA Resolution 75](https://iifa-aifi.org/en/32475.html) | Different-currency settlement needs a fresh exact settlement-day agreement and immediate completion. |
| Monetary increase for delayed debt is riba. | [IIFA Resolution 133](https://iifa-aifi.org/en/54162.html) | No late fee, compensation percentage, extension increase, or compounding. |
| Debts precede estate distribution. | [Qur’an 4:11–12](https://quran.com/4/11) | Preserve estate claims, but never impose automatic personal liability on heirs. |

Important honest distinctions:

- A voluntary, unconditioned better repayment can be permissible, but the app must not prompt, calculate, score, or create an expectation for it.
- A genuine deferred sale may have one fixed deferred price agreed at formation; it must not be disguised as a cash loan with interest.
- A gift, sadaqah, contribution, pledge, or community pool is not automatically debt.
- Same-currency set-off can be considered only through an exact mutual proposal with compatible rights; dashboard arithmetic is not legal settlement.
- Guarantee, collateral, hawalah, debt sale, hyperinflation, and advanced FX require separate expert-reviewed contracts.
- The popular wording “every loan that brings a benefit is riba” expresses a strong juristic rule for stipulated lender benefit, but its common Prophetic chain is extremely weak. The app must not publish it as a sound hadith.

## 6. Consolidated risk register

Priority is gate-first:

- **P0:** can create, reverse, increase, discharge, evidence, or disclose the wrong financial right; blocks any external real-obligation test.
- **P1:** required for a humane, durable, Muslim-oriented public product after P0 truth is fixed.
- **P2:** adoption/efficiency improvement that must preserve P0/P1 controls.

Synthetic breadth is listed only as modeled exposure. Zero modeled exposure never reduces the severity of an invisible code or Sharia risk.

### P0 — stop false financial state

| Final ID | Combined finding | Evidence | Modeled signal | Required disposition |
|---|---|---|---|---|
| **FA-01** | Pair “I owe them” can be stored as “they owe me.” | E2, Sharia `SQ-01` | Simulation incorrectly treated direction as corrected. | Disable pair debt creation until both directions pass end-to-end role tests. |
| **FA-02** | Default generic `REPAY_EXACT` can create an equal reverse debt after repayment. | E2, `SQ-02` | Mostly invisible to personas. | Remove the mode from generic debt. Use dedicated qard disbursement. |
| **FA-03** | Automatic netting records fictional payments and silently extinguishes reciprocal rights. | E2, `SQ-03` | Not detected by simulation. | Turn off pair/group auto-netting; require a separately accepted set-off document. |
| **FA-04** | Expense bundles replace accepted obligations and can change creditors without acceptance of the final schedule. | E2, `SQ-04` | Some profiles praised bundle UX. | Disable finalization until every affected party accepts the same hashed replacement schedule. |
| **FA-05** | iOS/backend payment contracts disagree; receiver lacks actual tender and FX terms. | E2, `SQ-05` | Cash recovery unproven for 99 modeled profiles. | Reconcile one generated API contract; disable FX payment; bind exact reviewed tender terms. |
| **FA-06** | Backend can create subunit UZS claims that iOS cannot display or settle consistently. | E2, `SQ-07` | Simulation incorrectly treated UZS as fully remediated. | Define reviewed accounting, display, electronic-settlement, and cash-settlement precision for every currency and enforce it consistently. |
| **FA-07** | A signer can read localized prose while accepting the hash of different English prose. | E2, `SQ-06` | Acceptance/localization was modeled as a strength. | Hash the exact canonical document shown; store locale/version and allow later retrieval. |
| **FA-08** | The model does not distinguish qard, existing debt, sale price, expense, or gift and has no principal-only invariant. | E2 + N3/N2, `SQ-08` | Community segment averaged 1.60 and repeatedly rejected debt language. | Introduce explicit obligation causes and hard qard invariants. |
| **FA-09** | A creator can nominate another expense payer and auto-accept for that person. | E2, `SQ-14` | Not reliably visible in the simulation. | Require the nominated payer to confirm actual payment before becoming creditor. |
| **FA-10** | Current transaction terms and legal acceptance are incomplete and not enforced on financial API routes. | E2 plus source-audit live warning, `SQ-20` | Legal-version drift was already a simulation blocker. | Reconcile deployed version, define reviewed transaction terms, and enforce current acceptance server-side. |

### P0 — prove consent, recovery, and evidence

| Final ID | Combined finding | Evidence | Required disposition |
|---|---|---|---|
| **EV-01** | Cash create/confirm/cancel/dispute/expiry recovery is not proven across relaunch, denied APNs, or device change. | E1 verification breadth; E0/E2 runtime gap | Pass an authenticated two-account physical-device matrix after the API contract is fixed. |
| **EV-02** | Cash handover disputes become terminal without an evidence/resolution lifecycle. | E2, `SQ-17` | Preserve statements/evidence; no confirmed balance until mutual or competent external resolution. |
| **EV-03** | Accepted documents are stored but not reliably retrievable by signers later. | E2, `SQ-18` | Give every party durable access to the exact document, hash, versions, and corrections. |
| **EV-04** | iOS “activity export” omits settled history despite a more complete backend history endpoint. | E2 + modeled export concern, `SQ-19` | Use the server endpoint as the base; label scope and add all required payments, acceptance, waiver, correction, and set-off evidence. |
| **EV-05** | TestFlight lacks consented release evidence capture; debug-only analytics cannot measure the real beta. | E2, simulation `OBS-01` | Add privacy-reviewed study capture or a separate consented diary system before recruitment. |

### P1 — humane and complete Muslim-oriented lifecycle

| Final ID | Finding | Required disposition |
|---|---|---|
| **HL-01** | No first-class hardship, respite, installment, partial waiver, or full waiver state. | Add private hardship; pause escalation; reschedule with no increase; record waiver separately from payment. |
| **HL-02** | “Overdue” drives formal-notice/evidence suggestions without distinguishing hardship, dispute, or proven capable delay. | Make escalation state- and evidence-aware; never assign a religious or moral label algorithmically. |
| **HL-03** | No death/estate representative flow. | Freeze unilateral edits, preserve evidence, verify representative authority, and prohibit automatic heir liability. |
| **HL-04** | Group visibility, lock-screen text, local-only mute, and admin access overexpose debt information. | Participant-only detail, generic previews, real server mute, staff purpose limits, redaction, access logs, and retention. |
| **HL-05** | Expense claims lack a first-class receipt/evidence object. | Add optional proof and the payer’s declaration of actual authorized lawful expense. |
| **HL-06** | Cross-currency consolidation creates a new delayed debt. | Keep disabled; do not offer future cross-currency replacement debt. |
| **HL-07** | No independent Sharia governance or exact certification boundary exists. | Qualified Hanafi/Islamic-finance review plus Uzbek legal and privacy/security review of the exact release. |

### P2 — address adoption friction without weakening consent

| Need | Synthetic breadth | Safe design |
|---|---:|---|
| Private/name-only counterparty | Registered-party friction: 138 modeled profiles | Store a private `DRAFT` or `CLAIMED` item only; exclude it from confirmed balances, reminders, reputation, and evidence claims until verified acceptance. |
| Redeemable invitation | 60 | Direct invite acceptance into the exact pending relationship without mandatory phonebook upload. |
| Offline operation | 85 reported / 83 tagged | Encrypted drafts or queued proposals with conspicuous `NOT SYNCED` status; never display local success as server-confirmed. |
| Repeat-last/templates | 65 | Generate a new draft requiring fresh review; never silently recur principal or acceptance. |
| Creditor receipt/collect-all | 58 | Receiver confirms real money and explicit allocation; do not auto-net. |
| CSV/Excel import | 23 | Preview, deduplicate, validate currencies, and import as claims/drafts only. |
| Respectful reminders | 23 | Private, frequency-limited, user-controlled, generic notification text, and paused for hardship/dispute. |
| Accessible contracting | 5 direct modeled exposures; 30 accessibility cases overall | Physical VoiceOver/Dynamic Type/camera/recovery tests and an authorized-representative path. |
| Group debt in either direction | 5 | Select absolute debtor and creditor roles explicitly; every affected person accepts their own exact obligation. |
| International phone scope | 5 profiles named +998-only sign-in as their main risk | Either publish a deliberate Uzbekistan-only scope or add reviewed international identity, privacy, and legal handling. |
| Community pools | Worst segment: 1.60 stars | Build a separate gift/pledge/contribution/trust model or declare the use case out of scope. |

## 7. Product functions: keep, redesign, or reject

### Keep as foundations

- A private ledger rather than a lender or money transmitter.
- Dedicated qard request where lender accepts, hands over money, and borrower confirms receipt before principal exists.
- Exact original currency on every obligation.
- Explicit participant acceptance and immutable event history.
- Two-sided cash receipt confirmation, after the API and recovery defects are fixed.
- Equal/custom expense-share preview.
- App lock, privacy shield, encryption, error visibility, and account-deletion protection of counterparty evidence.
- No interest, APR, compounding, late-fee, public score, debt marketplace, or automatic heir-liability engine was found in the audited source.

### Redesign before use

- Generic debt creation.
- Group debt direction and participant roles.
- Expense payer confirmation and evidence.
- Set-off and bundles.
- Payment receipt, recovery, allocation, and FX.
- Acceptance documents, terms, and exports.
- Reminders and escalation.
- Offline drafts, imports, recurring templates, and name-only counterparties.
- Hardship, waiver, dispute, correction, death, and estate handling.

### Reject from the Sharia-oriented core

- Interest, APR, lender yield, or compounding on qard.
- Any debt increase because of lateness, extension, rescheduling, inflation, CPI, gold, USD, or an interest index.
- Mandatory lender tips, gifts, favors, work, referrals, reciprocal loans, or premium purchases.
- Automatic set-off recorded as cash payment.
- Unaccepted bundle/novation that replaces original rights.
- Cross-currency future replacement debt or debt-for-debt trading.
- Factoring, discounted receivable sale, and a debt marketplace.
- Public overdue scoring, blacklist, shame badge, or contact/employer/relative pressure.
- Automatic guarantee, collateral forfeiture, or heir liability.
- “Sharia certified” marketing without an actual qualified independent body and exact scope statement.

## 8. Required remediation sequence

```mermaid
flowchart LR
    A["P0: stop false financial state"] --> B["P0: prove consent, money, and recovery"]
    B --> C["P1: hardship, privacy, dispute, and estate"]
    C --> D["Independent Sharia, legal, and security review"]
    D --> E["4–6-person physical-device smoke"]
    E --> F["Staged real-user beta with justified sample"]
    F --> G["Production re-audit and release decision"]
```

### Stage 0 — disable unsafe paths

1. Disable generic pair debt creation until direction is correct.
2. Remove generic `REPAY_EXACT`.
3. Turn off automatic pair/group netting.
4. Disable expense-bundle finalization.
5. Disable cross-currency payment and consolidation.
6. Stop nominated-payer auto-acceptance.
7. Use no Sharia/halal marketing claim.

### Stage 1 — make the ledger true

1. Separate:
   - existing lawful obligation;
   - principal-only qard request;
   - actual expense reimbursement;
   - gift/contribution;
   - later expert-reviewed contract types.
2. Enforce debtor, creditor, cause, principal, reviewed currency precision/settlement rules, and acceptance invariants in the backend.
3. Make ordinary repayment close debt without creating a reverse obligation.
4. Hash exactly what the signer reads and retain every accepted version.
5. Reconcile one versioned client/server payment contract.
6. Preserve original obligations; represent waiver, correction, set-off, and payment as different events.

### Stage 2 — make the lifecycle humane

1. Add hardship, no-increase respite, installment plan, partial waiver, and full waiver.
2. Add append-only dispute evidence and resolution without automatic adjudication.
3. Add participant-only privacy, generic push previews, real notification mute, and audited staff access.
4. Add estate freeze, verified representative, export, payment, and no-heir-liability boundary.
5. Make accepted documents and complete history export durable.

### Stage 3 — add adoption features safely

1. Private unverified drafts/claims.
2. Direct redeemable invitations.
3. Encrypted offline drafts/queue with visible sync status.
4. Draft-only recurrence/templates.
5. Reviewed CSV import as claims.
6. Receiver-confirmed collection allocation.
7. Uzbek Cyrillic/plain-language and assisted identity paths.
8. Explicit group debtor/creditor selection after the direction model is corrected.
9. Publish the +998-only scope or add reviewed international-number support.
10. Explicitly separate or exclude community pools.

### Stage 4 — govern the actual product

1. Reconcile public terms, server-required version, binary copy, API, database, feature flags, notifications, fees, and analytics.
2. Enforce current transaction terms at the API boundary.
3. Review monetization: the safest model is a transparent fixed software subscription independent of principal, duration, lateness, extension, or collection.
4. Obtain written review from:
   - a qualified Hanafi jurist familiar with Uzbek practice;
   - an Islamic-finance specialist;
   - Uzbek contract/privacy/consumer/estate counsel;
   - a security and privacy reviewer.
5. Reviewers must approve an identifiable functional/version/configuration boundary and the exact public claim scope.

## 9. Binary release gates

No external beta involving real obligations should begin until all P0 gates and the review-determined minimum hardship, dispute, privacy, and participant-protection controls pass. After P0, a fictional or token/reversible physical-device smoke can run before the broader P1 lifecycle is complete.

- [ ] Both debt directions produce the correct absolute debtor and creditor through create → accept → balance → pay → notify → export.
- [ ] Paying an existing debt can never create a reverse debt.
- [ ] Qard exists only after both parties confirm declared disbursement/receipt and can never exceed that mutually confirmed principal; the app does not claim independent proof that cash moved.
- [ ] No automatic netting writes fictional payment allocations.
- [ ] No bundle changes a creditor, debtor, amount, or source without every affected party accepting the exact final schedule.
- [ ] Every stored/split/paid/exported amount uses reviewed, consistent accounting/display/electronic/cash precision and no client hides a stored subunit.
- [ ] The payment client and server share one generated contract, including review token and exact tender/FX fields.
- [ ] Cross-currency features remain disabled unless the precise board-approved spot flow passes.
- [ ] Every signer reads, hashes, retrieves, and exports the exact same canonical localized document.
- [ ] Material edits invalidate prior consent and create a new version.
- [ ] Current required terms are enforced server-side on financial actions.
- [ ] Complete export reconciles open and settled obligations, payments, waivers, corrections, and set-offs.
- [ ] Cash create/confirm/cancel/dispute/expiry survives relaunch, denied APNs, and a second device with no unreachable pending action.
- [ ] Lock-screen previews contain no sensitive debt fact by default.
- [ ] No unresolved P0 finding exists in UI, API, import, admin, background job, or feature-flag path.

Before a Muslim-oriented public release, all P1 gates must also pass:

- [ ] Qard, existing debt, expense, and gift/contribution are separate contract flows.
- [ ] Principal cannot grow because of time, delay, extension, fee, or indexation.
- [ ] Unaccepted/disputed claims never enter confirmed balances, reputation, or collection.
- [ ] Hardship pauses escalation and permits no-increase respite.
- [ ] Waiver is distinct from payment.
- [ ] Private dispute and correction workflows preserve all evidence.
- [ ] Group and staff visibility is minimized and audited.
- [ ] Death creates an estate claim workflow, never automatic heir liability.
- [ ] Independent reviewers approve the precise production version and wording.

## 10. Real-user beta after the gates

The next study must be real, consented, and kept separate from the synthetic data. The number 222 is an inherited planning choice, not a statistically justified sample size. A research lead should justify the sample and may stage a smaller pilot first. If 222 is retained, the following protocol applies.

### Required preparation

1. First run a 4–6-person, two-account physical-device smoke covering:
   - OTP and MyID;
   - limited contacts;
   - APNs allowed and denied;
   - cash create, confirm, cancel, dispute, expiry, relaunch, and second device;
   - both debt directions;
   - UZS subunit/display and cash-rounding edge cases;
   - app lock/Face ID;
   - accepted-document retrieval;
   - complete export;
   - account deletion and an estate sandbox.
2. Use a consented in-app study channel or external diary form.
3. Fix compensation independently of positive feedback.
4. Include every dropout and unedited exit response.
5. Store data as `source=testflight`; never merge it into `source=synthetic`.

### Safety outcomes

These require zero failures:

- wrong debtor or creditor;
- wrong principal or currency;
- reverse debt after repayment;
- hidden fractional residue;
- fictional automatic payment;
- missing or mismatched accepted document;
- unreachable pending cash action;
- sensitive lock-screen disclosure;
- disputed claim entering a confirmed balance;
- principal increase caused by time, delay, extension, or fee.

### Human-outcome planning thresholds

If the 222-person design is retained, its proposed thresholds may be used as planning stop rules only after review. They are not validated benchmarks or proof of safety:

- primary task completed unaided: at least 202/222;
- final mean stars: at least 3.8;
- final median stars: at least 4;
- 1–2-star users: no more than 30/222;
- ledger trust “Yes”: at least 167/222;
- relevant use during days 24–30: at least 127/222;
- no subgroup median below 3.

Analyze at the participant level. Attempts from one person are clustered and must not be treated as independent observations.

Ask after relevant events:

1. What were you trying to do?
2. Did the ledger end in the state you expected, and what did you verify?
3. What surprised or worried you?
4. Did anyone help, and how many attempts were needed?
5. Will you keep using it, retry, use paper/chat, or stop?

No synthetic or beta quotation may be published as a testimonial without the real participant’s separate informed permission.

## 11. Honest product positioning

Today the safest wording is:

> **Internal prototype. Not approved for recording real obligations or for any Sharia-compliance claim.**

After the false-state, consent, recovery, and privacy defects are fixed—but before independent approval—a neutral description may be:

> **Qarz-Qurs is a private tool for recording and confirming money obligations. It does not transfer funds, lend money, decide disputes, act as a court or collection authority, or certify that a transaction is Sharia-compliant.**

After the code and lifecycle gates pass—but before certification—the product may say it is **designed to support transparent principal-only, interest-free records**. It still must not use a certification claim.

If independent reviewers later approve a precise scope, the public claim must identify:

- the reviewing body;
- the reviewed product version;
- the reviewed flows and exclusions;
- the review date;
- the monetization model;
- the change-control and re-review policy.

## 12. Evidence and reproducibility

Artifacts used:

- [222-person synthetic report](./2026-07-29-222-user-longitudinal-simulation.md)
  - SHA-256 `d01d2a828e148115dd8cad34298c34bad6b803d5739dbb93ef88083911c26e5a`
- [222-person simulation workbook](../outputs/019fad77-711e-70d2-98fe-addc94f598c6/Qarz-Qurs-222-user-longitudinal-simulation.xlsx)
  - SHA-256 `ab1722e76aaaa39bd7a334f2e04d268abff9df46e7edca4c7a29eea135687808`
- [Full Sharia debt and loan audit](./2026-07-29-full-sharia-debt-loan-audit.md)
  - SHA-256 `025fad075d2d0355c9761927b048a0e09ba55a4ae1d07bc111ad07db219a3b11`

The combined report is tied to repository HEAD `4b4934e`. Before relying on it after code, configuration, legal-copy, feature-flag, notification, API, or deployment changes:

1. rerun the financial invariant checks;
2. regenerate or re-audit the client/server contract;
3. refresh the production configuration snapshot;
4. repeat the relevant Sharia and legal review;
5. keep synthetic and real study data separately versioned.

## 13. Final conclusion

The combined audit does not reject Qarz-Qurs’s purpose. Accurate private records, mutual confirmation, honorable repayment, evidence preservation, respite for hardship, and voluntary forgiveness can all protect people from injustice.

The present risk is that the interface can look trustworthy while the underlying system records something different. A visible direction label cannot cure an inverted backend relationship. A polished acceptance screen cannot cure a mismatched hash. A pleasant bundle preview cannot authorize silent replacement of property rights. A high modeled trust score cannot make an invisible ledger mutation true.

Therefore:

1. **Keep the narrow product concept as a hypothesis, not a validated business.**
2. **Stop the current release.**
3. **Fix financial truth before adding growth features.**
4. **Build hardship, privacy, dispute, evidence, and estate handling into the core.**
5. **Test the real system on physical devices.**
6. **Run staged real-user research with a justified sample size—222 only if that design is retained—after the safety gates.**
7. **Seek independent Hanafi/Islamic-finance and Uzbek legal approval before any Sharia claim.**

The final direction is not “add an Islamic label.” It is to make the software a just recorder: exact about rights, unable to profit from time, merciful in hardship, careful with dignity, and honest about what it can and cannot prove.
