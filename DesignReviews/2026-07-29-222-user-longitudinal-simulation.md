# Qarz-Qurs — 222-user longitudinal simulation

_2026-07-29 · current HEAD `4b4934e` · build 1.0.0 (45) · fixed seed `2220729`_

> **SYNTHETIC PRE-MORTEM — NOT REAL USER RESEARCH.** All 222 people, 6,660 daily records, ratings, and reviews below are fictional composites. They are useful for finding risks and preparing a TestFlight study; they are not testimonials, retention predictions, or evidence that real users like or dislike Qarz-Qurs.

## Outcome

**Release verdict: HOLD before a 222-person external beta.** The score is not the reason. Three pre-test gates fail independently of sentiment: the live legal version does not match the submission gate, the trust-critical cash confirmation recovery flow has not passed an authenticated build-45 real-device test, and release evidence capture is absent. Synthetic sentiment can never override those gates.

| Metric | Synthetic result | Pre-registered target |
|---|---:|---:|
| Participants | 222 fictional composites | 222 |
| Primary assigned task completed unaided | 85/222 (38%) | ≥202/222 |
| First value by day 7 | 193/222 (87%) | Descriptive |
| New installers reaching first value by day 7 | 86/101 | ≥86/101 |
| Returned during days 2–7 | 206/222 | ≥157/222 |
| Completed relevant use during days 24–30 | 105/222 | ≥127/222 |
| Any app open during days 24–30 | 145/222 | Descriptive; not retention success |
| Meaningful task-attempt completion | 1446.5/2029 (71%) | Descriptive; attempts are clustered by user |
| Final/exit stars | mean 3.04, median 3.0 | mean ≥3.8, median ≥4.0 |
| 1–2 star users | 75/222 | ≤30/222 |
| Would trust ledger: Yes | 175/222 | ≥167/222 |
| Continue intent | 84 Yes / 73 Maybe / 65 No | Descriptive; formula-derived |
| Needed assistance at least once | 151/222 | Descriptive |
| Modeled dropout | 133/222 | Descriptive; all post-dropout days retained |
| Subgroups below median 3 | 5 | 0 |

Correctness and recoverability gates override all averages. A pleasant rating cannot cancel one unreachable pending cash action, wrong legal agreement, reversed debt, or inaccessible protected flow.

## Current-build correction

- Pair debt direction is now explicit and always visible. The old static/inverted-direction criticism is stale.
- MyID is deferred until a protected action; it no longer blocks merely entering the app.
- UZS input, overpayment protection, VoiceOver announcements, text scaling, balance search/sort, overdue state, receipts, mute/archive, and localization were substantially remediated.
- The July 28 “cash inbox route missing” note is stale at route level: a live unauthenticated probe now returns 401, not 404. The authenticated contract and full two-device lifecycle still require real-device proof.

## Week and month ratings

| Stars | Day 7 | Final/exit |
|---:|---:|---:|
| 5 ★★★★★ | 63 | 22 |
| 4 ★★★★☆ | 44 | 62 |
| 3 ★★★☆☆ | 46 | 63 |
| 2 ★★☆☆☆ | 33 | 53 |
| 1 ★☆☆☆☆ | 36 | 22 |

## Segment results

| Scenario family | Users | Avg stars | Primary unaided | D7 activation | D7 return | D30 relevant use | Task-attempt success |
|---|---:|---:|---:|---:|---:|---:|---:|
| Micro-retail daftar credit | 20 | 2.00 | 5% | 85% | 100% | 25% | 40% |
| Family and relative loans | 21 | 4.00 | 52% | 100% | 100% | 86% | 88% |
| Friends, meals, and trips | 20 | 3.30 | 65% | 80% | 85% | 50% | 77% |
| Household, rent, and utilities | 20 | 3.45 | 40% | 95% | 100% | 70% | 77% |
| Workplace loans and collections | 20 | 2.00 | 30% | 95% | 90% | 15% | 41% |
| Freelancer and business receivables | 20 | 2.75 | 35% | 90% | 90% | 30% | 65% |
| Mahalla, to‘y, and community collections | 20 | 1.60 | 0% | 35% | 80% | 10% | 26% |
| Migrant and multi-currency family money | 20 | 3.25 | 30% | 95% | 100% | 20% | 68% |
| Students and campus expenses | 20 | 3.45 | 35% | 85% | 85% | 70% | 85% |
| Proof, privacy, and conflict | 21 | 3.71 | 38% | 95% | 95% | 76% | 82% |
| Power, accessibility, and high-frequency use | 20 | 3.85 | 90% | 100% | 95% | 65% | 83% |

Equal-family diagnostic: average stars 3.03, primary unaided 38%, D7 return 93%, D30 relevant use 47%, and task-attempt success 66%. This prevents the two 21-person stress families from slightly overweighting the raw total.

Subgroup gate failures (median below 3): Scenario family — Micro-retail daftar credit (n=20, median 2.0); Scenario family — Workplace loans and collections (n=20, median 2.0); Scenario family — Mahalla, to‘y, and community collections (n=20, median 2.0); Accessibility — Visual-notification alternative (n=4, median 2.5); Accessibility — Identity-camera / assisted verification (n=4, median 2.0).

## Highest-priority findings

| ID | Severity | Finding | Fictional users hit | Evidence status |
|---|---|---|---:|---|
| REL-01 | BLOCKER | Cash confirmation recovery after relaunch/device change is not proven | 99/222 | Route exists; authenticated end-to-end behavior unverified |
| LEGAL-01 | BLOCKER | Live required legal version differs from the submission gate | 0/222 | Live verified |
| OBS-01 | HIGH | TestFlight has no release analytics or in-app study capture | 0/222 | Code verified |
| FIT-01 | HIGH | Records require registered, verified counterparties | 138/222 | Code verified |
| FIT-02 | HIGH | No fund/pool model for mahalla, to‘y, or community collections | 3/222 | Current product model verified |
| FIT-03 | HIGH | Group debt supports members owing the creator only | 5/222 | Code verified |
| FIT-04 | HIGH | Invite codes do not redeem into a relationship | 60/222 | Code and shipped-copy verified |
| ID-01 | HIGH | MyID is deferred, but still gates every core financial action | 54/222 | Code verified; intended policy |
| A11Y-01 | HIGH | MyID accessibility needs a real-device alternative-path test | 5/222 | Synthetic risk; SDK behavior not proven here |
| EFF-01 | HIGH | No recurring entry, repeat-last, or template flow | 65/222 | Repository search verified |
| EFF-02 | HIGH | No CSV/Excel import for an existing daftar | 23/222 | Repository search verified |
| FLOW-01 | HIGH | No creditor-side record-received or collect-all action | 58/222 | Code verified |
| EFF-03 | HIGH | No first-class debtor reminder/nudge workflow | 23/222 | Repository search verified |
| NET-01 | HIGH | No offline write queue for ledger mutations | 85/222 | Code architecture verified |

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
5. Run the actual 222-person beta with fixed compensation unrelated to positive feedback, anonymous exit surveys, and all dropouts included.

## Bias-resistant real study prompts

After each relevant event, ask only:

1. What were you trying to do?
2. Did the ledger end in the state you expected? What did you check?
3. What, if anything, surprised or worried you?
4. Did anyone help you? How many attempts did it take?
5. What will you do next: keep using, retry, use paper/chat, or stop?

At day 7 and day 30 collect the anchored 1–5 rating, ledger trust (Yes/Maybe/No), continuation intent, the single most important change, and an unedited review. Store those rows as `source=testflight`; never merge them into `source=synthetic` aggregates.

## Method

- Coverage design: 11 money-situation families with 20 profiles each plus one extra family-loan stress profile and one extra trust/adversarial profile. This is not a claim about Uzbekistan’s population.
- Narrative design: 222 unique IDs, names, ages/cross-cuts, schedules, and per-user random seeds are constructed from 44 disclosed narrative archetypes. Reused archetype language is not independent evidence.
- Cross-cuts: 101 new installers, 61 invited counterparties, 60 returning accounts; 121 Uzbek Latin, 25 Cyrillic-preferring, 56 Russian, 20 English; 50 high-, 111 medium-, and 61 low-frequency users; 30 accessibility cases.
- Duration: 30 complete rows per user, including non-use and post-dropout days; 6,660 user-day rows total.
- Stable per-user seeds keep one participant’s outcome unchanged if another profile is added or reordered.
- Evidence labels keep code/live facts, declared scope, and fictional reaction separate.
- Ratings are derived only from each fictional diary before cohort synthesis. They are not tuned to a preferred distribution.
- Trust, stars, recommendation, and continuation are formula-derived from overlapping diary signals; they are not independent measurements.
- The model hard-codes hypotheses for MyID completion, counterparty readiness, network failure, cash recovery, dropout, and reopening. A larger synthetic n reduces seed noise only; it does not reduce model bias. No real-population confidence interval or p-value is valid.
- No synthetic task time is reported as human time; the study records attempts, assistance, results, and recovery.

## All 222 synthetic reviews

### SYN-001 — Akmal A., 39 — 2/5 ★★☆☆☆

_Micro-retail daftar credit · Uzbek (Cyrillic-preferred) · New installer · Relevant use during days 24–30 · narrative archetype T-001_

This is an English rendering of a fictional Uzbek (Cyrillic-preferred) diary, not a human quote. Across 30 modeled days, Akmal A. opened the app on 7 days and completed 3 of 7 meaningful task attempts. The direction control is finally clear, but a ledger that only accepts app users still cannot replace the notebook under my counter. What worked: MyID is deferred until a protected financial action. The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: Records require registered, verified counterparties. One change before re-release: Let me add a private name-only customer, then invite them later.

- Day 7: 2/5
- Final/exit: 2/5
- Task completion: 3/7
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Maybe; recommend: 3/10
- Observed issue IDs: FIT-01, FIT-04, LANG-01, FLOW-01, EFF-01, EFF-02

### SYN-002 — Aziza A., 25 — 2/5 ★★☆☆☆

_Micro-retail daftar credit · Uzbek Latin · New installer · Dormant after week 2 · narrative archetype T-002_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Aziza A. opened the app on 5 days and completed 2 of 5 meaningful task attempts. I can see what each buyer owes, yet rebuilding the same instalment every week and manually chasing it turns the app into extra work. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Add repeat-last plus an opt-in due reminder.

- Day 7: 2/5
- Final/exit: 2/5
- Task completion: 2/5
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: FIT-01, FIT-04, FLOW-01, EFF-01

### SYN-003 — Elyor A., 36 — 2/5 ★★☆☆☆

_Micro-retail daftar credit · Uzbek Latin · Returning account · Dormant after week 2 · narrative archetype T-003_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Elyor A. opened the app on 4 days and completed 1 of 4 meaningful task attempts. The screens look safer than my spreadsheet, but there is no realistic first day when forty old balances must be typed one by one. What worked: Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Import a reviewed CSV with a preview before committing.

- Day 7: 2/5
- Final/exit: 2/5
- Task completion: 1/4
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: FIT-01, FIT-04, FLOW-01

### SYN-004 — Gulbahor A., 52 — 2/5 ★★☆☆☆

_Micro-retail daftar credit · Russian · Invited counterparty · Occasional / lapsed late · narrative archetype T-004_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Gulbahor A. opened the app on 5 days and completed 2 of 5 meaningful task attempts. Large text helps, but Latin-only Uzbek, weak data, and customers without accounts stack three barriers before I can record a sale. What worked: Errors and partial loads are surfaced instead of silently lying. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: MyID is deferred, but still gates every core financial action. One change before re-release: Support a durable offline draft and a Cyrillic-friendly path.

- Day 7: 3/5
- Final/exit: 2/5
- Task completion: 2/5
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: ID-01, NET-01

### SYN-005 — Akmal B., 42 — 2/5 ★★☆☆☆

_Micro-retail daftar credit · Uzbek Latin · Invited counterparty · Occasional / lapsed late · narrative archetype T-001_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Akmal B. opened the app on 8 days and completed 3 of 8 meaningful task attempts. The direction control is finally clear, but a ledger that only accepts app users still cannot replace the notebook under my counter. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Let me add a private name-only customer, then invite them later.

- Day 7: 3/5
- Final/exit: 2/5
- Task completion: 3/8
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Maybe; continue: No; recommend: 2/10
- Observed issue IDs: FIT-01, FLOW-01, EFF-01, EFF-02, FIT-04

### SYN-006 — Aziza B., 28 — 2/5 ★★☆☆☆

_Micro-retail daftar credit · Uzbek (Cyrillic-preferred) · New installer · Relevant use during days 24–30 · narrative archetype T-002_

This is an English rendering of a fictional Uzbek (Cyrillic-preferred) diary, not a human quote. Across 30 modeled days, Aziza B. opened the app on 11 days and completed 5 of 11 meaningful task attempts. I can see what each buyer owes, yet rebuilding the same instalment every week and manually chasing it turns the app into extra work. What worked: MyID is deferred until a protected financial action. The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: Records require registered, verified counterparties. One change before re-release: Add repeat-last plus an opt-in due reminder.

- Day 7: 3/5
- Final/exit: 2/5
- Task completion: 5/11
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Maybe; continue: Maybe; recommend: 2/10
- Observed issue IDs: LANG-01, FIT-04, FLOW-01, EFF-01, EFF-02, FIT-01

### SYN-007 — Elyor B., 39 — 1/5 ★☆☆☆☆

_Micro-retail daftar credit · English · Returning account · Dormant after week 2 · narrative archetype T-003_

This is an English rendering of a fictional English diary, not a human quote. Across 30 modeled days, Elyor B. opened the app on 4 days and completed 1 of 4 meaningful task attempts. The screens look safer than my spreadsheet, but there is no realistic first day when forty old balances must be typed one by one. No product strength was reached before the modeled blocker. Main observed risk: Records require registered, verified counterparties. One change before re-release: Import a reviewed CSV with a preview before committing.

- Day 7: 1/5
- Final/exit: 1/5
- Task completion: 1/4
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 1/10
- Observed issue IDs: FIT-01, FIT-04, FLOW-01

### SYN-008 — Gulbahor B., 55 — 2/5 ★★☆☆☆

_Micro-retail daftar credit · Uzbek Latin · New installer · Dormant after week 2 · narrative archetype T-004_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Gulbahor B. opened the app on 4 days and completed 1 of 4 meaningful task attempts. Large text helps, but Latin-only Uzbek, weak data, and customers without accounts stack three barriers before I can record a sale. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Support a durable offline draft and a Cyrillic-friendly path.

- Day 7: 2/5
- Final/exit: 2/5
- Task completion: 1/4
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: FIT-01, FIT-04, FLOW-01

### SYN-009 — Akmal D., 45 — 1/5 ★☆☆☆☆

_Micro-retail daftar credit · Uzbek Latin · New installer · Occasional / lapsed late · narrative archetype T-001_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Akmal D. opened the app on 9 days and completed 2 of 9 meaningful task attempts. The direction control is finally clear, but a ledger that only accepts app users still cannot replace the notebook under my counter. What worked: Uzbek Latin, Russian, and English localization feels deliberate. MyID is deferred until a protected financial action. Main observed risk: Records require registered, verified counterparties. One change before re-release: Let me add a private name-only customer, then invite them later.

- Day 7: 1/5
- Final/exit: 1/5
- Task completion: 2/9
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Maybe; continue: No; recommend: 0/10
- Observed issue IDs: ID-01, FIT-04, EFF-02, FIT-01

### SYN-010 — Aziza D., 31 — 2/5 ★★☆☆☆

_Micro-retail daftar credit · Uzbek Latin · New installer · Occasional / lapsed late · narrative archetype T-002_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Aziza D. opened the app on 5 days and completed 2 of 5 meaningful task attempts. I can see what each buyer owes, yet rebuilding the same instalment every week and manually chasing it turns the app into extra work. What worked: Uzbek Latin, Russian, and English localization feels deliberate. MyID is deferred until a protected financial action. Main observed risk: Invite codes do not redeem into a relationship. One change before re-release: Add repeat-last plus an opt-in due reminder.

- Day 7: 1/5
- Final/exit: 2/5
- Task completion: 2/5
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: ID-01, FIT-04, EFF-01

### SYN-011 — Elyor D., 42 — 3/5 ★★★☆☆

_Micro-retail daftar credit · Uzbek Latin · New installer · Opened but no completed relevant task during days 24–30 · narrative archetype T-003_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Elyor D. opened the app on 10 days and completed 5 of 10 meaningful task attempts. The screens look safer than my spreadsheet, but there is no realistic first day when forty old balances must be typed one by one. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Import a reviewed CSV with a preview before committing.

- Day 7: 2/5
- Final/exit: 3/5
- Task completion: 5/10
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: FIT-01, FIT-04, NET-01, EFF-01, EFF-02, FLOW-01

### SYN-012 — Gulbahor D., 58 — 3/5 ★★★☆☆

_Micro-retail daftar credit · Russian · Returning account · Opened but no completed relevant task during days 24–30 · narrative archetype T-004_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Gulbahor D. opened the app on 10 days and completed 6 of 10 meaningful task attempts. Large text helps, but Latin-only Uzbek, weak data, and customers without accounts stack three barriers before I can record a sale. What worked: The pair form states “they owe me” versus “I owe them” before saving. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Invite codes do not redeem into a relationship. One change before re-release: Support a durable offline draft and a Cyrillic-friendly path.

- Day 7: 4/5
- Final/exit: 3/5
- Task completion: 6/10
- Primary assigned task unaided: Pass; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: NET-01, EFF-01, EFF-02, FIT-04, FLOW-01

### SYN-013 — Akmal K., 48 — 2/5 ★★☆☆☆

_Micro-retail daftar credit · Uzbek Latin · Returning account · Opened but no completed relevant task during days 24–30 · narrative archetype T-001_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Akmal K. opened the app on 7 days and completed 3 of 7 meaningful task attempts. The direction control is finally clear, but a ledger that only accepts app users still cannot replace the notebook under my counter. What worked: Errors and partial loads are surfaced instead of silently lying. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Let me add a private name-only customer, then invite them later.

- Day 7: 3/5
- Final/exit: 2/5
- Task completion: 3/7
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: FIT-01, NET-01, FLOW-01, EFF-01, EFF-02

### SYN-014 — Aziza K., 34 — 1/5 ★☆☆☆☆

_Micro-retail daftar credit · Russian · New installer · Opened but no completed relevant task during days 24–30 · narrative archetype T-002_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Aziza K. opened the app on 8 days and completed 2 of 8 meaningful task attempts. I can see what each buyer owes, yet rebuilding the same instalment every week and manually chasing it turns the app into extra work. What worked: Uzbek Latin, Russian, and English localization feels deliberate. MyID is deferred until a protected financial action. Main observed risk: Records require registered, verified counterparties. One change before re-release: Add repeat-last plus an opt-in due reminder.

- Day 7: 2/5
- Final/exit: 1/5
- Task completion: 2/8
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Maybe; continue: No; recommend: 0/10
- Observed issue IDs: ID-01, FIT-04, FLOW-01, EFF-01, EFF-02, FIT-01

### SYN-015 — Elyor K., 45 — 2/5 ★★☆☆☆

_Micro-retail daftar credit · Russian · Invited counterparty · Relevant use during days 24–30 · narrative archetype T-003_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Elyor K. opened the app on 5 days and completed 2 of 5 meaningful task attempts. The screens look safer than my spreadsheet, but there is no realistic first day when forty old balances must be typed one by one. What worked: Uzbek Latin, Russian, and English localization feels deliberate. MyID is deferred until a protected financial action. Main observed risk: Invite codes do not redeem into a relationship. One change before re-release: Import a reviewed CSV with a preview before committing.

- Day 7: 1/5
- Final/exit: 2/5
- Task completion: 2/5
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Maybe; recommend: 3/10
- Observed issue IDs: ID-01, FIT-04, FLOW-01, EFF-01

### SYN-016 — Gulbahor K., 61 — 2/5 ★★☆☆☆

_Micro-retail daftar credit · Uzbek Latin · Returning account · Dormant after week 2 · narrative archetype T-004_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Gulbahor K. opened the app on 5 days and completed 2 of 5 meaningful task attempts. Large text helps, but Latin-only Uzbek, weak data, and customers without accounts stack three barriers before I can record a sale. What worked: Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Support a durable offline draft and a Cyrillic-friendly path.

- Day 7: 1/5
- Final/exit: 2/5
- Task completion: 2/5
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: FIT-01, FIT-04, FLOW-01, EFF-01

### SYN-017 — Akmal M., 51 — 2/5 ★★☆☆☆

_Micro-retail daftar credit · Uzbek Latin · Invited counterparty · Opened but no completed relevant task during days 24–30 · narrative archetype T-001_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Akmal M. opened the app on 8 days and completed 3 of 8 meaningful task attempts. The direction control is finally clear, but a ledger that only accepts app users still cannot replace the notebook under my counter. What worked: Uzbek Latin, Russian, and English localization feels deliberate. MyID is deferred until a protected financial action. Main observed risk: Records require registered, verified counterparties. One change before re-release: Let me add a private name-only customer, then invite them later.

- Day 7: 3/5
- Final/exit: 2/5
- Task completion: 3/8
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Maybe; continue: No; recommend: 2/10
- Observed issue IDs: ID-01, FLOW-01, EFF-01, EFF-02, FIT-01, FIT-04

### SYN-018 — Aziza M., 37 — 3/5 ★★★☆☆

_Micro-retail daftar credit · Russian · New installer · Relevant use during days 24–30 · narrative archetype T-002_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Aziza M. opened the app on 6 days and completed 3 of 6 meaningful task attempts. I can see what each buyer owes, yet rebuilding the same instalment every week and manually chasing it turns the app into extra work. What worked: Uzbek Latin, Russian, and English localization feels deliberate. MyID is deferred until a protected financial action. Main observed risk: MyID is deferred, but still gates every core financial action. One change before re-release: Add repeat-last plus an opt-in due reminder.

- Day 7: 3/5
- Final/exit: 3/5
- Task completion: 3/6
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: ID-01, FLOW-01, EFF-01, EFF-02

### SYN-019 — Elyor M., 48 — 2/5 ★★☆☆☆

_Micro-retail daftar credit · English · Invited counterparty · Occasional / lapsed late · narrative archetype T-003_

This is an English rendering of a fictional English diary, not a human quote. Across 30 modeled days, Elyor M. opened the app on 5 days and completed 2 of 5 meaningful task attempts. The screens look safer than my spreadsheet, but there is no realistic first day when forty old balances must be typed one by one. What worked: MyID is deferred until a protected financial action. Main observed risk: Records require registered, verified counterparties. One change before re-release: Import a reviewed CSV with a preview before committing.

- Day 7: 1/5
- Final/exit: 2/5
- Task completion: 2/5
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: FIT-01, FIT-04, FLOW-01, EFF-01

### SYN-020 — Gulbahor M., 64 — 2/5 ★★☆☆☆

_Micro-retail daftar credit · Uzbek Latin · Invited counterparty · Relevant use during days 24–30 · narrative archetype T-004_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Gulbahor M. opened the app on 5 days and completed 2 of 5 meaningful task attempts. Large text helps, but Latin-only Uzbek, weak data, and customers without accounts stack three barriers before I can record a sale. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Support a durable offline draft and a Cyrillic-friendly path.

- Day 7: 1/5
- Final/exit: 2/5
- Task completion: 2/5
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Maybe; recommend: 3/10
- Observed issue IDs: FIT-01, FIT-04, FLOW-01, EFF-01

### SYN-021 — Gavhar A., 23 — 4/5 ★★★★☆

_Family and relative loans · Russian · New installer · Relevant use during days 24–30 · narrative archetype T-005_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Gavhar A. opened the app on 23 days and completed 21 of 23 meaningful task attempts. Seeing exactly who owes whom reduces awkwardness. The acceptance ceremony still feels heavy for a small family favour. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Offer a private note first, with mutual acceptance as an optional upgrade.

- Day 7: 4/5
- Final/exit: 4/5
- Task completion: 21/23
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: FIT-01, REL-01

### SYN-022 — Doniyor A., 28 — 3/5 ★★★☆☆

_Family and relative loans · Uzbek Latin · New installer · Occasional / lapsed late · narrative archetype T-006_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Doniyor A. opened the app on 11 days and completed 8 of 11 meaningful task attempts. Two-sided cash confirmation is the right idea. I need to know that the request will still be reachable after both phones close the app. What worked: MyID is deferred until a protected financial action. Two-sided cash confirmation is a strong trust principle. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Prove the pending-cash inbox across relaunch and two devices.

- Day 7: 3/5
- Final/exit: 3/5
- Task completion: 8/11
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Maybe; continue: Maybe; recommend: 5/10
- Observed issue IDs: ID-01, REL-01

### SYN-023 — Charos A., 34 — 4/5 ★★★★☆

_Family and relative loans · Uzbek (Cyrillic-preferred) · New installer · Relevant use during days 24–30 · narrative archetype T-007_

This is an English rendering of a fictional Uzbek (Cyrillic-preferred) diary, not a human quote. Across 30 modeled days, Charos A. opened the app on 14 days and completed 12 of 14 meaningful task attempts. Deferred MyID is better than blocking sign-in, but the protected-action handoff still asks my mother to complete the hardest step at the most stressful moment. What worked: MyID is deferred until a protected financial action. The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Add an assisted, accessible identity recovery path.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 12/14
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: LANG-01, REL-01, FIT-01

### SYN-024 — Barno A., 25 — 4/5 ★★★★☆

_Family and relative loans · Uzbek Latin · Invited counterparty · Relevant use during days 24–30 · narrative archetype T-008_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Barno A. opened the app on 12 days and completed 11 of 12 meaningful task attempts. The history is calmer than a chat argument, but I still want a clear correction and exit process that preserves evidence without keeping the relationship active. What worked: MyID is deferred until a protected financial action. The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Design a mutual correction/write-off path with an audit trail.

- Day 7: 4/5
- Final/exit: 4/5
- Task completion: 11/12
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: REL-01, NET-01

### SYN-025 — Gavhar B., 26 — 3/5 ★★★☆☆

_Family and relative loans · Uzbek (Cyrillic-preferred) · Invited counterparty · Relevant use during days 24–30 · narrative archetype T-005_

This is an English rendering of a fictional Uzbek (Cyrillic-preferred) diary, not a human quote. Across 30 modeled days, Gavhar B. opened the app on 12 days and completed 10 of 12 meaningful task attempts. Seeing exactly who owes whom reduces awkwardness. The acceptance ceremony still feels heavy for a small family favour. What worked: MyID is deferred until a protected financial action. Two-sided cash confirmation is a strong trust principle. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Offer a private note first, with mutual acceptance as an optional upgrade.

- Day 7: 3/5
- Final/exit: 3/5
- Task completion: 10/12
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: ID-01, LANG-01, NET-01, FIT-01, REL-01

### SYN-026 — Doniyor B., 31 — 4/5 ★★★★☆

_Family and relative loans · Uzbek Latin · New installer · Relevant use during days 24–30 · narrative archetype T-006_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Doniyor B. opened the app on 15 days and completed 14 of 15 meaningful task attempts. Two-sided cash confirmation is the right idea. I need to know that the request will still be reachable after both phones close the app. What worked: MyID is deferred until a protected financial action. The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Prove the pending-cash inbox across relaunch and two devices.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 14/15
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: REL-01, FIT-01

### SYN-027 — Charos B., 37 — 4/5 ★★★★☆

_Family and relative loans · Russian · New installer · Relevant use during days 24–30 · narrative archetype T-007_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Charos B. opened the app on 6 days and completed 5 of 6 meaningful task attempts. Deferred MyID is better than blocking sign-in, but the protected-action handoff still asks my mother to complete the hardest step at the most stressful moment. What worked: MyID is deferred until a protected financial action. The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Add an assisted, accessible identity recovery path.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 5/6
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: REL-01

### SYN-028 — Barno B., 28 — 4/5 ★★★★☆

_Family and relative loans · Uzbek Latin · Invited counterparty · Relevant use during days 24–30 · narrative archetype T-008_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Barno B. opened the app on 13 days and completed 10 of 13 meaningful task attempts. The history is calmer than a chat argument, but I still want a clear correction and exit process that preserves evidence without keeping the relationship active. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Design a mutual correction/write-off path with an audit trail.

- Day 7: 4/5
- Final/exit: 4/5
- Task completion: 10/13
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: FIT-01, NET-01, REL-01

### SYN-029 — Gavhar D., 29 — 4/5 ★★★★☆

_Family and relative loans · English · New installer · Relevant use during days 24–30 · narrative archetype T-005_

This is an English rendering of a fictional English diary, not a human quote. Across 30 modeled days, Gavhar D. opened the app on 14 days and completed 12 of 14 meaningful task attempts. Seeing exactly who owes whom reduces awkwardness. The acceptance ceremony still feels heavy for a small family favour. What worked: MyID is deferred until a protected financial action. Two-sided cash confirmation is a strong trust principle. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Offer a private note first, with mutual acceptance as an optional upgrade.

- Day 7: 3/5
- Final/exit: 4/5
- Task completion: 12/14
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: FIT-01, REL-01

### SYN-030 — Doniyor D., 34 — 4/5 ★★★★☆

_Family and relative loans · Uzbek Latin · New installer · Relevant use during days 24–30 · narrative archetype T-006_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Doniyor D. opened the app on 8 days and completed 6 of 8 meaningful task attempts. Two-sided cash confirmation is the right idea. I need to know that the request will still be reachable after both phones close the app. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Prove the pending-cash inbox across relaunch and two devices.

- Day 7: 3/5
- Final/exit: 4/5
- Task completion: 6/8
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: ID-01, NET-01, REL-01

### SYN-031 — Charos D., 40 — 5/5 ★★★★★

_Family and relative loans · Russian · Returning account · Relevant use during days 24–30 · narrative archetype T-007_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Charos D. opened the app on 12 days and completed 12 of 12 meaningful task attempts. Deferred MyID is better than blocking sign-in, but the protected-action handoff still asks my mother to complete the hardest step at the most stressful moment. What worked: The pair form states “they owe me” versus “I owe them” before saving. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Add an assisted, accessible identity recovery path.

- Day 7: 5/5
- Final/exit: 5/5
- Task completion: 12/12
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 10/10
- Observed issue IDs: REL-01

### SYN-032 — Barno D., 31 — 5/5 ★★★★★

_Family and relative loans · Russian · Returning account · Relevant use during days 24–30 · narrative archetype T-008_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Barno D. opened the app on 6 days and completed 6 of 6 meaningful task attempts. The history is calmer than a chat argument, but I still want a clear correction and exit process that preserves evidence without keeping the relationship active. What worked: The pair form states “they owe me” versus “I owe them” before saving. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: No offline write queue for ledger mutations. One change before re-release: Design a mutual correction/write-off path with an audit trail.

- Day 7: 5/5
- Final/exit: 5/5
- Task completion: 6/6
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 10/10
- Observed issue IDs: NET-01

### SYN-033 — Gavhar K., 32 — 5/5 ★★★★★

_Family and relative loans · Uzbek Latin · New installer · Relevant use during days 24–30 · narrative archetype T-005_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Gavhar K. opened the app on 13 days and completed 13 of 13 meaningful task attempts. Seeing exactly who owes whom reduces awkwardness. The acceptance ceremony still feels heavy for a small family favour. What worked: MyID is deferred until a protected financial action. The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Offer a private note first, with mutual acceptance as an optional upgrade.

- Day 7: 5/5
- Final/exit: 5/5
- Task completion: 13/13
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 10/10
- Observed issue IDs: REL-01

### SYN-034 — Doniyor K., 37 — 5/5 ★★★★★

_Family and relative loans · Uzbek Latin · Returning account · Relevant use during days 24–30 · narrative archetype T-006_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Doniyor K. opened the app on 6 days and completed 6 of 6 meaningful task attempts. Two-sided cash confirmation is the right idea. I need to know that the request will still be reachable after both phones close the app. What worked: The pair form states “they owe me” versus “I owe them” before saving. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Prove the pending-cash inbox across relaunch and two devices.

- Day 7: 5/5
- Final/exit: 5/5
- Task completion: 6/6
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 10/10
- Observed issue IDs: REL-01

### SYN-035 — Charos K., 43 — 4/5 ★★★★☆

_Family and relative loans · Uzbek Latin · Invited counterparty · Relevant use during days 24–30 · narrative archetype T-007_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Charos K. opened the app on 23 days and completed 21 of 23 meaningful task attempts. Deferred MyID is better than blocking sign-in, but the protected-action handoff still asks my mother to complete the hardest step at the most stressful moment. What worked: MyID is deferred until a protected financial action. The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Add an assisted, accessible identity recovery path.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 21/23
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: NET-01, REL-01, FIT-01

### SYN-036 — Barno K., 34 — 3/5 ★★★☆☆

_Family and relative loans · Uzbek (Cyrillic-preferred) · Returning account · Relevant use during days 24–30 · narrative archetype T-008_

This is an English rendering of a fictional Uzbek (Cyrillic-preferred) diary, not a human quote. Across 30 modeled days, Barno K. opened the app on 19 days and completed 16 of 19 meaningful task attempts. The history is calmer than a chat argument, but I still want a clear correction and exit process that preserves evidence without keeping the relationship active. What worked: The pair form states “they owe me” versus “I owe them” before saving. Two-sided cash confirmation is a strong trust principle. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Design a mutual correction/write-off path with an audit trail.

- Day 7: 4/5
- Final/exit: 3/5
- Task completion: 16/19
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: No; continue: Maybe; recommend: 4/10
- Observed issue IDs: LANG-01, REL-01, FIT-01

### SYN-037 — Gavhar M., 35 — 5/5 ★★★★★

_Family and relative loans · Russian · New installer · Relevant use during days 24–30 · narrative archetype T-005_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Gavhar M. opened the app on 8 days and completed 8 of 8 meaningful task attempts. Seeing exactly who owes whom reduces awkwardness. The acceptance ceremony still feels heavy for a small family favour. What worked: MyID is deferred until a protected financial action. The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Offer a private note first, with mutual acceptance as an optional upgrade.

- Day 7: 5/5
- Final/exit: 5/5
- Task completion: 8/8
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 10/10
- Observed issue IDs: REL-01, NET-01

### SYN-038 — Doniyor M., 40 — 4/5 ★★★★☆

_Family and relative loans · Uzbek Latin · Returning account · Relevant use during days 24–30 · narrative archetype T-006_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Doniyor M. opened the app on 21 days and completed 20 of 21 meaningful task attempts. Two-sided cash confirmation is the right idea. I need to know that the request will still be reachable after both phones close the app. What worked: The pair form states “they owe me” versus “I owe them” before saving. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Prove the pending-cash inbox across relaunch and two devices.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 20/21
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: REL-01, NET-01

### SYN-039 — Charos M., 46 — 2/5 ★★☆☆☆

_Family and relative loans · Russian · New installer · Dormant after week 2 · narrative archetype T-007_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Charos M. opened the app on 4 days and completed 1 of 4 meaningful task attempts. Deferred MyID is better than blocking sign-in, but the protected-action handoff still asks my mother to complete the hardest step at the most stressful moment. What worked: Errors and partial loads are surfaced instead of silently lying. Main observed risk: MyID is deferred, but still gates every core financial action. One change before re-release: Add an assisted, accessible identity recovery path.

- Day 7: 2/5
- Final/exit: 2/5
- Task completion: 1/4
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: ID-01, NET-01

### SYN-040 — Barno M., 37 — 5/5 ★★★★★

_Family and relative loans · Uzbek Latin · Invited counterparty · Relevant use during days 24–30 · narrative archetype T-008_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Barno M. opened the app on 7 days and completed 7 of 7 meaningful task attempts. The history is calmer than a chat argument, but I still want a clear correction and exit process that preserves evidence without keeping the relationship active. What worked: MyID is deferred until a protected financial action. The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Design a mutual correction/write-off path with an audit trail.

- Day 7: 5/5
- Final/exit: 5/5
- Task completion: 7/7
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 10/10
- Observed issue IDs: REL-01

### SYN-041 — Gavhar S., 38 — 3/5 ★★★☆☆

_Family and relative loans · Uzbek Latin · Invited counterparty · Occasional / lapsed late · narrative archetype T-005_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Gavhar S. opened the app on 17 days and completed 14 of 17 meaningful task attempts. Seeing exactly who owes whom reduces awkwardness. The acceptance ceremony still feels heavy for a small family favour. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Offer a private note first, with mutual acceptance as an optional upgrade.

- Day 7: 4/5
- Final/exit: 3/5
- Task completion: 14/17
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: No; continue: Maybe; recommend: 4/10
- Observed issue IDs: FIT-01, REL-01

### SYN-042 — Timur A., 24 — 3/5 ★★★☆☆

_Friends, meals, and trips · Russian · Invited counterparty · Occasional / lapsed late · narrative archetype T-009_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Timur A. opened the app on 10 days and completed 7 of 10 meaningful task attempts. Custom split preview is excellent when everyone is already connected. Waiting for six people to install, sync, and verify is not a restaurant-table flow. What worked: MyID is deferred until a protected financial action. Equal/custom split previews make shared expenses understandable. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Allow a temporary split before every participant joins.

- Day 7: 5/5
- Final/exit: 3/5
- Task completion: 7/10
- Primary assigned task unaided: Pass; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: FIT-01, REL-01

### SYN-043 — Laylo A., 19 — 5/5 ★★★★★

_Friends, meals, and trips · Uzbek Latin · Invited counterparty · Relevant use during days 24–30 · narrative archetype T-010_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Laylo A. opened the app on 5 days and completed 5 of 5 meaningful task attempts. The pair flow is the strongest fit in the app: direction, amounts, and cash status are easy to scan. I would keep using it if recovery notifications prove reliable. What worked: MyID is deferred until a protected financial action. Equal/custom split previews make shared expenses understandable. Main observed risk: No offline write queue for ledger mutations. One change before re-release: Finish and demonstrate end-to-end cash recovery.

- Day 7: 5/5
- Final/exit: 5/5
- Task completion: 5/5
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 10/10
- Observed issue IDs: NET-01

### SYN-044 — Otabek A., 34 — 4/5 ★★★★☆

_Friends, meals, and trips · Russian · New installer · Relevant use during days 24–30 · narrative archetype T-011_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Otabek A. opened the app on 7 days and completed 5 of 7 meaningful task attempts. Bundles make a real trip understandable, but deposits and refunds still require knowing which debt mode maps to the human situation. What worked: MyID is deferred until a protected financial action. Equal/custom split previews make shared expenses understandable. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Provide a trip preset with plain-language consequences.

- Day 7: 1/5
- Final/exit: 4/5
- Task completion: 5/7
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: ID-01, REL-01, NET-01

### SYN-045 — Mohira A., 34 — 4/5 ★★★★☆

_Friends, meals, and trips · Uzbek Latin · Invited counterparty · Occasional / lapsed late · narrative archetype T-012_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Mohira A. opened the app on 5 days and completed 4 of 5 meaningful task attempts. Groups and split previews save arguments. One missed confirmation can leave the whole office unsure whether the cash handover is still pending. What worked: MyID is deferred until a protected financial action. Equal/custom split previews make shared expenses understandable. Main observed risk: MyID is deferred, but still gates every core financial action. One change before re-release: Make pending confirmation state durable and obvious.

- Day 7: 3/5
- Final/exit: 4/5
- Task completion: 4/5
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: ID-01

### SYN-046 — Timur B., 27 — 5/5 ★★★★★

_Friends, meals, and trips · English · Returning account · Relevant use during days 24–30 · narrative archetype T-009_

This is an English rendering of a fictional English diary, not a human quote. Across 30 modeled days, Timur B. opened the app on 13 days and completed 13 of 13 meaningful task attempts. Custom split preview is excellent when everyone is already connected. Waiting for six people to install, sync, and verify is not a restaurant-table flow. What worked: Equal/custom split previews make shared expenses understandable. Pair, group, custom-split, and bundle flows cover connected social groups well. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Allow a temporary split before every participant joins.

- Day 7: 5/5
- Final/exit: 5/5
- Task completion: 13/13
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 10/10
- Observed issue IDs: REL-01

### SYN-047 — Laylo B., 22 — 1/5 ★☆☆☆☆

_Friends, meals, and trips · Uzbek (Cyrillic-preferred) · Returning account · Blocked before first value · narrative archetype T-010_

This is an English rendering of a fictional Uzbek (Cyrillic-preferred) diary, not a human quote. Across 30 modeled days, Laylo B. opened the app on 4 days and completed 0 of 4 meaningful task attempts. The pair flow is the strongest fit in the app: direction, amounts, and cash status are easy to scan. I would keep using it if recovery notifications prove reliable. No product strength was reached before the modeled blocker. Main observed risk: Sign-in is limited to +998. One change before re-release: Finish and demonstrate end-to-end cash recovery.

- Day 7: 1/5
- Final/exit: 1/5
- Task completion: 0/4
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Maybe; continue: No; recommend: 0/10
- Observed issue IDs: PHONE-01

### SYN-048 — Otabek B., 37 — 4/5 ★★★★☆

_Friends, meals, and trips · Uzbek Latin · New installer · Relevant use during days 24–30 · narrative archetype T-011_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Otabek B. opened the app on 16 days and completed 14 of 16 meaningful task attempts. Bundles make a real trip understandable, but deposits and refunds still require knowing which debt mode maps to the human situation. What worked: MyID is deferred until a protected financial action. Equal/custom split previews make shared expenses understandable. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Provide a trip preset with plain-language consequences.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 14/16
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: REL-01, FIT-01, NET-01

### SYN-049 — Mohira B., 37 — 2/5 ★★☆☆☆

_Friends, meals, and trips · Uzbek Latin · Returning account · Occasional / lapsed late · narrative archetype T-012_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Mohira B. opened the app on 7 days and completed 3 of 7 meaningful task attempts. Groups and split previews save arguments. One missed confirmation can leave the whole office unsure whether the cash handover is still pending. What worked: Equal/custom split previews make shared expenses understandable. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Make pending confirmation state durable and obvious.

- Day 7: 2/5
- Final/exit: 2/5
- Task completion: 3/7
- Primary assigned task unaided: Pass; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: FIT-01, NET-01

### SYN-050 — Timur D., 30 — 4/5 ★★★★☆

_Friends, meals, and trips · Uzbek Latin · New installer · Relevant use during days 24–30 · narrative archetype T-009_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Timur D. opened the app on 14 days and completed 12 of 14 meaningful task attempts. Custom split preview is excellent when everyone is already connected. Waiting for six people to install, sync, and verify is not a restaurant-table flow. What worked: MyID is deferred until a protected financial action. Equal/custom split previews make shared expenses understandable. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Allow a temporary split before every participant joins.

- Day 7: 3/5
- Final/exit: 4/5
- Task completion: 12/14
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: FIT-01, REL-01

### SYN-051 — Laylo D., 25 — 3/5 ★★★☆☆

_Friends, meals, and trips · Uzbek Latin · New installer · Occasional / lapsed late · narrative archetype T-010_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Laylo D. opened the app on 11 days and completed 8 of 11 meaningful task attempts. The pair flow is the strongest fit in the app: direction, amounts, and cash status are easy to scan. I would keep using it if recovery notifications prove reliable. What worked: MyID is deferred until a protected financial action. Equal/custom split previews make shared expenses understandable. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Finish and demonstrate end-to-end cash recovery.

- Day 7: 5/5
- Final/exit: 3/5
- Task completion: 8/11
- Primary assigned task unaided: Pass; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: REL-01, FIT-01

### SYN-052 — Otabek D., 40 — 2/5 ★★☆☆☆

_Friends, meals, and trips · English · New installer · Relevant use during days 24–30 · narrative archetype T-011_

This is an English rendering of a fictional English diary, not a human quote. Across 30 modeled days, Otabek D. opened the app on 5 days and completed 2 of 5 meaningful task attempts. Bundles make a real trip understandable, but deposits and refunds still require knowing which debt mode maps to the human situation. What worked: Errors and partial loads are surfaced instead of silently lying. MyID is deferred until a protected financial action. Main observed risk: Records require registered, verified counterparties. One change before re-release: Provide a trip preset with plain-language consequences.

- Day 7: 1/5
- Final/exit: 2/5
- Task completion: 2/5
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Maybe; recommend: 3/10
- Observed issue IDs: ID-01, NET-01, FIT-01

### SYN-053 — Mohira D., 40 — 3/5 ★★★☆☆

_Friends, meals, and trips · Russian · Invited counterparty · Dormant after week 2 · narrative archetype T-012_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Mohira D. opened the app on 10 days and completed 7 of 10 meaningful task attempts. Groups and split previews save arguments. One missed confirmation can leave the whole office unsure whether the cash handover is still pending. What worked: Errors and partial loads are surfaced instead of silently lying. MyID is deferred until a protected financial action. Main observed risk: Records require registered, verified counterparties. One change before re-release: Make pending confirmation state durable and obvious.

- Day 7: 2/5
- Final/exit: 3/5
- Task completion: 7/10
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: NET-01, ID-01, FIT-01

### SYN-054 — Timur K., 33 — 3/5 ★★★☆☆

_Friends, meals, and trips · Uzbek (Cyrillic-preferred) · Returning account · Occasional / lapsed late · narrative archetype T-009_

This is an English rendering of a fictional Uzbek (Cyrillic-preferred) diary, not a human quote. Across 30 modeled days, Timur K. opened the app on 9 days and completed 6 of 9 meaningful task attempts. Custom split preview is excellent when everyone is already connected. Waiting for six people to install, sync, and verify is not a restaurant-table flow. What worked: Equal/custom split previews make shared expenses understandable. Pair, group, custom-split, and bundle flows cover connected social groups well. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Allow a temporary split before every participant joins.

- Day 7: 4/5
- Final/exit: 3/5
- Task completion: 6/9
- Primary assigned task unaided: Pass; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: LANG-01, NET-01, REL-01, FIT-01

### SYN-055 — Laylo K., 28 — 3/5 ★★★☆☆

_Friends, meals, and trips · Russian · New installer · Opened but no completed relevant task during days 24–30 · narrative archetype T-010_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Laylo K. opened the app on 8 days and completed 5 of 8 meaningful task attempts. The pair flow is the strongest fit in the app: direction, amounts, and cash status are easy to scan. I would keep using it if recovery notifications prove reliable. What worked: MyID is deferred until a protected financial action. Equal/custom split previews make shared expenses understandable. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Finish and demonstrate end-to-end cash recovery.

- Day 7: 5/5
- Final/exit: 3/5
- Task completion: 5/8
- Primary assigned task unaided: Pass; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: FIT-01, REL-01

### SYN-056 — Otabek K., 43 — 4/5 ★★★★☆

_Friends, meals, and trips · Uzbek Latin · Invited counterparty · Relevant use during days 24–30 · narrative archetype T-011_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Otabek K. opened the app on 6 days and completed 5 of 6 meaningful task attempts. Bundles make a real trip understandable, but deposits and refunds still require knowing which debt mode maps to the human situation. What worked: MyID is deferred until a protected financial action. Equal/custom split previews make shared expenses understandable. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Provide a trip preset with plain-language consequences.

- Day 7: 1/5
- Final/exit: 4/5
- Task completion: 5/6
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: FIT-01, REL-01

### SYN-057 — Mohira K., 43 — 4/5 ★★★★☆

_Friends, meals, and trips · Uzbek Latin · Returning account · Relevant use during days 24–30 · narrative archetype T-012_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Mohira K. opened the app on 23 days and completed 22 of 23 meaningful task attempts. Groups and split previews save arguments. One missed confirmation can leave the whole office unsure whether the cash handover is still pending. What worked: Equal/custom split previews make shared expenses understandable. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Make pending confirmation state durable and obvious.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 22/23
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: NET-01, REL-01, FIT-01

### SYN-058 — Timur M., 36 — 4/5 ★★★★☆

_Friends, meals, and trips · Uzbek Latin · New installer · Occasional / lapsed late · narrative archetype T-009_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Timur M. opened the app on 14 days and completed 11 of 14 meaningful task attempts. Custom split preview is excellent when everyone is already connected. Waiting for six people to install, sync, and verify is not a restaurant-table flow. What worked: MyID is deferred until a protected financial action. Equal/custom split previews make shared expenses understandable. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Allow a temporary split before every participant joins.

- Day 7: 4/5
- Final/exit: 4/5
- Task completion: 11/14
- Primary assigned task unaided: Pass; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: FIT-01, REL-01, NET-01

### SYN-059 — Laylo M., 31 — 3/5 ★★★☆☆

_Friends, meals, and trips · Uzbek Latin · New installer · Relevant use during days 24–30 · narrative archetype T-010_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Laylo M. opened the app on 14 days and completed 11 of 14 meaningful task attempts. The pair flow is the strongest fit in the app: direction, amounts, and cash status are easy to scan. I would keep using it if recovery notifications prove reliable. What worked: MyID is deferred until a protected financial action. Equal/custom split previews make shared expenses understandable. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Finish and demonstrate end-to-end cash recovery.

- Day 7: 4/5
- Final/exit: 3/5
- Task completion: 11/14
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Maybe; continue: Maybe; recommend: 5/10
- Observed issue IDs: FIT-01, REL-01, NET-01

### SYN-060 — Otabek M., 46 — 2/5 ★★☆☆☆

_Friends, meals, and trips · Russian · New installer · Dormant after week 2 · narrative archetype T-011_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Otabek M. opened the app on 4 days and completed 1 of 4 meaningful task attempts. Bundles make a real trip understandable, but deposits and refunds still require knowing which debt mode maps to the human situation. What worked: MyID is deferred until a protected financial action. Equal/custom split previews make shared expenses understandable. Main observed risk: Records require registered, verified counterparties. One change before re-release: Provide a trip preset with plain-language consequences.

- Day 7: 2/5
- Final/exit: 2/5
- Task completion: 1/4
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: ID-01, FIT-01

### SYN-061 — Mohira M., 46 — 3/5 ★★★☆☆

_Friends, meals, and trips · Uzbek Latin · Returning account · Relevant use during days 24–30 · narrative archetype T-012_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Mohira M. opened the app on 15 days and completed 12 of 15 meaningful task attempts. Groups and split previews save arguments. One missed confirmation can leave the whole office unsure whether the cash handover is still pending. What worked: Equal/custom split previews make shared expenses understandable. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Make pending confirmation state durable and obvious.

- Day 7: 4/5
- Final/exit: 3/5
- Task completion: 12/15
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Maybe; continue: Maybe; recommend: 5/10
- Observed issue IDs: FIT-01, REL-01

### SYN-062 — Dilnoza A., 18 — 3/5 ★★★☆☆

_Household, rent, and utilities · Uzbek Latin · New installer · Opened but no completed relevant task during days 24–30 · narrative archetype T-013_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Dilnoza A. opened the app on 13 days and completed 9 of 13 meaningful task attempts. The monthly record works and the math is clear, but retyping the same people, title, and amount pattern every month is needless friction. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Add recurring rent and a copy-previous-month action.

- Day 7: 3/5
- Final/exit: 3/5
- Task completion: 9/13
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: ID-01, EFF-01, FIT-01, NET-01

### SYN-063 — Umid A., 35 — 2/5 ★★☆☆☆

_Household, rent, and utilities · Russian · New installer · Dormant after week 2 · narrative archetype T-014_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Umid A. opened the app on 5 days and completed 2 of 5 meaningful task attempts. Acceptance and exact shares help trust, but repeated school and medical costs need templates and a respectful reminder rather than another manual chat. What worked: Errors and partial loads are surfaced instead of silently lying. Main observed risk: MyID is deferred, but still gates every core financial action. One change before re-release: Add reusable categories and consent-based reminders.

- Day 7: 2/5
- Final/exit: 2/5
- Task completion: 2/5
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: ID-01, NET-01

### SYN-064 — Raʼno A., 49 — 3/5 ★★★☆☆

_Household, rent, and utilities · English · Returning account · Relevant use during days 24–30 · narrative archetype T-015_

This is an English rendering of a fictional English diary, not a human quote. Across 30 modeled days, Raʼno A. opened the app on 7 days and completed 5 of 7 meaningful task attempts. The totals are readable at large text, yet dozens of residents and monthly repetition make registered-only entry impractical. What worked: Equal/custom split previews make shared expenses understandable. Pair, group, custom-split, and bundle flows cover connected social groups well. Main observed risk: Records require registered, verified counterparties. One change before re-release: Support batch recurring charges for invited or placeholder residents.

- Day 7: 5/5
- Final/exit: 3/5
- Task completion: 5/7
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: EFF-01, FIT-01

### SYN-065 — Nilufar A., 31 — 4/5 ★★★★☆

_Household, rent, and utilities · Uzbek Latin · New installer · Occasional / lapsed late · narrative archetype T-016_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Nilufar A. opened the app on 8 days and completed 6 of 8 meaningful task attempts. When I return, the balance view is calm and clear. I will not build a habit if a missed push means I have to hunt for a pending action. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Validate APNs-denied and foreground-refresh recovery.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 6/8
- Primary assigned task unaided: Pass; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: NET-01, FIT-01, EFF-01

### SYN-066 — Dilnoza B., 18 — 4/5 ★★★★☆

_Household, rent, and utilities · English · New installer · Relevant use during days 24–30 · narrative archetype T-013_

This is an English rendering of a fictional English diary, not a human quote. Across 30 modeled days, Dilnoza B. opened the app on 13 days and completed 11 of 13 meaningful task attempts. The monthly record works and the math is clear, but retyping the same people, title, and amount pattern every month is needless friction. What worked: MyID is deferred until a protected financial action. Equal/custom split previews make shared expenses understandable. Main observed risk: Records require registered, verified counterparties. One change before re-release: Add recurring rent and a copy-previous-month action.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 11/13
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: EFF-01, FIT-01

### SYN-067 — Umid B., 38 — 4/5 ★★★★☆

_Household, rent, and utilities · Uzbek Latin · Returning account · Relevant use during days 24–30 · narrative archetype T-014_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Umid B. opened the app on 23 days and completed 22 of 23 meaningful task attempts. Acceptance and exact shares help trust, but repeated school and medical costs need templates and a respectful reminder rather than another manual chat. What worked: Uzbek Latin, Russian, and English localization feels deliberate. Equal/custom split previews make shared expenses understandable. Main observed risk: Records require registered, verified counterparties. One change before re-release: Add reusable categories and consent-based reminders.

- Day 7: 4/5
- Final/exit: 4/5
- Task completion: 22/23
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: EFF-01, FIT-01

### SYN-068 — Raʼno B., 52 — 4/5 ★★★★☆

_Household, rent, and utilities · Russian · New installer · Relevant use during days 24–30 · narrative archetype T-015_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Raʼno B. opened the app on 7 days and completed 6 of 7 meaningful task attempts. The totals are readable at large text, yet dozens of residents and monthly repetition make registered-only entry impractical. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Support batch recurring charges for invited or placeholder residents.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 6/7
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: EFF-01, FIT-01

### SYN-069 — Nilufar B., 34 — 4/5 ★★★★☆

_Household, rent, and utilities · Uzbek (Cyrillic-preferred) · Invited counterparty · Relevant use during days 24–30 · narrative archetype T-016_

This is an English rendering of a fictional Uzbek (Cyrillic-preferred) diary, not a human quote. Across 30 modeled days, Nilufar B. opened the app on 7 days and completed 6 of 7 meaningful task attempts. When I return, the balance view is calm and clear. I will not build a habit if a missed push means I have to hunt for a pending action. What worked: MyID is deferred until a protected financial action. Equal/custom split previews make shared expenses understandable. Main observed risk: Records require registered, verified counterparties. One change before re-release: Validate APNs-denied and foreground-refresh recovery.

- Day 7: 4/5
- Final/exit: 4/5
- Task completion: 6/7
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: LANG-01, EFF-01, FIT-01

### SYN-070 — Dilnoza D., 19 — 5/5 ★★★★★

_Household, rent, and utilities · Russian · Invited counterparty · Relevant use during days 24–30 · narrative archetype T-013_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Dilnoza D. opened the app on 6 days and completed 6 of 6 meaningful task attempts. The monthly record works and the math is clear, but retyping the same people, title, and amount pattern every month is needless friction. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: No recurring entry, repeat-last, or template flow. One change before re-release: Add recurring rent and a copy-previous-month action.

- Day 7: 5/5
- Final/exit: 5/5
- Task completion: 6/6
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 10/10
- Observed issue IDs: EFF-01

### SYN-071 — Umid D., 41 — 3/5 ★★★☆☆

_Household, rent, and utilities · Russian · New installer · Relevant use during days 24–30 · narrative archetype T-014_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Umid D. opened the app on 12 days and completed 8 of 12 meaningful task attempts. Acceptance and exact shares help trust, but repeated school and medical costs need templates and a respectful reminder rather than another manual chat. What worked: MyID is deferred until a protected financial action. Equal/custom split previews make shared expenses understandable. Main observed risk: Records require registered, verified counterparties. One change before re-release: Add reusable categories and consent-based reminders.

- Day 7: 3/5
- Final/exit: 3/5
- Task completion: 8/12
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: ID-01, EFF-01, FIT-01, NET-01

### SYN-072 — Raʼno D., 55 — 3/5 ★★★☆☆

_Household, rent, and utilities · Uzbek Latin · Returning account · Occasional / lapsed late · narrative archetype T-015_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Raʼno D. opened the app on 9 days and completed 6 of 9 meaningful task attempts. The totals are readable at large text, yet dozens of residents and monthly repetition make registered-only entry impractical. What worked: Uzbek Latin, Russian, and English localization feels deliberate. Equal/custom split previews make shared expenses understandable. Main observed risk: Records require registered, verified counterparties. One change before re-release: Support batch recurring charges for invited or placeholder residents.

- Day 7: 3/5
- Final/exit: 3/5
- Task completion: 6/9
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: FIT-01, EFF-01

### SYN-073 — Nilufar D., 37 — 2/5 ★★☆☆☆

_Household, rent, and utilities · Uzbek Latin · Invited counterparty · Relevant use during days 24–30 · narrative archetype T-016_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Nilufar D. opened the app on 8 days and completed 3 of 8 meaningful task attempts. When I return, the balance view is calm and clear. I will not build a habit if a missed push means I have to hunt for a pending action. What worked: Errors and partial loads are surfaced instead of silently lying. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: MyID is deferred, but still gates every core financial action. One change before re-release: Validate APNs-denied and foreground-refresh recovery.

- Day 7: 1/5
- Final/exit: 2/5
- Task completion: 3/8
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Maybe; recommend: 3/10
- Observed issue IDs: ID-01, A11Y-01, NET-01, EFF-01

### SYN-074 — Dilnoza K., 22 — 4/5 ★★★★☆

_Household, rent, and utilities · Uzbek Latin · New installer · Relevant use during days 24–30 · narrative archetype T-013_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Dilnoza K. opened the app on 12 days and completed 10 of 12 meaningful task attempts. The monthly record works and the math is clear, but retyping the same people, title, and amount pattern every month is needless friction. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Add recurring rent and a copy-previous-month action.

- Day 7: 3/5
- Final/exit: 4/5
- Task completion: 10/12
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: ID-01, EFF-01, FIT-01, NET-01

### SYN-075 — Umid K., 44 — 3/5 ★★★☆☆

_Household, rent, and utilities · Uzbek Latin · Returning account · Dormant after week 2 · narrative archetype T-014_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Umid K. opened the app on 9 days and completed 6 of 9 meaningful task attempts. Acceptance and exact shares help trust, but repeated school and medical costs need templates and a respectful reminder rather than another manual chat. What worked: Errors and partial loads are surfaced instead of silently lying. Equal/custom split previews make shared expenses understandable. Main observed risk: Records require registered, verified counterparties. One change before re-release: Add reusable categories and consent-based reminders.

- Day 7: 4/5
- Final/exit: 3/5
- Task completion: 6/9
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: FIT-01, NET-01

### SYN-076 — Raʼno K., 58 — 3/5 ★★★☆☆

_Household, rent, and utilities · Russian · Invited counterparty · Relevant use during days 24–30 · narrative archetype T-015_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Raʼno K. opened the app on 16 days and completed 11 of 16 meaningful task attempts. The totals are readable at large text, yet dozens of residents and monthly repetition make registered-only entry impractical. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Support batch recurring charges for invited or placeholder residents.

- Day 7: 4/5
- Final/exit: 3/5
- Task completion: 11/16
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: EFF-01, FIT-01, NET-01

### SYN-077 — Nilufar K., 40 — 4/5 ★★★★☆

_Household, rent, and utilities · Uzbek Latin · New installer · Relevant use during days 24–30 · narrative archetype T-016_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Nilufar K. opened the app on 23 days and completed 21 of 23 meaningful task attempts. When I return, the balance view is calm and clear. I will not build a habit if a missed push means I have to hunt for a pending action. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Validate APNs-denied and foreground-refresh recovery.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 21/23
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: EFF-01, FIT-01

### SYN-078 — Dilnoza M., 25 — 2/5 ★★☆☆☆

_Household, rent, and utilities · Uzbek Latin · Invited counterparty · Opened but no completed relevant task during days 24–30 · narrative archetype T-013_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Dilnoza M. opened the app on 7 days and completed 3 of 7 meaningful task attempts. The monthly record works and the math is clear, but retyping the same people, title, and amount pattern every month is needless friction. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Add recurring rent and a copy-previous-month action.

- Day 7: 2/5
- Final/exit: 2/5
- Task completion: 3/7
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: FIT-01, EFF-01, NET-01

### SYN-079 — Umid M., 47 — 4/5 ★★★★☆

_Household, rent, and utilities · Uzbek Latin · Returning account · Relevant use during days 24–30 · narrative archetype T-014_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Umid M. opened the app on 14 days and completed 11 of 14 meaningful task attempts. Acceptance and exact shares help trust, but repeated school and medical costs need templates and a respectful reminder rather than another manual chat. What worked: Uzbek Latin, Russian, and English localization feels deliberate. Errors and partial loads are surfaced instead of silently lying. Main observed risk: Records require registered, verified counterparties. One change before re-release: Add reusable categories and consent-based reminders.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 11/14
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: EFF-01, NET-01, FIT-01

### SYN-080 — Raʼno M., 61 — 4/5 ★★★★☆

_Household, rent, and utilities · Uzbek Latin · Invited counterparty · Relevant use during days 24–30 · narrative archetype T-015_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Raʼno M. opened the app on 14 days and completed 12 of 14 meaningful task attempts. The totals are readable at large text, yet dozens of residents and monthly repetition make registered-only entry impractical. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Support batch recurring charges for invited or placeholder residents.

- Day 7: 4/5
- Final/exit: 4/5
- Task completion: 12/14
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: EFF-01, FIT-01

### SYN-081 — Nilufar M., 43 — 4/5 ★★★★☆

_Household, rent, and utilities · Uzbek (Cyrillic-preferred) · New installer · Relevant use during days 24–30 · narrative archetype T-016_

This is an English rendering of a fictional Uzbek (Cyrillic-preferred) diary, not a human quote. Across 30 modeled days, Nilufar M. opened the app on 7 days and completed 6 of 7 meaningful task attempts. When I return, the balance view is calm and clear. I will not build a habit if a missed push means I have to hunt for a pending action. What worked: Errors and partial loads are surfaced instead of silently lying. MyID is deferred until a protected financial action. Main observed risk: No recurring entry, repeat-last, or template flow. One change before re-release: Validate APNs-denied and foreground-refresh recovery.

- Day 7: 4/5
- Final/exit: 4/5
- Task completion: 6/7
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: NET-01, EFF-01, LANG-01

### SYN-082 — Jamshid A., 38 — 2/5 ★★☆☆☆

_Workplace loans and collections · Russian · Invited counterparty · Dormant after week 2 · narrative archetype T-017_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Jamshid A. opened the app on 4 days and completed 1 of 4 meaningful task attempts. A group is convenient, but sometimes I owe several workers and the group-debt shape only represents them owing me. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Support both group debt directions or state this use case is out of scope.

- Day 7: 2/5
- Final/exit: 2/5
- Task completion: 1/4
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: FIT-01, EFF-03

### SYN-083 — Sherali A., 27 — 2/5 ★★☆☆☆

_Workplace loans and collections · Uzbek Latin · New installer · Dormant after week 2 · narrative archetype T-018_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Sherali A. opened the app on 4 days and completed 1 of 4 meaningful task attempts. Collect-only is understandable after reading it, but the full workflow feels contractual for a routine advance. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Create a workplace-advance preset with the correct direction.

- Day 7: 2/5
- Final/exit: 2/5
- Task completion: 1/4
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: FIT-01, EFF-03

### SYN-084 — Nodira A., 29 — 3/5 ★★★☆☆

_Workplace loans and collections · Uzbek Latin · New installer · Relevant use during days 24–30 · narrative archetype T-019_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Nodira A. opened the app on 13 days and completed 7 of 13 meaningful task attempts. Search and group totals help, but I still have to remind people outside the app and cannot mark received cash from my side. What worked: Errors and partial loads are surfaced instead of silently lying. MyID is deferred until a protected financial action. Main observed risk: Invite codes do not redeem into a relationship. One change before re-release: Add a receiver-authorized record-received flow and safe nudges.

- Day 7: 5/5
- Final/exit: 3/5
- Task completion: 7/13
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Maybe; continue: Maybe; recommend: 5/10
- Observed issue IDs: NET-01, FLOW-01, FIT-04, EFF-03

### SYN-085 — Mansur A., 50 — 2/5 ★★☆☆☆

_Workplace loans and collections · Uzbek Latin · New installer · Opened but no completed relevant task during days 24–30 · narrative archetype T-020_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Mansur A. opened the app on 5 days and completed 2 of 5 meaningful task attempts. The ledger is more legible than a group chat, but language fallback and verification make me depend on a younger colleague. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: MyID is deferred, but still gates every core financial action. One change before re-release: Offer Uzbek Cyrillic and test the protected flow with older users.

- Day 7: 3/5
- Final/exit: 2/5
- Task completion: 2/5
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: ID-01, EFF-03, FLOW-01

### SYN-086 — Jamshid B., 41 — 1/5 ★☆☆☆☆

_Workplace loans and collections · Uzbek Latin · New installer · Blocked before first value · narrative archetype T-017_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Jamshid B. opened the app on 1 days and completed 0 of 1 meaningful task attempts. A group is convenient, but sometimes I owe several workers and the group-debt shape only represents them owing me. No product strength was reached before the modeled blocker. Main observed risk: Sign-in is limited to +998. One change before re-release: Support both group debt directions or state this use case is out of scope.

- Day 7: 1/5
- Final/exit: 1/5
- Task completion: 0/1
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 1/10
- Observed issue IDs: PHONE-01

### SYN-087 — Sherali B., 30 — 2/5 ★★☆☆☆

_Workplace loans and collections · Russian · New installer · Opened but no completed relevant task during days 24–30 · narrative archetype T-018_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Sherali B. opened the app on 8 days and completed 2 of 8 meaningful task attempts. Collect-only is understandable after reading it, but the full workflow feels contractual for a routine advance. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Create a workplace-advance preset with the correct direction.

- Day 7: 2/5
- Final/exit: 2/5
- Task completion: 2/8
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Maybe; continue: No; recommend: 2/10
- Observed issue IDs: FIT-01, FIT-04, EFF-03, FLOW-01

### SYN-088 — Nodira B., 32 — 2/5 ★★☆☆☆

_Workplace loans and collections · Uzbek Latin · Returning account · Opened but no completed relevant task during days 24–30 · narrative archetype T-019_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Nodira B. opened the app on 10 days and completed 5 of 10 meaningful task attempts. Search and group totals help, but I still have to remind people outside the app and cannot mark received cash from my side. What worked: Uzbek Latin, Russian, and English localization feels deliberate. Errors and partial loads are surfaced instead of silently lying. Main observed risk: Records require registered, verified counterparties. One change before re-release: Add a receiver-authorized record-received flow and safe nudges.

- Day 7: 5/5
- Final/exit: 2/5
- Task completion: 5/10
- Primary assigned task unaided: Pass; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Maybe; continue: No; recommend: 2/10
- Observed issue IDs: NET-01, EFF-03, FLOW-01, FIT-01, FIT-04

### SYN-089 — Mansur B., 53 — 2/5 ★★☆☆☆

_Workplace loans and collections · Uzbek Latin · Invited counterparty · Opened but no completed relevant task during days 24–30 · narrative archetype T-020_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Mansur B. opened the app on 5 days and completed 2 of 5 meaningful task attempts. The ledger is more legible than a group chat, but language fallback and verification make me depend on a younger colleague. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Invite codes do not redeem into a relationship. One change before re-release: Offer Uzbek Cyrillic and test the protected flow with older users.

- Day 7: 5/5
- Final/exit: 2/5
- Task completion: 2/5
- Primary assigned task unaided: Pass; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: FIT-04, EFF-03, FLOW-01

### SYN-090 — Jamshid D., 44 — 2/5 ★★☆☆☆

_Workplace loans and collections · Uzbek Latin · Returning account · Relevant use during days 24–30 · narrative archetype T-017_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Jamshid D. opened the app on 12 days and completed 5 of 12 meaningful task attempts. A group is convenient, but sometimes I owe several workers and the group-debt shape only represents them owing me. What worked: Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Group debt supports members owing the creator only. One change before re-release: Support both group debt directions or state this use case is out of scope.

- Day 7: 3/5
- Final/exit: 2/5
- Task completion: 5/12
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Maybe; continue: Maybe; recommend: 2/10
- Observed issue IDs: FIT-03, EFF-03, FLOW-01, FIT-04

### SYN-091 — Sherali D., 33 — 1/5 ★☆☆☆☆

_Workplace loans and collections · Uzbek (Cyrillic-preferred) · Returning account · Opened but no completed relevant task during days 24–30 · narrative archetype T-018_

This is an English rendering of a fictional Uzbek (Cyrillic-preferred) diary, not a human quote. Across 30 modeled days, Sherali D. opened the app on 5 days and completed 1 of 5 meaningful task attempts. Collect-only is understandable after reading it, but the full workflow feels contractual for a routine advance. No product strength was reached before the modeled blocker. Main observed risk: Records require registered, verified counterparties. One change before re-release: Create a workplace-advance preset with the correct direction.

- Day 7: 1/5
- Final/exit: 1/5
- Task completion: 1/5
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Maybe; continue: No; recommend: 0/10
- Observed issue IDs: FIT-03, LANG-01, FIT-01, EFF-03, FLOW-01

### SYN-092 — Nodira D., 35 — 3/5 ★★★☆☆

_Workplace loans and collections · Uzbek (Cyrillic-preferred) · New installer · Relevant use during days 24–30 · narrative archetype T-019_

This is an English rendering of a fictional Uzbek (Cyrillic-preferred) diary, not a human quote. Across 30 modeled days, Nodira D. opened the app on 6 days and completed 4 of 6 meaningful task attempts. Search and group totals help, but I still have to remind people outside the app and cannot mark received cash from my side. What worked: MyID is deferred until a protected financial action. Errors and partial loads are surfaced instead of silently lying. Main observed risk: Invite codes do not redeem into a relationship. One change before re-release: Add a receiver-authorized record-received flow and safe nudges.

- Day 7: 5/5
- Final/exit: 3/5
- Task completion: 4/6
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: LANG-01, FIT-04, NET-01, FLOW-01

### SYN-093 — Mansur D., 56 — 3/5 ★★★☆☆

_Workplace loans and collections · English · New installer · Occasional / lapsed late · narrative archetype T-020_

This is an English rendering of a fictional English diary, not a human quote. Across 30 modeled days, Mansur D. opened the app on 7 days and completed 4 of 7 meaningful task attempts. The ledger is more legible than a group chat, but language fallback and verification make me depend on a younger colleague. What worked: MyID is deferred until a protected financial action. Main observed risk: Invite codes do not redeem into a relationship. One change before re-release: Offer Uzbek Cyrillic and test the protected flow with older users.

- Day 7: 2/5
- Final/exit: 3/5
- Task completion: 4/7
- Primary assigned task unaided: Pass; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: FIT-04, EFF-03, FLOW-01

### SYN-094 — Jamshid K., 47 — 2/5 ★★☆☆☆

_Workplace loans and collections · Uzbek Latin · New installer · Opened but no completed relevant task during days 24–30 · narrative archetype T-017_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Jamshid K. opened the app on 7 days and completed 3 of 7 meaningful task attempts. A group is convenient, but sometimes I owe several workers and the group-debt shape only represents them owing me. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Group debt supports members owing the creator only. One change before re-release: Support both group debt directions or state this use case is out of scope.

- Day 7: 2/5
- Final/exit: 2/5
- Task completion: 3/7
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: FIT-03, EFF-03, FLOW-01

### SYN-095 — Sherali K., 36 — 1/5 ★☆☆☆☆

_Workplace loans and collections · Uzbek Latin · Returning account · Dormant after week 2 · narrative archetype T-018_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Sherali K. opened the app on 5 days and completed 1 of 5 meaningful task attempts. Collect-only is understandable after reading it, but the full workflow feels contractual for a routine advance. What worked: Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Group debt supports members owing the creator only. One change before re-release: Create a workplace-advance preset with the correct direction.

- Day 7: 2/5
- Final/exit: 1/5
- Task completion: 1/5
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 1/10
- Observed issue IDs: FIT-03, FIT-04, EFF-03, FLOW-01

### SYN-096 — Nodira K., 38 — 1/5 ★☆☆☆☆

_Workplace loans and collections · English · Invited counterparty · Dormant after week 2 · narrative archetype T-019_

This is an English rendering of a fictional English diary, not a human quote. Across 30 modeled days, Nodira K. opened the app on 5 days and completed 1 of 5 meaningful task attempts. Search and group totals help, but I still have to remind people outside the app and cannot mark received cash from my side. What worked: MyID is deferred until a protected financial action. Main observed risk: MyID is deferred, but still gates every core financial action. One change before re-release: Add a receiver-authorized record-received flow and safe nudges.

- Day 7: 1/5
- Final/exit: 1/5
- Task completion: 1/5
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 1/10
- Observed issue IDs: ID-01, EFF-03, FLOW-01

### SYN-097 — Mansur K., 59 — 2/5 ★★☆☆☆

_Workplace loans and collections · Uzbek Latin · New installer · Occasional / lapsed late · narrative archetype T-020_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Mansur K. opened the app on 9 days and completed 4 of 9 meaningful task attempts. The ledger is more legible than a group chat, but language fallback and verification make me depend on a younger colleague. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Offer Uzbek Cyrillic and test the protected flow with older users.

- Day 7: 1/5
- Final/exit: 2/5
- Task completion: 4/9
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Maybe; continue: No; recommend: 2/10
- Observed issue IDs: ID-01, A11Y-01, FIT-01, EFF-03, FLOW-01, FIT-04

### SYN-098 — Jamshid M., 50 — 2/5 ★★☆☆☆

_Workplace loans and collections · Russian · Invited counterparty · Occasional / lapsed late · narrative archetype T-017_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Jamshid M. opened the app on 5 days and completed 2 of 5 meaningful task attempts. A group is convenient, but sometimes I owe several workers and the group-debt shape only represents them owing me. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Group debt supports members owing the creator only. One change before re-release: Support both group debt directions or state this use case is out of scope.

- Day 7: 2/5
- Final/exit: 2/5
- Task completion: 2/5
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: FIT-03, FIT-04, NET-01

### SYN-099 — Sherali M., 39 — 3/5 ★★★☆☆

_Workplace loans and collections · Uzbek Latin · Invited counterparty · Occasional / lapsed late · narrative archetype T-018_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Sherali M. opened the app on 6 days and completed 3 of 6 meaningful task attempts. Collect-only is understandable after reading it, but the full workflow feels contractual for a routine advance. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Create a workplace-advance preset with the correct direction.

- Day 7: 2/5
- Final/exit: 3/5
- Task completion: 3/6
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: FIT-01, NET-01, EFF-03, FLOW-01

### SYN-100 — Nodira M., 41 — 2/5 ★★☆☆☆

_Workplace loans and collections · Russian · Returning account · Dormant after week 2 · narrative archetype T-019_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Nodira M. opened the app on 4 days and completed 1 of 4 meaningful task attempts. Search and group totals help, but I still have to remind people outside the app and cannot mark received cash from my side. What worked: Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Add a receiver-authorized record-received flow and safe nudges.

- Day 7: 2/5
- Final/exit: 2/5
- Task completion: 1/4
- Primary assigned task unaided: Pass; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: FIT-01, FIT-04, EFF-03

### SYN-101 — Mansur M., 62 — 2/5 ★★☆☆☆

_Workplace loans and collections · Russian · Returning account · Opened but no completed relevant task during days 24–30 · narrative archetype T-020_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Mansur M. opened the app on 7 days and completed 3 of 7 meaningful task attempts. The ledger is more legible than a group chat, but language fallback and verification make me depend on a younger colleague. What worked: Uzbek Latin, Russian, and English localization feels deliberate. Errors and partial loads are surfaced instead of silently lying. Main observed risk: Invite codes do not redeem into a relationship. One change before re-release: Offer Uzbek Cyrillic and test the protected flow with older users.

- Day 7: 2/5
- Final/exit: 2/5
- Task completion: 3/7
- Primary assigned task unaided: Pass; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: FIT-04, EFF-03, FLOW-01, NET-01

### SYN-102 — Rustam A., 30 — 1/5 ★☆☆☆☆

_Freelancer and business receivables · Uzbek Latin · New installer · Blocked before first value · narrative archetype T-021_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Rustam A. opened the app on 2 days and completed 0 of 2 meaningful task attempts. Due dates and explicit direction finally match my work. Clients who will not install Qarz-Qurs remain invisible, so this cannot be my only receivables record. No product strength was reached before the modeled blocker. Main observed risk: Sign-in is limited to +998. One change before re-release: Allow private client entries with optional later claiming.

- Day 7: 1/5
- Final/exit: 1/5
- Task completion: 0/2
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 1/10
- Observed issue IDs: PHONE-01

### SYN-103 — Sabina A., 20 — 2/5 ★★☆☆☆

_Freelancer and business receivables · English · New installer · Opened but no completed relevant task during days 24–30 · narrative archetype T-022_

This is an English rendering of a fictional English diary, not a human quote. Across 30 modeled days, Sabina A. opened the app on 7 days and completed 3 of 7 meaningful task attempts. The receipt and acceptance language are reassuring. A local fallback export must never look complete when the server feed is capped. What worked: Errors and partial loads are surfaced instead of silently lying. Main observed risk: MyID is deferred, but still gates every core financial action. One change before re-release: Ship a complete, filterable server statement with scope and date range.

- Day 7: 3/5
- Final/exit: 2/5
- Task completion: 3/7
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: NET-01, ID-01

### SYN-104 — Madina A., 34 — 1/5 ★☆☆☆☆

_Freelancer and business receivables · Uzbek Latin · New installer · Occasional / lapsed late · narrative archetype T-023_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Madina A. opened the app on 7 days and completed 3 of 7 meaningful task attempts. The first student is easy; repeating the same fee for every month and every family is where the app loses me. What worked: Uzbek Latin, Russian, and English localization feels deliberate. MyID is deferred until a protected financial action. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Add recurring invoices and one-tap repeat.

- Day 7: 1/5
- Final/exit: 1/5
- Task completion: 3/7
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Maybe; continue: No; recommend: 0/10
- Observed issue IDs: ID-01, FLOW-01, EXP-01, REL-01, FIT-01

### SYN-105 — Davron A., 27 — 2/5 ★★☆☆☆

_Freelancer and business receivables · Uzbek Latin · New installer · Relevant use during days 24–30 · narrative archetype T-024_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Davron A. opened the app on 7 days and completed 3.5 of 7 meaningful task attempts. Search is useful, but a hard two-hundred-row ceiling makes totals and exports dangerous for exactly the account that needs them most. What worked: Uzbek Latin, Russian, and English localization feels deliberate. MyID is deferred until a protected financial action. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Paginate the full ledger and prove export completeness.

- Day 7: 2/5
- Final/exit: 2/5
- Task completion: 3.5/7
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: No; continue: Maybe; recommend: 2/10
- Observed issue IDs: ID-01, EXP-01, SCALE-01, REL-01

### SYN-106 — Rustam B., 33 — 3/5 ★★★☆☆

_Freelancer and business receivables · Russian · Returning account · Occasional / lapsed late · narrative archetype T-021_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Rustam B. opened the app on 10 days and completed 7 of 10 meaningful task attempts. Due dates and explicit direction finally match my work. Clients who will not install Qarz-Qurs remain invisible, so this cannot be my only receivables record. What worked: The pair form states “they owe me” versus “I owe them” before saving. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Allow private client entries with optional later claiming.

- Day 7: 4/5
- Final/exit: 3/5
- Task completion: 7/10
- Primary assigned task unaided: Pass; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: FLOW-01, EXP-01, REL-01, FIT-01

### SYN-107 — Sabina B., 23 — 2/5 ★★☆☆☆

_Freelancer and business receivables · Russian · Invited counterparty · Opened but no completed relevant task during days 24–30 · narrative archetype T-022_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Sabina B. opened the app on 10 days and completed 5 of 10 meaningful task attempts. The receipt and acceptance language are reassuring. A local fallback export must never look complete when the server feed is capped. What worked: Uzbek Latin, Russian, and English localization feels deliberate. MyID is deferred until a protected financial action. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Ship a complete, filterable server statement with scope and date range.

- Day 7: 3/5
- Final/exit: 2/5
- Task completion: 5/10
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Maybe; continue: No; recommend: 2/10
- Observed issue IDs: ID-01, EXP-01, REL-01, FIT-01, FLOW-01

### SYN-108 — Madina B., 37 — 4/5 ★★★★☆

_Freelancer and business receivables · Uzbek Latin · Returning account · Opened but no completed relevant task during days 24–30 · narrative archetype T-023_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Madina B. opened the app on 10 days and completed 7 of 10 meaningful task attempts. The first student is easy; repeating the same fee for every month and every family is where the app loses me. What worked: Errors and partial loads are surfaced instead of silently lying. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: No creditor-side record-received or collect-all action. One change before re-release: Add recurring invoices and one-tap repeat.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 7/10
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: NET-01, FLOW-01, EXP-01

### SYN-109 — Davron B., 30 — 3/5 ★★★☆☆

_Freelancer and business receivables · Uzbek Latin · Returning account · Relevant use during days 24–30 · narrative archetype T-024_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Davron B. opened the app on 7 days and completed 4.5 of 7 meaningful task attempts. Search is useful, but a hard two-hundred-row ceiling makes totals and exports dangerous for exactly the account that needs them most. What worked: The pair form states “they owe me” versus “I owe them” before saving. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Paginate the full ledger and prove export completeness.

- Day 7: 5/5
- Final/exit: 3/5
- Task completion: 4.5/7
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Maybe; continue: Maybe; recommend: 5/10
- Observed issue IDs: FLOW-01, EXP-01, SCALE-01, REL-01, FIT-01

### SYN-110 — Rustam D., 36 — 3/5 ★★★☆☆

_Freelancer and business receivables · Uzbek (Cyrillic-preferred) · New installer · Occasional / lapsed late · narrative archetype T-021_

This is an English rendering of a fictional Uzbek (Cyrillic-preferred) diary, not a human quote. Across 30 modeled days, Rustam D. opened the app on 12 days and completed 9 of 12 meaningful task attempts. Due dates and explicit direction finally match my work. Clients who will not install Qarz-Qurs remain invisible, so this cannot be my only receivables record. What worked: MyID is deferred until a protected financial action. The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Allow private client entries with optional later claiming.

- Day 7: 4/5
- Final/exit: 3/5
- Task completion: 9/12
- Primary assigned task unaided: Pass; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: LANG-01, FLOW-01, EXP-01, REL-01, FIT-01

### SYN-111 — Sabina D., 26 — 4/5 ★★★★☆

_Freelancer and business receivables · Uzbek Latin · Invited counterparty · Relevant use during days 24–30 · narrative archetype T-022_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Sabina D. opened the app on 6 days and completed 5 of 6 meaningful task attempts. The receipt and acceptance language are reassuring. A local fallback export must never look complete when the server feed is capped. What worked: MyID is deferred until a protected financial action. The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Ship a complete, filterable server statement with scope and date range.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 5/6
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: FLOW-01, EXP-01, REL-01

### SYN-112 — Madina D., 40 — 3/5 ★★★☆☆

_Freelancer and business receivables · Uzbek Latin · Returning account · Opened but no completed relevant task during days 24–30 · narrative archetype T-023_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Madina D. opened the app on 16 days and completed 12 of 16 meaningful task attempts. The first student is easy; repeating the same fee for every month and every family is where the app loses me. What worked: The pair form states “they owe me” versus “I owe them” before saving. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Add recurring invoices and one-tap repeat.

- Day 7: 4/5
- Final/exit: 3/5
- Task completion: 12/16
- Primary assigned task unaided: Pass; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: FLOW-01, EXP-01, NET-01, FIT-01

### SYN-113 — Davron D., 33 — 3/5 ★★★☆☆

_Freelancer and business receivables · Uzbek (Cyrillic-preferred) · Returning account · Occasional / lapsed late · narrative archetype T-024_

This is an English rendering of a fictional Uzbek (Cyrillic-preferred) diary, not a human quote. Across 30 modeled days, Davron D. opened the app on 11 days and completed 7 of 11 meaningful task attempts. Search is useful, but a hard two-hundred-row ceiling makes totals and exports dangerous for exactly the account that needs them most. What worked: The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Paginate the full ledger and prove export completeness.

- Day 7: 4/5
- Final/exit: 3/5
- Task completion: 7/11
- Primary assigned task unaided: Pass; D30 relevant use: No; D30 any open: No
- Trust ledger: Maybe; continue: Maybe; recommend: 5/10
- Observed issue IDs: LANG-01, FLOW-01, EXP-01, SCALE-01, REL-01, FIT-01

### SYN-114 — Rustam K., 39 — 3/5 ★★★☆☆

_Freelancer and business receivables · Uzbek Latin · Invited counterparty · Relevant use during days 24–30 · narrative archetype T-021_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Rustam K. opened the app on 9 days and completed 6 of 9 meaningful task attempts. Due dates and explicit direction finally match my work. Clients who will not install Qarz-Qurs remain invisible, so this cannot be my only receivables record. What worked: Errors and partial loads are surfaced instead of silently lying. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Allow private client entries with optional later claiming.

- Day 7: 4/5
- Final/exit: 3/5
- Task completion: 6/9
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: NET-01, EXP-01, ID-01, FIT-01

### SYN-115 — Sabina K., 29 — 3/5 ★★★☆☆

_Freelancer and business receivables · English · Invited counterparty · Relevant use during days 24–30 · narrative archetype T-022_

This is an English rendering of a fictional English diary, not a human quote. Across 30 modeled days, Sabina K. opened the app on 6 days and completed 4 of 6 meaningful task attempts. The receipt and acceptance language are reassuring. A local fallback export must never look complete when the server feed is capped. What worked: MyID is deferred until a protected financial action. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Ship a complete, filterable server statement with scope and date range.

- Day 7: 3/5
- Final/exit: 3/5
- Task completion: 4/6
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: FIT-01, FLOW-01, EXP-01, REL-01

### SYN-116 — Madina K., 43 — 3/5 ★★★☆☆

_Freelancer and business receivables · Uzbek Latin · New installer · Relevant use during days 24–30 · narrative archetype T-023_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Madina K. opened the app on 13 days and completed 10 of 13 meaningful task attempts. The first student is easy; repeating the same fee for every month and every family is where the app loses me. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Add recurring invoices and one-tap repeat.

- Day 7: 3/5
- Final/exit: 3/5
- Task completion: 10/13
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: FIT-01, FLOW-01, EXP-01, NET-01, REL-01

### SYN-117 — Davron K., 36 — 3/5 ★★★☆☆

_Freelancer and business receivables · Uzbek Latin · Invited counterparty · Occasional / lapsed late · narrative archetype T-024_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Davron K. opened the app on 10 days and completed 6.5 of 10 meaningful task attempts. Search is useful, but a hard two-hundred-row ceiling makes totals and exports dangerous for exactly the account that needs them most. What worked: MyID is deferred until a protected financial action. The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Paginate the full ledger and prove export completeness.

- Day 7: 4/5
- Final/exit: 3/5
- Task completion: 6.5/10
- Primary assigned task unaided: Pass; D30 relevant use: No; D30 any open: No
- Trust ledger: Maybe; continue: Maybe; recommend: 5/10
- Observed issue IDs: NET-01, EXP-01, SCALE-01, REL-01, FIT-01, FLOW-01

### SYN-118 — Rustam M., 42 — 3/5 ★★★☆☆

_Freelancer and business receivables · Russian · New installer · Dormant after week 2 · narrative archetype T-021_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Rustam M. opened the app on 7 days and completed 4 of 7 meaningful task attempts. Due dates and explicit direction finally match my work. Clients who will not install Qarz-Qurs remain invisible, so this cannot be my only receivables record. What worked: MyID is deferred until a protected financial action. The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Allow private client entries with optional later claiming.

- Day 7: 4/5
- Final/exit: 3/5
- Task completion: 4/7
- Primary assigned task unaided: Pass; D30 relevant use: No; D30 any open: No
- Trust ledger: Maybe; continue: Maybe; recommend: 5/10
- Observed issue IDs: FLOW-01, EXP-01, REL-01, FIT-01

### SYN-119 — Sabina M., 32 — 3/5 ★★★☆☆

_Freelancer and business receivables · Russian · New installer · Occasional / lapsed late · narrative archetype T-022_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Sabina M. opened the app on 9 days and completed 6 of 9 meaningful task attempts. The receipt and acceptance language are reassuring. A local fallback export must never look complete when the server feed is capped. What worked: Uzbek Latin, Russian, and English localization feels deliberate. MyID is deferred until a protected financial action. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Ship a complete, filterable server statement with scope and date range.

- Day 7: 3/5
- Final/exit: 3/5
- Task completion: 6/9
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: ID-01, FLOW-01, EXP-01, REL-01, FIT-01

### SYN-120 — Madina M., 46 — 3/5 ★★★☆☆

_Freelancer and business receivables · Uzbek Latin · New installer · Occasional / lapsed late · narrative archetype T-023_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Madina M. opened the app on 10 days and completed 7 of 10 meaningful task attempts. The first student is easy; repeating the same fee for every month and every family is where the app loses me. What worked: MyID is deferred until a protected financial action. The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Add recurring invoices and one-tap repeat.

- Day 7: 4/5
- Final/exit: 3/5
- Task completion: 7/10
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: FLOW-01, EXP-01, REL-01, FIT-01

### SYN-121 — Davron M., 39 — 3/5 ★★★☆☆

_Freelancer and business receivables · Russian · Invited counterparty · Dormant after week 2 · narrative archetype T-024_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Davron M. opened the app on 9 days and completed 5.5 of 9 meaningful task attempts. Search is useful, but a hard two-hundred-row ceiling makes totals and exports dangerous for exactly the account that needs them most. What worked: Uzbek Latin, Russian, and English localization feels deliberate. Errors and partial loads are surfaced instead of silently lying. Main observed risk: MyID is deferred, but still gates every core financial action. One change before re-release: Paginate the full ledger and prove export completeness.

- Day 7: 3/5
- Final/exit: 3/5
- Task completion: 5.5/9
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Maybe; continue: Maybe; recommend: 5/10
- Observed issue IDs: ID-01, NET-01, EXP-01, SCALE-01

### SYN-122 — Malika A., 26 — 1/5 ★☆☆☆☆

_Mahalla, to‘y, and community collections · Uzbek Latin · Invited counterparty · Opened but no completed relevant task during days 24–30 · narrative archetype T-025_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Malika A. opened the app on 5 days and completed 1 of 5 meaningful task attempts. People are willing to contribute, but calling the pool a debt changes the social meaning and the non-users cannot be recorded. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Create a contribution pool with pledged, paid, and remaining states.

- Day 7: 1/5
- Final/exit: 1/5
- Task completion: 1/5
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Yes; continue: No; recommend: 1/10
- Observed issue IDs: FIT-01, FIT-04, EFF-02, EFF-01, FLOW-01

### SYN-123 — Feruza A., 49 — 2/5 ★★☆☆☆

_Mahalla, to‘y, and community collections · English · New installer · Opened but no completed relevant task during days 24–30 · narrative archetype T-026_

This is an English rendering of a fictional English diary, not a human quote. Across 30 modeled days, Feruza A. opened the app on 6 days and completed 2 of 6 meaningful task attempts. I need forty households every month, not forty verified chats. Manual reminders and payer-only settlement do not match collection work. What worked: MyID is deferred until a protected financial action. Errors and partial loads are surfaced instead of silently lying. Main observed risk: Records require registered, verified counterparties. One change before re-release: Build a community collection flow with repeat schedules.

- Day 7: 3/5
- Final/exit: 2/5
- Task completion: 2/6
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: FIT-01, EFF-02, NET-01, FLOW-01, EFF-03

### SYN-124 — Zarina A., 18 — 2/5 ★★☆☆☆

_Mahalla, to‘y, and community collections · Uzbek Latin · Returning account · Dormant after week 2 · narrative archetype T-027_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Zarina A. opened the app on 7 days and completed 3 of 7 meaningful task attempts. The app is precise, but a gift ledger is not the same as a debt contract. I need family-friendly words and guests who can stay offline. What worked: Errors and partial loads are surfaced instead of silently lying. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Add a private gift/reciprocity ledger type.

- Day 7: 4/5
- Final/exit: 2/5
- Task completion: 3/7
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: NET-01, EFF-01, FLOW-01, EFF-03, FIT-01

### SYN-125 — Maftuna A., 51 — 2/5 ★★☆☆☆

_Mahalla, to‘y, and community collections · English · Invited counterparty · Occasional / lapsed late · narrative archetype T-028_

This is an English rendering of a fictional English diary, not a human quote. Across 30 modeled days, Maftuna A. opened the app on 6 days and completed 2 of 6 meaningful task attempts. The current model can show amounts but not the meaning of pledged, received, and distributed funds. I would not force donors into debt language. What worked: Errors and partial loads are surfaced instead of silently lying. MyID is deferred until a protected financial action. Main observed risk: MyID is deferred, but still gates every core financial action. One change before re-release: Explicitly exclude charity or add an accountable fund model.

- Day 7: 2/5
- Final/exit: 2/5
- Task completion: 2/6
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: NET-01, ID-01, EFF-01, EFF-03

### SYN-126 — Malika B., 29 — 1/5 ★☆☆☆☆

_Mahalla, to‘y, and community collections · Uzbek Latin · New installer · Blocked before first value · narrative archetype T-025_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Malika B. opened the app on 5 days and completed 0 of 5 meaningful task attempts. People are willing to contribute, but calling the pool a debt changes the social meaning and the non-users cannot be recorded. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Invite codes do not redeem into a relationship. One change before re-release: Create a contribution pool with pledged, paid, and remaining states.

- Day 7: 1/5
- Final/exit: 1/5
- Task completion: 0/5
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Maybe; continue: No; recommend: 0/10
- Observed issue IDs: ID-01, A11Y-01, FIT-04, FLOW-01

### SYN-127 — Feruza B., 52 — 2/5 ★★☆☆☆

_Mahalla, to‘y, and community collections · Uzbek (Cyrillic-preferred) · New installer · Occasional / lapsed late · narrative archetype T-026_

This is an English rendering of a fictional Uzbek (Cyrillic-preferred) diary, not a human quote. Across 30 modeled days, Feruza B. opened the app on 11 days and completed 4 of 11 meaningful task attempts. I need forty households every month, not forty verified chats. Manual reminders and payer-only settlement do not match collection work. What worked: MyID is deferred until a protected financial action. Errors and partial loads are surfaced instead of silently lying. Main observed risk: Records require registered, verified counterparties. One change before re-release: Build a community collection flow with repeat schedules.

- Day 7: 2/5
- Final/exit: 2/5
- Task completion: 4/11
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Maybe; continue: No; recommend: 2/10
- Observed issue IDs: FIT-01, FIT-04, NET-01, EFF-01, LANG-01, FLOW-01, EFF-03, EFF-02

### SYN-128 — Zarina B., 20 — 2/5 ★★☆☆☆

_Mahalla, to‘y, and community collections · Uzbek Latin · New installer · Occasional / lapsed late · narrative archetype T-027_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Zarina B. opened the app on 5 days and completed 2 of 5 meaningful task attempts. The app is precise, but a gift ledger is not the same as a debt contract. I need family-friendly words and guests who can stay offline. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Add a private gift/reciprocity ledger type.

- Day 7: 1/5
- Final/exit: 2/5
- Task completion: 2/5
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: FIT-01, FIT-04, EFF-02, EFF-01, NET-01

### SYN-129 — Maftuna B., 54 — 2/5 ★★☆☆☆

_Mahalla, to‘y, and community collections · Russian · Invited counterparty · Dormant after week 2 · narrative archetype T-028_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Maftuna B. opened the app on 4 days and completed 1 of 4 meaningful task attempts. The current model can show amounts but not the meaning of pledged, received, and distributed funds. I would not force donors into debt language. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Explicitly exclude charity or add an accountable fund model.

- Day 7: 2/5
- Final/exit: 2/5
- Task completion: 1/4
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: FIT-01, FIT-04, EFF-02, EFF-01

### SYN-130 — Malika D., 32 — 2/5 ★★☆☆☆

_Mahalla, to‘y, and community collections · Uzbek Latin · New installer · Occasional / lapsed late · narrative archetype T-025_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Malika D. opened the app on 5 days and completed 2 of 5 meaningful task attempts. People are willing to contribute, but calling the pool a debt changes the social meaning and the non-users cannot be recorded. What worked: MyID is deferred until a protected financial action. Errors and partial loads are surfaced instead of silently lying. Main observed risk: Records require registered, verified counterparties. One change before re-release: Create a contribution pool with pledged, paid, and remaining states.

- Day 7: 1/5
- Final/exit: 2/5
- Task completion: 2/5
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: FIT-01, FIT-04, NET-01, EFF-01, FLOW-01

### SYN-131 — Feruza D., 55 — 2/5 ★★☆☆☆

_Mahalla, to‘y, and community collections · Uzbek Latin · Returning account · Opened but no completed relevant task during days 24–30 · narrative archetype T-026_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Feruza D. opened the app on 5 days and completed 1.5 of 5 meaningful task attempts. I need forty households every month, not forty verified chats. Manual reminders and payer-only settlement do not match collection work. What worked: Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: No fund/pool model for mahalla, to‘y, or community collections. One change before re-release: Build a community collection flow with repeat schedules.

- Day 7: 2/5
- Final/exit: 2/5
- Task completion: 1.5/5
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: FIT-02, FIT-04, EFF-02, EFF-01, FLOW-01

### SYN-132 — Zarina D., 23 — 2/5 ★★☆☆☆

_Mahalla, to‘y, and community collections · Russian · New installer · Relevant use during days 24–30 · narrative archetype T-027_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Zarina D. opened the app on 4 days and completed 1 of 4 meaningful task attempts. The app is precise, but a gift ledger is not the same as a debt contract. I need family-friendly words and guests who can stay offline. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Add a private gift/reciprocity ledger type.

- Day 7: 1/5
- Final/exit: 2/5
- Task completion: 1/4
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Maybe; recommend: 3/10
- Observed issue IDs: FIT-01, FIT-04, EFF-02, EFF-01

### SYN-133 — Maftuna D., 57 — 1/5 ★☆☆☆☆

_Mahalla, to‘y, and community collections · Uzbek (Cyrillic-preferred) · Returning account · Blocked before first value · narrative archetype T-028_

This is an English rendering of a fictional Uzbek (Cyrillic-preferred) diary, not a human quote. Across 30 modeled days, Maftuna D. opened the app on 4 days and completed 0 of 4 meaningful task attempts. The current model can show amounts but not the meaning of pledged, received, and distributed funds. I would not force donors into debt language. No product strength was reached before the modeled blocker. Main observed risk: Sign-in is limited to +998. One change before re-release: Explicitly exclude charity or add an accountable fund model.

- Day 7: 1/5
- Final/exit: 1/5
- Task completion: 0/4
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Maybe; continue: No; recommend: 0/10
- Observed issue IDs: PHONE-01

### SYN-134 — Malika K., 35 — 2/5 ★★☆☆☆

_Mahalla, to‘y, and community collections · Russian · Invited counterparty · Dormant after week 2 · narrative archetype T-025_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Malika K. opened the app on 4 days and completed 1 of 4 meaningful task attempts. People are willing to contribute, but calling the pool a debt changes the social meaning and the non-users cannot be recorded. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Create a contribution pool with pledged, paid, and remaining states.

- Day 7: 1/5
- Final/exit: 2/5
- Task completion: 1/4
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: FIT-01, FIT-04, EFF-02, EFF-01

### SYN-135 — Feruza K., 58 — 1/5 ★☆☆☆☆

_Mahalla, to‘y, and community collections · Russian · Returning account · Blocked before first value · narrative archetype T-026_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Feruza K. opened the app on 3 days and completed 0 of 3 meaningful task attempts. I need forty households every month, not forty verified chats. Manual reminders and payer-only settlement do not match collection work. What worked: Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Build a community collection flow with repeat schedules.

- Day 7: 1/5
- Final/exit: 1/5
- Task completion: 0/3
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 1/10
- Observed issue IDs: FIT-01, FIT-04, EFF-02

### SYN-136 — Zarina K., 26 — 2/5 ★★☆☆☆

_Mahalla, to‘y, and community collections · Uzbek Latin · New installer · Occasional / lapsed late · narrative archetype T-027_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Zarina K. opened the app on 3 days and completed 1 of 3 meaningful task attempts. The app is precise, but a gift ledger is not the same as a debt contract. I need family-friendly words and guests who can stay offline. What worked: Errors and partial loads are surfaced instead of silently lying. Main observed risk: MyID is deferred, but still gates every core financial action. One change before re-release: Add a private gift/reciprocity ledger type.

- Day 7: 1/5
- Final/exit: 2/5
- Task completion: 1/3
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: ID-01, NET-01

### SYN-137 — Maftuna K., 60 — 2/5 ★★☆☆☆

_Mahalla, to‘y, and community collections · Uzbek Latin · New installer · Occasional / lapsed late · narrative archetype T-028_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Maftuna K. opened the app on 5 days and completed 2 of 5 meaningful task attempts. The current model can show amounts but not the meaning of pledged, received, and distributed funds. I would not force donors into debt language. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Explicitly exclude charity or add an accountable fund model.

- Day 7: 1/5
- Final/exit: 2/5
- Task completion: 2/5
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: FIT-01, EFF-02, EFF-01, FLOW-01

### SYN-138 — Malika M., 38 — 1/5 ★☆☆☆☆

_Mahalla, to‘y, and community collections · Uzbek Latin · New installer · Blocked before first value · narrative archetype T-025_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Malika M. opened the app on 3 days and completed 0 of 3 meaningful task attempts. People are willing to contribute, but calling the pool a debt changes the social meaning and the non-users cannot be recorded. No product strength was reached before the modeled blocker. Main observed risk: Invite codes do not redeem into a relationship. One change before re-release: Create a contribution pool with pledged, paid, and remaining states.

- Day 7: 1/5
- Final/exit: 1/5
- Task completion: 0/3
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Yes; continue: No; recommend: 1/10
- Observed issue IDs: ID-01, FIT-04

### SYN-139 — Feruza M., 61 — 1/5 ★☆☆☆☆

_Mahalla, to‘y, and community collections · Russian · Returning account · Relevant use during days 24–30 · narrative archetype T-026_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Feruza M. opened the app on 11 days and completed 2.5 of 11 meaningful task attempts. I need forty households every month, not forty verified chats. Manual reminders and payer-only settlement do not match collection work. What worked: Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Build a community collection flow with repeat schedules.

- Day 7: 2/5
- Final/exit: 1/5
- Task completion: 2.5/11
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Maybe; continue: Maybe; recommend: 0/10
- Observed issue IDs: FIT-02, FIT-04, EFF-02, EFF-01, FLOW-01, EFF-03, FIT-01

### SYN-140 — Zarina M., 29 — 1/5 ★☆☆☆☆

_Mahalla, to‘y, and community collections · Uzbek Latin · Returning account · Opened but no completed relevant task during days 24–30 · narrative archetype T-027_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Zarina M. opened the app on 7 days and completed 1.5 of 7 meaningful task attempts. The app is precise, but a gift ledger is not the same as a debt contract. I need family-friendly words and guests who can stay offline. What worked: Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Add a private gift/reciprocity ledger type.

- Day 7: 1/5
- Final/exit: 1/5
- Task completion: 1.5/7
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Maybe; continue: No; recommend: 0/10
- Observed issue IDs: FIT-01, FIT-04, EFF-02, EFF-01, FLOW-01, EFF-03, FIT-02

### SYN-141 — Maftuna M., 63 — 1/5 ★☆☆☆☆

_Mahalla, to‘y, and community collections · Uzbek Latin · Invited counterparty · Occasional / lapsed late · narrative archetype T-028_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Maftuna M. opened the app on 5 days and completed 1 of 5 meaningful task attempts. The current model can show amounts but not the meaning of pledged, received, and distributed funds. I would not force donors into debt language. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Invite codes do not redeem into a relationship. One change before re-release: Explicitly exclude charity or add an accountable fund model.

- Day 7: 1/5
- Final/exit: 1/5
- Task completion: 1/5
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 1/10
- Observed issue IDs: ID-01, FIT-04, EFF-02, EFF-01, FLOW-01

### SYN-142 — Sardor A., 19 — 4/5 ★★★★☆

_Migrant and multi-currency family money · Uzbek Latin · Returning account · Occasional / lapsed late · narrative archetype T-029_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Sardor A. opened the app on 12 days and completed 8 of 10 meaningful task attempts. Separate currencies are clear and useful. The app correctly says it does not send money, but recovery must work across time zones and unreliable pushes. What worked: The pair form states “they owe me” versus “I owe them” before saving. Multi-currency balances keep UZS and USD distinct. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Prove multi-device pending cash recovery and notification fallback.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 8/10
- Primary assigned task unaided: Pass; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: REL-01, FIT-04

### SYN-143 — Sergey A., 40 — 4/5 ★★★★☆

_Migrant and multi-currency family money · English · New installer · Opened but no completed relevant task during days 24–30 · narrative archetype T-030_

This is an English rendering of a fictional English diary, not a human quote. Across 30 modeled days, Sergey A. opened the app on 8 days and completed 5 of 7 meaningful task attempts. Russian copy and multi-currency balances are strong. The flow still assumes every relative has a +998 account and MyID-ready device. What worked: Multi-currency balances keep UZS and USD distinct. MyID is deferred until a protected financial action. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Make counterparty eligibility visible before a long form.

- Day 7: 3/5
- Final/exit: 4/5
- Task completion: 5/7
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: ID-01, REL-01, NET-01

### SYN-144 — Sitora A., 18 — 3/5 ★★★☆☆

_Migrant and multi-currency family money · Uzbek (Cyrillic-preferred) · New installer · Occasional / lapsed late · narrative archetype T-031_

This is an English rendering of a fictional Uzbek (Cyrillic-preferred) diary, not a human quote. Across 30 modeled days, Sitora A. opened the app on 10 days and completed 6 of 9 meaningful task attempts. The app tells me the rule, but I cannot create an account with my number. That is a market exclusion, not a one-star bug hidden inside the product. What worked: Multi-currency balances keep UZS and USD distinct. MyID is deferred until a protected financial action. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Disclose +998-only eligibility before download and do not count me as an in-scope failure.

- Day 7: 4/5
- Final/exit: 3/5
- Task completion: 6/9
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Maybe; continue: Maybe; recommend: 5/10
- Observed issue IDs: ID-01, LANG-01, REL-01, FIT-01

### SYN-145 — Aziz A., 39 — 3/5 ★★★☆☆

_Migrant and multi-currency family money · Russian · Invited counterparty · Occasional / lapsed late · narrative archetype T-032_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Aziz A. opened the app on 9 days and completed 5 of 8 meaningful task attempts. The currency handling is careful, but an unsaved roadside entry is worse than paper. I need an explicit offline draft, never a fake success. What worked: MyID is deferred until a protected financial action. Multi-currency balances keep UZS and USD distinct. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Queue encrypted offline drafts with visible sync state.

- Day 7: 3/5
- Final/exit: 3/5
- Task completion: 5/8
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: FIT-01, REL-01, FIT-04

### SYN-146 — Sardor B., 22 — 4/5 ★★★★☆

_Migrant and multi-currency family money · Russian · Invited counterparty · Opened but no completed relevant task during days 24–30 · narrative archetype T-029_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Sardor B. opened the app on 5 days and completed 3 of 4 meaningful task attempts. Separate currencies are clear and useful. The app correctly says it does not send money, but recovery must work across time zones and unreliable pushes. What worked: MyID is deferred until a protected financial action. Multi-currency balances keep UZS and USD distinct. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Prove multi-device pending cash recovery and notification fallback.

- Day 7: 3/5
- Final/exit: 4/5
- Task completion: 3/4
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: FIT-01, REL-01

### SYN-147 — Sergey B., 43 — 2/5 ★★☆☆☆

_Migrant and multi-currency family money · Uzbek Latin · Invited counterparty · Occasional / lapsed late · narrative archetype T-030_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Sergey B. opened the app on 9 days and completed 4 of 8 meaningful task attempts. Russian copy and multi-currency balances are strong. The flow still assumes every relative has a +998 account and MyID-ready device. What worked: Multi-currency balances keep UZS and USD distinct. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Make counterparty eligibility visible before a long form.

- Day 7: 3/5
- Final/exit: 2/5
- Task completion: 4/8
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: ID-01, REL-01, FIT-04, FIT-01, NET-01

### SYN-148 — Sitora B., 21 — 2/5 ★★☆☆☆

_Migrant and multi-currency family money · Uzbek Latin · Invited counterparty · Occasional / lapsed late · narrative archetype T-031_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Sitora B. opened the app on 6 days and completed 1 of 5 meaningful task attempts. The app tells me the rule, but I cannot create an account with my number. That is a market exclusion, not a one-star bug hidden inside the product. What worked: Errors and partial loads are surfaced instead of silently lying. The product honestly says it records cash and does not transfer money. Main observed risk: MyID is deferred, but still gates every core financial action. One change before re-release: Disclose +998-only eligibility before download and do not count me as an in-scope failure.

- Day 7: 1/5
- Final/exit: 2/5
- Task completion: 1/5
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: ID-01, A11Y-01, NET-01

### SYN-149 — Aziz B., 42 — 3/5 ★★★☆☆

_Migrant and multi-currency family money · Uzbek (Cyrillic-preferred) · Returning account · Occasional / lapsed late · narrative archetype T-032_

This is an English rendering of a fictional Uzbek (Cyrillic-preferred) diary, not a human quote. Across 30 modeled days, Aziz B. opened the app on 9 days and completed 5 of 8 meaningful task attempts. The currency handling is careful, but an unsaved roadside entry is worse than paper. I need an explicit offline draft, never a fake success. What worked: Multi-currency balances keep UZS and USD distinct. Two-sided cash confirmation is a strong trust principle. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Queue encrypted offline drafts with visible sync state.

- Day 7: 3/5
- Final/exit: 3/5
- Task completion: 5/8
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Maybe; continue: Maybe; recommend: 5/10
- Observed issue IDs: FIT-01, LANG-01, REL-01, FIT-04

### SYN-150 — Sardor D., 25 — 2/5 ★★☆☆☆

_Migrant and multi-currency family money · Uzbek Latin · Invited counterparty · Dormant after week 2 · narrative archetype T-029_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Sardor D. opened the app on 5 days and completed 1 of 4 meaningful task attempts. Separate currencies are clear and useful. The app correctly says it does not send money, but recovery must work across time zones and unreliable pushes. What worked: Errors and partial loads are surfaced instead of silently lying. MyID is deferred until a protected financial action. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Prove multi-device pending cash recovery and notification fallback.

- Day 7: 2/5
- Final/exit: 2/5
- Task completion: 1/4
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Maybe; continue: No; recommend: 2/10
- Observed issue IDs: ID-01, NET-01, REL-01

### SYN-151 — Sergey D., 46 — 3/5 ★★★☆☆

_Migrant and multi-currency family money · Russian · Returning account · Opened but no completed relevant task during days 24–30 · narrative archetype T-030_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Sergey D. opened the app on 13 days and completed 7 of 11 meaningful task attempts. Russian copy and multi-currency balances are strong. The flow still assumes every relative has a +998 account and MyID-ready device. What worked: The pair form states “they owe me” versus “I owe them” before saving. Multi-currency balances keep UZS and USD distinct. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Make counterparty eligibility visible before a long form.

- Day 7: 3/5
- Final/exit: 3/5
- Task completion: 7/11
- Primary assigned task unaided: Pass; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: NET-01, REL-01, FIT-04, FIT-01

### SYN-152 — Sitora D., 24 — 4/5 ★★★★☆

_Migrant and multi-currency family money · Uzbek Latin · Invited counterparty · Occasional / lapsed late · narrative archetype T-031_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Sitora D. opened the app on 6 days and completed 4 of 5 meaningful task attempts. The app tells me the rule, but I cannot create an account with my number. That is a market exclusion, not a one-star bug hidden inside the product. What worked: MyID is deferred until a protected financial action. The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Disclose +998-only eligibility before download and do not count me as an in-scope failure.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 4/5
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: REL-01, FIT-04

### SYN-153 — Aziz D., 45 — 3/5 ★★★☆☆

_Migrant and multi-currency family money · Uzbek Latin · New installer · Occasional / lapsed late · narrative archetype T-032_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Aziz D. opened the app on 9 days and completed 5 of 8 meaningful task attempts. The currency handling is careful, but an unsaved roadside entry is worse than paper. I need an explicit offline draft, never a fake success. What worked: Multi-currency balances keep UZS and USD distinct. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Queue encrypted offline drafts with visible sync state.

- Day 7: 3/5
- Final/exit: 3/5
- Task completion: 5/8
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Maybe; continue: Maybe; recommend: 5/10
- Observed issue IDs: ID-01, NET-01, REL-01

### SYN-154 — Sardor K., 28 — 4/5 ★★★★☆

_Migrant and multi-currency family money · Russian · New installer · Relevant use during days 24–30 · narrative archetype T-029_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Sardor K. opened the app on 14 days and completed 11 of 12 meaningful task attempts. Separate currencies are clear and useful. The app correctly says it does not send money, but recovery must work across time zones and unreliable pushes. What worked: MyID is deferred until a protected financial action. The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Prove multi-device pending cash recovery and notification fallback.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 11/12
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: REL-01, FIT-04

### SYN-155 — Sergey K., 49 — 4/5 ★★★★☆

_Migrant and multi-currency family money · Uzbek Latin · Returning account · Relevant use during days 24–30 · narrative archetype T-030_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Sergey K. opened the app on 13 days and completed 9 of 11 meaningful task attempts. Russian copy and multi-currency balances are strong. The flow still assumes every relative has a +998 account and MyID-ready device. What worked: Multi-currency balances keep UZS and USD distinct. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Make counterparty eligibility visible before a long form.

- Day 7: 4/5
- Final/exit: 4/5
- Task completion: 9/11
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: FIT-01, REL-01, FIT-04, NET-01

### SYN-156 — Sitora K., 27 — 3/5 ★★★☆☆

_Migrant and multi-currency family money · Uzbek Latin · New installer · Dormant after week 2 · narrative archetype T-031_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Sitora K. opened the app on 8 days and completed 4 of 7 meaningful task attempts. The app tells me the rule, but I cannot create an account with my number. That is a market exclusion, not a one-star bug hidden inside the product. What worked: MyID is deferred until a protected financial action. The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Disclose +998-only eligibility before download and do not count me as an in-scope failure.

- Day 7: 3/5
- Final/exit: 3/5
- Task completion: 4/7
- Primary assigned task unaided: Pass; D30 relevant use: No; D30 any open: No
- Trust ledger: Maybe; continue: Maybe; recommend: 5/10
- Observed issue IDs: REL-01, FIT-04, FIT-01

### SYN-157 — Aziz K., 48 — 3/5 ★★★☆☆

_Migrant and multi-currency family money · Uzbek Latin · New installer · Dormant after week 2 · narrative archetype T-032_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Aziz K. opened the app on 9 days and completed 5 of 8 meaningful task attempts. The currency handling is careful, but an unsaved roadside entry is worse than paper. I need an explicit offline draft, never a fake success. What worked: MyID is deferred until a protected financial action. Multi-currency balances keep UZS and USD distinct. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Queue encrypted offline drafts with visible sync state.

- Day 7: 4/5
- Final/exit: 3/5
- Task completion: 5/8
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: FIT-01, REL-01, FIT-04, NET-01

### SYN-158 — Sardor M., 31 — 3/5 ★★★☆☆

_Migrant and multi-currency family money · Russian · New installer · Relevant use during days 24–30 · narrative archetype T-029_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Sardor M. opened the app on 8 days and completed 4 of 7 meaningful task attempts. Separate currencies are clear and useful. The app correctly says it does not send money, but recovery must work across time zones and unreliable pushes. What worked: MyID is deferred until a protected financial action. The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Prove multi-device pending cash recovery and notification fallback.

- Day 7: 4/5
- Final/exit: 3/5
- Task completion: 4/7
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: NET-01, REL-01, FIT-04, FIT-01

### SYN-159 — Sergey M., 52 — 3/5 ★★★☆☆

_Migrant and multi-currency family money · Uzbek Latin · New installer · Opened but no completed relevant task during days 24–30 · narrative archetype T-030_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Sergey M. opened the app on 6 days and completed 3 of 5 meaningful task attempts. Russian copy and multi-currency balances are strong. The flow still assumes every relative has a +998 account and MyID-ready device. What worked: MyID is deferred until a protected financial action. Multi-currency balances keep UZS and USD distinct. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Make counterparty eligibility visible before a long form.

- Day 7: 3/5
- Final/exit: 3/5
- Task completion: 3/5
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: FIT-01, NET-01, REL-01, FIT-04

### SYN-160 — Sitora M., 30 — 5/5 ★★★★★

_Migrant and multi-currency family money · Uzbek Latin · Returning account · Relevant use during days 24–30 · narrative archetype T-031_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Sitora M. opened the app on 13 days and completed 11 of 11 meaningful task attempts. The app tells me the rule, but I cannot create an account with my number. That is a market exclusion, not a one-star bug hidden inside the product. What worked: The pair form states “they owe me” versus “I owe them” before saving. Multi-currency balances keep UZS and USD distinct. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Disclose +998-only eligibility before download and do not count me as an in-scope failure.

- Day 7: 5/5
- Final/exit: 5/5
- Task completion: 11/11
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 10/10
- Observed issue IDs: REL-01, NET-01

### SYN-161 — Aziz M., 51 — 3/5 ★★★☆☆

_Migrant and multi-currency family money · English · New installer · Occasional / lapsed late · narrative archetype T-032_

This is an English rendering of a fictional English diary, not a human quote. Across 30 modeled days, Aziz M. opened the app on 6 days and completed 3 of 5 meaningful task attempts. The currency handling is careful, but an unsaved roadside entry is worse than paper. I need an explicit offline draft, never a fake success. What worked: MyID is deferred until a protected financial action. Multi-currency balances keep UZS and USD distinct. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Queue encrypted offline drafts with visible sync state.

- Day 7: 3/5
- Final/exit: 3/5
- Task completion: 3/5
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: FIT-01, REL-01

### SYN-162 — Oybek A., 18 — 5/5 ★★★★★

_Students and campus expenses · Uzbek Latin · Invited counterparty · Relevant use during days 24–30 · narrative archetype T-033_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Oybek A. opened the app on 14 days and completed 14 of 14 meaningful task attempts. The design feels serious for tiny debts. Friends install only if value appears before a long verification and contact-sync loop. What worked: MyID is deferred until a protected financial action. Equal/custom split previews make shared expenses understandable. Main observed risk: No recurrent blocker in this modeled path. One change before re-release: Let a student record a private IOU and invite later.

- Day 7: 5/5
- Final/exit: 5/5
- Task completion: 14/14
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 10/10
- Observed issue IDs: none

### SYN-163 — Kamron A., 18 — 3/5 ★★★☆☆

_Students and campus expenses · English · New installer · Occasional / lapsed late · narrative archetype T-034_

This is an English rendering of a fictional English diary, not a human quote. Across 30 modeled days, Kamron A. opened the app on 6 days and completed 4 of 6 meaningful task attempts. When the group already exists, equal and custom splits are fast and understandable. The invite loop is the real first-use tax. What worked: MyID is deferred until a protected financial action. Two-sided cash confirmation is a strong trust principle. Main observed risk: MyID is deferred, but still gates every core financial action. One change before re-release: Make one invite create a redeemable relationship.

- Day 7: 2/5
- Final/exit: 3/5
- Task completion: 4/6
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: ID-01

### SYN-164 — Mohinur A., 18 — 5/5 ★★★★★

_Students and campus expenses · Russian · New installer · Relevant use during days 24–30 · narrative archetype T-035_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Mohinur A. opened the app on 6 days and completed 6 of 6 meaningful task attempts. The SwiftUI labels are much better, but the MyID camera handoff is still the part that must be proven on a physical phone, not assumed from code. What worked: MyID is deferred until a protected financial action. Equal/custom split previews make shared expenses understandable. Main observed risk: No recurrent blocker in this modeled path. One change before re-release: Pass a VoiceOver identity and recovery test before beta.

- Day 7: 5/5
- Final/exit: 5/5
- Task completion: 6/6
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 10/10
- Observed issue IDs: none

### SYN-165 — Behruz A., 18 — 4/5 ★★★★☆

_Students and campus expenses · Uzbek (Cyrillic-preferred) · Returning account · Relevant use during days 24–30 · narrative archetype T-036_

This is an English rendering of a fictional Uzbek (Cyrillic-preferred) diary, not a human quote. Across 30 modeled days, Behruz A. opened the app on 21 days and completed 18 of 21 meaningful task attempts. Group expenses fit purchases, but membership dues are recurring collections rather than debts. The workaround creates the wrong mental model. What worked: Equal/custom split previews make shared expenses understandable. Pair, group, custom-split, and bundle flows cover connected social groups well. Main observed risk: Records require registered, verified counterparties. One change before re-release: Add a lightweight dues/collection preset.

- Day 7: 3/5
- Final/exit: 4/5
- Task completion: 18/21
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: FIT-01, FIT-04, LANG-01, NET-01

### SYN-166 — Oybek B., 18 — 2/5 ★★☆☆☆

_Students and campus expenses · Uzbek Latin · New installer · Dormant after week 2 · narrative archetype T-033_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Oybek B. opened the app on 3 days and completed 1 of 3 meaningful task attempts. The design feels serious for tiny debts. Friends install only if value appears before a long verification and contact-sync loop. What worked: Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: MyID is deferred, but still gates every core financial action. One change before re-release: Let a student record a private IOU and invite later.

- Day 7: 2/5
- Final/exit: 2/5
- Task completion: 1/3
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: ID-01

### SYN-167 — Kamron B., 18 — 4/5 ★★★★☆

_Students and campus expenses · Russian · Returning account · Relevant use during days 24–30 · narrative archetype T-034_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Kamron B. opened the app on 13 days and completed 11 of 13 meaningful task attempts. When the group already exists, equal and custom splits are fast and understandable. The invite loop is the real first-use tax. What worked: Uzbek Latin, Russian, and English localization feels deliberate. Equal/custom split previews make shared expenses understandable. Main observed risk: Records require registered, verified counterparties. One change before re-release: Make one invite create a redeemable relationship.

- Day 7: 3/5
- Final/exit: 4/5
- Task completion: 11/13
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: FIT-01, NET-01

### SYN-168 — Mohinur B., 19 — 1/5 ★☆☆☆☆

_Students and campus expenses · Uzbek Latin · New installer · Opened but no completed relevant task during days 24–30 · narrative archetype T-035_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Mohinur B. opened the app on 5 days and completed 1 of 5 meaningful task attempts. The SwiftUI labels are much better, but the MyID camera handoff is still the part that must be proven on a physical phone, not assumed from code. What worked: Errors and partial loads are surfaced instead of silently lying. Main observed risk: Invite codes do not redeem into a relationship. One change before re-release: Pass a VoiceOver identity and recovery test before beta.

- Day 7: 1/5
- Final/exit: 1/5
- Task completion: 1/5
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Yes; continue: No; recommend: 1/10
- Observed issue IDs: ID-01, FIT-04, NET-01

### SYN-169 — Behruz B., 20 — 3/5 ★★★☆☆

_Students and campus expenses · Russian · Invited counterparty · Relevant use during days 24–30 · narrative archetype T-036_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Behruz B. opened the app on 12 days and completed 8 of 12 meaningful task attempts. Group expenses fit purchases, but membership dues are recurring collections rather than debts. The workaround creates the wrong mental model. What worked: MyID is deferred until a protected financial action. Equal/custom split previews make shared expenses understandable. Main observed risk: Records require registered, verified counterparties. One change before re-release: Add a lightweight dues/collection preset.

- Day 7: 3/5
- Final/exit: 3/5
- Task completion: 8/12
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: FIT-01, FIT-04, NET-01

### SYN-170 — Oybek D., 18 — 4/5 ★★★★☆

_Students and campus expenses · Russian · Invited counterparty · Relevant use during days 24–30 · narrative archetype T-033_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Oybek D. opened the app on 13 days and completed 12 of 13 meaningful task attempts. The design feels serious for tiny debts. Friends install only if value appears before a long verification and contact-sync loop. What worked: MyID is deferred until a protected financial action. Equal/custom split previews make shared expenses understandable. Main observed risk: Records require registered, verified counterparties. One change before re-release: Let a student record a private IOU and invite later.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 12/13
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: FIT-01

### SYN-171 — Kamron D., 21 — 4/5 ★★★★☆

_Students and campus expenses · Uzbek (Cyrillic-preferred) · New installer · Relevant use during days 24–30 · narrative archetype T-034_

This is an English rendering of a fictional Uzbek (Cyrillic-preferred) diary, not a human quote. Across 30 modeled days, Kamron D. opened the app on 13 days and completed 12 of 13 meaningful task attempts. When the group already exists, equal and custom splits are fast and understandable. The invite loop is the real first-use tax. What worked: MyID is deferred until a protected financial action. Equal/custom split previews make shared expenses understandable. Main observed risk: Records require registered, verified counterparties. One change before re-release: Make one invite create a redeemable relationship.

- Day 7: 4/5
- Final/exit: 4/5
- Task completion: 12/13
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: LANG-01, FIT-01

### SYN-172 — Mohinur D., 22 — 4/5 ★★★★☆

_Students and campus expenses · Uzbek Latin · Returning account · Relevant use during days 24–30 · narrative archetype T-035_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Mohinur D. opened the app on 13 days and completed 11 of 13 meaningful task attempts. The SwiftUI labels are much better, but the MyID camera handoff is still the part that must be proven on a physical phone, not assumed from code. What worked: Uzbek Latin, Russian, and English localization feels deliberate. Equal/custom split previews make shared expenses understandable. Main observed risk: Records require registered, verified counterparties. One change before re-release: Pass a VoiceOver identity and recovery test before beta.

- Day 7: 4/5
- Final/exit: 4/5
- Task completion: 11/13
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: FIT-01, NET-01

### SYN-173 — Behruz D., 23 — 4/5 ★★★★☆

_Students and campus expenses · Uzbek Latin · Returning account · Relevant use during days 24–30 · narrative archetype T-036_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Behruz D. opened the app on 13 days and completed 12 of 13 meaningful task attempts. Group expenses fit purchases, but membership dues are recurring collections rather than debts. The workaround creates the wrong mental model. What worked: Equal/custom split previews make shared expenses understandable. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Add a lightweight dues/collection preset.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 12/13
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: FIT-01

### SYN-174 — Oybek K., 21 — 4/5 ★★★★☆

_Students and campus expenses · Uzbek Latin · Invited counterparty · Relevant use during days 24–30 · narrative archetype T-033_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Oybek K. opened the app on 14 days and completed 13 of 14 meaningful task attempts. The design feels serious for tiny debts. Friends install only if value appears before a long verification and contact-sync loop. What worked: MyID is deferred until a protected financial action. Equal/custom split previews make shared expenses understandable. Main observed risk: Records require registered, verified counterparties. One change before re-release: Let a student record a private IOU and invite later.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 13/14
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: NET-01, FIT-01

### SYN-175 — Kamron K., 24 — 4/5 ★★★★☆

_Students and campus expenses · Russian · New installer · Relevant use during days 24–30 · narrative archetype T-034_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Kamron K. opened the app on 23 days and completed 22 of 23 meaningful task attempts. When the group already exists, equal and custom splits are fast and understandable. The invite loop is the real first-use tax. What worked: MyID is deferred until a protected financial action. Equal/custom split previews make shared expenses understandable. Main observed risk: Records require registered, verified counterparties. One change before re-release: Make one invite create a redeemable relationship.

- Day 7: 4/5
- Final/exit: 4/5
- Task completion: 22/23
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: FIT-01

### SYN-176 — Mohinur K., 25 — 1/5 ★☆☆☆☆

_Students and campus expenses · Uzbek Latin · New installer · Blocked before first value · narrative archetype T-035_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Mohinur K. opened the app on 2 days and completed 0 of 2 meaningful task attempts. The SwiftUI labels are much better, but the MyID camera handoff is still the part that must be proven on a physical phone, not assumed from code. No product strength was reached before the modeled blocker. Main observed risk: Sign-in is limited to +998. One change before re-release: Pass a VoiceOver identity and recovery test before beta.

- Day 7: 1/5
- Final/exit: 1/5
- Task completion: 0/2
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Yes; continue: No; recommend: 1/10
- Observed issue IDs: PHONE-01

### SYN-177 — Behruz K., 26 — 4/5 ★★★★☆

_Students and campus expenses · Uzbek Latin · Returning account · Relevant use during days 24–30 · narrative archetype T-036_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Behruz K. opened the app on 14 days and completed 13 of 14 meaningful task attempts. Group expenses fit purchases, but membership dues are recurring collections rather than debts. The workaround creates the wrong mental model. What worked: Equal/custom split previews make shared expenses understandable. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Invite codes do not redeem into a relationship. One change before re-release: Add a lightweight dues/collection preset.

- Day 7: 4/5
- Final/exit: 4/5
- Task completion: 13/14
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: FIT-04

### SYN-178 — Oybek M., 24 — 1/5 ★☆☆☆☆

_Students and campus expenses · Uzbek Latin · Invited counterparty · Blocked before first value · narrative archetype T-033_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Oybek M. opened the app on 5 days and completed 0 of 5 meaningful task attempts. The design feels serious for tiny debts. Friends install only if value appears before a long verification and contact-sync loop. No product strength was reached before the modeled blocker. Main observed risk: Invite codes do not redeem into a relationship. One change before re-release: Let a student record a private IOU and invite later.

- Day 7: 1/5
- Final/exit: 1/5
- Task completion: 0/5
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Maybe; continue: No; recommend: 0/10
- Observed issue IDs: ID-01, FIT-04

### SYN-179 — Kamron M., 27 — 4/5 ★★★★☆

_Students and campus expenses · Uzbek Latin · New installer · Occasional / lapsed late · narrative archetype T-034_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Kamron M. opened the app on 13 days and completed 12 of 13 meaningful task attempts. When the group already exists, equal and custom splits are fast and understandable. The invite loop is the real first-use tax. What worked: MyID is deferred until a protected financial action. Equal/custom split previews make shared expenses understandable. Main observed risk: Records require registered, verified counterparties. One change before re-release: Make one invite create a redeemable relationship.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 12/13
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: FIT-01

### SYN-180 — Mohinur M., 28 — 4/5 ★★★★☆

_Students and campus expenses · Uzbek Latin · Returning account · Relevant use during days 24–30 · narrative archetype T-035_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Mohinur M. opened the app on 24 days and completed 23 of 24 meaningful task attempts. The SwiftUI labels are much better, but the MyID camera handoff is still the part that must be proven on a physical phone, not assumed from code. What worked: Equal/custom split previews make shared expenses understandable. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Records require registered, verified counterparties. One change before re-release: Pass a VoiceOver identity and recovery test before beta.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 23/24
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: FIT-01

### SYN-181 — Behruz M., 29 — 4/5 ★★★★☆

_Students and campus expenses · English · New installer · Relevant use during days 24–30 · narrative archetype T-036_

This is an English rendering of a fictional English diary, not a human quote. Across 30 modeled days, Behruz M. opened the app on 6 days and completed 5 of 6 meaningful task attempts. Group expenses fit purchases, but membership dues are recurring collections rather than debts. The workaround creates the wrong mental model. What worked: MyID is deferred until a protected financial action. Equal/custom split previews make shared expenses understandable. Main observed risk: Records require registered, verified counterparties. One change before re-release: Add a lightweight dues/collection preset.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 5/6
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: FIT-01

### SYN-182 — Bakhtiyor A., 49 — 4/5 ★★★★☆

_Proof, privacy, and conflict · Uzbek Latin · New installer · Relevant use during days 24–30 · narrative archetype T-037_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Bakhtiyor A. opened the app on 15 days and completed 11 of 13 meaningful task attempts. The app now states more facts and timestamps, but release legal version drift and a fallback export are unacceptable for evidence claims. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Deploy the approved legal version and a complete statement export.

- Day 7: 4/5
- Final/exit: 4/5
- Task completion: 11/13
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: ID-01, EXP-01, REL-01, FIT-01

### SYN-183 — Kamola A., 21 — 5/5 ★★★★★

_Proof, privacy, and conflict · Uzbek Latin · Returning account · Relevant use during days 24–30 · narrative archetype T-038_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Kamola A. opened the app on 5 days and completed 4 of 4 meaningful task attempts. Deferred MyID and app lock earn trust. Requiring contact sync to make an invitation useful still asks for more address-book access than my task needs. What worked: The pair form states “they owe me” versus “I owe them” before saving. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Production export endpoint is absent; fallback is limited to fetched rows. One change before re-release: Let invite redemption work without uploading the phonebook.

- Day 7: 5/5
- Final/exit: 5/5
- Task completion: 4/4
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 10/10
- Observed issue IDs: EXP-01

### SYN-184 — Ulugbek A., 42 — 3/5 ★★★☆☆

_Proof, privacy, and conflict · Russian · Returning account · Relevant use during days 24–30 · narrative archetype T-039_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Ulugbek A. opened the app on 19 days and completed 13 of 16 meaningful task attempts. I can enter the app now, which is an improvement, but I still cannot perform the core action without MyID. The product is simply not for me today. What worked: Uzbek Latin, Russian, and English localization feels deliberate. App lock, privacy shield, and explicit legal states support trust. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Offer a clearly limited private phone-only ledger tier.

- Day 7: 4/5
- Final/exit: 3/5
- Task completion: 13/16
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: No; continue: Maybe; recommend: 4/10
- Observed issue IDs: FIT-01, EXP-01, REL-01

### SYN-185 — Jasur A., 22 — 3/5 ★★★☆☆

_Proof, privacy, and conflict · Uzbek Latin · New installer · Occasional / lapsed late · narrative archetype T-040_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Jasur A. opened the app on 11 days and completed 6 of 9 meaningful task attempts. Acceptance protects me from some unwanted records. I still want the complete conflict lifecycle tested without relying on push timing. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Run reject, dispute, cancellation, expiry, and relaunch as one adversarial script.

- Day 7: 4/5
- Final/exit: 3/5
- Task completion: 6/9
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Maybe; continue: Maybe; recommend: 5/10
- Observed issue IDs: ID-01, EXP-01, REL-01, NET-01

### SYN-186 — Bakhtiyor B., 52 — 3/5 ★★★☆☆

_Proof, privacy, and conflict · Uzbek Latin · New installer · Opened but no completed relevant task during days 24–30 · narrative archetype T-037_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Bakhtiyor B. opened the app on 12 days and completed 7 of 10 meaningful task attempts. The app now states more facts and timestamps, but release legal version drift and a fallback export are unacceptable for evidence claims. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Deploy the approved legal version and a complete statement export.

- Day 7: 3/5
- Final/exit: 3/5
- Task completion: 7/10
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Maybe; continue: Maybe; recommend: 5/10
- Observed issue IDs: FIT-01, EXP-01, REL-01

### SYN-187 — Kamola B., 24 — 2/5 ★★☆☆☆

_Proof, privacy, and conflict · English · New installer · Occasional / lapsed late · narrative archetype T-038_

This is an English rendering of a fictional English diary, not a human quote. Across 30 modeled days, Kamola B. opened the app on 3 days and completed 1 of 3 meaningful task attempts. Deferred MyID and app lock earn trust. Requiring contact sync to make an invitation useful still asks for more address-book access than my task needs. No product strength was reached before the modeled blocker. Main observed risk: MyID is deferred, but still gates every core financial action. One change before re-release: Let invite redemption work without uploading the phonebook.

- Day 7: 1/5
- Final/exit: 2/5
- Task completion: 1/3
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 3/10
- Observed issue IDs: ID-01, EXP-01

### SYN-188 — Ulugbek B., 45 — 3/5 ★★★☆☆

_Proof, privacy, and conflict · Uzbek (Cyrillic-preferred) · Returning account · Relevant use during days 24–30 · narrative archetype T-039_

This is an English rendering of a fictional Uzbek (Cyrillic-preferred) diary, not a human quote. Across 30 modeled days, Ulugbek B. opened the app on 8 days and completed 4 of 7 meaningful task attempts. I can enter the app now, which is an improvement, but I still cannot perform the core action without MyID. The product is simply not for me today. What worked: App lock, privacy shield, and explicit legal states support trust. Errors and partial loads are surfaced instead of silently lying. Main observed risk: Records require registered, verified counterparties. One change before re-release: Offer a clearly limited private phone-only ledger tier.

- Day 7: 3/5
- Final/exit: 3/5
- Task completion: 4/7
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: FIT-01, LANG-01, EXP-01, NET-01

### SYN-189 — Jasur B., 25 — 4/5 ★★★★☆

_Proof, privacy, and conflict · Russian · New installer · Relevant use during days 24–30 · narrative archetype T-040_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Jasur B. opened the app on 14 days and completed 10 of 12 meaningful task attempts. Acceptance protects me from some unwanted records. I still want the complete conflict lifecycle tested without relying on push timing. What worked: MyID is deferred until a protected financial action. The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Run reject, dispute, cancellation, expiry, and relaunch as one adversarial script.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 10/12
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Maybe; continue: Yes; recommend: 7/10
- Observed issue IDs: EXP-01, REL-01, NET-01

### SYN-190 — Bakhtiyor D., 55 — 4/5 ★★★★☆

_Proof, privacy, and conflict · Uzbek Latin · New installer · Relevant use during days 24–30 · narrative archetype T-037_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Bakhtiyor D. opened the app on 14 days and completed 11 of 12 meaningful task attempts. The app now states more facts and timestamps, but release legal version drift and a fallback export are unacceptable for evidence claims. What worked: MyID is deferred until a protected financial action. The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Deploy the approved legal version and a complete statement export.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 11/12
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: EXP-01, REL-01, FIT-01

### SYN-191 — Kamola D., 27 — 3/5 ★★★☆☆

_Proof, privacy, and conflict · Uzbek (Cyrillic-preferred) · Returning account · Relevant use during days 24–30 · narrative archetype T-038_

This is an English rendering of a fictional Uzbek (Cyrillic-preferred) diary, not a human quote. Across 30 modeled days, Kamola D. opened the app on 21 days and completed 15 of 18 meaningful task attempts. Deferred MyID and app lock earn trust. Requiring contact sync to make an invitation useful still asks for more address-book access than my task needs. What worked: The pair form states “they owe me” versus “I owe them” before saving. App lock, privacy shield, and explicit legal states support trust. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Let invite redemption work without uploading the phonebook.

- Day 7: 5/5
- Final/exit: 3/5
- Task completion: 15/18
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Maybe; continue: Maybe; recommend: 5/10
- Observed issue IDs: LANG-01, EXP-01, REL-01, NET-01, FIT-01

### SYN-192 — Ulugbek D., 48 — 4/5 ★★★★☆

_Proof, privacy, and conflict · Uzbek Latin · Returning account · Opened but no completed relevant task during days 24–30 · narrative archetype T-039_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Ulugbek D. opened the app on 5 days and completed 3 of 4 meaningful task attempts. I can enter the app now, which is an improvement, but I still cannot perform the core action without MyID. The product is simply not for me today. What worked: Uzbek Latin, Russian, and English localization feels deliberate. App lock, privacy shield, and explicit legal states support trust. Main observed risk: Records require registered, verified counterparties. One change before re-release: Offer a clearly limited private phone-only ledger tier.

- Day 7: 3/5
- Final/exit: 4/5
- Task completion: 3/4
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: FIT-01, EXP-01

### SYN-193 — Jasur D., 28 — 5/5 ★★★★★

_Proof, privacy, and conflict · Uzbek Latin · New installer · Relevant use during days 24–30 · narrative archetype T-040_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Jasur D. opened the app on 6 days and completed 5 of 5 meaningful task attempts. Acceptance protects me from some unwanted records. I still want the complete conflict lifecycle tested without relying on push timing. What worked: MyID is deferred until a protected financial action. The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Run reject, dispute, cancellation, expiry, and relaunch as one adversarial script.

- Day 7: 5/5
- Final/exit: 5/5
- Task completion: 5/5
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 10/10
- Observed issue IDs: EXP-01, REL-01

### SYN-194 — Bakhtiyor K., 58 — 3/5 ★★★☆☆

_Proof, privacy, and conflict · Uzbek Latin · New installer · Opened but no completed relevant task during days 24–30 · narrative archetype T-037_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Bakhtiyor K. opened the app on 17 days and completed 11 of 14 meaningful task attempts. The app now states more facts and timestamps, but release legal version drift and a fallback export are unacceptable for evidence claims. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Deploy the approved legal version and a complete statement export.

- Day 7: 3/5
- Final/exit: 3/5
- Task completion: 11/14
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: Yes
- Trust ledger: No; continue: Maybe; recommend: 4/10
- Observed issue IDs: FIT-01, EXP-01, REL-01

### SYN-195 — Kamola K., 30 — 5/5 ★★★★★

_Proof, privacy, and conflict · Uzbek (Cyrillic-preferred) · Invited counterparty · Relevant use during days 24–30 · narrative archetype T-038_

This is an English rendering of a fictional Uzbek (Cyrillic-preferred) diary, not a human quote. Across 30 modeled days, Kamola K. opened the app on 6 days and completed 5 of 5 meaningful task attempts. Deferred MyID and app lock earn trust. Requiring contact sync to make an invitation useful still asks for more address-book access than my task needs. What worked: MyID is deferred until a protected financial action. The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Let invite redemption work without uploading the phonebook.

- Day 7: 5/5
- Final/exit: 5/5
- Task completion: 5/5
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 10/10
- Observed issue IDs: LANG-01, EXP-01, REL-01

### SYN-196 — Ulugbek K., 51 — 4/5 ★★★★☆

_Proof, privacy, and conflict · Russian · Returning account · Relevant use during days 24–30 · narrative archetype T-039_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Ulugbek K. opened the app on 13 days and completed 9 of 11 meaningful task attempts. I can enter the app now, which is an improvement, but I still cannot perform the core action without MyID. The product is simply not for me today. What worked: The pair form states “they owe me” versus “I owe them” before saving. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Offer a clearly limited private phone-only ledger tier.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 9/11
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: EXP-01, REL-01, FIT-01

### SYN-197 — Jasur K., 31 — 4/5 ★★★★☆

_Proof, privacy, and conflict · Russian · Invited counterparty · Relevant use during days 24–30 · narrative archetype T-040_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Jasur K. opened the app on 14 days and completed 11 of 12 meaningful task attempts. Acceptance protects me from some unwanted records. I still want the complete conflict lifecycle tested without relying on push timing. What worked: MyID is deferred until a protected financial action. The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Run reject, dispute, cancellation, expiry, and relaunch as one adversarial script.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 11/12
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: EXP-01, REL-01, FIT-01

### SYN-198 — Bakhtiyor M., 61 — 4/5 ★★★★☆

_Proof, privacy, and conflict · Uzbek Latin · New installer · Relevant use during days 24–30 · narrative archetype T-037_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Bakhtiyor M. opened the app on 7 days and completed 5 of 6 meaningful task attempts. The app now states more facts and timestamps, but release legal version drift and a fallback export are unacceptable for evidence claims. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Deploy the approved legal version and a complete statement export.

- Day 7: 3/5
- Final/exit: 4/5
- Task completion: 5/6
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: FIT-01, EXP-01, REL-01

### SYN-199 — Kamola M., 33 — 4/5 ★★★★☆

_Proof, privacy, and conflict · Russian · Invited counterparty · Relevant use during days 24–30 · narrative archetype T-038_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Kamola M. opened the app on 13 days and completed 9 of 11 meaningful task attempts. Deferred MyID and app lock earn trust. Requiring contact sync to make an invitation useful still asks for more address-book access than my task needs. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Let invite redemption work without uploading the phonebook.

- Day 7: 4/5
- Final/exit: 4/5
- Task completion: 9/11
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: ID-01, EXP-01, REL-01, FIT-01

### SYN-200 — Ulugbek M., 54 — 3/5 ★★★☆☆

_Proof, privacy, and conflict · Uzbek Latin · New installer · Relevant use during days 24–30 · narrative archetype T-039_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Ulugbek M. opened the app on 14 days and completed 9 of 12 meaningful task attempts. I can enter the app now, which is an improvement, but I still cannot perform the core action without MyID. The product is simply not for me today. What worked: MyID is deferred until a protected financial action. Uzbek Latin, Russian, and English localization feels deliberate. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Offer a clearly limited private phone-only ledger tier.

- Day 7: 4/5
- Final/exit: 3/5
- Task completion: 9/12
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Maybe; continue: Maybe; recommend: 5/10
- Observed issue IDs: FIT-01, EXP-01, REL-01

### SYN-201 — Jasur M., 34 — 4/5 ★★★★☆

_Proof, privacy, and conflict · Uzbek (Cyrillic-preferred) · Invited counterparty · Relevant use during days 24–30 · narrative archetype T-040_

This is an English rendering of a fictional Uzbek (Cyrillic-preferred) diary, not a human quote. Across 30 modeled days, Jasur M. opened the app on 14 days and completed 11 of 12 meaningful task attempts. Acceptance protects me from some unwanted records. I still want the complete conflict lifecycle tested without relying on push timing. What worked: MyID is deferred until a protected financial action. The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Run reject, dispute, cancellation, expiry, and relaunch as one adversarial script.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 11/12
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: LANG-01, EXP-01, REL-01, FIT-01

### SYN-202 — Bakhtiyor S., 64 — 4/5 ★★★★☆

_Proof, privacy, and conflict · Uzbek Latin · Invited counterparty · Relevant use during days 24–30 · narrative archetype T-037_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Bakhtiyor S. opened the app on 14 days and completed 11 of 12 meaningful task attempts. The app now states more facts and timestamps, but release legal version drift and a fallback export are unacceptable for evidence claims. What worked: MyID is deferred until a protected financial action. The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Deploy the approved legal version and a complete statement export.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 11/12
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: EXP-01, REL-01, NET-01, FIT-01

### SYN-203 — Bekzod A., 22 — 3/5 ★★★☆☆

_Power, accessibility, and high-frequency use · Uzbek Latin · Invited counterparty · Opened but no completed relevant task during days 24–30 · narrative archetype T-041_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Bekzod A. opened the app on 11 days and completed 6 of 9 meaningful task attempts. Direction, UZS rounding, and overpayment behavior are far more disciplined now. The remaining problem is release proof, not another visual polish pass. What worked: Uzbek Latin, Russian, and English localization feels deliberate. MyID is deferred until a protected financial action. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Automate the build-45 financial sentinel suite against production-like staging.

- Day 7: 5/5
- Final/exit: 3/5
- Task completion: 6/9
- Primary assigned task unaided: Pass; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Maybe; continue: Maybe; recommend: 5/10
- Observed issue IDs: NET-01, REL-01, FIT-01, EFF-01

### SYN-204 — Sherzod A., 18 — 5/5 ★★★★★

_Power, accessibility, and high-frequency use · Uzbek (Cyrillic-preferred) · New installer · Opened but no completed relevant task during days 24–30 · narrative archetype T-042_

This is an English rendering of a fictional Uzbek (Cyrillic-preferred) diary, not a human quote. Across 30 modeled days, Sherzod A. opened the app on 5 days and completed 4 of 4 meaningful task attempts. Text, symbols, and direction labels work without relying on red and green. Keep that discipline while adding no new color-only status. What worked: MyID is deferred until a protected financial action. The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: No recurring entry, repeat-last, or template flow. One change before re-release: Preserve redundant non-color cues in every new collection state.

- Day 7: 5/5
- Final/exit: 5/5
- Task completion: 4/4
- Primary assigned task unaided: Pass; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 10/10
- Observed issue IDs: LANG-01, EFF-01

### SYN-205 — Mavluda A., 54 — 4/5 ★★★★☆

_Power, accessibility, and high-frequency use · Uzbek Latin · New installer · Relevant use during days 24–30 · narrative archetype T-043_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Mavluda A. opened the app on 21 days and completed 15 of 18 meaningful task attempts. Large text is welcome, but unfamiliar Latin wording and contractual steps still make me ask family for help. What worked: Uzbek Latin, Russian, and English localization feels deliberate. MyID is deferred until a protected financial action. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Test an Uzbek Cyrillic, plain-language mode with older adults.

- Day 7: 4/5
- Final/exit: 4/5
- Task completion: 15/18
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: FIT-01, EFF-01, REL-01

### SYN-206 — Islom A., 19 — 3/5 ★★★☆☆

_Power, accessibility, and high-frequency use · Uzbek Latin · New installer · Relevant use during days 24–30 · narrative archetype T-044_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Islom A. opened the app on 9 days and completed 5 of 8 meaningful task attempts. The core amounts are readable, but a repeated fuel entry takes too many taps and a weak-signal save cannot be uncertain. What worked: Errors and partial loads are surfaced instead of silently lying. MyID is deferred until a protected financial action. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Add repeat-last and an offline-safe quick entry.

- Day 7: 2/5
- Final/exit: 3/5
- Task completion: 5/8
- Primary assigned task unaided: Not passed; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Maybe; continue: Maybe; recommend: 5/10
- Observed issue IDs: NET-01, ID-01, REL-01, EFF-01

### SYN-207 — Bekzod B., 25 — 3/5 ★★★☆☆

_Power, accessibility, and high-frequency use · English · New installer · Relevant use during days 24–30 · narrative archetype T-041_

This is an English rendering of a fictional English diary, not a human quote. Across 30 modeled days, Bekzod B. opened the app on 13 days and completed 9 of 11 meaningful task attempts. Direction, UZS rounding, and overpayment behavior are far more disciplined now. The remaining problem is release proof, not another visual polish pass. What worked: MyID is deferred until a protected financial action. Two-sided cash confirmation is a strong trust principle. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Automate the build-45 financial sentinel suite against production-like staging.

- Day 7: 4/5
- Final/exit: 3/5
- Task completion: 9/11
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: ID-01, EFF-01, REL-01, FIT-01

### SYN-208 — Sherzod B., 19 — 5/5 ★★★★★

_Power, accessibility, and high-frequency use · Russian · Returning account · Relevant use during days 24–30 · narrative archetype T-042_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Sherzod B. opened the app on 14 days and completed 12 of 12 meaningful task attempts. Text, symbols, and direction labels work without relying on red and green. Keep that discipline while adding no new color-only status. What worked: Uzbek Latin, Russian, and English localization feels deliberate. The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Preserve redundant non-color cues in every new collection state.

- Day 7: 5/5
- Final/exit: 5/5
- Task completion: 12/12
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 10/10
- Observed issue IDs: EFF-01, REL-01

### SYN-209 — Mavluda B., 57 — 5/5 ★★★★★

_Power, accessibility, and high-frequency use · Russian · New installer · Relevant use during days 24–30 · narrative archetype T-043_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Mavluda B. opened the app on 15 days and completed 12 of 13 meaningful task attempts. Large text is welcome, but unfamiliar Latin wording and contractual steps still make me ask family for help. What worked: Uzbek Latin, Russian, and English localization feels deliberate. MyID is deferred until a protected financial action. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Test an Uzbek Cyrillic, plain-language mode with older adults.

- Day 7: 5/5
- Final/exit: 5/5
- Task completion: 12/13
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 10/10
- Observed issue IDs: EFF-01, NET-01, REL-01

### SYN-210 — Islom B., 22 — 4/5 ★★★★☆

_Power, accessibility, and high-frequency use · Uzbek Latin · New installer · Relevant use during days 24–30 · narrative archetype T-044_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Islom B. opened the app on 22 days and completed 17 of 19 meaningful task attempts. The core amounts are readable, but a repeated fuel entry takes too many taps and a weak-signal save cannot be uncertain. What worked: Uzbek Latin, Russian, and English localization feels deliberate. MyID is deferred until a protected financial action. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Add repeat-last and an offline-safe quick entry.

- Day 7: 5/5
- Final/exit: 4/5
- Task completion: 17/19
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: EFF-01, REL-01, FIT-01

### SYN-211 — Bekzod D., 28 — 4/5 ★★★★☆

_Power, accessibility, and high-frequency use · Russian · Returning account · Relevant use during days 24–30 · narrative archetype T-041_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Bekzod D. opened the app on 15 days and completed 11 of 13 meaningful task attempts. Direction, UZS rounding, and overpayment behavior are far more disciplined now. The remaining problem is release proof, not another visual polish pass. What worked: Uzbek Latin, Russian, and English localization feels deliberate. Two-sided cash confirmation is a strong trust principle. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Automate the build-45 financial sentinel suite against production-like staging.

- Day 7: 4/5
- Final/exit: 4/5
- Task completion: 11/13
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: FIT-01, EFF-01, REL-01

### SYN-212 — Sherzod D., 22 — 3/5 ★★★☆☆

_Power, accessibility, and high-frequency use · Uzbek (Cyrillic-preferred) · Invited counterparty · Occasional / lapsed late · narrative archetype T-042_

This is an English rendering of a fictional Uzbek (Cyrillic-preferred) diary, not a human quote. Across 30 modeled days, Sherzod D. opened the app on 18 days and completed 12 of 15 meaningful task attempts. Text, symbols, and direction labels work without relying on red and green. Keep that discipline while adding no new color-only status. What worked: Errors and partial loads are surfaced instead of silently lying. MyID is deferred until a protected financial action. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Preserve redundant non-color cues in every new collection state.

- Day 7: 4/5
- Final/exit: 3/5
- Task completion: 12/15
- Primary assigned task unaided: Not passed; D30 relevant use: No; D30 any open: No
- Trust ledger: Maybe; continue: Maybe; recommend: 5/10
- Observed issue IDs: NET-01, LANG-01, EFF-01, REL-01, FIT-01

### SYN-213 — Mavluda D., 60 — 5/5 ★★★★★

_Power, accessibility, and high-frequency use · Uzbek Latin · Invited counterparty · Relevant use during days 24–30 · narrative archetype T-043_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Mavluda D. opened the app on 6 days and completed 5 of 5 meaningful task attempts. Large text is welcome, but unfamiliar Latin wording and contractual steps still make me ask family for help. What worked: Uzbek Latin, Russian, and English localization feels deliberate. MyID is deferred until a protected financial action. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Test an Uzbek Cyrillic, plain-language mode with older adults.

- Day 7: 5/5
- Final/exit: 5/5
- Task completion: 5/5
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 10/10
- Observed issue IDs: EFF-01, REL-01

### SYN-214 — Islom D., 25 — 5/5 ★★★★★

_Power, accessibility, and high-frequency use · Russian · Returning account · Relevant use during days 24–30 · narrative archetype T-044_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Islom D. opened the app on 6 days and completed 5 of 5 meaningful task attempts. The core amounts are readable, but a repeated fuel entry takes too many taps and a weak-signal save cannot be uncertain. What worked: Uzbek Latin, Russian, and English localization feels deliberate. The pair form states “they owe me” versus “I owe them” before saving. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Add repeat-last and an offline-safe quick entry.

- Day 7: 5/5
- Final/exit: 5/5
- Task completion: 5/5
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 10/10
- Observed issue IDs: EFF-01, REL-01

### SYN-215 — Bekzod K., 31 — 5/5 ★★★★★

_Power, accessibility, and high-frequency use · Uzbek Latin · Invited counterparty · Relevant use during days 24–30 · narrative archetype T-041_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Bekzod K. opened the app on 14 days and completed 12 of 12 meaningful task attempts. Direction, UZS rounding, and overpayment behavior are far more disciplined now. The remaining problem is release proof, not another visual polish pass. What worked: Uzbek Latin, Russian, and English localization feels deliberate. MyID is deferred until a protected financial action. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Automate the build-45 financial sentinel suite against production-like staging.

- Day 7: 5/5
- Final/exit: 5/5
- Task completion: 12/12
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 10/10
- Observed issue IDs: EFF-01, REL-01

### SYN-216 — Sherzod K., 25 — 3/5 ★★★☆☆

_Power, accessibility, and high-frequency use · Uzbek Latin · New installer · Relevant use during days 24–30 · narrative archetype T-042_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Sherzod K. opened the app on 7 days and completed 4 of 6 meaningful task attempts. Text, symbols, and direction labels work without relying on red and green. Keep that discipline while adding no new color-only status. What worked: Uzbek Latin, Russian, and English localization feels deliberate. MyID is deferred until a protected financial action. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Preserve redundant non-color cues in every new collection state.

- Day 7: 3/5
- Final/exit: 3/5
- Task completion: 4/6
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: FIT-01, EFF-01, REL-01

### SYN-217 — Mavluda K., 63 — 3/5 ★★★☆☆

_Power, accessibility, and high-frequency use · Uzbek Latin · Invited counterparty · Occasional / lapsed late · narrative archetype T-043_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Mavluda K. opened the app on 8 days and completed 4 of 7 meaningful task attempts. Large text is welcome, but unfamiliar Latin wording and contractual steps still make me ask family for help. What worked: Uzbek Latin, Russian, and English localization feels deliberate. Errors and partial loads are surfaced instead of silently lying. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Test an Uzbek Cyrillic, plain-language mode with older adults.

- Day 7: 3/5
- Final/exit: 3/5
- Task completion: 4/7
- Primary assigned task unaided: Pass; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: Maybe; recommend: 5/10
- Observed issue IDs: ID-01, NET-01, REL-01

### SYN-218 — Islom K., 28 — 1/5 ★☆☆☆☆

_Power, accessibility, and high-frequency use · Uzbek Latin · New installer · Dormant after week 2 · narrative archetype T-044_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Islom K. opened the app on 6 days and completed 1 of 5 meaningful task attempts. The core amounts are readable, but a repeated fuel entry takes too many taps and a weak-signal save cannot be uncertain. What worked: Uzbek Latin, Russian, and English localization feels deliberate. App lock, privacy shield, and explicit legal states support trust. Main observed risk: MyID is deferred, but still gates every core financial action. One change before re-release: Add repeat-last and an offline-safe quick entry.

- Day 7: 2/5
- Final/exit: 1/5
- Task completion: 1/5
- Primary assigned task unaided: Pass; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: No; recommend: 1/10
- Observed issue IDs: ID-01, A11Y-01

### SYN-219 — Bekzod M., 34 — 3/5 ★★★☆☆

_Power, accessibility, and high-frequency use · English · Returning account · Relevant use during days 24–30 · narrative archetype T-041_

This is an English rendering of a fictional English diary, not a human quote. Across 30 modeled days, Bekzod M. opened the app on 12 days and completed 7 of 10 meaningful task attempts. Direction, UZS rounding, and overpayment behavior are far more disciplined now. The remaining problem is release proof, not another visual polish pass. What worked: Two-sided cash confirmation is a strong trust principle. App lock, privacy shield, and explicit legal states support trust. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Automate the build-45 financial sentinel suite against production-like staging.

- Day 7: 3/5
- Final/exit: 3/5
- Task completion: 7/10
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Maybe; continue: Maybe; recommend: 5/10
- Observed issue IDs: FIT-01, EFF-01, REL-01

### SYN-220 — Sherzod M., 28 — 5/5 ★★★★★

_Power, accessibility, and high-frequency use · Russian · New installer · Opened but no completed relevant task during days 24–30 · narrative archetype T-042_

This is an English rendering of a fictional Russian diary, not a human quote. Across 30 modeled days, Sherzod M. opened the app on 5 days and completed 4 of 4 meaningful task attempts. Text, symbols, and direction labels work without relying on red and green. Keep that discipline while adding no new color-only status. What worked: Uzbek Latin, Russian, and English localization feels deliberate. MyID is deferred until a protected financial action. Main observed risk: No recurring entry, repeat-last, or template flow. One change before re-release: Preserve redundant non-color cues in every new collection state.

- Day 7: 5/5
- Final/exit: 5/5
- Task completion: 4/4
- Primary assigned task unaided: Pass; D30 relevant use: No; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 10/10
- Observed issue IDs: EFF-01

### SYN-221 — Mavluda M., 66 — 4/5 ★★★★☆

_Power, accessibility, and high-frequency use · Uzbek Latin · Invited counterparty · Relevant use during days 24–30 · narrative archetype T-043_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Mavluda M. opened the app on 21 days and completed 16 of 18 meaningful task attempts. Large text is welcome, but unfamiliar Latin wording and contractual steps still make me ask family for help. What worked: Uzbek Latin, Russian, and English localization feels deliberate. MyID is deferred until a protected financial action. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Test an Uzbek Cyrillic, plain-language mode with older adults.

- Day 7: 4/5
- Final/exit: 4/5
- Task completion: 16/18
- Primary assigned task unaided: Pass; D30 relevant use: Yes; D30 any open: Yes
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: EFF-01, REL-01, NET-01

### SYN-222 — Islom M., 31 — 4/5 ★★★★☆

_Power, accessibility, and high-frequency use · Uzbek Latin · Returning account · Occasional / lapsed late · narrative archetype T-044_

This is an English rendering of a fictional Uzbek Latin diary, not a human quote. Across 30 modeled days, Islom M. opened the app on 14 days and completed 9 of 12 meaningful task attempts. The core amounts are readable, but a repeated fuel entry takes too many taps and a weak-signal save cannot be uncertain. What worked: Uzbek Latin, Russian, and English localization feels deliberate. Two-sided cash confirmation is a strong trust principle. Main observed risk: Cash confirmation recovery after relaunch/device change is not proven. One change before re-release: Add repeat-last and an offline-safe quick entry.

- Day 7: 4/5
- Final/exit: 4/5
- Task completion: 9/12
- Primary assigned task unaided: Pass; D30 relevant use: No; D30 any open: No
- Trust ledger: Yes; continue: Yes; recommend: 8/10
- Observed issue IDs: FIT-01, EFF-01, REL-01, NET-01

## Honesty boundary

This simulation cannot reproduce real embarrassment between relatives, MyID consent decisions, low literacy, aging hands, weak rural connectivity, or the consequences of a disputed cash payment. It may expose plausible risks; it cannot validate desirability, culture, retention, accessibility, or trust. Only a consented human beta can produce real experimental-user reviews.
