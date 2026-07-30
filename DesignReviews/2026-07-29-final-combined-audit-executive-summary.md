# Qarz-Qurs — executive audit summary

_Re-analysis of the combined product, 222-person simulation, and Sharia audit · repository HEAD `4b4934e`_

Source: [full combined audit](./2026-07-29-final-combined-product-sharia-audit.md)

## Final answer

> **The narrow product concept remains plausible but unvalidated; the audited build is a NO-GO.**
>
> Do not release it publicly, use it with real external debts, or call it “Sharia-compliant,” “halal,” or an “Islamic loan app.” Internal sandbox work with fictional, reversible data may continue.

The decisive issue is not visual design or the absence of an interest screen. It is **financial truth**: the system can record, reverse, settle, replace, display, or evidence a financial right incorrectly.

## What the evidence really means

- The 222 personas are synthetic composites derived from 44 archetypes. Their 6,660 modeled user-days, ratings, reviews, trust, retention, and task results are hypotheses—not human research or testimonials.
- The synthetic result was already weak: mean **3.04/5**, only **85/222** primary tasks completed unaided, **75/222** low ratings, and **105/222** relevant use near day 30.
- More importantly, the simulation assumed that visible UI fixes also corrected the backend. The code audit showed that several of those assumptions were false.
- Therefore, the synthetic rating cannot validate the current build and should not be marketed or combined with future real-user data.
- The Sharia review is a product audit based on primary sources and institutional standards. It is not a fatwa or certification.
- Static code evidence proves risky code paths, not necessarily that the same incident has happened in production. Production configuration and binaries still require runtime verification.

The small `NET-01` count discrepancy—85 reported profiles versus 83 reconstructed tags—does not affect the release verdict.

## Seven reasons for the NO-GO

1. **Wrong debtor or creditor**

   The UI can show “I owe them,” while the backend records the creator as creditor.

2. **Repayment can create false debt**

   Generic `REPAY_EXACT` can generate an equal debt in the reverse direction after the first obligation is paid.

3. **Rights can be silently extinguished or replaced**

   Automatic netting records fictional payment allocations. Expense bundles can delete accepted source obligations and create new debtor-creditor relationships without everyone accepting the final schedule.

4. **Payment and FX truth is incomplete**

   iOS and backend payment contracts disagree. Required review-token and tender/FX terms are missing from the receiver’s experience, and cash recovery is not proven across relaunch, denied notifications, disputes, and device changes.

5. **UZS precision is inconsistent**

   The backend can create subunit UZS claims that the whole-unit iOS interface cannot faithfully show or settle. The [current ISO 4217 list](https://www.six-group.com/dam/download/financial-information/data-center/iso-currrency/lists/list-one.xml) gives UZS two minor units, while [Uzbekistan’s Central Bank distinguishes cash rounding from non-cash amounts](https://cbu.uz/ru/press_center/expert-explanation/134536/?mobile=Y). The proven defect is client/server/display/settlement inconsistency—not that every subunit UZS amount is inherently unlawful.

6. **Consent and evidence can misrepresent what was agreed**

   A person can read localized prose while accepting the hash of different English prose. Accepted documents are not reliably retrievable later, legal terms are incomplete/not server-enforced, and the iOS export omits settled history.

7. **The core Sharia contract model is missing**

   Qard, existing debt, sale price, expense reimbursement, and gift/contribution are not properly separated. There is no hard principal-only qard invariant, and the humane lifecycle—hardship, respite, waiver, dispute, privacy, and estate handling—is incomplete.

## Sharia baseline in plain language

- A cash qard returns equivalent principal only. Time, lateness, extension, fees, or indexation must not increase it.
- A claim is not a confirmed debt until the relevant party accepts it or a competent authority resolves it.
- The app must record the exact parties, cause, amount, currency, term, and document truthfully.
- Genuine hardship requires respite without increasing the debt; voluntary waiver should be supported.
- A gift, sadaqah, pledge, community contribution, and shared expense are not interchangeable with debt.
- Currency conversion needs exact contemporaneous terms and specialist controls.
- Privacy, dignity, evidence, and estate rights are part of the product’s religious responsibility.

No interest, APR, compounding, or late-fee engine was found. That is a good foundation, but **“no interest feature” is not the same as Sharia compliance**.

## What is worth keeping

- The idea of a private ledger rather than a lending or money-transfer service.
- The dedicated qard flow in which the lender and borrower confirm the declared handover before principal exists; the app must not claim this independently proves cash movement.
- Explicit participant acceptance and immutable history.
- Original-currency records.
- Two-sided cash confirmation after its API/recovery defects are fixed.
- Equal/custom expense-share previews.
- App lock, privacy shield, encryption, visible errors, and preservation of counterparty evidence during account deletion.
- The absence of public debtor scoring, a debt marketplace, automatic heir liability, and monetary late penalties.

## Best initial market hypothesis

After the financial model is repaired, the narrowest promising scope is:

> **Private connected family/friend obligations, principal-only qard, and accepted shared-expense reimbursement.**

The synthetic study suggested its strongest fit around family loans, proof/privacy cases, and students. It suggested poor fit for micro-retail daftar, workplace collections, and mahalla/to‘y/community funds.

Community gifts, pledges, sadaqah, dues, and pooled funds should either receive a separate non-debt model or be explicitly out of scope.

## Minimum action plan

One priority is tightened from the long audit: because the proposed beta lasts 30 days and involves real obligations, minimum hardship, dispute, waiver, and privacy controls belong **before the beta**, not only before public release.

### Now

1. Disable generic pair debt creation until direction is correct.
2. Remove generic `REPAY_EXACT`.
3. Turn off automatic netting.
4. Disable bundle finalization.
5. Disable cross-currency payment/consolidation.
6. Stop nominated-payer auto-acceptance.
7. Make no Sharia/halal marketing claim.

### Before any external beta with real obligations

1. Separate existing debt, qard, expense reimbursement, and gift/contribution.
2. Enforce debtor, creditor, principal, cause, reviewed currency precision/settlement, and acceptance invariants in the backend.
3. Make ordinary repayment close the debt without creating another debt.
4. Use one versioned client/server payment contract.
5. Hash, store, retrieve, and export the exact document the user reads.
6. Enforce current transaction terms server-side.
7. Provide complete open-and-settled history.
8. Pass both directions through create → accept → pay → notify → export.
9. Pass physical-device cash tests across relaunch, denied APNs, expiry, dispute, and second device.
10. Add consented study capture before recruiting real users.
11. Add private hardship and no-increase respite, and pause reminders/escalation during hardship or dispute.
12. Distinguish payment, partial/full waiver, correction, and dispute outcomes.
13. Use participant-only detail, generic push previews, a real server-side mute, and auditable staff access.
14. Add optional expense evidence and require a nominated payer to confirm actual payment.

### Before a Muslim-oriented public release

1. Enforce principal-only qard with no increase for time, delay, extension, fee, or indexation.
2. Complete the pre-beta hardship, installment, waiver, dispute, correction, and privacy controls for production scale.
3. Audit group/admin disclosure, staff purpose limits, redaction, access logs, and retention.
4. Add estate representatives and prohibit automatic personal liability for heirs.
5. Obtain written approval of the exact production version from a qualified Hanafi jurist, Islamic-finance specialist, Uzbek counsel, and privacy/security reviewer.

The safest v1 does not need to automate every advanced case. FX, bundles, community pools, aggressive escalation, guarantee, collateral, and debt transfer can remain disabled or explicitly out of scope. Rare dispute and estate cases may use a reviewed manual process until automation is justified.

## Real-beta gate

A staged real-user beta can begin only after the listed safety gates and minimum hardship, dispute, waiver, and privacy controls pass. The number 222 is a planning choice from the synthetic exercise, not a power-justified requirement; use it only if the research design justifies it.

- no P0 issue remains;
- both debt directions are correct end to end;
- repayment never creates reverse debt;
- principal never grows;
- no automatic fictional payment or unaccepted replacement occurs;
- all currency amounts are representable and payable;
- consent document, hash, storage, retrieval, and export are identical;
- cash actions remain recoverable after relaunch and device/notification changes;
- disputed claims stay outside confirmed balances;
- notification previews reveal no sensitive debt fact.

Safety failures must trigger a **zero-tolerance stop rule**; that does not prove zero residual risk. Real beta data must use informed consent, include dropouts and unedited exits, compensate independently of positive feedback, and remain separate from `source=synthetic`.

## Product wording

Today:

> **Internal prototype. Not approved for recording real obligations or for any Sharia-compliance claim.**

After the core truth, consent, recovery, and privacy defects are fixed—but before independent approval—a neutral description may be:

> **Qarz-Qurs is a private tool for recording and confirming money obligations. It does not transfer funds, lend money, decide disputes, act as a court or collection authority, or certify that a transaction is Sharia-compliant.**

## Bottom line

Qarz-Qurs does not need another layer of polish first. It needs a smaller, truthful core.

Keep the narrow concept as a hypothesis. Stop the release. Fix the ledger invariants. Add mercy and privacy to the lifecycle. Prove the production system on real devices. Then run staged consented research and seek independent Sharia and Uzbek legal approval.
