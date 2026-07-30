# Qarz-Qurs — 44-user longitudinal simulation

_2026-07-29 · current HEAD `4b4934e` · build 1.0.0 (45) · fixed seed `440729`_

> **SYNTHETIC PRE-MORTEM — NOT REAL USER RESEARCH.** All 44 people, daily events, ratings, and reviews below are fictional composites. They are useful for finding risks and preparing a TestFlight study; they are not testimonials, retention predictions, or evidence that real users like or dislike Qarz-Qurs.

## Outcome

**Release verdict: HOLD before a 44-person external beta.** The score is not the reason. Two pre-test gates fail independently of sentiment: the live legal version does not match the submission gate, and the trust-critical cash confirmation recovery flow has not passed an authenticated build-45 real-device test. Release telemetry is also absent, so the app cannot itself produce the requested honest longitudinal evidence.

| Metric | Synthetic result | Pre-registered target |
|---|---:|---:|
| Participants | 44 fictional composites | 44 |
| First value by day 7 | 41/44 (93%) | ≥40/44 primary task overall |
| New installers reaching first value by day 7 | 17/20 | ≥17/20 |
| Returned during days 2–7 | 41/44 | ≥31/44 |
| Used during days 24–30 | 26/44 | ≥25/44 |
| Meaningful task completion | 274.0/398 (69%) | ≥40/44 complete primary task unaided in the real study |
| Final/exit stars | mean 2.89, median 3.0 | mean ≥3.8, median ≥4.0 |
| 1–2 star users | 16/44 | ≤6/44 |
| Would trust ledger: Yes | 34/44 | ≥33/44 |

Correctness and recoverability gates override all averages. A pleasant rating cannot cancel one unreachable pending cash action, wrong legal agreement, reversed debt, or inaccessible protected flow.

## Current-build correction

- Pair debt direction is now explicit and always visible. The old static/inverted-direction criticism is stale.
- MyID is deferred until a protected action; it no longer blocks merely entering the app.
- UZS input, overpayment protection, VoiceOver announcements, text scaling, balance search/sort, overdue state, receipts, mute/archive, and localization were substantially remediated.
- The July 28 “cash inbox route missing” note is stale at route level: a live unauthenticated probe now returns 401, not 404. The authenticated contract and full two-device lifecycle still require real-device proof.

## Week and month ratings

| Stars | Day 7 | Final/exit |
|---:|---:|---:|
| 5 ★★★★★ | 10 | 3 |
| 4 ★★★★☆ | 8 | 9 |
| 3 ★★★☆☆ | 12 | 16 |
| 2 ★★☆☆☆ | 11 | 12 |
| 1 ★☆☆☆☆ | 3 | 4 |

## Segment results

| Scenario family | Users | Avg stars | D7 activation | D7 return | D30 relevant use | Task success |
|---|---:|---:|---:|---:|---:|---:|
| Micro-retail daftar credit | 4 | 2.25 | 100% | 100% | 100% | 40% |
| Family and relative loans | 4 | 4.25 | 100% | 75% | 75% | 85% |
| Friends, meals, and trips | 4 | 3.50 | 100% | 100% | 50% | 83% |
| Household, rent, and utilities | 4 | 3.00 | 100% | 100% | 25% | 68% |
| Workplace loans and collections | 4 | 2.25 | 100% | 100% | 25% | 44% |
| Freelancer and business receivables | 4 | 2.50 | 100% | 100% | 50% | 63% |
| Mahalla, to‘y, and community collections | 4 | 1.50 | 75% | 100% | 50% | 31% |
| Migrant and multi-currency family money | 4 | 2.50 | 75% | 75% | 25% | 62% |
| Students and campus expenses | 4 | 4.00 | 100% | 100% | 100% | 91% |
| Proof, privacy, and conflict | 4 | 2.75 | 75% | 75% | 75% | 77% |
| Power, accessibility, and high-frequency use | 4 | 3.25 | 100% | 100% | 75% | 78% |

## Highest-priority findings

| ID | Severity | Finding | Fictional users hit | Evidence status |
|---|---|---|---:|---|
| REL-01 | BLOCKER | Cash confirmation recovery after relaunch/device change is not proven | 19/44 | Route exists; authenticated end-to-end behavior unverified |
| LEGAL-01 | BLOCKER | Live required legal version differs from the submission gate | 0/44 | Live verified |
| OBS-01 | HIGH | TestFlight has no release analytics or in-app study capture | 0/44 | Code verified |
| FIT-01 | HIGH | Records require registered, verified counterparties | 28/44 | Code verified |
| FIT-02 | HIGH | No fund/pool model for mahalla, to‘y, or community collections | 0/44 | Current product model verified |
| FIT-03 | HIGH | Group debt supports members owing the creator only | 1/44 | Code verified |
| FIT-04 | HIGH | Invite codes do not redeem into a relationship | 12/44 | Code and shipped-copy verified |
| ID-01 | HIGH | MyID is deferred, but still gates every core financial action | 9/44 | Code verified; intended policy |
| A11Y-01 | HIGH | MyID accessibility needs a real-device alternative-path test | 2/44 | Synthetic risk; SDK behavior not proven here |
| EFF-01 | HIGH | No recurring entry, repeat-last, or template flow | 11/44 | Repository search verified |
| EFF-02 | HIGH | No CSV/Excel import for an existing daftar | 6/44 | Repository search verified |
| FLOW-01 | HIGH | No creditor-side record-received or collect-all action | 11/44 | Code verified |
| EFF-03 | HIGH | No first-class debtor reminder/nudge workflow | 7/44 | Repository search verified |
| NET-01 | HIGH | No offline write queue for ledger mutations | 16/44 | Code architecture verified |

The legal-version and observability gates may show zero affected fictional users because they are release/configuration facts, not invented diary events.

## What the current app does well

- **STR-01:** The pair form states “they owe me” versus “I owe them” before saving.
- **STR-02:** Uzbek Latin, Russian, and English localization feels deliberate.
- **STR-03:** Equal/custom split previews make shared expenses understandable.
- **STR-04:** Multi-currency balances keep UZS and USD distinct.
- **STR-05:** Two-sided cash confirmation is a strong trust principle.
- **STR-06:** MyID is deferred until a protected financial action.
- **STR-07:** App lock, privacy shield, and explicit legal states support trust.
- **STR-08:** The product honestly says it records cash and does not transfer money.
- **STR-09:** Errors and partial loads are surfaced instead of silently lying.
- **STR-10:** Pair, group, custom-split, and bundle flows cover connected social groups well.

## Pre-release order

1. Deploy and verify the approved legal document version; reconcile public policy, binary copy, and server response.
2. Run a 4–6-person, two-account physical-device smoke: OTP, MyID, limited contacts, APNs allowed/denied, cash create/confirm/cancel/dispute, relaunch, second device, Face ID lifecycle, export, and account deletion.
3. Add privacy-consented study capture or use an external diary form. `Analytics.track` is DEBUG-only, so TestFlight currently cannot produce the requested daily evidence.
4. Fix any correctness/recoverability failure before sentiment testing.
5. Run the actual 44-person beta with fixed compensation unrelated to positive feedback, anonymous exit surveys, and all dropouts included.

## Bias-resistant real study prompts

After each relevant event, ask only:

1. What were you trying to do?
2. Did the ledger end in the state you expected? What did you check?
3. What, if anything, surprised or worried you?
4. Did anyone help you? How many attempts did it take?
5. What will you do next: keep using, retry, use paper/chat, or stop?

At day 7 and day 30 collect the anchored 1–5 rating, ledger trust (Yes/Maybe/No), continuation intent, the single most important change, and an unedited review. Store those rows as `source=testflight`; never merge them into `source=synthetic` aggregates.

## Method

- Coverage design: 11 money-situation families × 4 variants, not a claim about Uzbekistan’s population.
- Cross-cuts: 20 new installers, 12 invited counterparties, 12 returning accounts; 24 Uzbek Latin, 5 Cyrillic-preferring, 11 Russian, 4 English; 10 high-, 22 medium-, and 12 low-frequency users; six accessibility cases.
- Duration: 30 complete rows per user, including non-use and post-dropout days; 1,320 user-day rows total.
- Evidence labels keep code/live facts, declared scope, and fictional reaction separate.
- Ratings are derived only from each fictional diary before cohort synthesis. They are not tuned to a preferred distribution.
- No synthetic task time is reported as human time; the study records attempts, assistance, results, and recovery.

## All 44 synthetic reviews

### SYN-001 — Akmal, 45 — 2/5 ★★☆☆☆

_Micro-retail daftar credit · Uzbek Latin · New installer · Retained through days 24–30_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Akmal opened the app on 9 days and completed 4 of 9 meaningful task attempts. The direction control is finally clear, but a ledger that only accepts app users still cannot replace the notebook under my counter. What worked: Uzbek Latin, Russian, and English localization feels deliberate. Errors and partial loads are surfaced instead of silently lying. Main observed risk: Records require registered, verified counterparties. One change before re-release: Let me add a private name-only customer, then invite them later.

- Day 7: 2/5
- Final/exit: 2/5
- Task completion: 4/9
- Trust ledger: Yes; continue: Maybe; recommend: 3/10
- Observed issue IDs: ID-01, FIT-04, NET-01, EFF-02, FIT-01

### SYN-002 — Aziza, 31 — 2/5 ★★☆☆☆

_Micro-retail daftar credit · Uzbek Latin · New installer · Retained through days 24–30_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Aziza opened the app on 7 days and completed 2 of 7 meaningful task attempts. I can see what each buyer owes, yet rebuilding the same instalment every week and manually chasing it turns the app into extra work. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Add repeat-last plus an opt-in due reminder.

- Day 7: 2/5
- Final/exit: 2/5
- Task completion: 2/7
- Trust ledger: Maybe; continue: Maybe; recommend: 2/10
- Observed issue IDs: FIT-01, FIT-04, FLOW-01, EFF-01, EFF-02

### SYN-003 — Elyor, 42 — 2/5 ★★☆☆☆

_Micro-retail daftar credit · Uzbek Latin · Invited counterparty · Retained through days 24–30_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Elyor opened the app on 8 days and completed 3 of 8 meaningful task attempts. The screens look safer than my spreadsheet, but there is no realistic first day when forty old balances must be typed one by one. What worked: Errors and partial loads are surfaced instead of silently lying. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Import a reviewed CSV with a preview before committing.

- Day 7: 3/5
- Final/exit: 2/5
- Task completion: 3/8
- Trust ledger: Yes; continue: Maybe; recommend: 3/10
- Observed issue IDs: NET-01, FIT-04, FLOW-01, EFF-01, EFF-02, FIT-01

### SYN-004 — Gulbahor, 58 — 3/5 ★★★☆☆

_Micro-retail daftar credit · Uzbek (Cyrillic-preferred) · New installer · Retained through days 24–30_

This is an English rendering of a fictional Uzbek (Cyrillic-preferred) diary, not a human quote. Across 30 modeled days, Gulbahor opened the app on 6 days and completed 3 of 6 meaningful task attempts. Large text helps, but Latin-only Uzbek, weak data, and customers without accounts stack three barriers before I can record a sale. What worked: MyID is deferred until a protected financial action. The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: Invite codes do not redeem into a relationship. One change before re-release: Support a durable offline draft and a Cyrillic-friendly path.

- Day 7: 3/5
- Final/exit: 3/5
- Task completion: 3/6
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: LANG-01, FIT-04, FLOW-01, NET-01, EFF-02

### SYN-005 — Gavhar, 29 — 4/5 ★★★★☆

_Family and relative loans · Uzbek Latin · New installer · Retained through days 24–30_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Gavhar opened the app on 14 days and completed 11 of 14 meaningful task attempts. Seeing exactly who owes whom reduces awkwardness. The acceptance ceremony still feels heavy for a small family favour. What worked: MyID is deferred until a protected financial action. Errors and partial loads are surfaced instead of silently lying. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Offer a private note first, with mutual acceptance as an optional upgrade.

- Day 7: 3/5
- Final/exit: 4/5
- Task completion: 11/14
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: FIT-01, NET-01, REL-01

### SYN-006 — Doniyor, 34 — 4/5 ★★★★☆

_Family and relative loans · Russian · Invited counterparty · Retained through days 24–30_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Doniyor opened the app on 15 days and completed 13 of 15 meaningful task attempts. Two-sided cash confirmation is the right idea. I need to know that the request will still be reachable after both phones close the app. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Prove the pending-cash inbox across relaunch and two devices.

- Day 7: 3/5
- Final/exit: 4/5
- Task completion: 13/15
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: FIT-01, REL-01

### SYN-007 — Charos, 40 — 5/5 ★★★★★

_Family and relative loans · Uzbek Latin · New installer · Retained through days 24–30_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Charos opened the app on 5 days and completed 5 of 5 meaningful task attempts. Deferred MyID is better than blocking sign-in, but the protected-action handoff still asks my mother to complete the hardest step at the most stressful moment. What worked: Errors and partial loads are surfaced instead of silently lying. MyID is deferred until a protected financial action. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Add an assisted, accessible identity recovery path.

- Day 7: 5/5
- Final/exit: 5/5
- Task completion: 5/5
- Trust ledger: Yes; continue: Yes; recommend: 10/10
- Observed issue IDs: NET-01, REL-01

### SYN-008 — Barno, 31 — 4/5 ★★★★☆

_Family and relative loans · Russian · Invited counterparty · Occasional / lapsed late_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Barno opened the app on 7 days and completed 6 of 7 meaningful task attempts. The history is calmer than a chat argument, but I still want a clear correction and exit process that preserves evidence without keeping the relationship active. What worked: MyID is deferred until a protected financial action. The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Design a mutual correction/write-off path with an audit trail.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 6/7
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: REL-01, NET-01

### SYN-009 — Timur, 30 — 3/5 ★★★☆☆

_Friends, meals, and trips · Uzbek Latin · New installer · Occasional / lapsed late_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Timur opened the app on 14 days and completed 11 of 14 meaningful task attempts. Custom split preview is excellent when everyone is already connected. Waiting for six people to install, sync, and verify is not a restaurant-table flow. What worked: MyID is deferred until a protected financial action. Equal/custom split previews make shared expenses understandable. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Allow a temporary split before every participant joins.

- Day 7: 4/5
- Final/exit: 3/5
- Task completion: 11/14
- Trust ledger: Maybe; continue: Maybe; recommend: 5/10
- Observed issue IDs: FIT-01, REL-01

### SYN-010 — Laylo, 25 — 4/5 ★★★★☆

_Friends, meals, and trips · English · New installer · Retained through days 24–30_

This is an English rendering of a fictional English diary, not a human quote. Across 30 modeled days, Laylo opened the app on 8 days and completed 7 of 8 meaningful task attempts. The pair flow is the strongest fit in the app: direction, amounts, and cash status are easy to scan. I would keep using it if recovery notifications prove reliable. What worked: MyID is deferred until a protected financial action. Equal/custom split previews make shared expenses understandable. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Finish and demonstrate end-to-end cash recovery.

- Day 7: 3/5
- Final/exit: 4/5
- Task completion: 7/8
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: FIT-01, REL-01

### SYN-011 — Otabek, 40 — 4/5 ★★★★☆

_Friends, meals, and trips · Uzbek Latin · Invited counterparty · Occasional / lapsed late_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Otabek opened the app on 6 days and completed 5 of 6 meaningful task attempts. Bundles make a real trip understandable, but deposits and refunds still require knowing which debt mode maps to the human situation. What worked: MyID is deferred until a protected financial action. Equal/custom split previews make shared expenses understandable. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Provide a trip preset with plain-language consequences.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 5/6
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: REL-01

### SYN-012 — Mohira, 40 — 3/5 ★★★☆☆

_Friends, meals, and trips · Russian · Returning account · Retained through days 24–30_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Mohira opened the app on 19 days and completed 16 of 19 meaningful task attempts. Groups and split previews save arguments. One missed confirmation can leave the whole office unsure whether the cash handover is still pending. What worked: Equal/custom split previews make shared expenses understandable. Pair, group, custom-split, and bundle flows cover connected social groups well. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Make pending confirmation state durable and obvious.

- Day 7: 4/5
- Final/exit: 3/5
- Task completion: 16/19
- Trust ledger: Maybe; continue: Maybe; recommend: 5/10
- Observed issue IDs: FIT-01, REL-01

### SYN-013 — Dilnoza, 19 — 3/5 ★★★☆☆

_Household, rent, and utilities · Uzbek Latin · New installer · Occasional / lapsed late_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Dilnoza opened the app on 9 days and completed 6 of 9 meaningful task attempts. The monthly record works and the math is clear, but retyping the same people, title, and amount pattern every month is needless friction. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Add recurring rent and a copy-previous-month action.

- Day 7: 3/5
- Final/exit: 3/5
- Task completion: 6/9
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: EFF-01, FIT-01

### SYN-014 — Umid, 41 — 3/5 ★★★☆☆

_Household, rent, and utilities · Uzbek Latin · New installer · Occasional / lapsed late_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Umid opened the app on 9 days and completed 6 of 9 meaningful task attempts. Acceptance and exact shares help trust, but repeated school and medical costs need templates and a respectful reminder rather than another manual chat. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Add reusable categories and consent-based reminders.

- Day 7: 4/5
- Final/exit: 3/5
- Task completion: 6/9
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: NET-01, FIT-01, EFF-01

### SYN-015 — Raʼno, 55 — 2/5 ★★☆☆☆

_Household, rent, and utilities · Uzbek (Cyrillic-preferred) · Invited counterparty · Dormant after week 2_

This is an English rendering of a fictional Uzbek (Cyrillic-preferred) diary, not a human quote. Across 30 modeled days, Raʼno opened the app on 4 days and completed 1 of 4 meaningful task attempts. The totals are readable at large text, yet dozens of residents and monthly repetition make registered-only entry impractical. What worked: Errors and partial loads are surfaced instead of silently lying. Main observed risk: MyID is deferred, but still gates every core financial action. One change before re-release: Support batch recurring charges for invited or placeholder residents.

- Day 7: 2/5
- Final/exit: 2/5
- Task completion: 1/4
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: ID-01, NET-01

### SYN-016 — Nilufar, 37 — 4/5 ★★★★☆

_Household, rent, and utilities · Uzbek Latin · Returning account · Retained through days 24–30_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Nilufar opened the app on 9 days and completed 8 of 9 meaningful task attempts. When I return, the balance view is calm and clear. I will not build a habit if a missed push means I have to hunt for a pending action. What worked: Uzbek Latin, Russian, and English localization feels deliberate. Equal/custom split previews make shared expenses understandable. Main observed risk: Records require registered, verified counterparties. One change before re-release: Validate APNs-denied and foreground-refresh recovery.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 8/9
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: EFF-01, FIT-01

### SYN-017 — Jamshid, 44 — 2/5 ★★☆☆☆

_Workplace loans and collections · Russian · New installer · Retained through days 24–30_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Jamshid opened the app on 9 days and completed 3 of 9 meaningful task attempts. A group is convenient, but sometimes I owe several workers and the group-debt shape only represents them owing me. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Support both group debt directions or state this use case is out of scope.

- Day 7: 2/5
- Final/exit: 2/5
- Task completion: 3/9
- Trust ledger: Maybe; continue: Maybe; recommend: 2/10
- Observed issue IDs: FIT-03, EFF-03, FLOW-01, FIT-01, FIT-04

### SYN-018 — Sherali, 33 — 2/5 ★★☆☆☆

_Workplace loans and collections · Uzbek Latin · New installer · Dormant after week 2_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Sherali opened the app on 4 days and completed 1 of 4 meaningful task attempts. Collect-only is understandable after reading it, but the full workflow feels contractual for a routine advance. What worked: MyID is deferred until a protected financial action. Errors and partial loads are surfaced instead of silently lying. Main observed risk: Records require registered, verified counterparties. One change before re-release: Create a workplace-advance preset with the correct direction.

- Day 7: 2/5
- Final/exit: 2/5
- Task completion: 1/4
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: FIT-01, NET-01, FIT-04, EFF-03

### SYN-019 — Nodira, 35 — 3/5 ★★★☆☆

_Workplace loans and collections · Uzbek Latin · Invited counterparty · Occasional / lapsed late_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Nodira opened the app on 9 days and completed 6 of 9 meaningful task attempts. Search and group totals help, but I still have to remind people outside the app and cannot mark received cash from my side. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Add a receiver-authorized record-received flow and safe nudges.

- Day 7: 4/5
- Final/exit: 3/5
- Task completion: 6/9
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: EFF-03, FLOW-01, FIT-01

### SYN-020 — Mansur, 56 — 2/5 ★★☆☆☆

_Workplace loans and collections · Russian · Returning account · Occasional / lapsed late_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Mansur opened the app on 5 days and completed 2 of 5 meaningful task attempts. The ledger is more legible than a group chat, but language fallback and verification make me depend on a younger colleague. What worked: Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Invite codes do not redeem into a relationship. One change before re-release: Offer Uzbek Cyrillic and test the protected flow with older users.

- Day 7: 3/5
- Final/exit: 2/5
- Task completion: 2/5
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: FIT-04, EFF-03, FLOW-01

### SYN-021 — Rustam, 36 — 2/5 ★★☆☆☆

_Freelancer and business receivables · Uzbek Latin · New installer · Dormant after week 2_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Rustam opened the app on 6 days and completed 3 of 6 meaningful task attempts. Due dates and explicit direction finally match my work. Clients who will not install Qarz-Qurs remain invisible, so this cannot be my only receivables record. What worked: Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: MyID is deferred, but still gates every core financial action. One change before re-release: Allow private client entries with optional later claiming.

- Day 7: 3/5
- Final/exit: 2/5
- Task completion: 3/6
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: ID-01, EXP-01

### SYN-022 — Sabina, 26 — 3/5 ★★★☆☆

_Freelancer and business receivables · Russian · Invited counterparty · Occasional / lapsed late_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Sabina opened the app on 11 days and completed 8 of 11 meaningful task attempts. The receipt and acceptance language are reassuring. A local fallback export must never look complete when the server feed is capped. What worked: MyID is deferred until a protected financial action. The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Ship a complete, filterable server statement with scope and date range.

- Day 7: 4/5
- Final/exit: 3/5
- Task completion: 8/11
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: FLOW-01, EXP-01, REL-01, FIT-01

### SYN-023 — Madina, 40 — 3/5 ★★★☆☆

_Freelancer and business receivables · Russian · Returning account · Retained through days 24–30_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Madina opened the app on 9 days and completed 6 of 9 meaningful task attempts. The first student is easy; repeating the same fee for every month and every family is where the app loses me. What worked: Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Add recurring invoices and one-tap repeat.

- Day 7: 3/5
- Final/exit: 3/5
- Task completion: 6/9
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: FIT-01, FLOW-01, EXP-01, REL-01

### SYN-024 — Davron, 33 — 2/5 ★★☆☆☆

_Freelancer and business receivables · Uzbek Latin · Returning account · Retained through days 24–30_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Davron opened the app on 14 days and completed 8 of 14 meaningful task attempts. Search is useful, but a hard two-hundred-row ceiling makes totals and exports dangerous for exactly the account that needs them most. What worked: Uzbek Latin, Russian, and English localization feels deliberate. The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Paginate the full ledger and prove export completeness.

- Day 7: 3/5
- Final/exit: 2/5
- Task completion: 8/14
- Trust ledger: Maybe; continue: Maybe; recommend: 2/10
- Observed issue IDs: FIT-01, FLOW-01, EXP-01, REL-01

### SYN-025 — Malika, 32 — 1/5 ★☆☆☆☆

_Mahalla, to‘y, and community collections · Uzbek Latin · New installer · Occasional / lapsed late_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Malika opened the app on 4 days and completed 1 of 4 meaningful task attempts. People are willing to contribute, but calling the pool a debt changes the social meaning and the non-users cannot be recorded. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Invite codes do not redeem into a relationship. One change before re-release: Create a contribution pool with pledged, paid, and remaining states.

- Day 7: 1/5
- Final/exit: 1/5
- Task completion: 1/4
- Trust ledger: Yes; continue: No; recommend: 1/10
- Observed issue IDs: ID-01, FIT-04, EFF-01

### SYN-026 — Feruza, 55 — 1/5 ★☆☆☆☆

_Mahalla, to‘y, and community collections · Uzbek (Cyrillic-preferred) · Invited counterparty · Retained through days 24–30_

This is an English rendering of a fictional Uzbek (Cyrillic-preferred) diary, not a human quote. Across 30 modeled days, Feruza opened the app on 9 days and completed 2 of 9 meaningful task attempts. I need forty households every month, not forty verified chats. Manual reminders and payer-only settlement do not match collection work. What worked: Errors and partial loads are surfaced instead of silently lying. Main observed risk: Invite codes do not redeem into a relationship. One change before re-release: Build a community collection flow with repeat schedules.

- Day 7: 2/5
- Final/exit: 1/5
- Task completion: 2/9
- Trust ledger: Maybe; continue: Maybe; recommend: 0/10
- Observed issue IDs: ID-01, A11Y-01, LANG-01, NET-01, EFF-03, FIT-04

### SYN-027 — Zarina, 23 — 2/5 ★★☆☆☆

_Mahalla, to‘y, and community collections · Uzbek Latin · Returning account · Retained through days 24–30_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Zarina opened the app on 10 days and completed 4 of 10 meaningful task attempts. The app is precise, but a gift ledger is not the same as a debt contract. I need family-friendly words and guests who can stay offline. What worked: Uzbek Latin, Russian, and English localization feels deliberate. Errors and partial loads are surfaced instead of silently lying. Main observed risk: Records require registered, verified counterparties. One change before re-release: Add a private gift/reciprocity ledger type.

- Day 7: 2/5
- Final/exit: 2/5
- Task completion: 4/10
- Trust ledger: Maybe; continue: Maybe; recommend: 2/10
- Observed issue IDs: FIT-01, EFF-02, EFF-01, FLOW-01, EFF-03, NET-01

### SYN-028 — Maftuna, 57 — 2/5 ★★☆☆☆

_Mahalla, to‘y, and community collections · Uzbek (Cyrillic-preferred) · Returning account · Occasional / lapsed late_

This is an English rendering of a fictional Uzbek (Cyrillic-preferred) diary, not a human quote. Across 30 modeled days, Maftuna opened the app on 6 days and completed 2 of 6 meaningful task attempts. The current model can show amounts but not the meaning of pledged, received, and distributed funds. I would not force donors into debt language. No product strength was reached before the modeled blocker. Main observed risk: Records require registered, verified counterparties. One change before re-release: Explicitly exclude charity or add an accountable fund model.

- Day 7: 2/5
- Final/exit: 2/5
- Task completion: 2/6
- Trust ledger: Maybe; continue: No; recommend: 2/10
- Observed issue IDs: FIT-01, LANG-01, EFF-02, EFF-01, FLOW-01, EFF-03

### SYN-029 — Sardor, 25 — 3/5 ★★★☆☆

_Migrant and multi-currency family money · Uzbek Latin · New installer · Retained through days 24–30_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Sardor opened the app on 12 days and completed 7 of 10 meaningful task attempts. Separate currencies are clear and useful. The app correctly says it does not send money, but recovery must work across time zones and unreliable pushes. What worked: Errors and partial loads are surfaced instead of silently lying. Multi-currency balances keep UZS and USD distinct. Main observed risk: Invite codes do not redeem into a relationship. One change before re-release: Prove multi-device pending cash recovery and notification fallback.

- Day 7: 5/5
- Final/exit: 3/5
- Task completion: 7/10
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: NET-01, FIT-04

### SYN-030 — Sergey, 46 — 3/5 ★★★☆☆

_Migrant and multi-currency family money · Russian · Invited counterparty · Occasional / lapsed late_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Sergey opened the app on 8 days and completed 4 of 7 meaningful task attempts. Russian copy and multi-currency balances are strong. The flow still assumes every relative has a +998 account and MyID-ready device. What worked: MyID is deferred until a protected financial action. Multi-currency balances keep UZS and USD distinct. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Make counterparty eligibility visible before a long form.

- Day 7: 4/5
- Final/exit: 3/5
- Task completion: 4/7
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: FIT-01, REL-01, FIT-04

### SYN-031 — Sitora, 24 — 1/5 ★☆☆☆☆

_Migrant and multi-currency family money · English · New installer · Blocked before first value_

This is an English rendering of a fictional English diary, not a human quote. Across 30 modeled days, Sitora opened the app on 2 days and completed 0 of 2 meaningful task attempts. The app tells me the rule, but I cannot create an account with my number. That is a market exclusion, not a one-star bug hidden inside the product. No product strength was reached before the modeled blocker. Main observed risk: Sign-in is limited to +998. One change before re-release: Disclose +998-only eligibility before download and do not count me as an in-scope failure.

- Day 7: 1/5
- Final/exit: 1/5
- Task completion: 0/2
- Trust ledger: Yes; continue: No; recommend: 1/10
- Observed issue IDs: PHONE-01

### SYN-032 — Aziz, 45 — 3/5 ★★★☆☆

_Migrant and multi-currency family money · Russian · Invited counterparty · Occasional / lapsed late_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Aziz opened the app on 12 days and completed 7 of 10 meaningful task attempts. The currency handling is careful, but an unsaved roadside entry is worse than paper. I need an explicit offline draft, never a fake success. What worked: Multi-currency balances keep UZS and USD distinct. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Queue encrypted offline drafts with visible sync state.

- Day 7: 4/5
- Final/exit: 3/5
- Task completion: 7/10
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: ID-01, REL-01, NET-01, FIT-04

### SYN-033 — Oybek, 18 — 4/5 ★★★★☆

_Students and campus expenses · Uzbek Latin · New installer · Retained through days 24–30_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Oybek opened the app on 15 days and completed 14 of 15 meaningful task attempts. The design feels serious for tiny debts. Friends install only if value appears before a long verification and contact-sync loop. What worked: MyID is deferred until a protected financial action. Equal/custom split previews make shared expenses understandable. Main observed risk: Records require registered, verified counterparties. One change before re-release: Let a student record a private IOU and invite later.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 14/15
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: FIT-01

### SYN-034 — Kamron, 21 — 4/5 ★★★★☆

_Students and campus expenses · Uzbek Latin · New installer · Retained through days 24–30_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Kamron opened the app on 14 days and completed 13 of 14 meaningful task attempts. When the group already exists, equal and custom splits are fast and understandable. The invite loop is the real first-use tax. What worked: MyID is deferred until a protected financial action. Equal/custom split previews make shared expenses understandable. Main observed risk: Records require registered, verified counterparties. One change before re-release: Make one invite create a redeemable relationship.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 13/14
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: FIT-01

### SYN-035 — Mohinur, 22 — 3/5 ★★★☆☆

_Students and campus expenses · Uzbek Latin · New installer · Retained through days 24–30_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Mohinur opened the app on 9 days and completed 6 of 9 meaningful task attempts. The SwiftUI labels are much better, but the MyID camera handoff is still the part that must be proven on a physical phone, not assumed from code. What worked: Uzbek Latin, Russian, and English localization feels deliberate. MyID is deferred until a protected financial action. Main observed risk: Records require registered, verified counterparties. One change before re-release: Pass a VoiceOver identity and recovery test before beta.

- Day 7: 2/5
- Final/exit: 3/5
- Task completion: 6/9
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: ID-01, A11Y-01, FIT-01

### SYN-036 — Behruz, 23 — 5/5 ★★★★★

_Students and campus expenses · Uzbek Latin · Invited counterparty · Retained through days 24–30_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Behruz opened the app on 15 days and completed 15 of 15 meaningful task attempts. Group expenses fit purchases, but membership dues are recurring collections rather than debts. The workaround creates the wrong mental model. What worked: MyID is deferred until a protected financial action. Equal/custom split previews make shared expenses understandable. Main observed risk: No recurrent blocker in this modeled path. One change before re-release: Add a lightweight dues/collection preset.

- Day 7: 5/5
- Final/exit: 5/5
- Task completion: 15/15
- Trust ledger: Yes; continue: Yes; recommend: 10/10
- Observed issue IDs: none

### SYN-037 — Bakhtiyor, 55 — 3/5 ★★★☆☆

_Proof, privacy, and conflict · Russian · Returning account · Retained through days 24–30_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Bakhtiyor opened the app on 7 days and completed 4 of 6 meaningful task attempts. The app now states more facts and timestamps, but release legal version drift and a fallback export are unacceptable for evidence claims. What worked: Uzbek Latin, Russian, and English localization feels deliberate. App lock, privacy shield, and explicit legal states support trust. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Deploy the approved legal version and a complete statement export.

- Day 7: 3/5
- Final/exit: 3/5
- Task completion: 4/6
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: FIT-01, EXP-01, REL-01

### SYN-038 — Kamola, 27 — 4/5 ★★★★☆

_Proof, privacy, and conflict · English · Returning account · Retained through days 24–30_

This is an English rendering of a fictional English diary, not a human quote. Across 30 modeled days, Kamola opened the app on 13 days and completed 9 of 11 meaningful task attempts. Deferred MyID and app lock earn trust. Requiring contact sync to make an invitation useful still asks for more address-book access than my task needs. What worked: The pair form states “they owe me” versus “I owe them” before saving. App lock, privacy shield, and explicit legal states support trust. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Let invite redemption work without uploading the phonebook.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 9/11
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: EXP-01, REL-01, FIT-01

### SYN-039 — Ulugbek, 48 — 1/5 ★☆☆☆☆

_Proof, privacy, and conflict · Uzbek Latin · New installer · Blocked before first value_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Ulugbek opened the app on 1 days and completed 0 of 1 meaningful task attempts. I can enter the app now, which is an improvement, but I still cannot perform the core action without MyID. The product is simply not for me today. No product strength was reached before the modeled blocker. Main observed risk: MyID is deferred, but still gates every core financial action. One change before re-release: Offer a clearly limited private phone-only ledger tier.

- Day 7: 1/5
- Final/exit: 1/5
- Task completion: 0/1
- Trust ledger: Yes; continue: No; recommend: 1/10
- Observed issue IDs: ID-01

### SYN-040 — Jasur, 28 — 3/5 ★★★☆☆

_Proof, privacy, and conflict · Russian · Returning account · Retained through days 24–30_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Jasur opened the app on 15 days and completed 11 of 13 meaningful task attempts. Acceptance protects me from some unwanted records. I still want the complete conflict lifecycle tested without relying on push timing. What worked: Uzbek Latin, Russian, and English localization feels deliberate. App lock, privacy shield, and explicit legal states support trust. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Run reject, dispute, cancellation, expiry, and relaunch as one adversarial script.

- Day 7: 3/5
- Final/exit: 3/5
- Task completion: 11/13
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: FIT-01, EXP-01, REL-01

### SYN-041 — Bekzod, 28 — 3/5 ★★★☆☆

_Power, accessibility, and high-frequency use · English · Returning account · Retained through days 24–30_

This is an English rendering of a fictional English diary, not a human quote. Across 30 modeled days, Bekzod opened the app on 12 days and completed 7 of 10 meaningful task attempts. Direction, UZS rounding, and overpayment behavior are far more disciplined now. The remaining problem is release proof, not another visual polish pass. What worked: Two-sided cash confirmation is a strong trust principle. App lock, privacy shield, and explicit legal states support trust. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Automate the build-45 financial sentinel suite against production-like staging.

- Day 7: 2/5
- Final/exit: 3/5
- Task completion: 7/10
- Trust ledger: Maybe; continue: Maybe; recommend: 5/10
- Observed issue IDs: FIT-01, EFF-01, REL-01

### SYN-042 — Sherzod, 22 — 5/5 ★★★★★

_Power, accessibility, and high-frequency use · Uzbek Latin · Returning account · Retained through days 24–30_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Sherzod opened the app on 13 days and completed 11 of 11 meaningful task attempts. Text, symbols, and direction labels work without relying on red and green. Keep that discipline while adding no new color-only status. What worked: Uzbek Latin, Russian, and English localization feels deliberate. The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Preserve redundant non-color cues in every new collection state.

- Day 7: 5/5
- Final/exit: 5/5
- Task completion: 11/11
- Trust ledger: Yes; continue: Yes; recommend: 10/10
- Observed issue IDs: EFF-01, REL-01, NET-01

### SYN-043 — Mavluda, 60 — 2/5 ★★☆☆☆

_Power, accessibility, and high-frequency use · Uzbek (Cyrillic-preferred) · New installer · Dormant after week 2_

This is an English rendering of a fictional Uzbek (Cyrillic-preferred) diary, not a human quote. Across 30 modeled days, Mavluda opened the app on 5 days and completed 1 of 4 meaningful task attempts. Large text is welcome, but unfamiliar Latin wording and contractual steps still make me ask family for help. What worked: Errors and partial loads are surfaced instead of silently lying. Main observed risk: MyID is deferred, but still gates every core financial action. One change before re-release: Test an Uzbek Cyrillic, plain-language mode with older adults.

- Day 7: 2/5
- Final/exit: 2/5
- Task completion: 1/4
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: LANG-01, ID-01, NET-01

### SYN-044 — Islom, 25 — 3/5 ★★★☆☆

_Power, accessibility, and high-frequency use · Uzbek Latin · Invited counterparty · Retained through days 24–30_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Islom opened the app on 18 days and completed 12 of 15 meaningful task attempts. The core amounts are readable, but a repeated fuel entry takes too many taps and a weak-signal save cannot be uncertain. What worked: Uzbek Latin, Russian, and English localization feels deliberate. MyID is deferred until a protected financial action. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Add repeat-last and an offline-safe quick entry.

- Day 7: 4/5
- Final/exit: 3/5
- Task completion: 12/15
- Trust ledger: Maybe; continue: Maybe; recommend: 5/10
- Observed issue IDs: FIT-01, EFF-01, REL-01, NET-01

## Honesty boundary

This simulation cannot reproduce real embarrassment between relatives, MyID consent decisions, low literacy, aging hands, weak rural connectivity, or the consequences of a disputed cash payment. It may expose plausible risks; it cannot validate desirability, culture, retention, accessibility, or trust. Only a consented human beta can produce real experimental-user reviews.
