# Qarz-Qurs — 33-Persona Real-World Usability Audit

_2026-07-25 · simulation-based UX study · **audit only, no code changed**_

## Method

33 simulated real-world users — spanning the actual spectrum of who would use a debt/expense ledger in Uzbekistan (age 17–63; Uzbek/Russian/English; first-smartphone to iOS-developer; shopkeeper, migrant worker, *to'y* collector, moneylender, VoiceOver & colorblind users, an adversarial debtor, a privacy hawk) — each **read the real SwiftUI screens** for their journey, walked their everyday scenario, and returned a star rating, a written review, and concrete friction points citing `file:line`. Every concrete bug / logic-mismatch / localization / accessibility claim was then **adversarially re-verified against the actual code**. 106 agents total, 0 errors.

- **Map** — 6 agents built a shared screen map from the real code.
- **Simulate** — 33 persona walkthroughs → 33 ratings + reviews + friction points.
- **Verify** — 66 concrete claims checked: **29 confirmed UX gaps, 9 confirmed code defects, 19 persona misunderstandings, 9 not-a-defect**.
- **Synthesize** — 16 cross-cutting themes, 7 segment insights, 15 ranked priorities.

## Headline result

**Average rating: 2.3 / 5** — and not one persona gave 5 stars.

| ★ | ★★ | ★★★ | ★★★★ | ★★★★★ |
|:--:|:--:|:--:|:--:|:--:|
| 2 | 21 | 8 | 2 | 0 |

> Qarz-Qurs is a beautifully crafted, genuinely localized ledger with real engineering discipline (correct minor-units, idempotent payments, honest two-sided confirmation, colorblind-safe design). But it fails the single question almost every Uzbek user brings to it: "let me write down that someone owes ME, right now, on paper-daftar terms." The dominant blocker is that debt creation is hard-coded so the creator is always the borrower, so shopkeepers, lenders, to'y/mahalla collectors, and money-senders-abroad cannot record their core use case at all — and worse, the UI direction label contradicts what the backend actually stores, a confirmed correctness defect that can record the opposite of what the label promises. Layered on top is a MyID passport + face-scan wall that gates ALL value behind state-ID KYC for an app that admits it never moves money, plus a hard requirement that every counterparty be a registered, verified app user. In its current shape the app fits only the narrow case of splitting a bill among tech-savvy friends who are all already on it — not the everyday Uzbek debt-notebook it presents itself as.

The paradox the study exposes: this is **excellent engineering pointed at the wrong shape of the problem.** The ledger core is disciplined (correct minor-units, idempotent payments, honest two-sided cash confirmation, colorblind-safe design, best-in-class UZ/RU localization) — but it answers a question almost no Uzbek user is asking. Everyone arrives wanting to *write down that someone owes them, right now, on paper-daftar terms*, and the app cannot do that: debt creation hard-codes the creator as the borrower, hides every value behind a state-ID face scan, and requires the other person to be a verified app user.

## The 15 priorities (ranked by persona-count × severity × real-life harm)

1. Fix debt direction: add a lender/borrower toggle so users can record 'X owes ME', and — separately and urgently — reconcile the UI direction label with what the backend actually stores (confirmed defect where the label can state the opposite of the persisted ledger). This is the #1 theme by persona count AND a correctness bug.
2. Add a phone-only / deferred-MyID tier plus a guest/demo mode so users get first value before any state-ID face scan; disclose the passport+face-scan requirement on the welcome screen and expose the privacy policy before consent.
3. Support name-only offline participants (creator-controlled placeholders a counterparty can later claim) so the app can model a real daftar of customers, households, and relatives who aren't app users.
4. Offer a unilateral 'private note' recording mode that is valid immediately, with counterparty acceptance as an optional upgrade rather than a precondition to the record existing.
5. Give creditors a 'record received' action, a 'collect all' mirror of Pay All, surfaced overdue flags (backend already sends the bucket), and opt-in debtor reminders.
6. Add a first-class collection/fund/pool type (one collector, many contributors, non-debt framing) and soften family-facing wording away from 'qarzdor/debtor', for to'y, mahalla, and trip-deposit use cases.
7. Add recurring/monthly entries, 'repeat last' quick-add, and CSV/Excel bulk import for at-scale and high-frequency loggers.
8. Enforce UZS zero-decimal input end-to-end and add an overpayment cap/warning to eliminate invented tiyin and un-appliable overpayments.
9. Fix onboarding VoiceOver announcements (validation, status, countdown, date hint, focusable retry, correct number grouping) and provide a non-biometric identity alternative so blind and non-Uzbek users aren't hard-blocked.
10. Add optional redundant color/+- direction cues (without breaking the colorblind-safe text/arrow system), an in-app large-text toggle, and Uzbek Cyrillic script for elderly users.
11. Send Accept-Language on every request and localize server-generated errors/validation; finish Russian parity and standardize 'soʻm' vs 'UZS'.
12. Add search/sort/filter to Balance List and Chats, and rename the payment CTA to 'Record payment' up front so it never reads as real-money 'Pay'.
13. Add exit/dispute tooling for 1:1 relationships (dispute-as-false, leave/mute/archive keeping the ledger, mutual write-off) and require acceptance for pair expenses as debts already do.
14. Add offline caching/offline-first entry with later sync, persist onboarding across interruptions, and support +7/international numbers for the migrant-worker segment.
15. Strengthen proof: shareable per-record receipts with names/timestamp/status, visible accepted-by/at, per-person/period PDF export, MyID-verified name on records, and hashed private contact discovery with a retention statement.

## Confirmed CODE DEFECTS (9) — hard bugs, verified at file:line

These survived adversarial re-verification against the source. The first three are the same root defect from different entry points.

### D1. [HIGH] Create Pair Debt sheet — logic-mismatch

Akmal's factual observations are confirmed by code. The direction at CreatePairDebtView.swift:77 is a static read-only Label, not a control. The whole pair form (and the sibling group form, CreateDebtSections.swift:32-88) offers only title/amount/currency/mode/period/due-date; DebtMode (collectOnly/repayExact, Obligation.swift:6-39) is a repayment-strictness setting, not a lender/borrower switch. The creator is always modeled as the debtor: the "they-owe-me" string debt_direction_lend ("%@ will owe you") is defined in all three languages but referenced nowhere in Swift — dead code — so the reverse direction is genuinely unrepresentable and uncontrollable from the UI. This is more than a missing feature: an existing team design-review (DesignReviews/2026-07-25-debt-direction-mismatch.md) documents that the backend controller sets creditorId = actor, so the first obligation materializes as "partner owes creator" — the exact OPPOSITE of the hardcoded copy, and ironically the direction Akmal actually wants. So the one part Akmal gets wrong is that the ledger may already land in his favour; but he cannot know or control this, and the UI copy actively tells him the opposite. For a debt/credit ledger app the inability to explicitly choose direction, plus a fixed label that contradicts the recorded money direction, is a real correctness/trust defect, not a persona misunderstanding or rig artifact.

**Evidence:** `Features/Pairs/CreatePairDebtView.swift:77 (hardcoded direction Label, no toggle) + Resources/en.lproj/Localizable.strings:1056 ("You will owe your partner this amount"); mirror string debt_direction_lend (strings:1036) referenced in zero Swift files; backend contradiction in DesignReviews/2026-07-25-debt-direction-mismatch.md`
  
**Fix hint:** Add an explicit I-owe / they-owe direction control to CreatePairDebtView (and the group form), wiring the choice to the backend creditor/debtor assignment; reuse the already-present-but-dead debt_direction_lend string. At minimum, reconcile the hardcoded pair_debt_direction copy (line 77) with the backend's actual recorded direction so the label cannot state the opposite of what the ledger stores — but the product-correct fix is a real direction toggle, since a debt/credit app must represent both directions. Note the intersecting REPAY_EXACT repay-leg concern flagged in the design-review doc before changing backend assignment.

### D2. [HIGH] Create Debt (group) - New Debt sheet — logic-mismatch

The persona's code pointers are accurate and the claim is confirmed, and the defect is actually deeper than the persona framed it. The group Create Debt form is one-directional: the creator is always the borrower (CreateDebtView.swift:346), the selected members are always lenders, and the direction footnote is hardcoded to "You will owe %@" (CreateDebtSections.swift:32-35) with no branch on draft.mode. A reverse-framing string debt_direction_lend ("%@ will owe you") exists in all three locales but is never referenced in Swift, so the form can never state the opposite direction. This is not merely harsh wording: the group draft defaults to mode .repayExact (CreateDebtSupport.swift:5), and per Obligation.swift plus the team's own DesignReviews/2026-07-25-debt-direction-mismatch.md, REPAY_EXACT's first materialized obligation is "participant owes borrower" — i.e. the selected people owe the creator. So for the default mode the footnote literally describes the opposite of what the backend records. The code comment at CreateDebtSections.swift:30-31 calls this line "the single most important fact of a debt — who will owe whom," yet it is mode-blind and, for the default mode, wrong. For the deposit-collector use case it reads exactly backwards, matching the persona's complaint. Mitigating factors keep it below blocker: the debt requires counterparty approval before it becomes binding, and the app's own team has flagged the underlying direction as contested/needing product adjudication rather than a settled one-line bug. But as shipped, a money screen states a direction that contradicts both the collector's intent and the default recorded semantics, which is a real correctness/trust defect.

**Evidence:** `CreateDebtSections.swift:32-35 (directionText hardcodes "debt_direction_borrow" = "You will owe %@", never branches on draft.mode); CreateDebtView.swift:346 (creator always borrowerId); CreateDebtSupport.swift:5 (default mode = .repayExact); Obligation.swift:8/21 + DesignReviews/2026-07-25-debt-direction-mismatch.md (REPAY_EXACT = participant owes borrower/creator); unused "debt_direction_lend" = "%@ will owe you" in en/ru/uz Localizable.strings:1036/820.`
  
**Fix hint:** Make directionText mode-aware instead of hardcoding debt_direction_borrow: for REPAY_EXACT (participants owe the creator) emit the existing debt_direction_lend "%@ will owe you"; for the collect/creator-owes case keep debt_direction_borrow. Before wiring this, resolve the direction ambiguity already documented in DesignReviews/2026-07-25-debt-direction-mismatch.md so the iOS copy and the backend obligation direction agree — fix only the one side that is wrong. Longer term, consider letting the group creator pick direction (owe vs. be owed) so deposit-collection is representable.

### D3. [HIGH] Create Pair Debt (Record a Debt) — logic-mismatch

The persona's functional conclusion ("recording that my sister owes me is impossible; the sheet only lets me record that I owe her") is WRONG — but it is induced by a real code defect. Tracing the pair-debt path end-to-end: the create request has no direction field (DebtDomainSupport.swift:194), and the backend unconditionally makes the CREATOR the creditor and the PARTNER the debtor. CreatePairDebtController.php:42-43 sets creditorId=actor / debtorId=otherUser; the participant who must accept is the partner (CreatePairDebtAction.php:108). At materialization (CreateObligationFromDebtAction.php:59-62), for COLLECT_ONLY the creditor is creator_id and for REPAY_EXACT's collect phase it is borrower_id — both equal the actor — while each participant (the partner) becomes the debtor_id. ListPairsAction.php:162-176 then files the actor (creditor) amount under "takes" (owed to them). Net: creating a pair debt from Gavhar's phone records that her SISTER owes HER and displays as money owed TO Gavhar — precisely her stated goal, and the ONLY thing this sheet can do. The defect is that the hardcoded direction caption at CreatePairDebtView.swift:77 (localized identically in en/ru/uz, strings:1056) states the INVERSE — "You will owe your partner" — and the counterparty comment at :5 mislabels the partner as "the lender." This is an inverted money-direction label, high severity for a debt-tracking app: it drives the correct user (a lender) away from the correct tool toward misusing Expenses, and conversely a user who genuinely wants to record "I owe you" will trust the caption and unknowingly create the opposite obligation (partner owes them). The acceptanceFootnote ("partner must accept") is the one correct piece, since the partner is the PENDING participant. Not a persona-misunderstanding write-off: the persona misread the outcome, but only because the UI's own label lies about direction.

**Evidence:** `CreatePairDebtView.swift:77 + Resources/en.lproj/Localizable.strings:1056 ("You will owe your partner this amount.") contradict backend CreatePairDebtController.php:42-43 (creditor=actor, debtor=partner), CreateObligationFromDebtAction.php:59-62 (creditor=creator/borrower=actor, participant=debtor=partner), and ListPairsAction.php:162-176 (actor as creditor → "takes"/owed-to-them). PairDebtPeriodTest.php confirms borrower_id=creator.`
  
**Fix hint:** The label at CreatePairDebtView.swift:77 must match the actual obligation direction. Since creating a pair debt makes the PARTNER owe the CREATOR, the string "pair_debt_direction" (Localizable.strings:1056 en, 840 ru, 1056 uz) should read "Your partner will owe you this amount." (uz: "Bu summani suhbatdoshingiz sizga qarz boʻladi.", ru: "Собеседник будет должен вам эту сумму."). Also correct the misleading code comment at CreatePairDebtView.swift:5 — the counterparty is the debtor/borrower, not "the lender." Longer term, if bidirectional recording is desired, add a direction toggle and plumb an explicit creditor/debtor into buildPairRequest (DebtDomainSupport.swift:194) — the backend action (CreatePairDebtAction) already accepts creditorId/debtorId, only the controller hardcodes actor=creditor.

### D4. [MEDIUM] New Expense — amount & custom-share fields — bug

The persona is correct and the chain is provable. UZS is a zero-decimal currency in the app's own model (comment at Extensions.swift:165-167 says tiyin cannot be paid in cash), yet the input/validation layer accepts 2 decimals via decimalPad fields and the generic regex, and nothing rounds tiyin to whole som on input or storage. Display for UZS (currencyString) shows 0 fraction digits, while the match check (customSharesMatchAmount) compares exact minor units. So a split like 100.00 = 33.33+33.33+33.34 (10000 minor) passes as 'matching' but renders as 33+33+33 = 99 soʻm beside a 100 soʻm total — displayed shares visibly fail to sum to the displayed total while the app accepts them, and un-payable fractional som get recorded. This is a genuine internal inconsistency: a zero-decimal display model paired with a two-decimal input/validation model. Not money loss (underlying math is exact) and no crash, so medium, but real user confusion and un-payable amounts.

**Evidence:** `Core/Extensions.swift:250 regex ^-?\d+(?:\.\d{1,2})?$ accepts 2 decimals for ALL currencies; CreateExpenseSections.swift:28 & :283 both use decimalPad so UZS tiyin is enterable; Core/Extensions.swift:168-190 renders UZS with 0 fraction digits (zeroDecimalDisplayCodes); CreateExpenseSupport.swift:181-186 customSharesMatchAmount compares in minor units; running total at CreateExpenseSections.swift:191-194 uses the 0-decimal currencyString.`
  
**Fix hint:** For codes in zeroDecimalDisplayCodes, make input and display share one decimal model: either reject/round to whole major units on entry (e.g. force maximumFractionDigits=0 in normalizedMajorDecimalString / minorUnits parsing per currency) or round amountMinor and each share to the currency's minor-unit granularity before the customSharesMatchAmount comparison, so the accepted state always matches the displayed figures.

### D5. [MEDIUM] Step 3 — MyID Details (inline validation) — accessibility

The persona's evidence is accurate. At AuthMyIDDetailsView.swift:121-127 the `inlineValidationMessage` (which includes "Enter a real date in DD.MM.YYYY format." / "Введите действительную дату…") is rendered as a plain `Text` with only `.font`, `.foregroundStyle`, `.fixedSize`, and an `.accessibilityIdentifier`. There is no `UIAccessibility.post(notification: .announcement, …)` and no `onChange` observing `inlineValidationMessage`. SwiftUI does NOT auto-announce a newly-appeared Text, so a VoiceOver user whose focus is still in the birth-date field (where they were just typing) hears nothing when the error appears.

By direct contrast, AuthErrorText.swift:40-46 attaches `.onChange(of: message)` and calls `UIAccessibility.post(notification: .announcement, argument: newValue)` on every non-empty change — the code comment explicitly justifies this ("a VoiceOver user gets total silence when it fails. Speak every auth failure the moment it appears."). So the codebase demonstrably knows the correct pattern and applies it to server/auth errors (errorMessage at line 129) but NOT to the inline client-side validation message. Same screen, two error surfaces, only one is spoken.

I verified this is not a rig artifact: all three strings resolve in en/ru/uz Localizable.strings, so the message genuinely renders on screen. The trigger condition is realistic — `birthDateDigits.count == 8 && !isBirthDateValid` fires on any 8-digit-but-invalid date (e.g. 32.13.2020). The completion checkmark is also `.accessibilityHidden(true)` (line 376) and the Continue button is disabled via `canStartMyIDSession`, so a blind user gets zero spoken signal about why they cannot proceed — a genuine dead-end in a KYC/onboarding step.

Severity is medium rather than high: the message text does exist in the accessibility tree, so a user who manually swipes down past both cards could eventually land on it and hear it — the info is reachable, just not announced. But relative to the affected population (VoiceOver users) it is a real stuck-point, and the codebase's own established pattern makes the omission a clear defect rather than a design choice.

**Evidence:** `AuthMyIDDetailsView.swift:121-127 vs AuthErrorText.swift:40-46`
  
**Fix hint:** Mirror AuthErrorText: add `.onChange(of: inlineValidationMessage) { newValue in guard let newValue, !newValue.isEmpty else { return }; UIAccessibility.post(notification: .announcement, argument: newValue) }` on the inline Text (or on the enclosing VStack). Ideally debounce so the message isn't re-announced on every keystroke as digits are typed, and/or bind the error to the offending field via `.accessibilityValue`/an invalid trait so focus-based reading also surfaces it.

### D6. [MEDIUM] Home — hero balance card — accessibility

The code deliberately forces an ASCII breaking space (U+0020) as the thousands separator, overriding the locale's non-breaking space (Russian NumberFormatter default is U+00A0/U+202F). I hexdumped line 187 to confirm the byte is 0x20, not a no-break space. That breaking space tokenizes the digit groups, so VoiceOver can voice "1 500 000" as separate numbers rather than a single "один миллион пятьсот тысяч" — a non-breaking space is instead parsed as one number and read correctly. The hero card then passes this exact space-grouped string as its accessibilityLabel (HomeViewSections.swift:69) with no spell-out or separator normalization; the sibling BalanceOverviewCard.accessibilityAmount (Extensions/BalanceOverviewCard.swift:26) has the same issue. The persona's file:line diagnosis is accurate. It is a genuine code-level accessibility degradation, fixable in code, and it undermines the app's core value specifically for VoiceOver users. Severity is medium: not a crash, sighted users unaffected, digits still conveyed, and the effect is intermittent by iOS version — but it directly harms the balance-listening use case.

**Evidence:** `Core/Extensions.swift:187 `formatter.groupingSeparator = " "` (hexdump-verified U+0020 ASCII breaking space, overriding the Russian-locale default U+00A0); Features/Home/HomeViewSections.swift:68-70 feeds raw `totalBalanceText` straight into `.accessibilityLabel`.`
  
**Fix hint:** Keep the ASCII-space grouping only for the visual Text; build the accessibilityLabel from a VoiceOver-friendly rendering. Simplest: for the a11y string, use the locale's default grouping separator (non-breaking space U+00A0/U+202F) instead of forcing " ", or provide a plain-digit / spelled-out number. Apply to both HomeViewSections.swift:69 and BalanceOverviewCard.accessibilityAmount so the hero and overview cards read consistently.

### D7. [MEDIUM] Step 4 — MyID verification status card — accessibility

The persona's pointer is correct. AuthErrorText.swift:40-46 explicitly posts a VoiceOver .announcement on error-message change, but the status card at AuthVerifyOTPView.swift:135-141 is plain Text with no accessibility live region, no .updatesFrequently trait, no onChange announcement, and no accessibilityElement grouping on the AuthCard (114-146). So status transitions (waiting/opening/completing/paused/ready) are conveyed visually only. I verified real-world impact against the state machine: the SUCCESS terminal state is mitigated — completeMyID (AuthViewModel.swift:620-630) calls go(to:5/6), navigating away so VoiceOver re-announces the new screen. But the persona's literal case — backing out of the MyID camera — is genuinely silent: onUserExited routes to launchMyIDSDK completion (242-246) which sets errorMessage=nil and didLeaveMyIDEarly=true, so AuthErrorText fires nothing AND the screen does not navigate. The transient 'Completing verification…' (isCompletingMyID) is also unannounced. This is a real, incomplete-a11y defect (announcement built for errors but not the parallel status region), not a persona misunderstanding. Severity medium rather than high because the main success flow self-announces via navigation; the harm is concentrated on the cancel/pause and completing states, where a VoiceOver user gets no cue that scanning ended.

**Evidence:** `AuthVerifyOTPView.swift:135-141 (status Text, no live region/announcement) vs AuthErrorText.swift:40-46 (error path posts UIAccessibility.post(.announcement)); silent-pause path AuthVerifyOTPView.swift:242-246 sets errorMessage=nil + didLeaveMyIDEarly=true with no announcement`
  
**Fix hint:** Mirror the AuthErrorText pattern on the status card: add `.onChange(of: statusTitle)` (or of a combined status token) that posts `UIAccessibility.post(notification: .announcement, argument: statusTitle + ", " + statusSubtitle)` for non-error transitions — critically the 'paused'/user-exit and 'completing' states. Also group the card via `.accessibilityElement(children: .combine)` so it reads as one status item, and consider `.accessibilityAddTraits(.updatesFrequently)`. Guard against double-speaking the error (AuthErrorText already announces that case).

### D8. [MEDIUM] Home — hero balance (error state) — accessibility

The claim holds up against the code. Line 133 applies `.accessibilityElement(children: .combine)` to the whole `HomeHeroBalanceSection` VStack. In the error state that subtree includes the retry Button (98–107). SwiftUI's `.combine` merges all descendants into one accessibility element and demotes any interactive descendant (the retry button) to an accessibility custom action rather than a directly-focusable button. Result: a VoiceOver user hears one long combined label (polarity + placeholder balance + error message) and the retry is no longer swipe-navigable as its own "Retry, button" element — it is only reachable via the actions rotor (swipe up/down). That is a real, code-level a11y degradation of the primary recovery control on the app's most important card, proven at file:line. It is not fully broken (the action still exists as a custom action), so severity is medium: VoiceOver users who don't habitually explore custom actions will perceive the failed balance card as a dead end. The combine is unconditional — it is not scoped to only the balance-number group, and there is no compensating `.accessibilityAction(named:)` to keep retry first-class. The sighted 44pt tap target (line 103) is fine; the defect is specific to assistive-tech navigation.

**Evidence:** `Features/Home/HomeViewSections.swift:133 applies .accessibilityElement(children: .combine) to the entire hero VStack, which in the error branch (lines 83–108) contains the retry Button at lines 98–107.`
  
**Fix hint:** Stop combining over the interactive branch. Options: (a) scope `.combine` to only the balance/polarity/metrics Group and leave the error+retry region with default containment so the Button stays independently focusable; or (b) keep the combine but add an explicit `.accessibilityAction(named: Text("retry".localized), onRetry)` and mark the element with `.isButton` in the error state; or (c) apply `.accessibilityElement(children: .contain)` when `inlineErrorMessage != nil`. Preferred: keep the numbers combined for a clean single read, but do not swallow the retry button.

### D9. [LOW] Step 3 — MyID Details (date of birth field) — accessibility

The asymmetry is real and code-proven. The birthDate TextField sets an explicit accessibilityLabel(title) = "Дата рождения" but no hint, while the passport field one branch below sets both label and a format hint ("auth_passport_input_hint"). With an explicit accessibilityLabel and no hint, VoiceOver announces label + trait only; the DD.MM.YYYY ordering is carried solely by the visual `prompt` placeholder and is not reliably spoken. Grep of all three .strings files shows only a passport hint exists — no birth-date hint was ever authored. This is exactly the intended team pattern (present on the sibling field) not applied to the date field, i.e. a genuine broken/missing a11y hint, not a persona misunderstanding. Severity is low rather than high because the format is the regionally standard order, a visible field caption and placeholder exist, and an auth_birth_date_format_error message surfaces on malformed input, so a blind user is under-informed about input order but not permanently blocked.

**Evidence:** `AuthMyIDDetailsView.swift:405 birthDate field has .accessibilityLabel(title) with no .accessibilityHint; sibling passport at :424-425 has .accessibilityLabel + .accessibilityHint("auth_passport_input_hint"). No birth-date hint string exists in ru/en/uz Localizable.strings; DD.MM.YYYY order lives only in the visual prompt (line 64).`
  
**Fix hint:** Add .accessibilityHint to the .birthDate case at line ~405 using a new localized key (e.g. auth_birth_date_input_hint) describing the order in words — "Введите день, месяц и год: две цифры дня, две цифры месяца, четыре цифры года." — and add ru/en/uz entries mirroring auth_passport_input_hint. Optionally also set an accessibilityIdentifier for parity.

## The 16 themes

### [BLOCKER] Debt direction is one-directional AND the UI label contradicts the backend
_category: logic-mismatch · 12 personas affected_

Every debt-creation path (pair CreatePairDebtView.swift:77, group CreateDebtView.swift:346) hard-codes the current user as borrower with a static, toggle-less direction label; the pair request struct carries no borrower/direction field at all. There is no way to record 'X owes ME'. This alone defeats shopkeepers, moneylenders, to'y/mahalla collectors, remittance senders, and family lenders — the majority of real Uzbek debt-tracking. Critically, the Gavhar code trace shows the label is not just limiting but WRONG: the backend (CreatePairDebtController / CreateObligationFromDebtAction / ListPairsAction) records the creator as CREDITOR (owed-to), while the on-screen copy says 'You will owe your partner this amount' — the ledger can store the opposite of what the user is told, and the mirror string debt_direction_lend ('%@ will owe you') exists and is fully localized but is wired to zero Swift files.

**Evidence:** 18 of 33 personas hit this (Akmal, Gulnora, Malika, Sardor, Rustam, Anvar, Oybek, Zarina, Sabina, Nodira, Gavhar, Elyor, Laylo, Doniyor, Otabek, Feruza, Bekzod-noted). Code-verified as confirmed-code-defect: CreatePairDebtView.swift:77 + en.lproj:1056 vs backend CreatePairDebtController.php:42-43 / CreateObligationFromDebtAction.php:59-62; unused debt_direction_lend at en/ru/uz:1036/820; DesignReviews/2026-07-25-debt-direction-mismatch.md.

**Recommendation:** Add an explicit lender/borrower direction toggle to both pair and group create-debt forms and plumb borrower_id through CreatePairDebtRequest. URGENT and separable: reconcile the UI copy with what the backend actually persists before anything else — a label that misstates who owes whom is a data-integrity/trust failure, not a feature gap. Wire the already-localized debt_direction_lend string.
  
**Personas:** Akmal, Gulnora, Malika, Sardor, Rustam, Anvar, Oybek, Zarina, Gavhar, Elyor, Doniyor, Nodira

### [BLOCKER] Mandatory MyID passport + face scan gates all value for a no-money app
_category: cultural-fit · 10 personas affected_

Onboarding forces a state MyID face scan matched to an Uzbek passport (2 Latin letters + 7 digits) plus date of birth, with no skip, no guest/demo, and no lighter path — before the user can view a balance or record a single entry. For an app that repeatedly and honestly states it never moves money, this is wildly disproportionate: MyID is what Uzbeks use for banking and government. It hard-blocks non-residents (no non-Uzbek passport path), the elderly, low-literacy users, remote/proxy setup for a parent, and anyone on a weak field connection.

**Evidence:** ~22 of 33 personas cite it, many as their give-up point (Ulugbek 1★, Oybek, Kamola, Mavluda, Charos, Sitora, Farrukh, Jasur, Feruza, Gavhar, Elyor). Ulugbek: welcome screen sells a 'friendly notebook' and never warns of passport/face price until Step 3/4. Sitora hard-blocked (passport field rejects non-Uzbek). Charos cannot set it up for her mother remotely. No privacy policy readable before accepting terms (link only in Profile, post-auth).

**Recommendation:** Introduce a phone-only / deferred-MyID tier that lets users browse and keep a private ledger, escalating to MyID only when a feature genuinely needs verified identity (if ever, given no money moves). Add a guest/demo mode, disclose the passport+face-scan requirement on the welcome screen, expose the privacy policy before consent, and provide a non-Uzbek identity path.
  
**Personas:** Ulugbek, Oybek, Kamola, Mavluda, Charos, Sitora, Farrukh, Jasur, Feruza, Elyor

### [BLOCKER] Counterparties must be registered, verified app users — no offline/name-only people
_category: missing-feature · 10 personas affected_

Every debt is pair-scoped and every counterparty must already be a MyID-verified Qarz-Qurs user; the picker only lists existing pairs and non-users can only be sent an invite link that creates no record. There is no way to jot 'Akmal owes 50k' against a plain name. This makes the app unable to model a real daftar of 30+ customers, 40 mahalla households, 150 wedding guests, or an elderly relative who will never install anything.

**Evidence:** Hit by every shopkeeper/collector persona (Akmal 30+, Elyor 40, Feruza 40, Malika 20, Zarina 150, Dilnoza roommates, Timur dinner, Gulnora, Doniyor). Code-verified: DebtsViewModel.swift:129 (createPairDebt requires .pair scope), PairsViewModel.swift:114-119 (createPair needs registered userId), ContactsViewModel.swift:148-165 (non-users get only an invite link, no pair). The app is honest about the limit but the limit is the wrong model.

**Recommendation:** Support lightweight, name-only offline participants (creator-controlled placeholder entries) that a counterparty can later 'claim' by joining. This is the single highest-leverage change to make the app usable as an actual debt notebook, and pairs naturally with the deferred-MyID tier.
  
**Personas:** Akmal, Elyor, Feruza, Malika, Zarina, Dilnoza, Timur, Gulnora, Doniyor, Rustam

### [HIGH] Recording is a draft → finalize → accept handshake, not a unilateral note
_category: logic-mismatch · 9 personas affected_

Tapping 'Create Debt' only saves a DRAFT; the user must then Send for approval and the counterparty must formally Accept before the record becomes active. For a personal notebook this is backwards — paper needs nobody's permission — and it means a debtor who never taps Accept leaves the lender with no record. Between family it is culturally jarring to ask a sister to 'accept' a debt like a contract.

**Evidence:** Cited by Akmal, Gulnora, Feruza, Zarina, Bekzod, Anvar, Farrukh, Sabina, Oybek, Charos, Gavhar. Expenses commit instantly (createExpense dismisses immediately) while debts require the handshake — an inconsistency several personas tripped on. Anvar: 'if my borrower never taps Accept, the debt never exists.'

**Recommendation:** Offer a unilateral 'private note' mode where a creator's record is valid immediately and the counterparty acceptance is an optional upgrade to a mutually-attested record, rather than a precondition to existence. Reserve the accept-handshake for the mutual-agreement use cases that actually want it.
  
**Personas:** Akmal, Gulnora, Feruza, Zarina, Anvar, Farrukh, Oybek, Gavhar, Charos

### [HIGH] Collectors cannot record money received; no reminders, overdue, or collect-all
_category: logic-mismatch · 5 personas affected_

The cash-record flow is strictly payer-initiated: the creditor who physically took cash in hand cannot mark it received (canPayNow requires type==.pay; receive rows have no action). 'Pay All' only appears on the money-you-owe side. There are no reminders/nudges anywhere, and although the backend sends an overdue bucket that the app decodes, it is never surfaced — so due dates are decorative. This guts the collector and lender use cases.

**Evidence:** Feruza (mahalla), Doniyor, Malika, Rustam (invoices), Anvar (overdue never shown despite being decoded). Code-verified: BalanceListRowSupport.swift:286/302 (canPayNow/footer require .pay), BalanceListSupport.swift:68 (pay-all guard type==.pay), APIEndpoints.swift:301-303 (no client path to create a cash-payment request), no reminder code exists app-wide.

**Recommendation:** Add a creditor-side 'record received' action, a 'collect all' mirror of Pay All, surface the already-available overdue bucket with visible late flags, and add opt-in reminders/nudges for debtors.
  
**Personas:** Feruza, Doniyor, Malika, Rustam, Anvar

### [HIGH] 'Debt/qarz' framing is culturally wrong for gifts, contributions, and pools
_category: cultural-fit · 5 personas affected_

To'yona (wedding gifts), to'y 'gap' contributions, and mahalla dues are gifts/reciprocity, not qarz — but the app forces them through the Debt feature, framing collected gift money as a scary 'You owe' figure and calling relatives 'qarzdor' (debtor), a heavy word between family. There is no fund/collection/pool/contribution object, so a trip deposit pool or 20-person to'y collection has to be bent into a debt the collector appears to owe. Uzbek 'qarzdor' wording strains family relationships.

**Evidence:** Malika (to'y), Zarina (to'yona, 150 guests), Feruza (mahalla dues), Gavhar (sister called qarzdor feels like a case file), Otabek (trip deposit pool has no home). Collect Only mode exists with good plain-language copy but is buried in a collapsed 'More Options'.

**Recommendation:** Add a first-class collection/fund/pool type (one collector, many contributors, in-flow, non-debt framing) with per-person paid/pledged/remaining, and soften family-facing wording away from qarzdor/debtor/obligation. Surface Collect Only mode instead of hiding it.
  
**Personas:** Malika, Zarina, Feruza, Gavhar, Otabek

### [HIGH] Elderly-hostile: no color-coded amounts, no in-app text size, Latin-only script
_category: accessibility · 4 personas affected_

Every amount renders in the same dark ink; direction lives only in a small gray subtitle, so older users who read by color and numbers (not sentences) cannot tell owed-to-me from I-owe at a glance. HomeBalancePolarity.color is defined but referenced nowhere. There is no in-app text-size control (relies entirely on iOS Dynamic Type), and Uzbek is Latin-only (oʻ/gʻ) which trips readers who learned Cyrillic. UZS/soʻm labels are used inconsistently for the same currency.

**Evidence:** Gulnora, Mavluda, Doniyor, Feruza. Code-verified: HomeViewSections.swift:673-681 (all amounts .primary, direction only in accessibilityLabel), HomeViewSupport.swift:140-149 (HomeBalancePolarity.color unused, 0 refs), DesignSystem.swift:340-341 (moneyPositive==moneyNegative==primary). Note tension: Sherzod (colorblind) praises the no-color design as textbook-correct — so add color as redundant, not sole, signal.

**Recommendation:** Add optional red/green (or +/- sign) as a redundant direction cue layered on the existing text/arrow system so it helps elders without breaking colorblind safety; add an in-app large-text toggle; offer Uzbek Cyrillic script; and standardize on 'soʻm' everywhere instead of mixing in the ISO code 'UZS'.
  
**Personas:** Gulnora, Mavluda, Doniyor, Feruza

### [HIGH] Onboarding VoiceOver gaps and no non-biometric identity path lock out blind users
_category: accessibility · 2 personas affected_

The onboarding — the one screen everyone must pass — has multiple confirmed VoiceOver defects, and the mandatory MyID face scan is inherently unverifiable and unskippable for a blind user, hard-blocking account creation with no alternative. Individually minor gaps compound into an unusable flow precisely where the app is least forgiving.

**Evidence:** Shahnoza (blind) blocked at date-of-birth. Code-verified defects: birthDate field has no accessibilityHint for DD.MM.YYYY order (AuthMyIDDetailsView.swift:405 vs passport at :424); inline validation reason not announced (:121-127 plain Text); MyID status card transitions silent (AuthVerifyOTPView.swift:135-141); SMS countdown/notices silent (AuthStep1PhoneView.swift:349-401); hero balance combines the retry button into one element making it unreachable (HomeViewSections.swift:133); ASCII grouping-space makes VoiceOver read big totals as separate number groups (Extensions.swift:187).

**Recommendation:** Post .announcement on validation/status/countdown changes (the pattern already exists in AuthErrorText.swift:44-45), add the date-format hint and field-accepted values, un-combine the hero so retry is focusable, and provide a non-biometric / assisted identity alternative so blindness is not a hard wall.
  
**Personas:** Shahnoza, Sherzod

### [HIGH] No recurring/monthly and no bulk import — every entry is retyped by hand
_category: missing-feature · 5 personas affected_

There is no recurring/monthly/repeat concept and no template or quick-add: fixed monthly rent, mahalla dues for 40 households, and daily petrol all force recreating a full titled form each time. There is also no CSV/Excel import to migrate an existing debtor sheet — only export. This makes ongoing and at-scale bookkeeping impractical.

**Evidence:** Dilnoza (rent), Feruza (40 households monthly), Islom (daily petrol, wants 'like yesterday'), Elyor/Akmal (migrate Excel/daftar of 40). Verified: no repeat/template/recurring code exists; the only data-transfer is CSV export behind a server flag.

**Recommendation:** Add recurring/repeating entries and a 'repeat last' quick-add, plus bulk/CSV import to migrate existing ledgers. Pair with a widget/lock-screen quick-entry for high-frequency loggers.
  
**Personas:** Dilnoza, Feruza, Islom, Elyor, Akmal

### [MEDIUM] UZS zero-decimal not enforced on input; no overpayment guardrail
_category: bug · 2 personas affected_

The app's own model treats UZS as zero-decimal (tiyin cannot be paid in cash) and displays it that way, yet the amount and custom-share fields accept two decimals via decimalPad, so users can enter tiyin that no one can pay. Equal splits then show '33 333 сум' rows summing to 99 999 on screen while the backend carries sub-som residue, making 'Left/Осталось' read 0 while a nonzero balance remains. Separately, the pay amount field pre-fills the remaining but accepts any larger number with no cap or 'exceeds what you owe' warning.

**Evidence:** Nigora (invented tiyin, trust broke at the split preview), Bekzod (overpayment slips through, no client cap). Code-verified confirmed-defect: Extensions.swift:250 regex accepts 2 decimals for all currencies; CreateExpenseSections.swift:28/283 decimalPad; zeroDecimalDisplayCodes renders UZS at 0 fraction digits — display/validation mismatch.

**Recommendation:** Enforce whole-som (zero-decimal) input end-to-end for UZS, add an overpayment cap/warning at the amount field, and disclose who absorbs the leftover unit in an equal split.
  
**Personas:** Nigora, Bekzod

### [MEDIUM] No exit, block, leave, dispute-as-wrong, or write-off for a 1:1 relationship
_category: missing-feature · 2 personas affected_

A user with a debt recorded against them has almost no recourse: there is no way to dispute a claim as simply false (the only 'Dispute' is for cash-handover receipts), no block/mute/archive/leave for a 1:1 money chat, and 'Cancel debt' only works on a draft you created and haven't sent. In a 1:1 chat an expense commits instantly with no acceptance, so a bad actor can drop obligations on you. Delete Account is the only exit and it leaves the records visible to the other side anyway.

**Evidence:** Jasur (false/fake claim, no dispute, no exit), Barno (no door marked exit, can't write off a contentious debt). Verified: DebtDetailAction is finalize/accept/reject/pay only; pair expense commits on Create with no draft; delete warns records may stay visible.

**Recommendation:** Add a 'dispute as incorrect' path distinct from the irreversible Reject, a way to leave/mute/archive a 1:1 while retaining the ledger, and a mutual or grace-period write-off for contentious debts. Consider requiring acceptance for pair expenses too, matching debts.
  
**Personas:** Jasur, Barno

### [MEDIUM] Weak proof: no shareable receipt, no timestamps, self-chosen names, whole-account CSV only
_category: trust · 3 personas affected_

Users who want the app as evidence get little: Share produces a bare string ('Ужин · 50 000') with no names/date/status; records show only 'Today/Yesterday/9 Mar' with no time, timezone, or often year; the only export is a whole-account CSV behind a server flag with no per-person/period filter and no preview; and while identity is MyID-verified, records display the self-chosen profile name (changeable anytime), not the passport name. 'accepted_at' is in the model but never shown.

**Evidence:** Sabina (no sendable receipt), Bakhtiyor (legal/tax: no timestamps, no per-person statement, name is self-chosen, accepted-by/at hidden), Barno (no single-person proof). The consolidation 'Agreement Code' hash is the only document-like artifact and is unexplained.

**Recommendation:** Add a shareable per-debt/per-payment receipt (both names, date+time+tz, amount, confirmation status), show accepted-by/at, offer per-person/period export in a readable format (PDF), and display the MyID-verified name on records where proof matters.
  
**Personas:** Sabina, Bakhtiyor, Barno

### [MEDIUM] Non-Uzbek locale/server-error localization and contact-privacy gaps
_category: localization · 3 personas affected_

The client never sends an Accept-Language header, so any server-generated error or validation sentence the client doesn't specifically recognize is shown verbatim — leaking Russian prose to an English user. Uzbek is more complete than Russian in places (uz 1289 vs ru ~1073 keys). Separately, the contacts step promises 'nothing else leaves your phone' while uploading raw (unhashed) normalized phone numbers, with no data-retention statement for non-matches and no privacy-policy link during onboarding.

**Evidence:** Sitora (English UI, errors switch to Russian; confirmed: APIClient.swift:106-107 no Accept-Language, ErrorMessageResolver.swift:100-103 passes unmapped prose through). Kamola (raw-number upload vs Signal/WhatsApp hashed discovery; 'ничего не покидает' misleading; no retention/policy link). Empty-state loanword 'elementlar' (Gulnora).

**Recommendation:** Send Accept-Language on every request and localize server errors/validation; finish Russian parity; use hashed/private contact discovery, add a data-retention statement and an in-onboarding privacy-policy link, and make 'skip contacts' the visually equal choice.
  
**Personas:** Sitora, Kamola, Gulnora

### [MEDIUM] No offline support, poor 2G behavior, and verification restarts on interruption
_category: performance · 4 personas affected_

Nothing is cached: no balance, yesterday's debt, or chat history is visible without a live connection, and Home re-fetches balance, chats, and activity on every load, so on 2G each request spins up to ~60s before erroring. If the app is killed mid-onboarding the whole verification restarts from Step 1 (phone, SMS, face scan again). This makes the app unusable in exactly the rural/field conditions (Farrukh) where a seed-loan daftar matters most.

**Evidence:** Farrukh (2G, face scan on 2G, everything network-loaded, restart on kill). Charos (assisted setup interrupted by a call restarts from Step 1). Sardor (Uzbek SIM roaming in Russia barely gets SMS; +998-only, no +7; 60s resend lock). Davron (cold load fans out per-pair detail fetches in batches of 8).

**Recommendation:** Add offline caching and offline-first entry with later sync, persist onboarding progress across kills, and support +7/international numbers for the large migrant-worker segment.
  
**Personas:** Farrukh, Charos, Sardor, Davron

### [MEDIUM] No search/sort/filter at scale; onboarding button retitles from 'Pay' to 'Record'
_category: ui-gap · 5 personas affected_

Two distinct friction clusters. At scale there is no search, sort, or filter on the Balance List or Chats — the only .searchable in the entire app is Contacts (which shows no balances), so finding one debtor among 50+ means scrolling; Home caps the avatar strip at 10 and Recent Activity at 6. Separately, the primary CTA labeled 'Pay'/'Оплатить сейчас' opens a sheet that retitles itself 'Record cash payment', a bait-and-switch several users read as the app failing to actually move money.

**Evidence:** Scale: Davron (50+ debts, nowhere to type a name; verified ContactsView.swift:215 is the only .searchable). Button confusion: Dilnoza, Mavluda, Sabina, Barno, Sitora, Feruza all paused at Pay→Record. Also Chats vs 'Money chats' naming inconsistency (Dilnoza, Sitora).

**Recommendation:** Add search/sort/filter to Balance List and Chats (server-side who-owes-me/overdue, by amount, by age) and an A–Z index for long lists. Rename the entry control to 'Record payment' up front so it never reads as a real-money 'Pay'. Unify 'Chats'/'Money chats' naming.
  
**Personas:** Davron, Dilnoza, Mavluda, Sabina, Barno

### [LOW] No real money movement (Click/Payme/Uzum) — expected by younger urban users
_category: missing-feature · 4 personas affected_

The app only records offline cash handovers the receiver must confirm; it never integrates a payment rail. Younger, urban, and diaspora users expected to actually send or request money (Click/Payme/Uzum) and read the record-only model as a dead end. Note this cuts both ways: many personas explicitly praised the 'we never touch your money' honesty as a reason to trust it, so this is a positioning decision, not a pure defect.

**Evidence:** Dilnoza, Timur, Sitora, Sabina wanted a real rail. Counter-signal: Jasur, Doniyor, Malika, Bakhtiyor, Farrukh cited the record-only honesty as a delight. So a payment rail should be additive/optional, not a replacement for the ledger's trusted record-only core.

**Recommendation:** Consider an optional 'request to pay' / payment-link handoff to Click/Payme/Uzum layered on top of the record-only ledger, clearly separated so the trusted no-money-movement core stays intact for users who value it.
  
**Personas:** Dilnoza, Timur, Sitora, Sabina

## Segment insights

### elderly / low-tech
This segment is effectively locked out at both ends. Entry: the MyID passport-series + DD.MM.YYYY birthdate + face scan + wall-of-legal-text requires a family member to complete it (Gulnora, Mavluda, Charos's mother), and even then the payoff is a reading-heavy, mono-color ledger they cannot parse. In-app: amounts are all the same ink with no red/green, no in-app text-size control, Uzbek is Latin-only for a Cyrillic-schooled generation, and 'You will receive' vs 'You must pay' phrases look nearly identical. The tab-bar icons and big grouped 'soʻm' numbers are the only things that landed. Fixes: assisted/proxy onboarding, redundant color/+- cues, large-text toggle, Cyrillic script.

### accessibility
A genuine split verdict. The colorblind developer (Sherzod, 4★) called the design textbook-correct — owe/owed is conveyed entirely without color via titles, per-row Incoming/Outgoing text, arrow-shape glyphs, and people-first VoiceOver labels — so any red/green added for elders MUST be redundant, never load-bearing. But the blind user (Shahnoza) is hard-blocked: onboarding has confirmed VoiceOver defects (silent validation, silent status/countdown, unhinted date field, retry button swallowed into a combined element, big numbers read as fragments) and the mandatory face scan is unverifiable and unskippable without a non-biometric alternative. Accessibility is strong in the steady-state ledger and weak-to-blocking in the gauntlet everyone must pass first.

### adversarial / trust
The app protects you from a lender fabricating a debt (creator is always borrower, cash needs receiver confirmation, no auto-interest) — but offers almost nothing once a claim or a bad relationship exists: no 'this is false' dispute, no block/leave/archive on a 1:1, no unilateral write-off, instant-commit pair expenses, and Delete Account leaves records visible to the other side. Trust-minded users also found the proof layer thin (self-chosen display names on MyID-verified accounts, no timestamps, whole-account-only CSV) and privacy gaps (raw phone-number upload behind a 'nothing leaves your phone' promise). The security model defends the debtor-of-record but abandons the wrongly-accused.

### cultural-fit & tone
The product's mental model is a formal two-party loan contract, which collides with Uzbek social money. Gifts (to'yona), collective contributions (to'y gap, mahalla badali), and family lending are all forced through 'qarz/debt', framed with an accept-required contract and the word 'qarzdor' (debtor) — jarring between a sister or at a wedding, where money that came IN shows as a scary 'You owe'. The warm folksy name 'Qarz-Qurs', the chat metaphor, and Collect Only mode show the team understands the culture, but the culture-fit features are buried or absent. Needs a non-debt collection/gift/pool type and softer relational wording.

### power-users / scale
Breaks down past a handful of relationships. No search/sort/filter anywhere except Contacts (which has no balances), so 50+ debtors means scrolling; Home caps strips at 10/6; cold loads fan out per-pair detail fetches. No bulk/CSV import to migrate an existing Excel/daftar of 40 debtors, no recurring entries, and no multi-party netting/debt-simplification (Nodira wanted Splitwise-style cycle collapse; Otabek wanted a pool with collected/spent/remaining) — consolidation is pair-scoped and only nets what you owe. The ledger core is correct and disciplined; it simply has no tools for volume.

### localization
Best-in-class where it's static and worst where it's dynamic. Every persona praised complete, natural Uzbek and Russian with correct plurals and no English leaks — a real rarity locally. But the client sends no Accept-Language header, so server-generated errors/validation leak Russian prose to English users (Sitora), Russian trails Uzbek in key count in spots, one empty-state uses the techy loanword 'elementlar', and the same currency shows as both 'soʻm' and 'UZS'. Also non-Uzbek identities are hard-blocked at the passport field. The translation assets are excellent; the runtime language-negotiation and non-resident paths are the gap.

### onboarding / first-value
Time-to-first-value is catastrophic for the target user: nearly every persona hit 10+ minutes or gave up entirely, because the app demands its heaviest commitments (state-ID passport, live face scan, legal consent) BEFORE showing any value, with no guest/demo/read-only mode and no warning on the welcome screen that 'Get Started' means surrendering your face and passport (Ulugbek). Then the first real action — recording a debt — often turns out to be the wrong direction or a draft awaiting someone else's approval. The rare fast starts (Sherzod <2min, Bekzod ~3min, Davron <2min) were users whose goal happened to match the one supported shape. Defer identity, add a demo mode, and make 'record who owes me' work on the first try.

## Appendix A — all 33 reviews

| # | Persona | Age | ★ | Rec | Time-to-first-value |
|--:|---|--:|:--:|:--:|---|
| 4 | **Bekzod** — iOS developer stress-testing correctness | 28 | ★★★★☆ | ✅ | ~3 min to create the debt; cannot record any repayment until finalize + lenders accept |
| 25 | **Sherzod** — Colorblind (deuteranopia) | 22 | ★★★★☆ | ✅ | under 2 min |
| 7 | **Nigora** — Accountant who distrusts rounding | 38 | ★★★☆☆ | ❌ | ~5 min to the split screen; trust broke at the equal-split preview |
| 12 | **Shahnoza** — Low-vision user on VoiceOver | 41 | ★★★☆☆ | ❌ | заблокирована на вводе даты рождения в MyID |
| 19 | **Otabek** — Trip organizer: deposits then reconcile | 29 | ★★★☆☆ | ❌ | 10+ min - I got it working only after reading the mode descriptions and the net view |
| 20 | **Sabina** — Was scammed once, wants proof | 26 | ★★★☆☆ | ❌ | recording is quick, but my actual goal — a sendable receipt both sides see — never reached |
| 22 | **Laylo** — Splits everything with boyfriend (a Pair) | 20 | ★★★☆☆ | ✅ | 10+ min (blocked behind MyID passport + face scan before logging a single item) |
| 27 | **Islom** — Gig driver splitting daily fuel, one-handed | 25 | ★★★☆☆ | ✅ | 10+ min (MyID passport + face scan gate before first entry) |
| 28 | **Charos** — Sets up the app remotely for her mother | 40 | ★★★☆☆ | ❌ | hit the wall at the MyID step, ~4 min in |
| 32 | **Sitora** — International student, English only | 24 | ★★★☆☆ | ❌ | gave up at MyID (needs an Uzbek passport) |
| 1 | **Dilnoza** — University student, splits rent with roommates | 19 | ★★☆☆☆ | ❌ | blocked at Add Members (~5 min in) |
| 3 | **Gulnora** — Grandmother on her first smartphone | 63 | ★★☆☆☆ | ❌ | gave up at MyID face scan (son pushed her through; empty Home after) |
| 5 | **Malika** — Mother collecting to'y (wedding) money | 32 | ★★☆☆☆ | ❌ | gave up at group member picker, ~10 min |
| 6 | **Sardor** — Migrant worker in Russia, remittances | 24 | ★★☆☆☆ | ❌ | reached my brother's chat, then blocked — no way to log the money I sent |
| 8 | **Jasur** — Debtor who avoids paying | 21 | ★★☆☆☆ | ❌ | stalled ~5 min at the MyID face-scan / passport wall |
| 9 | **Feruza** — Mahalla treasurer collecting monthly dues | 55 | ★★☆☆☆ | ❌ | gave up at setup — no monthly-dues option, and every household needs a MyID face scan |
| 10 | **Timur** — Splitting a restaurant bill at the table | 30 | ★★☆☆☆ | ❌ | gave up at the table — needs all 6 pre-registered via passport scan before any split |
| 11 | **Oybek** — Teenager with informal IOUs | 17 | ★★☆☆☆ | ❌ | 10+ min; stalled at the MyID passport + face scan, then hit the wrong-direction debt wall |
| 13 | **Rustam** — Freelancer tracking money clients owe him | 36 | ★★☆☆☆ | ❌ | gave up at "Record a Debt" — couldn't express that a client owes me |
| 14 | **Kamola** — Privacy-conscious, distrusts contact upload | 27 | ★★☆☆☆ | ❌ | reached contacts step in ~3 min (after the MyID wall) |
| 15 | **Anvar** — Informal moneylender charging interest | 50 | ★★☆☆☆ | ❌ | gave up at the Record-a-Debt form (~10 min in) |
| 16 | **Zarina** — Recording wedding gifts received (to'yona) | 23 | ★★☆☆☆ | ❌ | 10+ min, then blocked at first guest |
| 17 | **Doniyor** — The friend who always fronts money | 34 | ★★☆☆☆ | ❌ | 10+ min (MyID passport face-scan gate) |
| 18 | **Mavluda** — Retiree, low literacy | 60 | ★★☆☆☆ | ❌ | gave up at onboarding (MyID passport step) — needed a family member |
| 21 | **Farrukh** — Rural farmer, seasonal loan, 2G | 42 | ★★☆☆☆ | ❌ | gave up at onboarding (MyID face scan on 2G) |
| 24 | **Nodira** — Manages a web of debts, wants netting | 35 | ★★☆☆☆ | ❌ | 10+ min, then realized no netting exists |
| 26 | **Barno** — Falling out with a friend over money | 31 | ★★☆☆☆ | ❌ | balance visible in ~2 min; never reached an exit or proof |
| 29 | **Davron** — Power lender with 50+ active debts | 33 | ★★☆☆☆ | ❌ | under 2 min to see my totals; gave up trying to jump to one specific debtor |
| 30 | **Gavhar** — Wants family lending to feel kind | 29 | ★★☆☆☆ | ❌ | 10+ min, then blocked — my real goal was never reachable |
| 31 | **Bakhtiyor** — Legal/tax-minded, wants evidence-grade records | 52 | ★★☆☆☆ | ❌ | 10+ min (MyID/паспорт), и ради моей цели ценность так и не наступила |
| 33 | **Elyor** — Migrating from a paper daftar / Excel | 39 | ★★☆☆☆ | ❌ | got into the app in ~6 min, but blocked at first real value — could not record a single ledger entry |
| 2 | **Akmal** — Grocery shop owner giving nasiya (store credit) | 45 | ★☆☆☆☆ | ❌ | gave up — recorded 0 customer debts |
| 23 | **Ulugbek** — Refuses to verify identity via MyID | 48 | ★☆☆☆☆ | ❌ | gave up at onboarding (MyID passport step) |

### 4. Bekzod, 28 — iOS developer stress-testing correctness  ·  ★★★★☆ (4/5)
_EN · expert tech · would recommend · first value: ~3 min to create the debt; cannot record any repayment until finalize + lenders accept_

**"Ledger discipline is real (idempotency and minor-units done right) but "Left" means two different numbers and overpay slips through"**

I came to break the money paths, not admire them, and the plumbing held up better than most fintech I review. Minor units end to end (decodeMinorUnits everywhere), no float drift, even-split remainder spread one tiyin at a time and previewed identically to what gets POSTed. The idempotency is the part I expected to be fake and wasn't: ExecuteIdempotencyStore reuses one UUID per identical request fingerprint and regenerates on any change, execute is guarded by execution==nil, and after success the whole pay button is swapped for a Done bar so a double-submit is physically unreachable. Review-token errors invalidate the snapshot and force a fresh preview. That is the correct model.

Where I lost trust: on a quick-pay the details card labels the debt's remaining "Left", then if I overpay the review labels the un-appliable overpayment "Left" too — same word, two totally different numbers, one flow. And nothing caps or warns on overpay: I typed well over remaining, the hero just showed the allocated figure and a tiny "Left 40 000" with no "you overpaid" anywhere. For a custom REPAY_EXACT debt, Mode and Split default hidden inside a collapsed "More Options" — the two most consequential ledger choices. I'd use this to track debts among people I already trust, but I'd fix the "Left" collision before putting a real customer dispute in front of it.

**Friction points:**
- `[HIGH/comprehension]` **Payment flow — Details + Review (quick-pay a debt)** — Paying one REPAY_EXACT debt, the details card shows the debt's remaining under the word 'Left', and when I overpaid, the review card showed the un-appliable overpayment ALSO under 'Left'. Same label, two unrelated quantities, in the same flow. In a ledger app that is exactly the kind of ambiguity that turns into a 'you said I had X left' argument.  
  ↳ _evidence:_ `PayFlowInputCards.swift:95 Text("label_left") = debt remaining; PayFlowComponentSupport.swift:156 label_left = preview.amountLeft (leftover tender). "label_left" = "Left" (en), "Осталось" (ru), "Qoldi" (uz).`
- `[HIGH/logic-mismatch]` **Payment flow — Details/Review (overpayment)** — The amount field is pre-filled with my full remaining, but I can type any larger number and hit Review — there is no client cap and no 'this exceeds what you owe' warning. The review hero then shows the ALLOCATED amount (not what I typed), so a fast payer thinks they paid what they entered while a chunk silently isn't applied.  
  ↳ _evidence:_ `PayFlowSupport.swift:248-256 requestAmount(.target) only requires parsedAmount > 0 (no upper bound); PayFlowReviewCards.swift:106 hero total = preview.totalAllocated, overpayment surfaced only as a tiny reference row.`
- `[MEDIUM/ui-gap]` **Create Debt (group) — sheet** — To build a REPAY_EXACT custom-split debt, the Mode and Split Type pickers are hidden inside a 'More Options' disclosure that defaults closed. The two choices that most change the ledger meaning of the debt are the two you have to go hunting for.  
  ↳ _evidence:_ `CreateDebtSections.swift:10 @State private var showsOptions = false; Mode/Split pickers live inside DisclosureGroup at CreateDebtSections.swift:93-104.`
- `[MEDIUM/missing-feature]` **Create Debt draft alert → Debt Detail** — Nothing can be recorded as a payment for a long time: Create only saves a DRAFT, then a 'Saved as a draft' alert, then Send for approval (finalize), then every lender must accept, and only then does Debt Detail offer 'Record Repayment'. For a REPAY_EXACT debt I wanted to immediately test partial/overpay, the pay path is gated behind counterparties I don't control.  
  ↳ _evidence:_ `CreateDebtView.swift:299-311 draft alert (debt_send_for_approval / debt_keep_as_draft); DebtDetailSupport.swift:186-208 nextStep chain finalize → accept → pay; record_repayment only under .active/.partiallyAccepted with suggestedPayAmount != nil.`
- `[LOW/comprehension]` **Create Debt (group) — sheet** — I typed a total in the (default) Equal split, then switched Split to Custom; the hero total blanked to '0' because in custom mode the total is derived from the per-lender rows, which start empty. My typed figure looks lost (it's actually retained but hidden and unused).  
  ↳ _evidence:_ `CreateDebtSections.swift:57 isEditable: draft.splitType == .equal; CreateDebtSupport.swift:45-56/61-64 custom total = sum of custom inputs, hero shows '0' until rows are filled.`
- `[LOW/ui-gap]` **Payment flow — Review (partial payment)** — On a partial repayment the review shows Allocated and (when non-zero) Left, but never states what will still be owed on the debt after this payment — the per-allocation remainingAfter is fetched and thrown away.  
  ↳ _evidence:_ `PayFlowReviewCards.swift:188-206 allocationRow renders only allocateAmount; PayExecutionModels.swift:11/35 PayAllocation.remainingAfter is decoded but unused in the review UI.`

**Unmet needs:** No overpayment guardrail or explicit warning — a payer who fat-fingers an extra digit gets no 'this exceeds what you owe' cue before recording.; No way to record that the PARTNER/lender owes ME in the same debt sheet — direction is fixed to 'I owe the lenders'.; Custom-split group debt has no 'Allocated X of Y' running total like the expense form; the total is defined by the parts, so I can't state a target total and verify the shares reconcile to it.; Partial-payment review never shows what will still be owed on the debt after this payment (remainingAfter is decoded but never rendered).

### 25. Sherzod, 22 — Colorblind (deuteranopia)  ·  ★★★★☆ (4/5)
_EN · high tech · would recommend · first value: under 2 min_

**"A money ledger I can finally read without guessing red from green"**

As a deuteranope I brace for finance apps: they always paint "you owe" red and "owed to you" green, and I'm left counting on context to survive. So I opened the balance list expecting the usual fight. Instead — relief. This thing is basically monochrome. I dug into the code and the palette literally says color is "reserved for genuine validation errors and destructive confirmation" (DesignSystem.swift:270), and moneyPositive/moneyNegative/success/warning all resolve to the same near-black ink. Direction is spelled out everywhere in words: the screen splits into "You are owed" vs "You owe", every row tags itself "Incoming" or "Outgoing" (Localizable.strings:964), and VoiceOver even leads with "You are owed, 50 000 UZS". Nothing about owe-vs-owed depends on a hue I can't see. That's rare and I respect it.

Two things keep it off 5 stars. First, the amount tint is still wired to source-type roles (expense/debt/bundle) in code (BalanceListRowSupport.swift:193) — invisible today because everything collapses to one color, but if a designer ever restores real hues, my amounts get tinted by category, not direction, with no non-color backup. Second, Home's recent-activity rows only show the "you owe / owes you" line when a balance item is attached; otherwise a row's direction is visible to VoiceOver only. I'd trust it with family debts. Fix the Home rows and I'm all in.

**Friction points:**
- `[MEDIUM/accessibility]` **Home — Recent Activity** — I scanned the Home recent-activity list to see which rows I owe vs am owed. Some rows show a 'You owe X' / 'X owes you' caption, others show only a title, a 'Debt · Open' subtitle, and a plain amount — no visible direction at all. The amount is rendered in plain primary ink with no sign and no color, so for those rows I literally cannot tell direction on screen; it exists only in the VoiceOver label.  
  ↳ _evidence:_ `HomeViewSections.swift:672-681 (amount in `.primary`, direction only via `balanceAccessibilityTitle` accessibilityLabel); ActivityViewSupport.swift:188-200 `detailText` returns nil when the MeBalanceItem/counterparty is absent, so the on-screen direction line is conditional`
- `[LOW/trust]` **Balance List (You owe / You are owed)** — As a developer I checked how the row amount gets its color. It's driven by an `accentRole` keyed to source type and status (expense→warning, debt→primary, bundle→success, settled→success, closed→muted). Today those roles all resolve to one ink so nothing shows — fine. But the machinery means color intent is category/status-based, not direction-based. If anyone ever restores real hues to success/warning, my amounts would suddenly be tinted by expense-vs-debt (colors that don't map to owe/owed) with no non-color fallback on the number itself — reintroducing exactly the red/green problem I came in fearing.  
  ↳ _evidence:_ `BalanceListRowSupport.swift:193-211 (sourceTypeAccentRole); DesignSystem.swift:314 (success=primary, warning=primary), :340-346 — a latent, currently-dormant color coupling`
- `[LOW/comprehension]` **Balance List row** — The direction glyph tile on each row always uses the same brand-primary background regardless of direction — only the arrow's rotation (down-left vs up-right) changes. Two rows scanned fast look near-identical at the icon level; I lean entirely on the 'Incoming'/'Outgoing' word beside it, which thankfully is always there.  
  ↳ _evidence:_ `BalanceListRowSections.swift:113-121 (glyph always `.background(AppColors.primary)`, white icon); BalanceListRowSupport.swift:99 (only arrow.down.left vs arrow.up.right differs)`
- `[LOW/accessibility]` **Balance List row** — Lifecycle state (draft/open/settled/closed) barely changes the amount color: open, settled and draft amounts all land on the same primary ink; only 'closed' shifts to muted. So state is effectively text-pill-only. That's genuinely good for me (no color reliance), but it means everyone parses state from a small caption pill, and a low-contrast muted 'closed' amount is the one case where a state reads purely as a slightly dimmer number.  
  ↳ _evidence:_ `BalanceListRowSections.swift:324-333 (amountColor: closed→muted, otherwise accentColor); BalanceListRowSupport.swift:176-191 with success/warning=primary`

**Unmet needs:** No explicit +/- sign on amounts. Direction is in words and arrows, which works, but a leading sign would let me scan owe-vs-owed even faster without reading the caption.; Source-type on a row (debt vs expense vs bundle) is only distinguishable by a small text badge; its intended color role currently renders invisible, so there is no shape/icon redundancy if I want to tell a debt from an expense at a glance.

### 7. Nigora, 38 — Accountant who distrusts rounding  ·  ★★★☆☆ (3/5)
_RU · high tech · would NOT recommend · first value: ~5 min to the split screen; trust broke at the equal-split preview_

**"The one control I care about works — but it invents a tiyin that som doesn't have"**

As an accountant I judge a splitter by one thing: do the parts sum to the whole, exactly? The custom-share card ("Свои доли") passed. I entered 33 334 + 33 333 + 33 333, watched "Распределено 100 000 из 100 000 сум" update on every keystroke, and the red "Сумма долей должна совпадать с плановой суммой" only cleared when it truly reconciled (ExpenseDomainSupport.swift:81-84 enforces == to the minor unit). That is exactly the discipline I want, and it forced me to enter my own "Вы" share too. Good.

Then I lost trust. This app secretly stores UZS with two decimals (centsPerUnit = 100) and only hides the fraction on screen. So an Equal split of 100 000 by three produces obligations of 33 333.34 / 33 333.33 / 33 333.33 — which all render as three identical "33 333 сум" that add up to 99 999 on screen while the ledger claims 100 000. Three equal numbers that don't sum to the total is the first thing an auditor circles in red. Worse, the amount field accepts "33333.33" for som, so I can enter tiyin nobody can ever pay, and they vanish in the display. Som has no cent. Model it that way, or I can't trust it with a client's money.

**Friction points:**
- `[HIGH/trust]` **Group Chat → New Expense (Equal Split)** — I switched to Поровну for 100 000 UZS / 3. The preview and the resulting three obligations all display as identical '33 333 сум', which sum to 99 999 on screen — not 100 000. To an accountant, three equal shares that don't add up to the stated total looks like a broken ledger, even though the missing 1 som is hidden sub-unit rounding.  
  ↳ _evidence:_ `Core/Extensions.swift:189-190 forces UZS to 0 fraction digits while distributeAmount spreads the remainder in minor units; CreateDebtSupport.swift:82 comment: 'A sub-display remainder (UZS hides tiyin)'`
- `[HIGH/bug]` **New Expense — amount & custom-share fields** — The som amount and each custom-share field accept two decimal places (e.g. '33333.33'). I can enter tiyin that no one can pay in cash; the display then shows whole som, so shares that don't visibly sum to the total can still be accepted as 'matching'. The sum check passes on hidden minor units the reader can't see.  
  ↳ _evidence:_ `Core/Extensions.swift:250 regex '^-?\\d+(?:\\.\\d{1,2})?$' allows 2 decimals for every currency; CreateExpenseSections.swift:192-194 renders the running total via currencyString (0 decimals for UZS)`
- `[MEDIUM/trust]` **Payment flow — Review (Allocated / Left)** — Because obligations can carry sub-som residue (e.g. 33 333.34), the 'Осталось'/Left row can read '0 сум' on screen while the app still treats the balance as non-zero, so an item I believe is settled may refuse to close. A balance that shows zero but isn't is the worst possible thing to hand an accountant.  
  ↳ _evidence:_ `PayFlowComponentSupport.swift:157 renders amountLeft via currencyString (0 decimals for UZS); PayFlowComponentSupport.swift:342 gates behavior on 'preview.amountLeft != 0'`
- `[MEDIUM/missing-feature]` **Group creation / Add Members (prerequisite for a 3-way split)** — To split anything three ways I first had to create a Group and add two members — and members only appear if they are already MyID-verified Qarz-Qurs users. There is no way to record a three-person split against people who aren't onboarded, which is most of my real counterparties.  
  ↳ _evidence:_ `AddMembersView selection feeds the split; ExpenseDomainSupport.swift:55-58 requires non-empty group participants; CreateExpenseView.swift:308-309 blocks until a member is selected`
- `[LOW/localization]` **New Expense — Custom Split validation messages** — The same sum-mismatch error is worded two different ways: the inline red text under the shares says the shares must match the 'плановой суммой' (planned amount), but the disabled-button reason at the bottom says they must match the 'общей суммой' (total amount). For someone reconciling to the unit, seeing the same figure named two ways in one form is a small but real credibility ding.  
  ↳ _evidence:_ `ru.lproj/Localizable.strings: error_custom_shares_total = 'Сумма долей должна совпадать с плановой суммой.' vs custom_shares_total_mismatch = 'Сумма долей должна совпадать с общей суммой.' (used together in CreateExpenseView.swift:312-314)`

**Unmet needs:** A way to record a 3-way split without both other people being fully MyID-onboarded Qarz-Qurs users first; An itemized, exportable breakdown showing each person's obligation to the exact unit so I can reconcile against my own books; Whole-som (zero-decimal) enforcement for UZS end-to-end, not just in display; Disclosure of WHO absorbs the leftover unit in an equal split

### 12. Shahnoza, 41 — Low-vision user on VoiceOver  ·  ★★★☆☆ (3/5)
_RU · med tech · would NOT recommend · first value: заблокирована на вводе даты рождения в MyID_

**"Хорошо продумали VoiceOver — но паспорт с закрытыми глазами я не введу"**

Я почти всё делаю на слух, поэтому первым делом слушаю, как приложение говорит. И тут приятно удивилась: заставку можно пропустить одной кнопкой «Пропустить заставку», всё по-русски, ничего не осталось на английском. Прогресс говорит «Шаг 1 из 6», кнопка с плюсом наверху честно называется «Новый долг», а не «кнопка». Когда я ошиблась с кодом из SMS, телефон сам вслух прочитал ошибку — это редко кто делает, спасибо. Но дальше начались проблемы. На экране MyID меня попросили ввести дату рождения, а VoiceOver сказал только «Дата рождения, текстовое поле» — в каком порядке, день или месяц сначала? Не сказал. У поля паспорта подсказка есть, а у даты — нет. Я ввела не так, кнопка «Продолжить» осталась серой, а почему — молчок, подсказка появляется только на экране. Я застряла. И даже если пройду — там требуют сканировать лицо через камеру MyID, а я не вижу, попаду ли я в кадр, и обойти это нельзя. Сам баланс, ради которого я и пришла, приложение читает как одну строку, но большие суммы с пробелами VoiceOver иногда рвёт на «1, 500, 000». Старались — но именно там, где мне тяжелее всего, меня оставили одну.

**Friction points:**
- `[HIGH/accessibility]` **Step 3 — MyID Details (date of birth field)** — VoiceOver прочитал поле только как «Дата рождения, текстовое поле». В каком порядке вводить — DD.MM.YYYY? — я на слух не узнала. Плейсхолдер DD.MM.YYYY виден только глазами. У соседнего поля паспорта подсказка есть, у даты — нет, и это несправедливо именно к незрячему.  
  ↳ _evidence:_ `AuthMyIDDetailsView.swift:405 birthDate .accessibilityLabel(title) без .accessibilityHint; сравнить с passport .accessibilityHint("auth_passport_input_hint") на line 425`
- `[HIGH/accessibility]` **Step 3 — MyID Details (inline validation)** — Я ввела дату неправильно, кнопка «Продолжить» осталась серой. Причина («Enter a real date in DD.MM.YYYY format.») появляется на экране, но VoiceOver её НЕ проговаривает. Ошибки авторизации приложение озвучивает, а вот эту — нет. Я просто застряла, не понимая, что не так.  
  ↳ _evidence:_ `AuthMyIDDetailsView.swift:121-127 — inlineValidationMessage это обычный Text без UIAccessibility.post(.announcement); в отличие от AuthErrorText.swift:45, который озвучивает каждую ошибку`
- `[HIGH/trust]` **Step 3/4 — MyID identity (face scan requirement)** — Единственный путь завести аккаунт — сканирование лица камерой MyID с инструкцией «Держите лицо в кадре». Я не вижу, попадаю ли я в кадр, VoiceOver этот сторонний экран не контролирует, и обойти шаг нельзя. Для незрячего это может оказаться непроходимой стеной ещё до того, как я увижу свой баланс.  
  ↳ _evidence:_ `AuthVerifyOTPView.swift subtitle "auth_verify_identity_subtitle" + "auth_myid_camera_instructions" (line 51); onboarding не имеет альтернативы MyID (RootView routing, единственный путь)`
- `[MEDIUM/accessibility]` **Home — hero balance card** — Ради баланса я и ставила приложение. Сумму оно даёт одной фразой вместе с «Вам должны», это хорошо. Но крупные числа форматируются с обычным пробелом-разделителем, а не разделителем русской локали, и VoiceOver такие числа порой читает как отдельные группы «1, 500, 000», а не «один миллион пятьсот тысяч». Для того, кто слушает баланс, это подрывает главное.  
  ↳ _evidence:_ `Core/Extensions.swift:187 formatter.groupingSeparator = " " (принудительный ASCII-пробел поверх locale); сумма подаётся в accessibilityLabel как сырой totalBalanceText в HomeViewSections.swift:68-70`
- `[MEDIUM/accessibility]` **Step 4 — MyID verification status card** — Статус меняется «Подготовка… → Открываем MyID → Завершаем проверку… → Готово», но эти смены VoiceOver сам не объявляет — только ошибки. Я не понимаю, закончилось ли сканирование, пока вручную не найду свайпом карточку статуса или не замечу, что кнопка стала «Продолжить».  
  ↳ _evidence:_ `AuthVerifyOTPView.swift:135-141 statusTitle/statusSubtitle — обычные Text без live region/announcement; анонс есть только у AuthErrorText (line 148)`
- `[LOW/accessibility]` **Step 2 — SMS code (notices & countdown)** — Уведомления «Новый код отправлен», «Код действует ещё M:SS» и «Код истёк» мелькают только визуально и не проговариваются. Обратный отсчёт для меня беззвучен — я не слышу, сколько осталось до истечения кода и когда можно нажать «Отправить снова».  
  ↳ _evidence:_ `AuthStep1PhoneView.swift:355-401 — codeNotice/resend внутри TimelineView без UIAccessibility.post(.announcement); иконки .accessibilityHidden, но текст не анонсируется`
- `[LOW/accessibility]` **Step 3 — MyID Details (field completion check)** — Когда поле заполнено верно, появляется галочка, а фокус сам прыгает на следующее поле. Но галочка скрыта от VoiceOver, и подтверждения «поле принято» я не слышу — только неожиданно оказываюсь в другом поле.  
  ↳ _evidence:_ `AuthMyIDDetailsView.swift:374-376 completionCheck .accessibilityHidden(true); авто-переход фокуса lines 207-211`
- `[LOW/accessibility]` **Home — hero balance (error state)** — Вся карточка баланса объединена в один элемент. Когда баланс не загрузился и появляется кнопка «Попробовать снова», она сливается в общий элемент, и до неё как до отдельной кнопки добраться труднее.  
  ↳ _evidence:_ `HomeViewSections.swift:133 .accessibilityElement(children: .combine) охватывает и retry-кнопку lines 98-107`

**Unmet needs:** Голосовая подсказка формата даты рождения (день/месяц/год) при пустом поле; Озвучивание причины, почему кнопка «Продолжить» неактивна (инлайн-валидация не проговаривается); Доступный или альтернативный путь идентификации для незрячих — сканирование лица камерой невозможно проверить вслепую и обойти нельзя; Гарантия, что крупные суммы читаются VoiceOver как одно число, а не как отдельные группы цифр

### 19. Otabek, 29 — Trip organizer: deposits then reconcile  ·  ★★★☆☆ (3/5)
_EN/RU · high tech · would NOT recommend · first value: 10+ min - I got it working only after reading the mode descriptions and the net view_

**"The ledger actually nets correctly - but it's the wrong shape for a deposit pool"**

I organize trips: collect a fixed deposit from 8 people, spend it, refund the difference. I need a pot. This app has no pot. The closest primitive is a group "New Debt" where I set myself as borrower and the 8 as lenders in "Collect Only" mode - which, read technically, is right: they gave money, I hold it, no exact repayment. But the form tells me "Вы будете должны: [8 people]" / "You will owe %@". I'm COLLECTING a deposit and the screen says I owe everyone. As the organizer that reads backwards and I had to think hard before I trusted it. My travelers never would.

Credit where due: once I recorded the deposit as a debt and logged expenses as me paying, the group net position genuinely nets both together per person. The math is real, not fake. That's more rigorous than most splitters.

But there's no "collected X, spent Y, refund each Z" screen - I eyeball 8 net rows. Group consolidation ("Combine What You Owe") is pair-only, so I can't settle the pool in one move. Every expense forces me into the split ("You - Always included"), no "paid by someone else". And each deposit needs 8 approvals plus cash confirmations.

I can reverse-engineer it. I won't hand it to my group. Fix the deposit framing and add a pool summary and I'd reconsider.

**Friction points:**
- `[HIGH/logic-mismatch]` **Create Debt (group) - New Debt sheet** — The only group primitive that fits collecting a deposit is a debt with me as borrower and the 8 travelers as lenders. But the form's direction footnote reads 'You will owe %@' / 'Вы будете должны: [8 people]'. I'm collecting money FROM them and the screen tells me I owe all of them. It's technically the pool-holder framing, but for a deposit collector it reads exactly backwards and undermines trust.  
  ↳ _evidence:_ `CreateDebtSections.swift:32-35 directionText -> 'debt_direction_borrow' = 'You will owe %@'; CreateDebtView.swift:346 borrowerId = appState.currentUser?.id (creator is always the borrower)`
- `[HIGH/missing-feature]` **Group Info / Profile - Net Position** — After I record the deposit and log expenses, the only place the true-up shows up is the per-member net in Group Info. There is no pool summary anywhere - no 'collected X, spent Y, refund each Z'. For 8 travelers I'm doing mental math down a column instead of reading one reconciliation card.  
  ↳ _evidence:_ `grep for deposit/pool/fund/reconcile/true-up/prepaid across Resources/en.lproj/Localizable.strings and Features/ returns zero matches; GroupDetailSupport.swift:38-58 exposes only a single netText/netDirectionText per member`
- `[MEDIUM/missing-feature]` **Combine What You Owe (Consolidation)** — At trip end I wanted to collapse the 8-way deposit-versus-expenses tangle into one clean number per person and settle. Consolidation exists only in 1:1 pair chats, not in groups, so there's no single-move settle for the group pool.  
  ↳ _evidence:_ `grep 'consolidat' across Features/ hits only Features/Pairs/*, Features/Home/*, Features/Payments/* - nothing in Features/Groups/*`
- `[MEDIUM/logic-mismatch]` **Create Expense (group) - sheet** — For the true-up I log trip expenses as me paying, but I'm always locked into the split ('You - Always included') and there's no 'paid by' picker even though the data model has one. So when a co-traveler fronts a cost I can't record it as them paying, and for a pure collection I can't exclude myself from the split.  
  ↳ _evidence:_ `CreateExpenseSections.swift:95-98 locked row name='you', subtitle='always_included', isLocked:true; CreateExpenseView submit calls createExpense with no paidBy (ExpensesViewModel.swift:177 paidByUserId defaults nil, no UI control); custom shares reject 0 for any participant (ExpenseDomainSupport.swift:73-79 -> 'custom_share_invalid')`
- `[MEDIUM/trust]` **Create Debt - 'Saved as a draft' approval alert** — The deposit I already collected in cash has to be entered as a draft, then 'Send for approval', then each of the 8 lenders must accept before it's active, and later confirm cash handovers. That's a lot of ceremony and approvals from non-technical travelers for money that already changed hands.  
  ↳ _evidence:_ `CreateDebtView.swift:304-315 alert 'debt_created_draft_title' with 'debt_send_for_approval'/'debt_keep_as_draft'; acceptance footnote 'debt_must_accept_named' = '%@ must accept before this debt becomes active.'`
- `[LOW/comprehension]` **Group Chat (money timeline)** — In one group thread the deposit shows as a Debt ('you owe') and every trip expense as an Expense ('they owe you'). The direction flips card to card and only reconciles in the hidden net, so a traveler scanning the thread can easily read it as me being in debt to them.  
  ↳ _evidence:_ `Obligation.swift:322-344 debt vs expense render as different types/icons; GroupDetailSupport netByCurrency is the only place the two directions net out`

**Unmet needs:** A 'pool/fund' object: collected total, spent total, remaining, and a per-person refund/true-up figure; A native way to record 'others owe me a fixed amount' up front without framing it as me owing them; One-move group settlement/consolidation to close the pool per person at trip end; Ability to log an expense someone else paid, or exclude myself from a collection

### 20. Sabina, 26 — Was scammed once, wants proof  ·  ★★★☆☆ (3/5)
_RU · med tech · would NOT recommend · first value: recording is quick, but my actual goal — a sendable receipt both sides see — never reached_

**"Наконец обе стороны подтверждают — но прислать нормальную расписку нельзя"**

Меня один раз уже кинули, поэтому я всё скринлю и хочу, чтобы у меня на руках было доказательство, которое видит и должник. Хорошее: приложение честное. Когда я записываю оплату, оно прямо пишет «Записать оплату наличными» и «Получатель должен подтвердить передачу наличных до погашения баланса». Должник сам жмёт подтверждение — «Ожидается подтверждение от [имя]». Это уже не моё слово против его слова, это мне нравится. Долг тоже становится активным только после «Отправить на подтверждение», есть «Условия обязательства». Всё по-русски, читается нормально.

Но главного нет. Кнопка «Поделиться» отправляет просто текст «Ужин · 50 000» — ни имени, ни даты, ни статуса «подтверждено». Я такое сама в заметках напишу, кому это докажет? Настоящей расписки/чека, которую можно скинуть человеку и которую видят оба, здесь нет. И «Записать долг» в личном чате умеет только «Вы будете должны эту сумму собеседнику» — то есть я не могу записать, что должны МНЕ. Это же наоборот от того, что мне нужно. Плюс всё держится на том, что второй человек тоже прошёл MyID со сканом лица и паспортом — не каждый на это пойдёт. Пользоваться буду для близких, но как доказательство против того, кто кинет — пока не доверяю.

**Friction points:**
- `[BLOCKER/trust]` **Money conversation bubble / Debt Detail — Share action** — I long-pressed a debt and tapped «Поделиться» expecting a receipt to send. It only shares a bare string like «Ужин · 50 000». No counterparty name, no date, no «подтверждено» status, no link the other side can open. As someone who was scammed, this proves nothing — I could type the same thing in Notes myself.  
  ↳ _evidence:_ `Features/Chats/MoneyConversationBubble.swift:43 shareText: "\(presentation.title) · \(presentation.amount)"; DebtDetailSections.swift:238 shareText: "\(snapshot.title) — \($0)"`
- `[HIGH/logic-mismatch]` **Create Pair Debt sheet** — I wanted to record that a person owes ME. But «Записать долг» in a 1:1 chat is fixed to «Вы будете должны эту сумму собеседнику» — I can only record debts where I am the borrower. My whole reason for using this (proof people owe me) can't be entered directly; I'd have to wait for the other person to record it or disguise it as an expense.  
  ↳ _evidence:_ `Resources/ru.lproj/Localizable.strings pair_debt_direction = «Вы будете должны эту сумму собеседнику.»; CreatePairDebtView.swift:77 Label("pair_debt_direction".localized)`
- `[HIGH/cultural-fit]` **Onboarding (MyID) as it affects proof** — The confirmation is only worth something if the OTHER person is a fully onboarded user. Onboarding forces a MyID face scan matched to an Uzbek passport. A customer or the exact kind of person who might cheat me will not hand their passport and face to an app — so there's no confirmation, and I'm back to my word against theirs.  
  ↳ _evidence:_ `Screen spec / RootView: the only account path is phone SMS + mandatory MyID face scan against a 2-letter+7-digit Uzbek passport; auth_verify_with_myid flow (AuthMyIDDetailsView.swift, AuthVerifyOTPView.swift)`
- `[MEDIUM/comprehension]` **Create Pair Debt — Saved as a draft alert** — I tapped Create thinking the debt was now on record. It only saved a DRAFT and popped an alert asking «Отправить на подтверждение» vs keep draft. If I'd tapped away I'd think I had proof when nobody was actually notified. The Expense sheet, which looks identical, commits immediately — inconsistent.  
  ↳ _evidence:_ `Resources/ru.lproj/Localizable.strings debt_send_for_approval = «Отправить на подтверждение»; CreatePairDebtView.swift:23 showApprovalPrompt / createdDebtId draft flow`
- `[MEDIUM/ui-gap]` **Payment flow — settled confirmation** — When a cash payment settles, the proof is a toast that disappears after a few seconds, and CSV «Экспорт» is my own spreadsheet, not something the other side sees. There is no per-payment receipt I can re-open later and show as evidence.  
  ↳ _evidence:_ `Activity settled-cash card auto-dismisses ~3.5s (ActivityView cash toast); export is self-generated CSV — ActivityViewModel.swift:432 fileName = "activity-export-...csv"`
- `[LOW/comprehension]` **Quick Pay entry vs Pay sheet** — I tapped «Оплатить сейчас» and landed on «Записать оплату наличными». For a second it felt like a switch — pay became just record. I get it after reading (the app never moves money), but the label change at the moment of paying made me pause and re-check.  
  ↳ _evidence:_ `button_pay_now = «Оплатить сейчас» vs pay_action_record_cash_payment = «Записать оплату наличными» (Resources/ru.lproj/Localizable.strings; PayFlowComponentSupport.swift:296)`

**Unmet needs:** A shareable, credible receipt of a single debt/payment (with both names, date, amount, and confirmation status) that I can send to the other person and that they see the same way; A way to record that someone owes ME in a 1:1 chat; A persistent proof I can re-open and show later, instead of a toast that vanishes in a few seconds; Proof that works even when the other person is not a MyID-verified app user

### 22. Laylo, 20 — Splits everything with boyfriend (a Pair)  ·  ★★★☆☆ (3/5)
_UZ/RU · high tech · would recommend · first value: 10+ min (blocked behind MyID passport + face scan before logging a single item)_

**"The one net number is finally here — but logging every 3k coffee is a whole form"**

Ok so the thing I actually wanted — one running "he owes me 15k" number instead of ten separate settle-ups — this app DOES have it. The pair chat header says "Sizga qarzdor / Вам должны" with a single net amount and "N ta ochiq element" underneath, and it keeps rolling as we add stuff. That's the whole reason I'd use this over just texting each other. And honestly the Russian and Uzbek are proper, not Google-translated — plurals agree, nothing half-English. Rare. Respect.

But my life is dozens of tiny back-and-forths: he grabs my coffee, I cover the taxi, I buy lunch. To log one 3k thing I have to open a whole modal, and it won't let me continue until I type a title — "Davom etish uchun nom kiriting." I have to NAME a 3000 so'm coffee? There's no quick "+3k, taxi" one-tap. After the fifth one I'm just doing math in my head again, which is exactly what I downloaded this to stop.

And the timeline underneath is every single item as its own card. The net is nice up top, but the body is the cluttered ledger I was afraid of. Plus getting in at all needed a full MyID passport face scan just to split coffee with my boyfriend. It works, I'll probably keep it, but they overbuilt the ceremony and underbuilt the 10-second entry.

**Friction points:**
- `[HIGH/missing-feature]` **Create Pair Expense sheet** — Every tiny split opens a full modal and refuses to proceed until I type a title. For a 3000 so'm coffee I have to invent a name; there's no quick-add, recent-amount, or template anywhere.  
  ↳ _evidence:_ `CreatePairExpenseView.swift:315-316 returns 'form_reason_enter_title' = 'Enter a title to continue'; grep for quick/recent/template/preset in the pair create views returns nothing`
- `[HIGH/trust]` **Auth Flow (MyID onboarding)** — To log a single shared coffee with my boyfriend I first had to pass phone OTP plus a mandatory MyID state-identity flow matching a real Uzbek passport (2 letters + 7 digits) and a face scan. That's a lot of ceremony before any value.  
  ↳ _evidence:_ `Auth cluster NOTES: 'The ONLY path to an account is phone SMS + mandatory MyID... A user without an Uzbek passport/MyID cannot complete onboarding'; AuthMyIDDetailsView passport prompt 'AD1234567'`
- `[MEDIUM/logic-mismatch]` **Create Pair Debt sheet** — The debt sheet can only record that I owe him — the direction is fixed. In a real back-and-forth sometimes he owes me, and I can't express that here; I'd have to route it through an Expense split or make him create it.  
  ↳ _evidence:_ `pair_debt_direction (CreatePairDebtView.swift:77) = 'You will owe your partner this amount.' — hardcoded, no direction toggle`
- `[MEDIUM/logic-mismatch]` **Create Pair Debt — 'Saved as a draft' alert** — After I fill the debt form, tapping Create doesn't record it — it saves a draft and asks to 'Send for approval', then my boyfriend has to formally accept before it counts. That's heavy handshake for a tiny IOU between two people.  
  ↳ _evidence:_ `CreatePairDebtView.swift:229-239 shows 'debt_created_draft_title' then buttons 'debt_send_for_approval' = 'Send for approval' / 'debt_keep_as_draft' = 'Keep as draft'`
- `[MEDIUM/ui-gap]` **Pair Chat (timeline)** — The net up top is what I wanted, but everything below is a separate card per item, oldest-to-newest. With dozens of tiny entries it becomes exactly the cluttered ledger I was trying to escape; there's no summary-only or grouped view.  
  ↳ _evidence:_ `PairChatSections.swift:176+ renders a LazyVStack of individual historyItems with no aggregation/collapse mode`
- `[LOW/comprehension]` **Pair Chat action bar** — The bottom bar offers 'New Expense', 'Record a Debt' AND 'Ask to Borrow Cash' — for me these three blur together. I just want to log 'he owes me', and I'm not sure which button that is.  
  ↳ _evidence:_ `PairChatSections.swift:89-99 — the code's own comments admit 'Borrow request is indistinguishable from New Debt for a normal user'`

**Unmet needs:** A quick-add: one-tap or one-line amount entry for tiny recurring splits without opening a full modal and naming each item; A direction-flexible way to say 'HE owes ME' as fast as 'I owe him' — right now the debt sheet only records me owing; A collapsed/summary-only view of the relationship so I'm not scrolling a card per 3k transaction; A lighter entry gate — mandatory state-ID passport + face scan is overkill for casual couple expense-splitting

### 27. Islom, 25 — Gig driver splitting daily fuel, one-handed  ·  ★★★☆☆ (3/5)
_UZ · med tech · would recommend · first value: 10+ min (MyID passport + face scan gate before first entry)_

**"Oʻzbekcha ekani zoʻr, lekin har kuni benzin yozish uchun juda sekin"**

Men mashinani sherigim bilan boʻlishaman, har kuni benzin pulini yarmiga boʻlaman — koʻpincha rulda, bir qoʻlda. Birinchi navbatda: butun ilova toza oʻzbekchada, lotin yozuvida. "Teng boʻlinadi — 2 kishidan har biri ≈ X toʻladi" degan yozuvni koʻrib xursand boʻldim, bizda koʻp pul ilovalari faqat rus tilida. Pastdagi "Qoʻshish" va "Pay" tugmalari, "Xarajat yaratish" tugmasi ekranning pastida — bosh barmoq yetadi, buni yaxshi qilishibdi.

Lekin har kuni bir xil ishni qilaman, ilova esa har safar meni toʻliq forma toʻldirishga majbur qiladi. Eng achchigʻi — "nom" majburiy: summani yozsam ham "Davom etish uchun nom kiriting" deb tugmani oʻchiradi. Har kuni "benzin" deb yozib oʻtiraman. "Kechagi kabi takrorlash" yoki shablon yoʻq. Xarajat ham "Qoʻshish" menyusining ichida yashiringan — bitta ortiqcha bosish.

Eng katta muammo: kim toʻlaganini tanlab boʻlmaydi. Baʼzi kunlar men quyaman, baʼzi kunlar u. Formada "kim toʻladi" degan joy yoʻq, shuning uchun u toʻlagan kuni notoʻgʻri yozilib qoladi. Rulda ishonch qiyin.

Boshida telefon + pasport + yuz skaneri (MyID) soʻradi — benzin boʻlish uchun ogʻirroq, lekin bir marta. Umuman ishlaydi, ishonaman, tilim uchun saqlab qolaman — ammo tezlik yoʻq.

**Friction points:**
- `[HIGH/missing-feature]` **Create Pair Expense (New Expense)** — Har kuni bir xil benzin boʻlishini yozaman, lekin har safar toʻliq forma: nom + summa + yaratish. 'Kechagi kabi' yoki shablon degan narsa yoʻq. Rulda, bir qoʻlda bu juda sekin.  
  ↳ _evidence:_ `grep repeat|duplicate|template|recurring|quick-add over Features/ returns no create-shortcut; every entry rebuilds CreatePairExpenseDraft() (CreatePairExpenseView.swift:17)`
- `[HIGH/trust]` **Onboarding — MyID (Step 3/4)** — Bitta benzin yozuvidan oldin telefon kodi, pasport maʼlumoti va yuz skaneri soʻraldi. Benzin boʻlish uchun ogʻir — nega yuzim va pasportim kerak deb oʻyladim. Pasportim bor, oʻtdim, lekin birinchi taassurot ogʻir.  
  ↳ _evidence:_ `uz auth_myid_details_rationale: '...soʻng qisqa yuz skanerini soʻraydi — maʼlumotlaringiz faqat MyIDga yuboriladi.'; Step 4 (AuthVerifyOTPView) MyID majburiy, oʻtkazib boʻlmaydi`
- `[MEDIUM/logic-mismatch]` **Create Pair Expense (New Expense)** — Baʼzi kunlar benzinni men quyaman, baʼzi kunlar sherigim. Formada 'kim toʻladi' degan joy yoʻq, shuning uchun u toʻlagan kunni toʻgʻri yoza olmayman — ilova doim meni toʻlovchi deb oladi.  
  ↳ _evidence:_ `CreatePairExpenseView.swift:277-286 createExpense chaqiruvi paidByUserId ni bermaydi; ExpenseDomainSupport.swift buildPairRequest 'paidByUserId: input.paidByUserId' yuboradi, u esa hamisha nil; view'da payer boshqaruvi yoʻq (grep paidBy = 0 hits)`
- `[MEDIUM/ui-gap]` **Create Pair Expense (New Expense)** — Faqat summani yozsam ham tugma oʻchiq turadi va 'Davom etish uchun nom kiriting' deydi. Benzin har kuni bir xil, nomni majburlash ortiqcha.  
  ↳ _evidence:_ `CreatePairExpenseView.swift:315-317 disabledReason returns 'form_reason_enter_title' when normalizedTitle.isEmpty (uz: 'Davom etish uchun nom kiriting')`
- `[MEDIUM/ui-gap]` **Pair Chat action bar** — Xarajat qoʻshish uchun avval 'Qoʻshish' pillini bosaman, keyin ochilgan menyudan 'Yangi xarajat'ni tanlayman — har kuni ortiqcha bir bosish.  
  ↳ _evidence:_ `MoneyConversationComposer.swift:98-113 — barcha add-actionlar 'chat_add' ('Qoʻshish') Menu ichiga yigʻilgan; faqat Pay alohida tugma (115-124)`
- `[MEDIUM/accessibility]` **Create Pair Expense (New Expense)** — Forma ochilishi bilan kursor eng tepadagi 'Nom' maydoniga tushadi, klaviatura chiqadi. Bir qoʻlda ekranning tepasiga cho'zilishga toʻgʻri keladi, muhim summa maydoni va tugma esa pastda.  
  ↳ _evidence:_ `CreatePairExpenseView.swift:204 .autoFocus($focusedField, to:.title); title ScrollView'ning birinchi maydoni (54-59)`
- `[LOW/ui-gap]` **Home** — Home'dagi '+' tugmasi oʻng-tepada — bir qoʻlda eng yetib boʻlmaydigan joy, ustiga u xarajat emas, 'Yangi qarz' ochadi. Menga kerak emas.  
  ↳ _evidence:_ `HomeView.swift toolbar ToolbarItem(placement:.navigationBarTrailing) '+' opens New Debt picker; comment 'Recording a debt is the app's core job'`

**Unmet needs:** 'Kechagi benzin boʻlishini takrorlash' — bir tugmali qayta kiritish yoki saqlangan shablon (kod boʻyicha hech qanday repeat/template/recurring yoʻq); Faqat summa kiritib tez boʻlish (majburiy nomni oʻtkazib yuborish); Bugun kim toʻlaganini tanlash (men yoki sherigim); Nasos oldida tez yozish uchun widget / qulf ekrani yorligʻi — tab, chat, menyu kezmasdan

### 28. Charos, 40 — Sets up the app remotely for her mother  ·  ★★★☆☆ (3/5)
_RU/UZ · high tech · would NOT recommend · first value: hit the wall at the MyID step, ~4 min in_

**"Polished setup, but I can't actually set it up FOR my mother"**

I do the tech in our family, so my plan was simple: install it, get it working, hand Mama a finished app. This app makes that almost impossible, and not for a good reason I can explain to her.

To create an account you need a phone that gets the SMS, plus MyID — the state face scan matched to her passport and birth date. So I can't sit at my desk and set her up. She has to be there, holding her phone, with her own face and her own passport. Fine, security, I understand. But then killing the app before the face scan wipes everything back to the phone screen ("For your security, verification starts over"). During a call from her neighbour, we lost 10 minutes twice.

The bigger worry is after handoff. The account is welded to whatever number and face did MyID — no "change number", no device move. When she gets a new phone in a year, she redoes the whole face scan alone. And the app she'll actually touch is not simple: recording a debt saves a "draft" and asks to "Send for approval", and the Pay button opens a screen that says it only RECORDS cash, doesn't send it. Mama will not understand why "Pay" doesn't pay.

Credit where due: full Russian, language menu before login, the phone field lets me fix a middle digit. Competent. Just not built for someone setting it up on behalf of an elder.

**Friction points:**
- `[BLOCKER/missing-feature]` **Step 3 — MyID Details & Step 4 — MyID camera** — My whole goal was to set the app up for my mother remotely and hand her a working account. But onboarding requires a live MyID face scan matched to HER passport and birth date, with the SMS going to HER SIM. There is no proxy, guardian, or on-behalf-of setup — I cannot complete this for her from my own location. She must be physically present with her face and passport, which defeats 'I configure it, she uses it'.  
  ↳ _evidence:_ `Resources/en.lproj/Localizable.strings:1075 auth_myid_details_rationale = 'MyID... asks for a short face scan — your details go only to MyID.'; AuthViewModel.swift:522-532 sends passData/birthDate/isResident:true`
- `[HIGH/trust]` **Step 1 — Phone Number / whole account model** — The account is permanently bound to the phone number and identity that completed MyID, and there is no way to change the phone number or move to a new device afterward. If I had set it up on MY phone to 'get it working first', it would become my account, not hers. And when she replaces her phone later, she must redo the entire MyID face scan alone, back home, without me.  
  ↳ _evidence:_ `grep for change_phone/update_phone/edit_phone/transfer account in Resources/en.lproj/Localizable.strings returns nothing — onboarding (RequestOTPView) is the only account path`
- `[HIGH/logic-mismatch]` **Step 1 — Phone (verification restart)** — An assisted setup gets interrupted constantly — a call comes in, she taps the wrong thing, the app is killed. Every time that happened before the face scan finished, all progress was thrown away and I was dumped back on the empty phone screen with a 'starts over' banner. For a slow, careful setup with an elderly person this is painful; nothing before MyID is resumable.  
  ↳ _evidence:_ `AuthViewModel.swift:33-37 and :73 (showsVerificationRestartNotice); Resources/en.lproj/Localizable.strings:1176 auth_verification_restarted = 'For your security, verification starts over. Your number is safe to enter again.'`
- `[HIGH/comprehension]` **Create Pair Debt sheet + Pay flow (post-handoff usage)** — Thinking ahead to Mama using this alone: recording a debt does NOT just record it — tapping Create saves a DRAFT and pops an alert asking to 'Send for approval' vs 'Keep as draft'. And the Pay button opens a sheet titled 'Record payment' whose commit button is 'Record cash payment' and which stresses it only records an offline handover, never moves money. A non-technical elder will think she paid, or think her debt entry vanished. This is the real handoff wall.  
  ↳ _evidence:_ `CLUSTER notes: CreatePairDebtView.swift:219-231 'Saved as a draft' alert; PayFlowComponentSupport.swift:296 'Record cash payment' vs Activity 'Pay Now'`
- `[MEDIUM/accessibility]` **App Lock (biometric gate)** — If I enable app lock while setting up on her phone, she is later met with 'Confirm it's you with Face ID, Touch ID, or your device passcode.' If she has no Face ID enrolled or forgets her passcode, she is locked out of her own balances, and the only escape is a 'Turn off app lock' button whose hint about setting a device passcode she will not follow. A security feature I toggle at setup can strand the actual user.  
  ↳ _evidence:_ `Resources/en.lproj/Localizable.strings:1010 unlock_subtitle; :1127 app_lock_turn_off_hint 'This device can’t verify you right now...'; AppLockView in App/QarzQursApp.swift:323`
- `[MEDIUM/ui-gap]` **Step 5 — Profile Setup (name)** — The name field auto-focuses and just says 'This is how your contacts will see you.' — with my hands on the phone during her setup it is very easy to type MY name instead of hers, and nothing clarifies whose name this is. There is also a 'Skip for now' that leaves the account with no name at all, so her contacts would see nothing recognizable.  
  ↳ _evidence:_ `ProfileSetupView.swift:24-28 and :69; Resources/en.lproj/Localizable.strings:19 name_visible_message = 'This is how your contacts will see you.'; :23 skip_for_now`
- `[LOW/bug]` **Step 4 — MyID camera (mismatch handling)** — The mismatch handling force-navigates back to the details screen whenever an error message merely contains the substring 'pasport' (or SDK code 2). If MyID ever returns an unrelated message that happens to include that word, we would get bounced back and told our passport/birth date don't match when they do — confusing during an already stressful face-scan step.  
  ↳ _evidence:_ `AuthViewModel.swift:182 `if code == 2 || message.lowercased().contains("pasport")` then go(to: 3) with auth_myid_details_mismatch`

**Unmet needs:** Remote/proxy onboarding — configure an account for another person without being physically present with their face and SIM; A helper/guardian mode or shared setup for a non-technical elder; Change phone number or migrate the account to a new device without a full MyID re-scan; A simplified 'assisted' mode for the end user (fewer states, plainer money vocabulary)

### 32. Sitora, 24 — International student, English only  ·  ★★★☆☆ (3/5)
_EN · high tech · would NOT recommend · first value: gave up at MyID (needs an Uzbek passport)_

**"The English UI is flawless — but the passport wall locks me out and the errors switch to Russian"**

As someone who only reads English, I'll give credit where it's due: the in-app English is genuinely complete. I never once hit a raw key like "home_balance_payable" or a stray Cyrillic word, the app opened in English on its own, and there's even a language globe before you sign in. That's rarer than it should be, so thank you — for a Tashkent app this is careful work.

But two things break the "works fully in English" promise exactly where it counts. First, onboarding demands an Uzbek passport — the field only accepts two Latin letters and seven digits ("AD1234567") and won't let me Continue otherwise, and it silently flags me as a resident with no other option. I'm an international student. I can't get past the identity step at all. Second, the app never tells the server what language I want, so the moment something fails I get the backend's error sentence verbatim — and here that means Russian or Uzbek text I can't read. Same worry with the legal terms I'm forced to tick "I have read and accept" on: they load with no language set, while the MyID call right next to it does send a locale.

And "Pay Now" doesn't pay anyone — it just records a cash handover my friend has to confirm. For splitting a dinner bill I wanted Payme/Click, not a ledger note. Beautiful English, but I'm locked out and can't trust the parts I can't read.

**Friction points:**
- `[BLOCKER/missing-feature]` **Step 3 — MyID Details / Step 4 — MyID Identity** — I tried to enter my (foreign) passport but the field only accepts two Latin letters plus seven digits and rejects anything else, keeping Continue disabled with 'Enter two Latin letters and seven digits, for example AD1234567.' The account is also hardcoded as a resident. There is no foreign-document or non-resident path, so as an international student I can never create an account, no matter how good the English is.  
  ↳ _evidence:_ `AuthViewModel.swift:348 `return normalized.range(of: "^[A-Z]{2}[0-9]{7}$", options: .regularExpression) != nil` and AuthViewModel.swift:530 `isResident: true``
- `[HIGH/localization]` **Global error banners (Payments, Debts, Home, Chats)** — I run the app in English, but the client never tells the server my language and any server error/validation sentence it doesn't specifically recognize is shown to me exactly as the backend wrote it. For a Uzbekistan-first backend that means a failed action can surface Russian or Uzbek text I cannot read, right when I most need to understand what went wrong.  
  ↳ _evidence:_ `APIClient.swift:106-107 set only Content-Type and Accept (no Accept-Language); ErrorMessageResolver.swift:103 `return passthrough` returns the raw server sentence, and APIClient.swift:284 `return "\(message) \(validationMessage)"` concatenates raw server validation text`
- `[HIGH/trust]` **Step 3 — Legal Consent / Legal Re-acceptance Gate** — To finish onboarding I have to switch on a toggle that says I've read and accept the terms (blocked otherwise by 'Accept the required terms to continue.'), but the terms document title, summary, and body are pulled from the server with no language specified. I could be forced to legally accept binding text that arrives in Russian or Uzbek — and I literally cannot continue without accepting it.  
  ↳ _evidence:_ `APIEndpoints.swift:320-322 (`/legal/required` sends only the `context` query item, no locale) while Models/User.swift:131 shows the MyID request right beside it DOES carry a `locale` field; LegalDocument renders server `title`/`summary`/`body`/`acceptanceText` verbatim (Models/User.swift:74-78)`
- `[MEDIUM/logic-mismatch]` **Payment flow — Record payment** — I tapped 'Pay Now' expecting to actually settle a split with a friend, but the sheet is titled 'Record payment', the commit button reads 'Record cash payment', and it keeps telling me the receiver must confirm a cash handover. The app never moves money — it only logs offline cash. For splitting a restaurant bill that's not what 'Pay' led me to expect.  
  ↳ _evidence:_ `button_pay_now = 'Pay Now' but pay_action_record_cash_payment = 'Record cash payment' and pay_cash_confirmation_desc = 'The receiver must confirm the cash handover before the balance is settled.'`
- `[LOW/comprehension]` **Chats list / Home / Contacts** — The English is clean but inconsistent across the same concepts, which made me second-guess whether screens matched. The tab is 'Chats' in the nav bar but 'Money chats' in the empty state; the Home tile says 'Pay'/'Receive' but the screen it opens is titled 'You owe'/'You are owed'; and the invite feature is called four different things in one flow (Enter Invite Code / Accept Invite / Invite code / invite token).  
  ↳ _evidence:_ `chats_title = 'Chats' vs money_chats_title = 'Money chats'; button_pay = 'Pay' vs home_balance_payable = 'You owe'; new_debt_no_contacts_desc etc. — labels differ for identical destinations`

**Unmet needs:** A way to onboard with a foreign / non-Uzbek passport, or any non-resident identity path — as a real international student I'm hard-blocked at MyID; Server-side error, validation, and legal text delivered in my chosen app language (the client sends no Accept-Language header, so English is impossible for anything the backend generates); Actual money movement or a payment-provider handoff (Payme/Click) for splitting costs — the app only records offline cash, which isn't how I settle bills with friends

### 1. Dilnoza, 19 — University student, splits rent with roommates  ·  ★★☆☆☆ (2/5)
_UZ/RU · high tech · would NOT recommend · first value: blocked at Add Members (~5 min in)_

**"Beautiful and finally in Uzbek — but making my roommates passport-scan just to split rent is too much"**

Okay, first the good: it looks clean, the animations are smooth, and it's actually fully in Russian AND Uzbek, which almost no local app bothers to do. Creating my "Kvartira" group took two taps and it dropped me straight into adding people — nice. When I made the rent expense it even showed me "Поровну — каждый из 3 платит ≈ 1 000 000" live as I toggled my roommates. That part felt like Splitwise.

Then it fell apart. To add Malika and Nigora I open Add Members and… they're not there. There's no "invite by number" here at all — the list only shows people who already installed the app AND passed MyID. So before I can split anything, both my roommates have to download it, type their passport (AD1234567), and do a face scan for the government ID service. For splitting rent?? They'll laugh at me. In Splitwise I just type a phone number and settle later.

And even once they're in, marking rent as paid isn't "tap paid" — I create a draft, finalize it, each of them has to Accept Terms like a contract, then record a cash handover, then I confirm each one. Five steps to say "Nigora paid." Plus there's no monthly/recurring rent, so I redo this whole thing every month. It's careful and honest (it only records cash, doesn't actually move money), but way too heavy for students who just Click each other money. Love the polish, can't use it.

**Friction points:**
- `[BLOCKER/missing-feature]` **Add Members (member picker)** — I created my rent group and went to add my 2 roommates, but the picker only shows people already registered in the app. There is no 'invite by phone number' here — my roommates simply don't appear, so I literally cannot add them and my whole task dead-ends.  
  ↳ _evidence:_ `AddMembersView.swift:278 `await usersViewModel.fetchUsers()` populates the list; empty state is 'label_no_users_found' / 'subtitle_no_users' with no invite affordance. Inviting lives in a separate Contacts > Invite a Friend flow.`
- `[HIGH/cultural-fit]` **Step 3 — MyID Details & Legal Consent** — To even exist in the app every person needs to enter their Uzbek passport and do a MyID state face scan. For me it's doable, but requiring all 3 roommates to do government biometric ID just to track apartment rent is wildly disproportionate — most won't bother, which kills the group.  
  ↳ _evidence:_ `AuthMyIDDetailsView.swift:54 subtitle: 'auth_myid_details_subtitle' + rationale; passport field prompt 'AD1234567' (line 78), 2 Latin letters + 7 digits. No lighter path exists — MyID is the only route to an account.`
- `[HIGH/logic-mismatch]` **Expense Detail / Create Expense** — Marking rent as 'paid' is a 5-step ceremony: I create a draft, I Finalize, each roommate must Accept Terms (a legal-style card), each records a cash payment, then I confirm each handover. I just wanted to tick who paid this month.  
  ↳ _evidence:_ `finalize_desc = 'Finalize to create obligations and start payment tracking.'; ExpenseDetailView.swift:781 acceptance card with 'button_accept_terms' (Accept Terms) + Reject; PayFlow then requires the receiver to confirm the cash. Nothing is a single 'mark paid'.`
- `[MEDIUM/logic-mismatch]` **Create Expense (group) — Equal Split** — When I split rent equally, the app assumes I paid the full rent to the landlord and my roommates owe ME their share. In reality we each pay the landlord our own third — the app can't represent 'each person paid the landlord directly', it only tracks reimbursement to the creator.  
  ↳ _evidence:_ `CreateExpenseView submission never sets paidByUserId (ExpenseDomainSupport.swift CreateExpenseEqualRequest.paidByUserId defaults nil), so 'you' (creator) is treated as payer; obligations flow to the creator. 'You / Always included' is locked (CreateExpenseSections.swift:96).`
- `[MEDIUM/missing-feature]` **Group Chat / Create Expense** — Rent is the same amount every single month, but there's no recurring/monthly expense. I have to recreate the whole expense and have everyone re-accept it again each month, forever.  
  ↳ _evidence:_ `No recurring/repeat/monthly logic anywhere in Features/ or Models/ (only 'scheduleRefresh' data-refresh helpers). Create Expense has a free-text 'Period' field (placeholder_period) and a due date, but no repeat option.`
- `[MEDIUM/trust]` **Payment flow (Record payment)** — I tapped what looked like 'Pay' expecting to actually send money (Click/Payme style), then the screen renamed itself to 'Record payment' / 'Record cash payment' and explained it only logs an offline cash handover the other person must confirm. As a tech user this label switch mid-flow felt like a bait.  
  ↳ _evidence:_ `Balance/Activity CTAs say 'button_pay_now' but the sheet nav title is 'Record payment' and the commit button is 'Record cash payment' (Payments cluster / PayFlow). App never moves money by design.`
- `[LOW/comprehension]` **Chats list** — On my empty account the nav bar says 'Chats' but the content header underneath says 'Money chats' — two names for the same tab made me pause for a second wondering if I was in the right place.  
  ↳ _evidence:_ `chats_title = 'Chats' (nav) vs money_chats_title = 'Money chats' (in-content header shown in empty/loading states).`

**Unmet needs:** Add a roommate by phone number even if they haven't installed the app / passed MyID; One-tap 'mark as paid this month' without a finalize + accept-terms + confirm handshake; Recurring monthly rent that doesn't need recreating every month; A model where each roommate pays the landlord their own share directly (not everyone reimbursing the creator); Real money movement / payment-link (Click, Payme, Uzum) instead of only recording offline cash; A single 'who has paid rent this month' view instead of opening each expense

### 3. Gulnora, 63 — Grandmother on her first smartphone  ·  ★★☆☆☆ (2/5)
_UZ · very-low tech · would NOT recommend · first value: gave up at MyID face scan (son pushed her through; empty Home after)_

**"Menga o'zbekchada gaplashadi — lekin kim menga qarzdorligini yoza olmayman"**

O'g'lim telefonimga o'rnatib berdi. Men faqat bir narsani ko'rmoqchi edim: kim menga qarz, qancha. Ochsam, avval yuzimni skanerga tutishimni va pasport raqamimni yozishimni so'radi ("Shaxsingizni tasdiqlang"). Men umrimda internetga yuzimni bermaganman. Nega shunchaki daftarga o'xshab ko'rsatib bo'lmaydi? O'g'lim yordam berdi, bazo'r kirdim.

Ichkarida hammasi o'zbekcha, chiroyli yozilgan — buni yaxshi ko'rdim, ko'zoynaksiz ham tushunarli. Lekin "+" bosib nabiram Akmalni tanlasam, "Bu summani suhbatdoshingizga siz qarz bo'lasiz" deb yozadi. Men unga qarz emasman — U menga qarzdor! Men qarz yozolmayman, faqat o'zim qarzdor bo'lganimni. Buni Akmalning o'zi telefonidan yozishi kerak ekan. Qo'shnilarimning telefoni ham yo'q, ilova ham yo'q, yuz skaneri ham qilmaydi.

Shuning uchun uy sahifamda "Barcha hisoblar yopilgan" deb turibdi — holbuki besh kishi menga pul qarz! Raqamlar ham bir xil qora rangda, qizil-yashil yo'q, qaysi biri menikiligini ajratolmayman.

Chiroyli qilingan, o'zbekchasi zo'r. Ammo menga kerak bo'lgan yagona narsa — "kim menga qarzdor"ni yozib qo'yish — bu ilovada yo'q.

**Friction points:**
- `[BLOCKER/trust]` **Step 3/4 — MyID Details & Face Scan** — She only wanted to look at who owes her, but the app refuses to open until she enters her Uzbek passport (2 Latin letters + 7 digits), date of birth, and does a live face scan. A scam-wary 63-year-old on her first smartphone will not give her face and passport to an app her son just installed, and there is no lighter 'just view my ledger' path.  
  ↳ _evidence:_ `auth_verify_identity = 'Shaxsingizni tasdiqlang'; auth_passport_data = 'Pasport maʼlumoti'; mandatory MyID flow in AuthMyIDDetailsView.swift / AuthVerifyOTPView.swift (no skip)`
- `[BLOCKER/logic-mismatch]` **New Debt form (CreatePairDebtView)** — Her whole purpose is to write down that a grandchild or neighbor owes HER. She taps '+', picks Akmal, and the form fixes the direction to the opposite: 'Bu summani suhbatdoshingizga siz qarz boʻlasiz' (you will owe your partner). There is no way in this form to record that the other person owes her — the debtor has to self-report from their own phone.  
  ↳ _evidence:_ `CreatePairDebtView.swift:69 pair_debt_direction = 'You will owe your partner this amount.'; comment lines 5-6 'the lender who must accept this debt'`
- `[BLOCKER/missing-feature]` **New Debt counterparty picker / Contacts** — To record any debt she must pick an existing 'direct chat', and 'Someone else' just routes to Contacts to invite a person who must then install the app AND pass MyID. Her cash-based neighbors and grandkids will never do a face-scan onboarding, so she can never enter them. Her ledger stays empty and Home therefore shows 'All settled' though five people really owe her.  
  ↳ _evidence:_ `HomeViewSections.swift:392-400; home_new_debt_no_contacts_desc = 'Qarzning ikki tomoni boʻladi. Avval kontakt bilan chat boshlang, soʻng qarzni shu yerda yozib qoʻying.'`
- `[HIGH/accessibility]` **Home — Recent Activity rows** — Every amount is printed in the same plain dark ink; whether it is owed-to-her or owed-by-her lives only in a small gray subtitle line, and a payable shows as a bare minus sign. With presbyopia she scans the numbers and cannot tell who owes whom without reading tiny gray Uzbek text.  
  ↳ _evidence:_ `HomeViewSections.swift:609-623 — amount is '.font(.headline).foregroundStyle(.primary)'; comment: 'Direction stays in the detail line ... not in a second colour language.'`
- `[MEDIUM/accessibility]` **Profile / whole app** — She needs large text but Profile offers only Appearance, Language, currency, push and app-lock — no in-app text-size control. The app leans entirely on iOS Dynamic Type (which she'd need help enabling), and several key bits are pinned at caption/footnote size with amounts allowed to shrink (minimumScaleFactor 0.75), so critical numbers can get smaller, not bigger.  
  ↳ _evidence:_ `ProfileViewSections preferences (Appearance/Language/Payment currency/Push/App Lock only); HomeViewSections.swift:619 amount '.minimumScaleFactor(0.75)'; direction/date at .footnote/.caption`
- `[LOW/localization]` **Balance List — You are owed (empty)** — The empty 'You are owed' screen reads 'Qabul qilish uchun elementlar yoʻq' — 'elementlar' (elements) is a foreign, techy loanword an Uzbek-only grandmother would not use for money owed. The rest of the Uzbek is warm and natural, so this one word stands out as odd.  
  ↳ _evidence:_ `uz.lproj/Localizable.strings no_receive_items = 'Qabul qilish uchun elementlar yoʻq'`

**Unmet needs:** Record that a specific person owes HER, unilaterally, without that person having the app; Track cash debts of neighbors/grandkids who are not app users; Open the app to just view balances without a face scan and passport; Bigger, color-coded numbers (red/green) she can read at a glance with old eyes; An in-app large-text setting she can turn on without going into iOS system settings

### 5. Malika, 32 — Mother collecting to'y (wedding) money  ·  ★★☆☆☆ (2/5)
_UZ/RU · med tech · would NOT recommend · first value: gave up at group member picker, ~10 min_

**"Chiroyli ilova, lekin to'yga pul yig'ish uchun emas — everything says I OWE my relatives"**

Men to'yga qarindoshlardan gap puli yig'yapman — 20 kishidan, har biri har xil summa beradi. Menga faqat bitta narsa kerak edi: kim berdi, kim hali bermadi. Ilova o'zbekcha va ruscha to'liq tarjima qilingan, bu juda yoqdi — hech qayerda inglizcha so'z chiqmadi. Lekin mantiq butunlay teskari. Har bir "qarz"da yaratuvchi — men — "qarzdor" bo'lib qolaman. Suhbatdoshga: "Bu summani suhbatdoshingizga siz qarz bo'lasiz" deb yozadi. Men qarzdor emasman, men YIG'YAPMAN! Uyda bosh sahifada "Вы должны" (siz to'lashingiz kerak) deb chiqsa, xudo saqlasin, kim ko'rib qolsa nima deydi.

Guruh ochib, "Faqat yig'ish" rejimini topdim — bu to'g'ri yo'lga o'xshaydi. Lekin qarindoshlarimni qo'sha olmadim: ro'yxatda faqat ilovaga MyID pasport skani bilan ro'yxatdan o'tganlar chiqar ekan. 20 ta qarindoshim, kattalari ham bor, hammasi pasport bilan yuzini skanerlab o'tirsinmi? Va har biri qarzni "qabul qilishi" kerak ekan. Bu to'y emas, bank hujjati.

Kim to'ladi, kim qolди — buni ko'rish ham noqulay: ismlar bir joyda, "1-majburiyat, 2-majburiyat" degan qoldiq boshqa joyda, ismsiz. Eslatma yuborish yo'q. Oilaviy pul uchun ishonmayman.

**Friction points:**
- `[BLOCKER/logic-mismatch]` **Create Debt / Create Pair Debt** — As the to'y collector I need to record that a relative owes ME a contribution. Every debt makes the creator the borrower/debtor. The pair form literally states the fixed direction and there is no toggle to flip it. I can only ever record that I owe them.  
  ↳ _evidence:_ `CreateDebtView.swift:342 `borrowerId: appState.currentUser?.id`; pair_debt_direction = "Bu summani suhbatdoshingizga siz qarz boʻlasiz." ("You will owe your partner this amount.")`
- `[BLOCKER/missing-feature]` **Add Members (group member picker)** — I tried to add my 20 relatives to the to'y group but the list only shows people already registered in the app. There is no way to add a plain contact or a name. Every relative would first have to install the app and pass a MyID passport face-scan onboarding just to be added.  
  ↳ _evidence:_ `AddMembersView.swift:50-59 filteredUsers filters `usersViewModel.users` only; onboarding requires MyID passport (AuthMyIDDetailsView, auth_myid_details_subtitle)`
- `[HIGH/trust]` **Home hero balance / Group COLLECT_ONLY debt** — The only supported collection path (group debt, Collect Only, me as creator) frames me as the borrower, so money my relatives gifted me shows up under 'You owe' polarity. Seeing 'Вы должны' for gift money I collected is alarming and looks wrong to anyone glancing at my phone.  
  ↳ _evidence:_ `home_balance_payable = "Вы должны" / "Siz toʻlashingiz kerak"; borrower is fixed to currentUser (CreateDebtView.swift:342)`
- `[HIGH/logic-mismatch]` **Create Debt / Debt Detail (acceptance)** — Even if my relatives were all on the app, each debt is a two-sided contract every lender must accept before it becomes active. For a to'y that means chasing 20 people to open the app and tap Accept before I can even track anything. Nobody hands over cash that way.  
  ↳ _evidence:_ `CreateDebtView.swift:106-114; debt_must_accept_generic = "Qarz kuchga kirishi uchun tanlangan kreditorlar uni qabul qilishi kerak."`
- `[HIGH/ui-gap]` **Debt Detail (Participants + Obligations)** — My core need is one clear 'who still hasn't paid' view. Instead names with planned amounts are in the Participants section, and the outstanding amounts are in a separate Obligations section whose rows are generic 'Obligation 1', 'Obligation 2' with no name attached. I can't tell at a glance which relative still owes.  
  ↳ _evidence:_ `DebtDetailSections.swift:459 obligation_index = "%d-majburiyat" ("Obligation %d"); participant row shows only plannedAmountText (DebtDetailSections.swift:404)`
- `[HIGH/cultural-fit]` **Whole product framing** — A to'y 'gap' contribution is a gift, not a qarz (loan/debt). The app has no collection, fund, or contribution concept — I have to bend the 'Debt' feature ('Yangi qarz', 'Qarz yaratish') to my purpose, which feels culturally wrong: I am not lending or borrowing, I am gathering wedding money.  
  ↳ _evidence:_ `new_debt_title = "Yangi qarz", create_debt_button = "Qarz yaratish"; grep of en.lproj shows no contribution/fund/wedding/collection concept`
- `[MEDIUM/comprehension]` **Create Debt (uneven amounts)** — Every relative gives a different amount, so I need custom per-person amounts. That option is hidden inside a collapsed 'More Options' where I also have to switch Split Type to Custom. I nearly missed it and would have split everything equally by mistake.  
  ↳ _evidence:_ `CreateDebtSections.swift:92 — Mode/Split Type/Currency/Period/Due date live in a default-closed 'More Options' disclosure`
- `[MEDIUM/missing-feature]` **Debt Detail / Activity** — Collecting from 20 people means chasing the ones who haven't paid. There is no way to remind or nudge a relative who still owes. The only 'reminder' in the app is the phonebook-sync prompt, which is unrelated.  
  ↳ _evidence:_ `grep for remind/nudge in Features/ matches only ContactsView sync reminder (ContactsViewSections.swift); no payer-reminder path exists`

**Unmet needs:** A one-collector, many-payers collection/fund type for to'y contributions that isn't framed as debt I owe; A single clear 'still outstanding' list showing each relative's name + pledged + remaining in one place; Ability to add relatives who are not app users (by name/contact), without forcing each through MyID passport onboarding; Reminders/nudges to relatives who haven't paid their contribution yet; A view of money coming IN to me, not a scary 'You owe' figure for gift money I collected

### 6. Sardor, 24 — Migrant worker in Russia, remittances  ·  ★★☆☆☆ (2/5)
_RU · med tech · would NOT recommend · first value: reached my brother's chat, then blocked — no way to log the money I sent_

**"Serious app, perfect Russian — but I can't write down the money I actually send home"**

I came to do one simple thing: record the money I send my brother to hold and spend on the family, so later we both see the same number and nobody argues. The app looks serious and the Russian is perfect everywhere — that I liked. But when I open the chat with my brother and press "Записать долг", the form only lets me say "Вы будете должны эту сумму собеседнику" — that I owe HIM. There is no button to say he is holding MY money. The one record I actually need, I cannot make myself; my brother would have to install the app, scan his face in MyID with his passport, and enter it from his side. I'm in Russia — my Uzbek SIM barely gets SMS and there's no +7 option, and before I even see the app I must pass a face scan. Then "Создать долг" only saved a черновик until I "Отправить на подтверждение" — I almost left thinking it was done. What's good: once a debt is accepted it can't be quietly changed, every entry shows who wrote it and when, and cash must be confirmed by the receiver. That trust part is exactly what I wanted. But for my situation — sending money home — it just doesn't fit. For now I keep it in my notes.

**Friction points:**
- `[BLOCKER/logic-mismatch]` **Pair Chat — Create Pair Debt sheet** — I sent my brother money to hold and spend on the family, and I wanted to log it. In our chat I tapped 'Record a Debt', but the form's fixed line reads 'Вы будете должны эту сумму собеседнику' — it only records that I owe HIM. There is no toggle to record that he is holding / owes me. The exact thing I came to do is impossible from my own phone.  
  ↳ _evidence:_ `CreatePairDebtView.swift:69 Label("pair_debt_direction"...) = 'You will owe your partner this amount.' / line 5 comment 'the lender who must accept this debt'`
- `[HIGH/trust]` **Record-a-debt (pair and group) — whole flow** — Because the person creating a debt is always the borrower, the only record that would protect me — 'my brother owes/holds my money' — can only be created by my brother, on his phone, after his own MyID. I am the one worried about being cheated, yet I cannot unilaterally create the record I need; I have to trust the other side to enter it. That is backwards for a tamper-evident ledger.  
  ↳ _evidence:_ `CreateDebtView.swift:73-74 availableLenders = members.filter { $0.userId != appState.currentUser?.id } (creator is always excluded as a lender, i.e. always the borrower)`
- `[HIGH/cultural-fit]` **Step 1 Phone + Step 3/4 MyID** — I live and work in Russia. Sign-up is +998 only — my Uzbek SIM barely receives SMS while roaming and there is no +7 option, so I may never get the code. And before I can even look at the app I must pass a MyID face scan against my Uzbek passport. Just to jot down money I sent my brother, that is a huge wall of identity checks for a migrant abroad.  
  ↳ _evidence:_ `AuthStep1PhoneView.swift:72 Text("+998") fixed prefix, no country picker; auth_myid_details_rationale = 'MyID — государственный сервис идентификации Узбекистана... короткое сканирование лица'; App/QarzQursApp.swift:138-142 only MainTabView when authenticated, else RequestOTPView (no way to try first)`
- `[MEDIUM/comprehension]` **Create Pair Debt — Mode help text under 'More Options'** — The 'Только собрать' mode explains 'Кредиторы просто фиксируют выданное — точный возврат не требуется' — that is EXACTLY what I want (record what I gave, no repayment). But the same form insists 'Вы будете должны' (I owe). The help text speaks as the lender while the form casts me as the one who owes — the words fight each other. And the mode is hidden under a collapsed 'More Options', so I almost never saw it.  
  ↳ _evidence:_ `debt_mode_collect_only_desc = 'Кредиторы просто фиксируют выданное — точный возврат не требуется.' vs pair_debt_direction = 'Вы будете должны эту сумму собеседнику.'; mode lives inside DisclosureGroup labelled 'label_more_options' (CreatePairDebtView.swift:128-133)`
- `[MEDIUM/comprehension]` **Create Pair Debt — 'Saved as a draft' alert** — I typed the amount and tapped 'Создать долг', believing the record was made. Instead it only saved a 'Сохранено как черновик' and asked whether to 'Отправить на подтверждение'. If I had tapped 'Оставить черновиком' or just closed, my brother would never see it and I would walk away thinking money was recorded when nothing was sent.  
  ↳ _evidence:_ `CreatePairDebtView.swift:219-231 alert("debt_created_draft_title") 'Сохранено как черновик' with 'Отправить на подтверждение' / 'Оставить черновиком'`
- `[MEDIUM/performance]` **Step 2 OTP + Step 4 MyID (poor connectivity)** — On a weak Russian network my SMS was slow to arrive; resend is locked for a full minute and the code shows an expiry countdown, so a late SMS can already be dead when it lands. Then the MyID face scan needs a live connection with no offline fallback. On bad signal the whole onboarding just stalls at the door.  
  ↳ _evidence:_ `AuthViewModel.swift:389 resendAvailableAt = Date().addingTimeInterval(60); auth_myid_network_failed = 'MyID не удалось подключиться к сервису. Проверьте соединение...'`
- `[LOW/missing-feature]` **Create Pair Debt — fields** — I wanted to write down WHY the money is there — 'для семьи, потратить на детей' — so the record makes sense later. The debt form only has a one-line Title (placeholder 'Взято в долг на аренду'); there is no notes/description field, unlike the Borrow Cash form which has one.  
  ↳ _evidence:_ `CreatePairDebtView.swift fields are only title/amount/currency/period/dueDate/mode; no note field (contrast 'Ask to Borrow Cash' which has 'Note (Optional)')`

**Unmet needs:** Log money I SENT to someone to hold/spend (outgoing, they are accountable) — not only money I owe; Sign up and receive codes on a Russian +7 number, or use my Uzbek number reliably while abroad; Create the 'they owe me' record myself instead of depending on the other person to enter it; A shareable per-person statement/receipt I can show as proof of what I sent; A note field to explain what the money is for

### 8. Jasur, 21 — Debtor who avoids paying  ·  ★★☆☆☆ (2/5)
_UZ/RU · med tech · would NOT recommend · first value: stalled ~5 min at the MyID face-scan / passport wall_

**"Great if you're the one collecting. If a debt lands on you, there's almost no way to make it go away."**

Honestly I downloaded this to see what happens when a friend "logs" that I owe him. First shock: I can't even open it without a MyID face scan and my real passport — "MyID is Uzbekistan's state identity service." No guest mode, nothing. So before I can even argue about a debt, they've got my face and passport on file. That already killed the vibe.

Once inside, credit where it's due: nobody can just invent a debt in my name. When you make a debt the app says "You will owe your partner this amount" — the person creating it is always the borrower, so a guy can't slap "Jasur owes me" on me directly. And it never actually moves money — paying just "records a cash payment" the other side has to confirm. So technically I can ignore an open debt forever and nothing auto-charges me. For an avoider, that part is honestly fine.

But the expense trick got me: a friend split a "dinner" onto me and it went live instantly — no approval, no "do you agree." Suddenly I'm shown owing half. I went hunting for a delete or a dispute button. There isn't one. Only the person who created it can cancel it, and only while it's a draft. There's a "Reject," but it only shows up sometimes, it's permanent, and it literally stays "on record as rejected." I can't block the person, I can't leave a 1:1 chat, and deleting my account keeps the records visible to them anyway. It's a ledger built for the lender, not me.

**Friction points:**
- `[HIGH/missing-feature]` **Debt Detail / Expense Detail** — A debt/expense was recorded against me and I went to remove it. The only destructive action is 'Cancel debt', and it's hidden unless I'm the creator AND it's still a draft. As the debtor I have zero power to delete or take down a record someone else made about me.  
  ↳ _evidence:_ `DebtDetailSupport.swift:235-242 resolveCanCancel requires `debt.status == .draft` and `debt.creatorId == currentUserId``
- `[HIGH/logic-mismatch]` **Debt Detail / Expense Detail** — There is no way to say 'this claim is wrong/fake.' The only 'Dispute' in the whole app is for cash handover receipts — 'Use this only if you never received the cash' — which is about money arriving, not about whether the debt itself is legitimate. My only tool against a bogus obligation is 'Reject', which is irreversible and is permanently stamped as rejected against me.  
  ↳ _evidence:_ `en.lproj borrow_confirm_dispute_message = "Use this only if you never received the cash."; debt_reject_confirm_message = "Rejecting cannot be undone. The debt stays on record as rejected."`
- `[HIGH/logic-mismatch]` **Create Pair Expense / my Pair Chat** — In a 1:1 chat a friend created an expense and it committed the instant he tapped Create — no draft, no 'do you accept', it just dismisses and I'm shown owing my half. Debts get a whole 'Saved as a draft / Send for approval' handshake, but an expense that puts money on me skips all of that.  
  ↳ _evidence:_ `CreatePairExpenseView.swift:280-282 (createExpense → AppHaptics.success → dismiss, no approval prompt) vs CreatePairDebtView.swift:219-231 (draft + 'Send for approval' alert)`
- `[HIGH/trust]` **Debt Detail** — Even the 'Reject' option isn't guaranteed. The Accept/Reject terms card only appears when the backend sends an acceptance document; for an active obligation with no such doc there's no reject button at all — I'm just shown as owing with only 'Record Repayment' available.  
  ↳ _evidence:_ `DebtDetailView.swift:52 gates the bar on `snapshot.acceptanceDocument == nil`; DebtDetailSupport.swift:196-208 only returns the .accept step when `debt.acceptanceDocument != nil``
- `[HIGH/cultural-fit]` **Onboarding — MyID (Step 3/4)** — You cannot even look at the app, let alone respond to a claim against you, without a real Uzbek passport and a MyID state face scan. If I don't have a passport handy, or simply don't want my biometrics tied to a debt someone else is asserting, I'm locked out entirely — there's no read-only or guest access.  
  ↳ _evidence:_ `Step 3 'Verify with MyID' subtitle ('MyID is Uzbekistan's state identity service... your details go only to MyID') + Step 4 mandatory face scan; passport format enforced as 2 letters + 7 digits`
- `[MEDIUM/missing-feature]` **Pair Chat** — I wanted to stop this person from dropping more expenses on me. There is no block, no report, and no way to leave or delete a 1:1 money chat. Groups at least have 'Leave Group' — a one-on-one chat has nothing. Once someone opens a money conversation with me it's permanent on my side too.  
  ↳ _evidence:_ `Pairs feature has no leave/archive/block action (PairChatView has no equivalent of the Group 'Leave Group'/'Archive Group' menu); no block/report keys exist in Localizable.strings`
- `[MEDIUM/trust]` **Profile / Delete Account** — My escape idea was to just delete the account. But the confirmation says the records stay visible to the other side anyway, and deletion is blocked outright if I have any open borrow/cash activity. So there's no clean way out — the debt follows me either way.  
  ↳ _evidence:_ `delete_account_confirm_message = "...Records you shared may stay visible to your friends. This cannot be undone."; account_delete_unresolved_borrow_activity = "Finish or cancel every active borrowing and cash handover before deleting your account."`

**Unmet needs:** A way to dispute a claim as simply wrong/fake, not just an irreversible 'Reject'; Ability to delete or hide a record someone else logged against me; Use or at least browse the app without surrendering my face + passport to MyID; Block someone from splitting expenses onto me, or leave a 1:1 chat entirely; Deleting my account should actually clear what others see, not leave the records up

### 9. Feruza, 55 — Mahalla treasurer collecting monthly dues  ·  ★★☆☆☆ (2/5)
_UZ · low tech · would NOT recommend · first value: gave up at setup — no monthly-dues option, and every household needs a MyID face scan_

**"Chiroyli oʻzbekcha, lekin mahalla badali uchun emas — 40 xonadonni bu yerga sigʻdira olmadim"**

Men mahalla xazinachisiman, har oy 40 xonadondan badal yigʻaman. Menga kerak boʻlgani oddiy: kim toʻladi, kim toʻlamadi — roʻyxat, va har biriga kvitansiya. Ilova oʻzbek tilida, soʻmda — buni maqtayman, hamma yozuv tushunarli ("Siz olishingiz kerak", "Qarzni yozib qoʻyish"). Lekin ishlatib boʻlmadi. Birinchidan, hech qanday "har oy" degan narsa yoʻq — har safar qoʻlda yangi qarz kiritishim kerak, 40 tadan, 12 oy. Ikkinchidan, xonadonlarni guruhga qoʻshish uchun har biri ilovani oʻrnatib, MyID orqali yuzini skaner qildirishi kerak ("qisqa yuz skaneri"). Kampir-chollarga buni tushuntira olmayman. Uchinchisi eng yomoni: pulni men qoʻlga olaman, lekin ilovada "toʻladi" deb men belgilay olmayman — faqat toʻlovchi oʻzi telefonidan qayd etsa, keyin men tasdiqlayman. Naqd pul qoʻlimda-yu, hali kutib turishim kerakmi? Va guruhda "kim toʻladi" degan yagona roʻyxat yoʻq — har bir xarajatni alohida ochib, har birini "qabul qildi/qilmadi" deb tekshirishim kerak. Qarzni kiritsam ham u avval qoralama boʻlib qoladi, keyin har bir kishi qabul qilishi kerak. Bu do'stlar bilan bir tovoq osh puli boʻlishishga yaxshi ilova, mahalla hisobiga emas. Ishonch bilan pulni yoza olmadim.

**Friction points:**
- `[BLOCKER/missing-feature]` **Create Debt / Create Expense (group) — More Options** — My whole job is a FIXED monthly due repeated every month for 40 households. I looked everywhere for a 'har oy'/monthly/recurring option and there is none — the form only offers a one-off 'Period' and a single 'Due date'. I would have to hand-enter every household's due again from scratch each month, forever.  
  ↳ _evidence:_ `CreateDebtSections.swift:92-132 More Options exposes only Period + one Due date field; grep of Features/Models/Core for recurr|monthly|repeat|schedule returns only scheduleRefresh()/animation.repeatForever code — no recurring feature or string key exists.`
- `[BLOCKER/logic-mismatch]` **Balance List (Receive) / Pay flow** — I collect cash in person, so I am the one who should mark a household as paid. But the record-payment button ('Naqd toʻlovni qayd etish') only ever appears on money I OWE, never on money owed to me. As the collector I have no way to record that a household handed me their dues — I must wait for each household to open their own app and self-report.  
  ↳ _evidence:_ `BalanceListRowSupport.swift:286 canPayNow requires `type == .pay`; PayFlow/Pay Now entry points are all pay-side, so a creditor cannot launch a payment record for an obligation owed to them.`
- `[HIGH/cultural-fit]` **Add Members (member picker) + Step 3/4 MyID** — To add my 40 households to a group, each one must already be a registered Qarz-Qurs user — which means every elderly neighbour has to install the app, enter their passport, and pass a MyID face scan. There is no way to add a plain household by name. My mahalla will never all do a state face scan just to pay 20,000 soʻm dues.  
  ↳ _evidence:_ `AddMembersView.swift:7,278 lists only UsersViewModel.fetchUsers() (existing app users); onboarding forces MyID — 'MyID qisqa yuz skanerini soʻraydi' (auth_myid_details_rationale) with mandatory passport 'AD1234567' (auth_passport_format_error).`
- `[HIGH/missing-feature]` **Group Info / Expense Detail — participants** — I need ONE clear screen: 40 names, green if paid, red if not, for this month. The group screen only lists members with their role (Owner/Member) — not who paid. The only per-person paid status is buried inside each individual expense's participant list, and even that shows 'Pending/Accepted/Rejected', not a simple paid/unpaid I can read at a glance.  
  ↳ _evidence:_ `GroupDetailView member rows show role only (GroupDetailSections member roster); ExpenseDetailView.swift:536-607 participant status is Pending/Accepted/Rejected (acceptance, not payment).`
- `[HIGH/logic-mismatch]` **Create Debt — 'Saved as a draft' approval alert** — When I recorded a debt it did not go live — it said 'Qoralama sifatida saqlandi' (saved as a draft) and told me the other person must accept before it becomes active. For 40 households that is 40 separate approvals I have to chase before the ledger even counts anything. A mahalla due is not something a neighbour 'accepts' — they simply owe it.  
  ↳ _evidence:_ `debt_created_draft_title = 'Qoralama sifatida saqlandi'; debt_must_accept_named = 'Qarz kuchga kirishi uchun %@ uni qabul qilishi kerak.' (uz.lproj/Localizable.strings:1111,1116).`
- `[MEDIUM/comprehension]` **Create Debt (group) — direction footnote** — When I opened the debt form to record that households owe the mahalla, it told me 'Siz ... ga qarzdor boʻlasiz' (You will owe them). It made ME the borrower. I am the collector, not the borrower — I could not find how to say the other side owes me, so I was confused about which button does what.  
  ↳ _evidence:_ `CreateDebtSections.swift:33 uses debt_direction_borrow = 'Siz %@ ga qarzdor boʻlasiz'; the creator is always the borrower and selected members are the lenders.`
- `[MEDIUM/comprehension]` **Pay flow (Record payment)** — I tapped what looked like a pay button and landed on a screen that keeps saying it only RECORDS cash and that 'the receiver must confirm before the balance is settled' ('Balans yopilishidan oldin qabul qiluvchi ... tasdiqlashi kerak'). I already have the cash in my hand — why must the payer confirm afterwards? Together with words like 'Bundle' and 'Combine What You Owe', it felt made for someone younger than me.  
  ↳ _evidence:_ `pay_cash_confirmation_desc (uz) = 'Balans yopilishidan oldin qabul qiluvchi naqd pul topshirilganini tasdiqlashi kerak.'; button pay_action_record_cash_payment = 'Naqd toʻlovni qayd etish' (Localizable.strings:182,391).`
- `[MEDIUM/trust]` **Activity — export / proof** — Each household wants a receipt and I must answer to the community, so I need reliable proof. The only export is a CSV hidden behind a server flag that may not even be turned on, and there is no per-household printable receipt to hand over. Without a dependable receipt I cannot trust this for real dues money.  
  ↳ _evidence:_ `ActivityView.swift:147 export shown only if appState.capabilities.activityCSVExportEnabled; AppEnumsModels defaults activityCSVExportEnabled and paymentsDirectEnabled to false (`?? false`, lines ~60-64), so export/payments can be absent entirely.`

**Unmet needs:** Recurring/monthly dues — set an amount once and have it repeat each month for the whole roster; A single paid/unpaid roster for the group's members (who has paid this month's dues, who hasn't); Creditor-side 'mark as received' so the collector who took cash in hand can record it herself; Ability to add households who are NOT app users (a plain name/placeholder for offline neighbours); A printable/shareable per-household receipt as proof of payment; Bulk collection — one action to bill all 40 households at once instead of 40 separate entries

### 10. Timur, 30 — Splitting a restaurant bill at the table  ·  ★★☆☆☆ (2/5)
_RU/EN · high tech · would NOT recommend · first value: gave up at the table — needs all 6 pre-registered via passport scan before any split_

**"I just wanted to split a dinner — instead I ran a KYC onboarding at the table"**

I paid 480k for six of us and pulled this out to split it before the tea got cold. Wrong app for that. There is no "I paid, split it" button anywhere on Home — the "+" there opens "New Debt" for one person. To split six ways I first make a Group (name it, Create), then Add Members, then it dumps me back to the Chats list, so I hunt for the group, open it, tap New Expense, and re-tick the exact same five people I just added (Participants defaults to only "You"). Type 480000, and yes it correctly says "Split equally — each of 6 pays ≈ 80 000". Nice math. Useless speed.

Then the wall: everyone at the table must already be a Qarz-Qurs user, and signing up needs a MyID passport face scan. I'm not making Jasur scan his passport over plov to owe me 80k. And even for those on the app, my expense saves as a draft I must Finalize, then each of five has to open the app and tap "Принять условия" before anything shows as owed. It never moves money either — the button literally says "Записать оплату наличными." Russian is fully translated, I'll give it that. As a slow family ledger, maybe. As a bill-splitter at the table, no.

**Friction points:**
- `[BLOCKER/missing-feature]` **Home / Chats** — I wanted to split the 480k bill immediately. Home's '+' opens a 1:1 'New Debt' counterparty picker, not a split. To split six ways I have to leave Home, go to Chats, create a Group, add members, reopen the group, and only then find 'New Expense'. There is no fast bill-split entry point anywhere.  
  ↳ _evidence:_ `HomeView.swift:191-199 '+' toolbar button opens the New Debt counterparty picker (pair-only); group creation lives under Chats '+' → 'New Group Chat' (ChatsView.swift:88-90)`
- `[BLOCKER/cultural-fit]` **Add Members (member picker)** — Add Members only lists people who are already Qarz-Qurs users. My dinner guests aren't. Getting them on means each does phone OTP plus a mandatory MyID passport face scan before I can even add them — impossible to do at the table for a 80k share.  
  ↳ _evidence:_ `AddMembersView.swift:50 `return usersViewModel.users` (list is the registered /users directory only); onboarding requires MyID passport face scan ('The ONLY path to an account is phone SMS + mandatory MyID face scan matched against a real Uzbek passport')`
- `[HIGH/logic-mismatch]` **Payment flow — Details/Review** — After all the setup I still can't get anyone to actually pay me here. The commit button records an offline cash handover the other person must confirm — the app never moves money. My goal was 'everyone settles now', and this can't do that.  
  ↳ _evidence:_ `"pay_action_record_cash_payment" = "Record cash payment"; "pay_cash_confirmation_desc" = "The receiver must confirm the cash handover before the balance is settled."`
- `[HIGH/logic-mismatch]` **Expense Detail** — Creating the expense didn't make anyone owe me. It saved as a draft I have to Finalize, and then each of five guests must open their own app and tap 'Accept Terms' before it counts. So 'everyone owes me 80k' is actually 'pending five separate approvals', not immediate.  
  ↳ _evidence:_ `ExpenseDetailView.swift:148-150 draft next step is "finalize_expense"; ExpenseDetailView.swift:786 participant "button_accept_terms" gate; participants show Pending/Accepted status`
- `[MEDIUM/ui-gap]` **Create Expense (group)** — I already picked the five people when adding group members, but New Expense starts with only 'You' selected and forces me to tick all five again, or the button stays disabled with 'Select at least one participant'. Redundant tapping while six people watch me fumble.  
  ↳ _evidence:_ `CreateExpenseView.swift:55 `draft = CreateGroupExpenseDraft()` starts with empty selectedMemberIds; CreateExpenseView.swift:308 disabledReason returns "select_participant"`
- `[MEDIUM/ui-gap]` **Create Group → Add Members** — After I create the group and add members, the whole sheet closes back to the Chats list instead of dropping me into the new group. I then have to locate the group and open it just to add the expense I came here to add.  
  ↳ _evidence:_ `CreateGroupView.swift:172 `AddMembersView(groupId: createdGroupId) { dismiss() }`; AddMembersView.swift:288-294 finish() calls onFinish() which dismisses the entire sheet`
- `[LOW/comprehension]` **Create Expense (group)** — There's no 'who paid' field. The form silently assumes I paid. Tonight that's true, but if Jasur had covered the bill I'd have no way to record that from this screen.  
  ↳ _evidence:_ `CreateExpenseView.swift:262-271 calls viewModel.createExpense(...) with no paidByUserId; ExpenseDomainSupport.swift:99 plumbs paidByUserId but this screen always leaves it nil`

**Unmet needs:** A one-tap 'I paid, split this bill' flow from Home that doesn't require building a group first; Splitting with people who aren't registered app users (or a lightweight name-only participant); Actually collecting the money — a payment rail or request-to-pay, not just recording a cash IOU; Making 'they owe me' instant, without a draft→finalize→five-separate-approvals chain; A 'who paid' selector so the bill-payer is explicit rather than silently assumed

### 11. Oybek, 17 — Teenager with informal IOUs  ·  ★★☆☆☆ (2/5)
_UZ/RU · high tech · would NOT recommend · first value: 10+ min; stalled at the MyID passport + face scan, then hit the wrong-direction debt wall_

**"Beautifully built, but lending 10k to a classmate feels like opening a bank account"**

I just wanted to log the 10k I lent Jasur so neither of us forgets. The design is clean and, respect, it's fully in Uzbek (most local apps stay half-Russian). But sign-up demands MyID: a "short face scan" and my passport (AD1234567). State ID and a face scan to remember a tea-money loan to a school friend? That's not playful, that's a bank. Worse: I can't record anything until Jasur ALSO does phone + SMS + passport + face scan first — it literally says "start a chat with a contact first." Two teenagers both doing KYC for one 10k IOU.

Then I tapped "Record a Debt" and it reads "you will owe this amount to your partner." I gave HIM the money, he owes ME — but the app makes ME the debtor and there's no way to flip the direction. And "Create Debt" doesn't even send it: "Saved as a draft → Send for approval," then Jasur has to accept before it's real. Three steps, two people, one 10k. That is exactly the bureaucracy I didn't want.

The app is well made and looks trustworthy — but for small loans between classmates it's far too heavy. None of Splitwise's lightness. I won't recommend it to my friends for this.

**Friction points:**
- `[BLOCKER/logic-mismatch]` **Create Pair Debt — form sheet** — My actual goal is 'my friend owes ME 10k', but the sheet is hardcoded so I am always the borrower — 'you will owe this amount to your partner'. There is no direction toggle, so the one button literally named 'Record a Debt' records the opposite of what happened. To log that he owes me, HE would have to create the debt on his phone.  
  ↳ _evidence:_ `pair_debt_direction UZ: 'Bu summani suhbatdoshingizga siz qarz boʻlasiz' (CreatePairDebtView.swift:69); comment at line 5 'the lender who must accept this debt' — creator is always the debtor`
- `[HIGH/cultural-fit]` **Auth Step 3/4 — MyID Details & face scan** — To even create an account I must enter a real Uzbek passport (2 letters + 7 digits) and pass a MyID face scan. For a 17-year-old logging a 10k loan to a classmate this is wildly disproportionate — it kills the 'playful, not bureaucratic' feel before I've recorded a single tenge.  
  ↳ _evidence:_ `auth_myid_details_rationale UZ: 'MyID — Oʻzbekistonning davlat identifikatsiya xizmati... qisqa yuz skanerini soʻraydi'; passport regex ^[A-Z]{2}[0-9]{7}$ at AuthViewModel.swift:348`
- `[HIGH/logic-mismatch]` **Create Pair Debt — 'Saved as a draft' approval alert** — Tapping 'Create Debt' does NOT send it — it saves a DRAFT, then an alert offers 'Send for approval' vs 'Keep as draft', and even after sending, my friend must accept before it's active. Three steps and a counterparty approval to note a 10k IOU is exactly the ceremony I wanted to avoid. The sibling expense sheet, by contrast, just saves and closes.  
  ↳ _evidence:_ `debt_created_draft_title UZ 'Qoralama sifatida saqlandi'; debt_send_for_approval 'Tasdiqlashga yuborish'; approval alert wiring at CreatePairDebtView.swift:219-231. Expense dismisses immediately with no approval (CreatePairExpenseView.swift:280-281)`
- `[HIGH/logic-mismatch]` **New Debt — counterparty picker** — I can't record the loan until my classmate is already a Qarz-Qurs user and in my chats. The picker just tells me to go start a chat / add a contact first — meaning Jasur must install the app and complete phone+OTP+MyID before my 10k can exist anywhere. Both sides doing full KYC for one small IOU is a non-starter among school friends.  
  ↳ _evidence:_ `home_new_debt_no_contacts_desc UZ: 'Qarzning ikki tomoni boʻladi. Avval kontakt bilan chat boshlang, soʻng qarzni shu yerda yozib qoʻying.'`
- `[MEDIUM/comprehension]` **Pair Chat action bar** — Three of the five actions are all 'qarz'-flavoured and blur together for me: 'Qarzni yozib qoʻyish' (Record a Debt), 'Naqd pul qarz soʻrash' (Ask to Borrow Cash), and 'Qarzlaringizni birlashtirish' (Combine What You Owe). I genuinely wasn't sure which one records a loan I already gave versus asks to borrow.  
  ↳ _evidence:_ `menu_new_debt_plain vs menu_borrow_request_plain; the code even flags it — PairChatSections.swift:89-99 comment 'Borrow request is indistinguishable from New Debt for a normal user'`
- `[MEDIUM/cultural-fit]` **Overall vibe (Pair Chat / Chats)** — I wanted something playful for casual classmate money. Instead every screen is a serious green ledger — confirmation dialogs, 'record'/'track' wording, draft/approval flows. There is zero fun: no emoji, no reactions, nothing that makes logging 10k with a friend feel casual.  
  ↳ _evidence:_ `grep of Features/Pairs and Features/Chats for emoji|reaction|sticker|gif returns nothing; action labels are all formal finance verbs (menu_new_debt_plain 'Qarzni yozib qoʻyish')`

**Unmet needs:** A one-tap way to record 'my friend owes ME' without the other person installing the app or approving anything; A lightweight casual/IOU mode that skips MyID face-scan + passport for tiny 5-20k amounts; Any playful element (emoji, reactions, a fun confirmation) — grep of Features/Pairs and Features/Chats finds zero emoji/reaction/sticker code; it's a pure serious ledger

### 13. Rustam, 36 — Freelancer tracking money clients owe him  ·  ★★☆☆☆ (2/5)
_EN · high tech · would NOT recommend · first value: gave up at "Record a Debt" — couldn't express that a client owes me_

**"Polished, but it records who I owe — not who owes me. Wrong tool for chasing clients."**

I freelance and wanted one place to log what clients owe me, with due dates, and nudge the late ones. This app is clean and clearly well-built, but it fights my whole use case. In a 1:1 chat the only "Record a Debt" form says, in bold, "You will owe your partner this amount." There's no direction switch — the creator is always the one who owes. So the app literally won't let me state that a client owes me; I'd be recording the reverse. Then I found the team's own note (DesignReviews/2026-07-25-debt-direction-mismatch.md) admitting the backend actually books the opposite of what that screen promises. For a money ledger, a screen whose text and stored balance disagree is a hard no — I can't trust totals I'd bill against. On top of that, every client has to install this and pass Uzbek MyID face-scan onboarding just to appear as a contact. There are due-date fields (buried under "More Options", YYYY-MM-DD), but no "overdue" state and no reminders — pushes only fire on created/paid events, nothing time-based. No invoice number, no notes worth the name, no export. This is a personal money-between-friends tracker. As professional receivables software it doesn't work, and the direction contradiction actively worries me.

**Friction points:**
- `[BLOCKER/logic-mismatch]` **Create Pair Debt sheet** — I opened the only 'Record a Debt' form in a 1:1 client chat to log an invoice they owe me. The direction is hardcoded to me owing them, with no way to flip it, so I cannot record a receivable at all.  
  ↳ _evidence:_ `"pair_debt_direction" = "You will owe your partner this amount." (Resources/en.lproj/Localizable.strings:1056); CreatePairDebtView.swift:5-6 documents the partner as 'the lender who must accept this debt'`
- `[BLOCKER/trust]` **Create Pair Debt sheet / resulting ledger** — After discovering the label wouldn't let me record what I want, I found the team's own review noting the create screen promises one direction while the backend stores the opposite. For money I'd bill against, a UI that contradicts the stored balance is untrustworthy.  
  ↳ _evidence:_ `DesignReviews/2026-07-25-debt-direction-mismatch.md:47-49 — 'A user who reads "You will owe your partner 100 000" and taps create ends up with a ledger whose first obligation reads "partner owes you 100 000" — reversed from what they were told.'`
- `[HIGH/missing-feature]` **Debt Detail / Activity** — I set a due date expecting the app to flag overdue invoices and remind me to chase clients. Nothing surfaces overdue and no reminder ever fires — statuses are only Open/Settled/Closed/Draft and pushes are event-only.  
  ↳ _evidence:_ `No 'overdue' string exists; obligation statuses are obligation_status_open/settled/obligation_status_closed only; push templates are all event-driven (Localizable.strings:1144-1172); PushNotificationManager.swift:486 only re-presents a received push after 0.1s — no calendar/time trigger anywhere.`
- `[HIGH/cultural-fit]` **Onboarding Step 3/4 (MyID) + New Debt counterparty picker** — To log several client debts I first have to get each client into the app — and each one must pass phone+SMS plus mandatory Uzbek MyID passport face-scan. Most of my clients won't do a state-ID scan just to be in my ledger.  
  ↳ _evidence:_ `auth_verify_with_myid + auth_myid_details_subtitle (Localizable.strings); New Debt picker requires an existing contact: home_new_debt_no_contacts_desc = 'A debt has two sides. Start a chat with a contact first, then record it here.'`
- `[MEDIUM/missing-feature]` **Create Pair Debt sheet** — Even setting direction aside, there's nothing professional here: the amount field placeholder frames it as a personal loan, and there's no invoice number, itemization, or export.  
  ↳ _evidence:_ `"placeholder_borrowed_rent" = "Borrowed for rent" (Localizable.strings:827); form fields are only Title/Amount/Currency/Period/Due date/Mode (CreatePairDebtView.swift:52-132)`
- `[MEDIUM/ui-gap]` **Create Pair Debt sheet** — Due date — the field I care about most — is hidden inside a collapsed 'More Options' disclosure and expects a raw YYYY-MM-DD, so due-date-first entry takes extra taps.  
  ↳ _evidence:_ `dueDate lives inside DisclosureGroup(isExpanded:$showsOptions) (CreatePairDebtView.swift:74-98); placeholder_due_date_format = 'YYYY-MM-DD'`
- `[MEDIUM/comprehension]` **Create Pair Debt → 'Saved as a draft' alert** — I tapped 'Create Debt' assuming it was recorded, but it only saved a draft and then required the client's approval before it counts. Per-invoice, waiting on client acceptance is heavy workflow for simple bookkeeping.  
  ↳ _evidence:_ `debt_created_draft_title = 'Saved as a draft' with 'Send for approval'/'Keep as draft' (CreatePairDebtView.swift:219-231); debt_must_accept_partner = 'Your partner must accept before this debt becomes active.'`

**Unmet needs:** Record a debt owed TO me from the creditor side (an invoice), not just debts where I'm the borrower; Automatic overdue detection and reminders to chase late clients — the whole point of dues tracking; Invoice essentials: invoice/reference number, a real notes/description field, and PDF/CSV export I can send a client; Add a client without forcing them through mandatory Uzbek MyID state-ID face-scan onboarding; A dedicated receivables/clients view separate from personal 'money chats'

### 14. Kamola, 27 — Privacy-conscious, distrusts contact upload  ·  ★★☆☆☆ (2/5)
_RU · high tech · would NOT recommend · first value: reached contacts step in ~3 min (after the MyID wall)_

**"Пропустить контакты можно — но «ничего не покидает телефон» это неправда"**

Я пришла ровно за одним ответом: заставят ли меня отдать телефонную книгу. Хорошая новость — нет. На шаге «Синхронизируйте контакты» есть кнопка «ПIn the code «Пока пропустить», и она реально завершает вход и пускает в приложение без единого контакта. Разрешение на контакты просят только когда я сама жму «Синхронизировать» — просто открыть экран безопасно. Русский перевод живой, с правильными множественными числами. За это уважение.

Но я читаю внимательно. Карточка обещает: «Мы используем номера телефонов только чтобы найти друзей… больше ничего не покидает ваш телефон». Открываю код — и вижу, что при синхронизации на сервер уходит до 500 номеров из моей книжки, в открытом виде (998XXXXXXXXX), без хеширования, POST /contacts/sync. То есть номера моих родных и коллег, которые в приложении даже не зарегистрированы, всё равно улетают к ним. «Больше ничего» — это лукавство: сами номера как раз покидают телефон. Нигде — ни слова о том, хранят ли они несовпавшие номера, и ссылки на политику конфиденциальности в онбординге нет.

И это ещё цветочки. Чтобы вообще дойти до контактов, меня заставили пройти MyID: паспорт, дата рождения и скан лица, без возможности пропустить — ради приложения, которое даже деньги не переводит, а просто считает долги. Для меня это несоразмерно. Долги друзьям я тут вести не доверю.

**Friction points:**
- `[BLOCKER/trust]` **Step 3/4 — MyID Details & Identity Verification** — Before I could even reach the optional contacts step, onboarding forced me through MyID: passport number, date of birth, and a face scan, with no skip button anywhere on the MyID screens. The rationale I read is 'MyID — государственный сервис идентификации Узбекистана… попросит короткое сканирование лица' (Resources/ru.lproj/Localizable.strings:859). For an app that only tracks IOUs and, by its own copy, never moves real money, demanding my government ID and biometrics is wildly disproportionate — a far bigger privacy intrusion than the contacts sync I came to scrutinize.  
  ↳ _evidence:_ `No skip in AuthMyIDDetailsView.swift / AuthVerifyOTPView.swift (grep for skip/Пропустить returned nothing); rationale Resources/ru.lproj/Localizable.strings:859`
- `[HIGH/trust]` **Step 6 — Contacts Sync** — The privacy card promises 'больше ничего не покидает ваш телефон' (nothing else leaves your phone). But syncDeviceContacts enumerates every contact's phone numbers and POSTs up to 500 of them, in plaintext canonical form (998XXXXXXXXX), to /contacts/sync. So the numbers of my friends and family — including people not on the app — absolutely DO leave my phone. 'Nothing ELSE' is weasel wording that reads, to a technical user, as exactly the contact harvesting it pretends not to be.  
  ↳ _evidence:_ `Resources/ru.lproj/Localizable.strings:21 vs ContactsViewModel.swift:124-126 (POST .syncContacts) and :247-251 (enumerate all contact.phoneNumbers); cap 500 at ContactPhoneNormalization.swift:4,90; endpoint '/contacts/sync' APIEndpoints.swift:235`
- `[HIGH/trust]` **Step 6 — Contacts Sync** — There is no statement anywhere in onboarding about data retention — what happens to numbers that don't match a user — and no privacy-policy link on this screen. The only privacy text is the single contact_sync_info line. The 'Политика конфиденциальности' link exists only in Profile, which I can't reach until AFTER I've already signed in and (potentially) synced. So I cannot review the data policy before handing over my address book.  
  ↳ _evidence:_ `Step4ContactsSyncView.swift:53 renders only 'contact_sync_info'; privacy_policy string (Resources/ru.lproj/Localizable.strings:501) is wired only into ProfileView (post-auth)`
- `[MEDIUM/trust]` **Step 6 — Contacts Sync** — Matching is done by uploading raw normalized phone numbers, not hashes. As a developer I know Signal/WhatsApp do private contact discovery (hashing, bloom filters, enclaves). Here the server sees my entire plaintext contact list, so even if I trust the intent, the data model itself exposes my whole social graph.  
  ↳ _evidence:_ `ContactPhoneNormalization.normalize returns plaintext '998XXXXXXXXX' (ContactPhoneNormalization.swift:23-24), sent as SyncContactsRequest{phones:[String]} ContactsViewModel.swift:30,124-126`
- `[MEDIUM/trust]` **Step 6 — Contacts Sync** — On entry the screen auto-calls GET /contacts (fetchContacts) and sets didSyncContacts = !contacts.isEmpty. If the backend already holds matches for me — because someone ELSE uploaded my number, or a prior session — the screen flips straight to the 'synced' state, the 'Пока пропустить' button disappears, and the only forward control becomes 'Continue'/'Re-sync'. My number can already be in their graph through other people's uploads, entirely outside my control.  
  ↳ _evidence:_ `Step4ContactsSyncView.swift:191-196 (loadContactsIfNeeded → fetchContacts; didSyncContacts = !contacts.isEmpty); Skip hidden once hasSyncedContacts, Step4ContactsSyncView.swift:122-128`
- `[LOW/ui-gap]` **Step 6 — Contacts Sync** — Pre-sync, the prominent primary button is 'Синхронизировать контакты' while the privacy-preserving choice 'Пока пропустить' is the de-emphasized secondary button. The safer option is visually the weaker one — a mild nudge toward giving up the address book.  
  ↳ _evidence:_ `Step4ContactsSyncView.swift:112-128 (primary=contacts_sync_button, secondary=skip_for_now)`

**Unmet needs:** A statement of what happens to phone numbers that do NOT match an existing user — are they stored, retained, used to build a social graph, or discarded?; A privacy-policy / data-handling link available DURING onboarding, before I decide to upload my address book (the privacy_policy link only exists in Profile, after auth).; Privacy-preserving contact matching (hashing / bloom filter) instead of uploading raw phone numbers.; A way to use a debt tracker without mandatory state-ID (MyID) passport + face-scan verification.

### 15. Anvar, 50 — Informal moneylender charging interest  ·  ★★☆☆☆ (2/5)
_UZ · med tech · would NOT recommend · first value: gave up at the Record-a-Debt form (~10 min in)_

**"Chiroyli dastur, lekin foizni ham, qarzni to'g'ri tomonga ham yoza olmayman"**

Men odamlarga foiz bilan pul beraman. Bugun 5 000 000 so'm berdim, muddati bilan, ustiga foiz. Menga uchta narsa kerak: asosiy summa, foiz, va kechikkanini ko'rish. Dastur o'zbekcha, chiroyli, MyID bilan pasport tekshiruvi ham bor — bunisi menga yoqdi, ishonch uchun yaxshi. Lekin ish boshlaganimda devorga urildim.

Birinchisi: qarz yozadigan joyda "Bu summani suhbatdoshingizga siz qarz bo'lasiz" deb turibdi. Ya'ni MEN unga qarzdor bo'lib qolaman, aksincha emas! Men pul BERGANMAN. Qarzni faqat qarz oluvchi o'zi yozib, meni tanlashi kerak ekan. Men, pul bergan odam, o'zim yoza olmayman. Bu aqlga sig'maydi.

Ikkinchisi: foiz degan narsa umuman yo'q. Hech qaerda. "Aniq to'lash" rejimi "aynan shu summani qaytarasiz" deydi — men ko'proq qaytarilishini istayman-ku. Summani 5 500 000 deb yozib, farqni yashirishga majburman.

Uchinchisi: "Qoralama sifatida saqlandi", qarz oluvchi qabul qilmasa, hech narsa qolmaydi. Mening dunyomda pul qo'ldan chiqdimi — qarz bor.

Muddat qo'yish bor, lekin kechikkan qarzni qizil bilan ko'rsatmaydi. Menga eng kerakli narsa — kim kechiktirgani — ko'rinmaydi. Do'stlar ovqat pulini bo'lishishi uchun yaxshi dastur. Menikiga emas.

**Friction points:**
- `[BLOCKER/logic-mismatch]` **Create Pair Debt (Record a Debt / Qarz yaratish)** — I opened the debt form in my borrower's chat to record the 5,000,000 I lent him. The fixed footnote says the debt runs FROM me TO him — it records me as the one who owes. The direction is hardcoded and there is no toggle to flip it, so as the lender I cannot originate a record that HE owes ME. The only path is for the borrower to install the app and create the debt himself, naming me.  
  ↳ _evidence:_ `Resources/en.lproj/Localizable.strings:1056 "pair_debt_direction" = "You will owe your partner this amount."; hardcoded label at Features/Pairs/CreatePairDebtView.swift:69; createPairDebt sends no borrowerId (DebtsViewModel.swift:120-158) so the creator is always the borrower`
- `[BLOCKER/missing-feature]` **Create Pair Debt — form + More Options** — I looked through the whole form and expanded More Options: currency, period, due date, and Mode (Collect Only / Repay Exact). There is nowhere to enter a foiz (interest rate). My whole business is principal plus interest. I can only type one flat amount, so I'd have to bake the interest into the amount and lie in the title, losing the breakdown I actually need to track.  
  ↳ _evidence:_ `Models/Obligation.swift:42-66 Debt struct has title, amount, dueDate, mode — no interest/rate field (only fxRate at :759 for currency conversion); repo-wide grep for interest/foiz/процент returns nothing`
- `[HIGH/ui-gap]` **Debt Detail (Qarz tafsilotlari)** — The one thing I care about most is which loans are late. The backend already sends an overdue bucket, and the app reads it into the debt snapshot — but it never displays it. I only see a plain 'Muddat' (due date) fact row and have to compare dates in my head. There is no red 'overdue/late' flag anywhere.  
  ↳ _evidence:_ `Debt.overdue / OverdueMetadata exists (Models/Obligation.swift:52, 393) and is carried into DebtDetailSnapshot.overdueBucket (Features/Debts/DebtDetailSupport.swift:114,153), but grep finds zero rendering of overdueBucket/overdue in DebtDetailSections.swift, DebtDetailView.swift, Home or Activity; due date only shown as a fact row at DebtDetailSections.swift:300`
- `[HIGH/trust]` **Create Pair Debt — 'Saved as a draft' approval alert** — After I tap Create, the debt is only a draft and a message says it becomes real only after the other person accepts. If my borrower simply never taps Accept, there is no record of my 5 million at all. For a moneylender the debt exists the moment cash leaves my hand — waiting on the borrower's approval to make it 'real' is backwards and risky.  
  ↳ _evidence:_ `Resources/uz.lproj/Localizable.strings:1111 "debt_created_draft_title" = "Qoralama sifatida saqlandi"; :1125 "debt_must_accept_partner" = "Qarz kuchga kirishi uchun suhbatdoshingiz uni qabul qilishi kerak."; flow at CreatePairDebtView.swift:219-231`
- `[HIGH/cultural-fit]` **Onboarding (MyID) + New Debt counterparty picker** — To put a debt on someone, that person must already be a Qarz-Qurs user (the picker lists existing chats; 'Someone else' just sends me off to invite them). And joining requires a mandatory MyID passport face scan. Many of the people I lend to informally will never install an app and pass a state passport face-scan just to owe me money. So most of my real book can't be recorded here at all.  
  ↳ _evidence:_ `Mandatory phone+MyID passport onboarding (Auth Step 3/4, AuthMyIDDetailsView.swift / AuthVerifyOTPView.swift — no account without an Uzbek passport); New Debt picker requires an existing pair or routes to invite (Features/Home/HomeViewSections.swift:425-434)`
- `[MEDIUM/comprehension]` **Create Pair Debt — Mode (More Options)** — The Mode choice is 'Faqat yig'ish' vs 'Aniq to'lash' — settlement jargon that doesn't map to lending at interest. 'Aniq to'lash' even explains 'you return exactly this amount', which directly contradicts what I do: I expect MORE back than I gave. Neither option fits an interest loan.  
  ↳ _evidence:_ `Resources/en.lproj/Localizable.strings:1200 "debt_mode_repay_exact_desc" = "You return exactly this amount, and every repayment is confirmed until it is settled."; modes at Models/Obligation.swift:6-9`

**Unmet needs:** Recording interest / foiz on a loan (principal + interest + total); Originating a loan as the LENDER (record that someone owes me, not that I owe them); Overdue / late highlighting so I can see which loans have passed their due date; Penalty or rollover on an overdue loan; A loan that is real the moment cash leaves my hand, without the borrower having to tap Accept in an app

### 16. Zarina, 23 — Recording wedding gifts received (to'yona)  ·  ★★☆☆☆ (2/5)
_UZ · med tech · would NOT recommend · first value: 10+ min, then blocked at first guest_

**"Chiroyli, o'zbekcha — lekin to'yonani qarz deb yozadi, mehmonlarim esa ilovada yo'q"**

Men to'yimda kim qancha to'yona berganini yozib qo'ymoqchi edim — xolam, ammam, qo'shnilar — keyin ularning to'yida qaytarish uchun. Onasi aytgan "to'y daftari"ning telefondagi ko'rinishi bo'lsa, deb umid qildim. Til bo'yicha zo'r: hamma narsa toza o'zbekchada, som ham to'g'ri ko'rsatiladi, tiyinsiz. MyID orqali kirish ishonch beradi, o'zim pasportim borligi uchun bemalol o'tdim.

Lekin ilova hamma narsani "qarz" deb ataydi. Bosh sahifada "Siz to'lashingiz kerak" deb turadi, tugma "Yangi qarz", "Qarzni yozib qo'yish". To'yona qarz emas-ku! Xolam menga sovg'a berdi, men unga "qarzdorman" deb yozsam, uyalaman. Yomoni — men bir summani yozsam, u "qoralama" bo'lib qoladi va xolam telefonida "qabul qiling" degan so'rov chiqadi. 65 yoshli xolamga qarz tasdiqlash so'rovi yuborish — bu mumkin emas.

Eng katta muammo: mehmonni yozish uchun u ham ilovada ro'yxatdan o'tgan, MyID qilgan bo'lishi kerak. Menda 150 dan ortiq mehmon, ko'pchiligi keksa. Ularning hech biri fintech ilovaga yuzini skanerlab kirmaydi. Ya'ni daftarimga birorta odamni yoza olmayman. "Boshqa birov" tugmasi meni faqat taklif yuborishga olib boradi.

Chiroyli qilingan, o'zbekchasi ajoyib — lekin menga kerak bo'lgan ish uchun umuman yaramaydi.

**Friction points:**
- `[BLOCKER/cultural-fit]` **Home / New Debt (core action)** — I want to log a wedding gift (to'yona), but the whole app calls it 'qarz' (debt/loan). The Home hero says 'Siz to'lashingiz kerak' (You must pay), the button is 'Yangi qarz' (New debt), and the empty-state action is 'Qarzni yozib qo'yish' (Record a debt). A gift is not a loan; recording my aunt's to'yona as a debt feels wrong and, toward elders, shameful.  
  ↳ _evidence:_ `uz.lproj: home_balance_payable="Siz to'lashingiz kerak" (line 312), new_debt_title="Yangi qarz" (line 265), home_record_first_debt="Qarzni yozib qo'yish" (line 1272)`
- `[BLOCKER/missing-feature]` **New Debt — counterparty picker** — I can only pick people who are already Qarz-Qurs users. My 150 wedding guests — mostly older relatives — are not on the app. Tapping the only other option just tells me a debt has two sides and pushes me to start a chat / invite them. I literally cannot add a single guest to my ledger.  
  ↳ _evidence:_ `HomeViewSections.swift:448-456 empty picker only offers 'start_chat_button'; home_new_debt_no_contacts_desc="Qarzning ikki tomoni bo'ladi. Avval kontakt bilan chat boshlang..." (uz:1274); Contact model requires a user id (ContactsViewModel.swift:7-18)`
- `[BLOCKER/logic-mismatch]` **Create Pair Debt — 'Saved as a draft' approval alert** — After I fill in an amount, it only saves a DRAFT and asks to 'Send for approval', warning that the other person must accept before it becomes active. So my aunt would get a 'debt — accept?' request on her phone. Sending elders an approval request over a wedding gift is unthinkable in my culture.  
  ↳ _evidence:_ `CreatePairDebtView.swift:228-240; uz debt_created_draft_title="Qoralama sifatida saqlandi" (1111), debt_send_for_approval="Tasdiqlashga yuborish" (1112), debt_must_accept_named="Qarz kuchga kirishi uchun %@ uni qabul qilishi kerak." (1116)`
- `[HIGH/logic-mismatch]` **Create Pair Debt sheet** — The direction is fixed to 'Bu summani suhbatdoshingizga siz qarz bo'lasiz' (You will owe your partner this amount). But at my wedding the gift went the other way — they gave ME money. I can't naturally express 'X gave me a gift', only 'I owe them'. And the default mode is the strictest one, 'Aniq to'lash' (Repay Exact), which says I must return exactly this amount and every payment is confirmed until settled.  
  ↳ _evidence:_ `pair_debt_direction="Bu summani suhbatdoshingizga siz qarz bo'lasiz." (uz:1056); default mode .repayExact in CreatePairDebtDraft (CreateDebtSupport.swift:166); debt_mode_repay_exact_desc="Aynan shu summani qaytarasiz va har bir to'lov to'liq yopilgunicha tasdiqlanadi." (uz:1200)`
- `[HIGH/trust]` **Onboarding — Step 3/4 MyID** — Even to keep my own private wedding notebook I had to pass a state passport + date-of-birth match and a face scan. I could do it, but the moment I realized every single guest would also need to do this to appear in my ledger, the app became unusable for the one thing I opened it for.  
  ↳ _evidence:_ `auth_myid_details_rationale="MyID — O'zbekistonning davlat identifikatsiya xizmati... qisqa yuz skanerini so'raydi" (uz:1075); passport format enforced 'AD1234567' (auth_passport_format_error uz:64); MyID steps are non-skippable per the flow`
- `[MEDIUM/comprehension]` **Create Pair Debt — More Options** — The only mode that fits a gift — 'Faqat yig'ish' (Collect Only): 'track what was given; no exact repayment required' — is hidden inside a 'More Options' section that is collapsed by default, under a screen titled 'Yangi qarz'. I would never have found it, and the label is still accounting jargon, not 'gift'.  
  ↳ _evidence:_ `CreatePairDebtView.swift:82 DisclosureGroup with showsOptions=false default; debt_mode_collect_only_desc="Qarz beruvchilar faqat bergan summani qayd etadi; aniq qaytarish talab qilinmaydi." (uz:1199)`
- `[MEDIUM/missing-feature]` **Create Pair Debt sheet** — There's nowhere to write what the gift actually was. A real to'y daftari records 'gold ring', 'from father's side', 'came with her husband'. The plain debt form only has Title, Amount, Currency, Period, Due date, Mode — no free note or category.  
  ↳ _evidence:_ `CreatePairDebtDraft has only title/amount/currencyCode/period/dueDate/mode (CreateDebtSupport.swift:161-166); no note key exists in strings`
- `[MEDIUM/cultural-fit]` **Home / Activity rows** — Because a gift I recorded shows as something I must settle, the rows offer 'Hozir to'lash' (Pay Now) and the debt form pushes a due date. It nags me to 'pay back' a warm social gift as if it were an overdue bill, with cold money-app pressure.  
  ↳ _evidence:_ `button_pay_now="Hozir to'lash" (uz:552); AppDueDateField in the debt sheet (CreatePairDebtView.swift:102)`

**Unmet needs:** Recording a gift/to'yona against someone who is NOT an app user (free-text name + amount); A gift/reciprocity framing instead of debt/loan (qarz) framing; Bulk entry for a ~150-person wedding guest list; A private ledger that does not require the other side to accept anything; A note/category per entry (e.g. 'gold ring', 'from mother's side'); A 'reciprocate at their to'y' reminder rather than a 'pay by due date' nag

### 17. Doniyor, 34 — The friend who always fronts money  ·  ★★☆☆☆ (2/5)
_UZ/RU · high tech · would NOT recommend · first value: 10+ min (MyID passport face-scan gate)_

**"Beautiful ledger, but it can't chase anyone — and I'm always the one owed"**

Men doim do'stlarga pul beraman — I'm the guy who fronts money for the whole group. So I opened this to do two things: reconcile everyone in one go, and poke the people who owe me. The build quality is real — chat-per-friend is intuitive, the push notifications are proper and even come in Russian/Uzbek, and I respect that it's honest it never moves real money. But here's my problem. "Pay All" only exists when *I* owe. On the "You are owed" side (where I live) there's no "Collect all", no settle-all-incoming, nothing — the rows are just text I can stare at. Worse, I literally cannot record that Rustam paid me 500k. Only the debtor can record the cash handover; I just wait and confirm. And there is no reminder, no nudge, no "poke this person" button anywhere in the app. So to actually get my money I still open Telegram and chase them one by one, exactly like before. Even the "Pay All" I'd use makes me pick one chat at a time — "Which chat do you want to settle?" — that's not "all". For a lender this is a passive notebook, not a collections tool. Chiroyli, lekin menga foydasi kam. I'll keep tracking a couple of big loans here, but I can't push the group onto it — half of them won't even pass the MyID passport scan.

**Friction points:**
- `[BLOCKER/missing-feature]` **Home / Balance List (You are owed)** — My whole reason for installing this is to nudge the friends who owe me. There is no reminder, nudge, or 'poke' anywhere — I searched the entire app experience and every screen only shows or records; nothing lets me prompt a debtor. I still have to chase in Telegram.  
  ↳ _evidence:_ `grep for 'remind'/'nudge' across Features/ and all Localizable.strings returns zero hits; only reactive server push exists (Core/PushNotificationManager.swift)`
- `[HIGH/logic-mismatch]` **Balance List — Pay tile vs Receive tile** — As the person who's always owed, I expected a 'settle everyone' action. But 'Pay All' only ever appears on the money-I-owe side. On 'You are owed' the button is simply absent — the headline reconcile feature is invisible to a creditor.  
  ↳ _evidence:_ `BalanceListSupport.swift:68 `guard type == .pay else { return [] }` in payAllScopeOptions; BalancePayAllButton only shown `if type == .pay, canPayAll` (BalanceListView.swift:101)`
- `[HIGH/logic-mismatch]` **Balance List (You are owed) rows / Debt Detail** — A friend handed me cash back and I wanted to log it. I can't. Receive rows have no action button, and the pay sheet is always 'You hand over the cash' — outgoing only. Reconciliation is fully hostage to the debtor opening the app and recording it themselves.  
  ↳ _evidence:_ `BalanceListView.swift:202 `onPayNow: type == .pay ? { quickPay(from: item) } : nil` (receive rows get nil action); PayFlowInputCards.swift:3 'records a cash handover that the receiver still has to confirm'`
- `[MEDIUM/comprehension]` **Pay All — scope confirmation dialog** — Even the Pay All I could use (when I owe a few people) doesn't pay all — it makes me choose one chat. The label promises a batch action but delivers one-scope-at-a-time, so I tap through each person anyway.  
  ↳ _evidence:_ `select_scope_to_pay_all = "Which chat do you want to settle?" (Localizable.strings:763); BalanceListView.swift:236-241 opens a per-scope picker when >1 scope`
- `[MEDIUM/missing-feature]` **Home / Activity** — I set due dates on the bigger loans expecting the app to flag them when they go late. Nothing ever surfaces an overdue item or reminds either side — due dates are write-only decoration.  
  ↳ _evidence:_ `grep for 'overdue'/'dueDate'/'due_date' across Features/Home, Features/Activity, Features/Chats returns no hits`
- `[MEDIUM/cultural-fit]` **Onboarding — MyID passport face scan** — My use case needs the whole friend group on the app so I can track them. But onboarding forces a mandatory MyID passport (2 letters + 7 digits) and face scan — half my casual-debtor friends won't bother, so I can't even record them here.  
  ↳ _evidence:_ `AuthMyIDDetailsView requires passport 'AD1234567' + DOB and a MyID face scan; there is no email/password or lightweight path (auth cluster has only phone+MyID)`
- `[LOW/ui-gap]` **Home — Recent Activity amounts** — Scanning a dozen balances fast, I can't tell owed-to-me from I-owe by the number — amounts are all in the same plain ink, direction is only in the small subtitle text.  
  ↳ _evidence:_ `Per HomeViewSections.swift:614-623 amounts render obligation.amount in plain primary ink with direction kept only in subtitle/VoiceOver`

**Unmet needs:** A way to remind/nudge a debtor to pay me back (reminders don't exist anywhere in the app); A 'Collect All' / settle-all-incoming action for a creditor, mirroring Pay All; Ability to record that someone paid ME back, instead of waiting on the debtor to record it; Overdue flagging — I set due dates but nothing ever marks a debt late or alerts anyone; A true one-tap reconcile across all my chats, not one chat at a time

### 18. Mavluda, 60 — Retiree, low literacy  ·  ★★☆☆☆ (2/5)
_UZ · very-low tech · would NOT recommend · first value: gave up at onboarding (MyID passport step) — needed a family member_

**"Kartinkalar yaxshi, lekin ochib ham ololmadim — juda ko'p yozuv"**

Nabiram telefonimga o'rnatib berdi. Ochsam, chiroyli yashil belgi aylanib chiqadi, buni yoqtirdim. Telefon raqamimni kiritdim, SMS keldi, raqamlarni terdim — buni uddaladim, raqamlar katta va aniq. Keyin bir varaq chiqdi: pasport raqamini "AD1234567" deb yozing, tug'ilgan kunni "DD.MM.YYYY" deb yozing, pastda uzun-uzun shartlarni o'qib "qabul qilaman"ni bosing, keyin yuzimni kameraga tuting. Men buni o'zim qila olmadim. Pasportimdagi lotin harflarni qayerdan topaman, qaysi biri? Xato yozsam qizil yozuv chiqadi. Nabiramni chaqirdim, u qildi. Yolg'iz odam bunga kira olmaydi.

Ichkariga kirgach ham menga qiyin. Pastdagi rasmchalar — uy, gaplashish, soat, odam — yaxshi, ularni tushunaman. Lekin pul qayerda? Hammasi bir xil qora raqam, bir xil yashil karta. Kimdan qarz olganman, kimga berganman — rangidan bilib bo'lmaydi. Faqat "olishingiz kerak" va "to'lashingiz kerak" deb yozilgan, ikkalasi bir-biriga o'xshaydi, ko'zim ilg'amaydi. Men kimga qancha bergan bo'lsam, shuni yozmoqchiman — lekin "yangi qarz"da faqat "men to'layman" deb turadi.

Rost gap: raqamlar chiroyli, soʻm yozilgani ham yaxshi. Lekin men uchun juda ko'p o'qish bor. Bolalarim yordamsiz ishlatolmayman.

**Friction points:**
- `[BLOCKER/comprehension]` **Step 3 — MyID Details & Legal Consent** — To even open the app I have to type my passport as 'AD1234567' (two Latin letters plus seven numbers), type my birthday as 'DD.MM.YYYY', read a wall of legal text and tick a box, then hold my face to the camera. Every single one of these is reading and exact typing — the thing I am worst at. If I get one letter wrong a red line appears. There is no way to look around the app first without doing all this.  
  ↳ _evidence:_ `AuthMyIDDetailsView.swift:78 prompt 'AD1234567'; :64 prompt 'DD.MM.YYYY'; :106 legal acceptance Toggle; auth_passport_format_error = 'Ikki lotin harfi va yetti raqam kiriting, masalan AD1234567.'`
- `[HIGH/cultural-fit]` **Pre-sign-in Language Menu / whole app** — The Uzbek is written in Latin letters with the little curls (oʻ, gʻ) — 'oʻtkazib', 'toʻlashingiz'. I learned to read in the old Cyrillic alphabet. My eye trips on every word. There is Russian too, but that is also Cyrillic-hard for me and it is a different language. There is no Uzbek-in-Cyrillic anywhere.  
  ↳ _evidence:_ `Core/LocalizationManager.swift:62-65 only .english/.uzbek/.russian; uz.lproj strings are Latin script (e.g. 'Hozircha oʻtkazib yuborish', 'Siz toʻlashingiz kerak')`
- `[HIGH/accessibility]` **Home (hero + Recent Activity)** — I read numbers, not sentences, and I go by colour. But here every amount is the same black number, and the big card at the top is green whether the money is coming to me or going out of me. Nothing turns red when I owe. So I cannot tell 'good money' from 'bad money' at a glance — I have to read the words, which is exactly what I can't do quickly.  
  ↳ _evidence:_ `HomeViewSections.swift:669-671 comment 'Direction stays in the detail line ("You owe X" / "X owes you") ... not in a second colour language'; hero polarity drawn in AppColors.onPrimary (HomeViewSections.swift:54) instead of its own red/green .color defined but unused at HomeViewSupport.swift:140-149`
- `[MEDIUM/comprehension]` **Home hero balance** — The only thing telling me which way the money goes are the phrases 'Siz olishingiz kerak' and 'Siz toʻlashingiz kerak' — they look almost the same, they differ only in the middle of a long word — and a tiny white arrow inside a circle. For someone who reads slowly, a down-left arrow and an up-right arrow both look like 'an arrow' and both are white on green.  
  ↳ _evidence:_ `home_balance_receivable = 'Siz olishingiz kerak' vs home_balance_payable = 'Siz toʻlashingiz kerak'; glyphs arrow.down.left.circle.fill vs arrow.up.right.circle.fill in HomeViewSupport.swift:129-138`
- `[MEDIUM/logic-mismatch]` **Payment flow — Details / Review** — I tapped 'Hozir toʻlash' (Pay now) thinking I would settle it. Instead a page opened called 'Naqd toʻlovni qayd etish' (Record cash payment) saying I hand the cash over in person and the other person must confirm it in the app before the balance closes. My neighbour does not have this app. So I press pay, but nothing is really settled until she confirms — I don't understand why my own record isn't enough.  
  ↳ _evidence:_ `button_pay_now = 'Hozir toʻlash' but the commit button is pay_action_record_cash_payment = 'Naqd toʻlovni qayd etish'; pay_next_step_confirm = 'Qabul qiluvchi buni ilovada tasdiqlaydi.'; pay_cash_confirmation_desc requires receiver confirmation`
- `[MEDIUM/logic-mismatch]` **Create Pair Debt sheet** — The whole reason I want this app is to remember money I LENT to my children and neighbours. But 'Yangi qarz' only lets me say I owe my partner — it says fixed 'you will owe your partner this amount'. I cannot write down that someone owes ME. For an old woman who lends, not borrows, this is backwards.  
  ↳ _evidence:_ `CreatePairDebtView.swift:69 hardcoded footnote 'You will owe your partner this amount.' (uz: 'Bu summani hamkoringizga qarzdor bo'lasiz'); partner is always the accepting lender (CreatePairDebtView.swift:5)`
- `[LOW/localization]` **Create forms / amount labels** — In some places the money says 'soʻm', which I know well. In other places it says 'UZS' — those Latin letters mean nothing to me. Same money, two names.  
  ↳ _evidence:_ `currency_symbol_uzs = 'soʻm' but amount_uzs = 'Summa (UZS)', planned_amount = 'Rejalashtirilgan summa (UZS)', label_amount_uzs = 'Miqdor (UZS)'`

**Unmet needs:** An assisted or family-completed way to get past the MyID passport/face-scan wall — a low-literacy 60-year-old cannot type a Latin passport series and DD.MM.YYYY birthdate and read legal terms alone; Uzbek in Cyrillic script for the older generation; Colour-coded amounts (red = I owe, green = owed to me) so direction is readable without words; A simple 'I lent / I borrowed' choice so a lender can record money owed to her; Bigger, picture-based cues and less reading for critical actions

### 21. Farrukh, 42 — Rural farmer, seasonal loan, 2G  ·  ★★☆☆☆ (2/5)
_UZ · low tech · would NOT recommend · first value: gave up at onboarding (MyID face scan on 2G)_

**"Uzbek tili yaxshi, lekin dalada ishlamaydi — yuz skaneri va internet talab qiladi"**

Men urug' likka pul olmoqchiman, kuzda hosildan keyin qaytaraman. Bitta qarz — o'zim uchun yozib qo'yay dedim. Til yaxshi, hammasi o'zbekcha, buni tan olaman — "Telefon raqamingizni kiriting", "Qarzni yozib qo'yish", hatto internet yo'qligi ham chiroyli yozilgan: "Internet aloqasi yo'q. Tarmoqni tekshirib, qayta urinib ko'ring." Bu kam uchraydi, rahmat.

Lekin ichkariga kira olmadim. Boshidan yuz skaneri (MyID) va pasport majbur. Telefon bilan oddiy kirish yo'q — men dalada, ustunda bitta chiziq zo'rg'a bor, yuzimni videoga tushirib yuborolmayman. Pasport raqamini ham har doim yonimda saqlamayman. Shu joyda to'xtadim.

Aytaylik kirdim ham — qarzni kimga yozaman? Dastur "avval kontakt bilan chat boshlang" deydi. Menga urug' bergan qo'shnim bu dasturda yo'q, u ham yuz skaneridan o'tmaydi. Ya'ni o'z qarzimni o'zim yozib qo'yolmayman, u kishi telefonidan "qabul qildim" bosishi kerak ekan. Qarz men bilan hosilim orasidagi ish, boshqaning telefoniga bog'liq bo'lmasligi kerak.

Eng yomoni — internet o'chsa, hech narsa ko'rinmaydi. Kechagi qarzim ham. Signal zaif bo'lsa, aylanaverib turadi, keyin xato beradi. Menga oflayn daftar kerak edi, bu esa doim internet so'raydigan dastur.

**Friction points:**
- `[BLOCKER/missing-feature]` **Step 3/4 — MyID Details & Identity Verification** — Ro'yxatdan o'tish uchun SMS kodidan keyin majburiy yuz skaneri (MyID) va o'zbek pasporti (AD1234567) + tug'ilgan sana talab qilinadi. Telefon-only yoki skanersiz yo'l umuman yo'q. Men zaif 2G da yuzimni videoga skanerlab yubora olmayman, va pasportim doim yonimda emas. Bu butun dasturni yopib qo'yadi.  
  ↳ _evidence:_ `grep for skipMyID/bypassMyID/phoneOnly in Features/Auth/*.swift returns nothing (no bypass path); auth_myid_details_rationale = 'MyID — O'zbekistonning davlat identifikatsiya xizmati... qisqa yuz skanerini so'raydi'`
- `[BLOCKER/missing-feature]` **App Root / Home (all data screens)** — Internet yo'q bo'lsa hech narsa ko'rinmaydi — na balans, na kechagi qarzim, na chat tarixi. Hamma ekran har safar tarmoqdan yuklaydi. Signalsiz dala uchun dastur bo'sh devor. Menga oflayn daftar kerak edi.  
  ↳ _evidence:_ `grep for URLCache/CoreData/persist/offline-queue across Core, Models, App returns nothing; APIClient.swift:33-34 uses `URLSession.shared.data(for: request)` with no cache; every ViewModel fetches fresh`
- `[HIGH/performance]` **Home / any first load on 2G** — Zaif 2G da har bir so'rov 60 soniyagacha aylanadi, keyin xato beradi. Home bir necha marta yuklaydi (balans, chatlar, faoliyat), demak spinner 'abadiy' turgandek tuyuladi. Bu mening eng qo'rqadigan holatim edi.  
  ↳ _evidence:_ `APIClient.swift:31-38 and :164 — URLRequest created with no timeoutInterval override, so it uses the default 60s per request; no shorter timeout for slow-network users`
- `[HIGH/logic-mismatch]` **New Debt — counterparty picker sheet** — Qarzni yozish uchun avval qarz beruvchini kontakt/pair sifatida tanlashim kerak. 'Boshqa odam' bossam, meni Kontaktlarga olib boradi va uni taklif qilishni so'raydi. Qo'shnim dasturda yo'q va yuz skaneridan o'tmaydi — shuning uchun 'Akmalga urug' uchun 2 000 000 qarzman' deb oddiy yozib qo'yolmayman.  
  ↳ _evidence:_ `home_new_debt_no_contacts_desc = 'Qarzning ikki tomoni bo'ladi. Avval kontakt bilan chat boshlang, so'ng qarzni shu yerda yozib qo'ying.'; home_new_debt_other_person = 'Boshqa odam' routes to ContactsView (HomeViewSections.swift:425-434)`
- `[HIGH/logic-mismatch]` **Create Pair Debt — 'Saved as a draft' approval alert** — 'Qarz yaratish' bossam, u faqat qoralama bo'lib qoladi va qarz beruvchi telefonidan 'qabul qildim' bosmaguncha kuchga kirmaydi. Bu mening hosilim haqidagi qarzim — nega boshqaning tugma bosishini kutishim kerak? Qo'shnim internetga ulanmasa, qarz hech qachon 'faol' bo'lmaydi.  
  ↳ _evidence:_ `debt_created_draft_title = 'Qoralama sifatida saqlandi'; debt_must_accept_partner = 'Qarz kuchga kirishi uchun suhbatdoshingiz uni qabul qilishi kerak.' (CreatePairDebtView.swift:219-231)`
- `[MEDIUM/trust]` **Auth Flow — verification restart on kill** — Zaif 2G da dastur o'rtada uzilib qolsa, qayta ochganda hammasi boshidan boshlanadi — 1-qadamga qaytadi. Har safar telefon, SMS, skanerni qaytadan qilishim juda charchatadi.  
  ↳ _evidence:_ `auth_verification_restarted = 'Xavfsizlik uchun tekshiruv boshidan boshlanadi. Raqamingizni qayta kiritsangiz bo'ladi.' (Steps 1-4 not resumable per flow)`
- `[MEDIUM/logic-mismatch]` **Step 2 — SMS Code (OTP)** — 2G da SMS kechikib keladi. Kod muddati tugab qolishi mumkin ('Kod muddati tugadi. Yangisini so'rang.') va qayta yuborish uchun 60 soniya kutishim kerak. Sekin tarmoqda bu aylanma tuzoq bo'ladi.  
  ↳ _evidence:_ `AuthViewModel.swift:389 `resendAvailableAt = Date().addingTimeInterval(60)`; resend_code_in = 'Qayta yuborish: %d soniya'; auth_code_expired = 'Kod muddati tugadi. Yangisini so'rang.'`
- `[MEDIUM/comprehension]` **Create Pair Debt — More Options (period + due date)** — 6 oylik mavsumiy qarz uchun ikkita alohida joy bor: 'Davr' (erkin matn, '3 oy') va alohida 'To'lov muddati' sana tugmasi — ikkalasi ham 'Ko'proq sozlamalar' ichida yashiringan va ikkalasi ham majburiy emas. Qaysi birini to'ldirishni va umuman ular biror narsaga ta'sir qiladimi bilmayman.  
  ↳ _evidence:_ `CreatePairDebtView.swift:96-106 shows both `label_period` (placeholder '3 oy') and AppDueDateField inside a collapsed DisclosureGroup; isFormValid (CreateDebtSupport.swift) requires only title + amount`
- `[LOW/comprehension]` **Create Pair Debt — Mode (Collect Only / Repay Exact)** — 'Faqat yig'ish' va 'Aniq to'lash' — bitta oddiy qarz uchun menga keraksiz atamalar. Tushuntirish bor, lekin baribir ortiqcha. Yaxshiyamki 'Ko'proq sozlamalar' ichida yashiringan.  
  ↳ _evidence:_ `debt_mode_collect_only = 'Faqat yig'ish'; debt_mode_repay_exact = 'Aniq to'lash'; default is .repayExact (CreateDebtSupport.swift CreatePairDebtDraft.mode)`

**Unmet needs:** Yuz skanersiz / pasportsiz oddiy telefon bilan ro'yxatdan o'tish (MyID majburiy, chetlab o'tish yo'li yo'q); Internetsiz ishlash — qarzni oflayn yozib, keyin sinxronlash; hozir hech narsa saqlanmaydi; Qarz beruvchi dasturda bo'lmasa ham bitta shaxsiy qarzni yozib qo'yish; Zaif 2G da tez ishlash — 60 soniya kutmasdan; Bitta uzoq muddatli (6 oy) qarzni sodda ko'rinishda kuzatish

### 24. Nodira, 35 — Manages a web of debts, wants netting  ·  ★★☆☆☆ (2/5)
_RU · high tech · would NOT recommend · first value: 10+ min, then realized no netting exists_

**"Аккуратный учёт долгов 1-на-1, но это не Splitwise — цикл долгов оно не свернёт"**

Я веду целую паутину долгов между роднёй: Азиз должен мне, я должна Беку, Бек должен Азизу. Пришла сюда ровно за одним — чтобы приложение свернуло этот круг, как делает Splitwise («simplify debts»). Его тут просто нет. Единственное «Объединить ваши долги» работает только внутри одного чата и только в одну сторону: «Все ваши открытые долги в этом чате будут объединены в одну сумму» — и появляется, только когда должна я. Свести Азиз→я→Бек→Азиз невозможно, каждую пару надо гасить вручную.

Хуже: я вообще не могу записать, что кто-то должен МНЕ. В долге по паре жёстко написано «Вы будете должны эту сумму собеседнику», а в группе я всегда заёмщик. Чтобы «Азиз должен мне», я должна ждать, пока он сам заведёт долг — а для этого он обязан пройти MyID со сканом лица по узбекскому паспорту. Половина моей родни это делать не станет.

В группе тоже нет матрицы «кто кому должен» — только «Вы должны в этой группе». Русский перевод, честно, отличный, интерфейс аккуратный, шаг черновик→подтверждение внушает доверие. Но для моей задачи это дорогой блокнот на двоих, а не нетинг. Технически сделано хорошо, по сути — не то.

**Friction points:**
- `[BLOCKER/missing-feature]` **Combine What You Owe (Consolidation) / whole app** — I came specifically to net a debt cycle across three relatives. There is no debt-simplification anywhere. The only consolidation endpoints are pair-scoped (.pairConsolidationPreview / .pairConsolidations) and the feature literally says it only merges debts 'in this chat'.  
  ↳ _evidence:_ `desc_consolidate_plain = "All open debts you owe in this chat will be combined into a single amount."; PairDetailViewModel.swift:531-551 (pair-only endpoints)`
- `[BLOCKER/logic-mismatch]` **Create Pair Debt / Create Debt (group)** — I cannot record that a relative owes me. The pair debt sheet fixes the direction to me-owes, and the group debt always assigns me as borrower. As the family lender this is exactly backwards for most of my entries.  
  ↳ _evidence:_ `pair_debt_direction = "You will owe your partner this amount."; CreateDebtView.swift:346 borrowerId = appState.currentUser?.id`
- `[HIGH/logic-mismatch]` **Pair Chat — Combine What You Owe** — Even the single-pair consolidation only combines what I owe and only shows up when my net is negative. It cannot combine what is owed to me, and it never crosses people, so it does nothing for a mutual web of debts.  
  ↳ _evidence:_ `PairChatView.swift:582-586 canCurrentUserConsolidate requires pairNetAmount < 0; consolidation_direction copy is one-directional`
- `[HIGH/missing-feature]` **Group Info / Profile** — A group only shows 'Your Net Position'. The member list shows names and roles but no balance, so I can never see who-owes-whom inside the family group — the exact picture I need to reason about a cycle.  
  ↳ _evidence:_ `GroupDetailSupport.swift netDirectionText = label_you_owe_group/label_group_owes_you (self only); GroupDetailSections.swift:344-347 member row renders only displayName + roleText`
- `[HIGH/cultural-fit]` **Onboarding — Step 3/4 MyID** — Every counterparty must complete a mandatory MyID face scan matched to an Uzbek passport, with no skip. To model my debt web, all my relatives (some elderly, some abroad) must pass state-ID verification just to appear — most simply won't, so the ledger can never be complete.  
  ↳ _evidence:_ `auth_myid_details_rationale = "MyID is Uzbekistan’s state identity service ... asks for a short face scan"; auth_passport_format_error requires 'two Latin letters and seven digits'; no skip control in AuthMyIDDetailsView/AuthVerifyOTPView`
- `[MEDIUM/comprehension]` **Balance List — Pay All** — 'Pay All' asks 'Which chat do you want to settle?' and settles one scope at a time, paying only my debts. Coming from Splitwise I expected one 'settle up' that clears the mutual balances; instead it is per-relationship and never nets.  
  ↳ _evidence:_ `select_scope_to_pay_all = "Which chat do you want to settle?"; BalanceListView.swift:244 openPayAll(for scope) pays a single ScopeContext`

**Unmet needs:** Multi-party debt simplification / netting of a cycle (A owes B, B owes C, C owes A); A single 'settle up' that clears the whole web at once; Ability to record that someone owes ME as a debt from my side; A group view of who-owes-whom across all members, not just my own net

### 26. Barno, 31 — Falling out with a friend over money  ·  ★★☆☆☆ (2/5)
_UZ/RU · med tech · would NOT recommend · first value: balance visible in ~2 min; never reached an exit or proof_

**"It remembers the debt beautifully — but there's no door marked "exit""**

I came here for one thing: close this debt with a person I no longer want in my life, get something that proves it, and be done. The chat is clean, the balance card tells me exactly who owes whom, and — thank God — it's fully in Russian and Uzbek, even the scary parts. But the app assumes every relationship is a friendship you keep. On her chat there's only a little person icon at the top; I tapped it hoping for "block" or "leave" or at least "archive," and it's just her name, phone, and the balance. Nothing. Groups can be archived and left, a person cannot. So I'm stuck seeing her forever. Worse: to "close" it I tap Pay, and the screen renames itself to "Record cash payment" and tells me "The balance updates once they confirm." She can also just Dispute it. Someone I'm fighting with will never tap Confirm — so the balance sits "Cash confirmation pending" with no way for me to force it closed or write it off. The only true exit is Delete Account, which erases MY history (the opposite of proof) and is even blocked until she confirms. I can't export just her ledger as evidence either. Honest app, good translations, wrong assumption about people.

**Friction points:**
- `[BLOCKER/missing-feature]` **Pair User Info (partner profile) / Pair Chat toolbar** — I opened the friend's chat and tapped the only toolbar control — the person icon — expecting to find block, mute, archive, or leave. The profile screen is purely informational: avatar, name, phone, status, and the owe/get/balance rows. There is no destructive or exit action anywhere, and the pair chat toolbar has no '...' options menu like groups do. My whole reason for opening the app — leave this relationship but keep the record — is simply not buildable.  
  ↳ _evidence:_ `PairUserInfoView.swift (entire file: only AppAvatar, name, MoneyChatContextCard, phone/status rows, owe/get metrics — no button); PairChatSections.swift:31-51 toolbar exposes only PairChatToolbarProfileButton (person.fill), no ellipsis menu`
- `[HIGH/logic-mismatch]` **Payment flow — Execution result (cash confirmation pending)** — I paid her in cash to close it and recorded it, but the app says the balance only settles when SHE confirms, and she can Dispute it instead. With someone I've fallen out with, she'll never tap Confirm — so my debt is frozen at 'Cash confirmation pending' with no unilateral way to finalize. The app can't represent 'I'm done, regardless of her.'  
  ↳ _evidence:_ `Localizable.strings pay_next_step_settled = 'The balance updates once they confirm.'; cash_request_dispute_message = 'The cash request will be marked as disputed and will not settle the balance.'; pay_cash_confirmation_pending = 'Cash confirmation pending'`
- `[HIGH/missing-feature]` **Debt Detail / Expense Detail** — I looked for a way to just close or write off the active debt and end it. 'Cancel debt' only exists for a draft I created and haven't sent; once it's live there's no cancel/forgive. Closing an expense requires it to be fully paid first. So there is no honest 'we're finished, I'm writing this off' action for a live, contested debt.  
  ↳ _evidence:_ `DebtDetailView.swift:97-98 'debt_cancel' button calls deleteDraftDebt() (draft only); APIEndpoints.swift:257 cancelDebt maps to '/groups/{groupId}/debts/{debtId}'; Localizable.strings close_desc = 'Everything is paid. Close the expense to complete the thread.'`
- `[HIGH/missing-feature]` **Activity — CSV export / bubble Share** — I wanted a clean proof of THIS person's account to keep. The only export is a whole-account Activity CSV, and it dumps every relationship into one file — I can't isolate just her. It's also switched off by default, so the button may not even appear. Long-pressing a bubble to Share only gives me a single line like 'Dinner · 500 000 UZS', not a dated, two-name record I could show anyone.  
  ↳ _evidence:_ `ActivityView.swift:300 calls viewModel.exportActivity() with no contextType/contextId even though ActivityViewModel.swift:409 supports per-context export; AppEnumsModels.swift:191 activityCSVExportEnabled: false (default off); MoneyConversationBubble.swift:43 shareText: '\(presentation.title) · \(presentation.amount)'`
- `[MEDIUM/trust]` **Profile — Delete Account** — Delete Account is the only real 'never see them again' exit, but it's all-or-nothing: it erases MY chats and debt history (the exact proof I wanted to keep), warns her copies may survive, and it can be blocked until every cash handover is confirmed — which she controls. So my only exit destroys my evidence and can be held hostage by the person I'm trying to escape.  
  ↳ _evidence:_ `Localizable.strings delete_account_confirm_message = 'Your profile, chats, and debt history will be permanently deleted. Records you shared may stay visible to your friends. This cannot be undone.'; account_delete_unresolved_borrow_activity = 'Finish or cancel every active borrowing and cash handover before deleting your account.'`
- `[MEDIUM/comprehension]` **Payment flow — Details stage (Record payment)** — I tapped 'Pay' expecting to settle and be finished. The sheet retitles itself 'Record payment' and the button reads 'Record cash payment', and only in the fine print do I learn it just logs an offline handover she must confirm. For a normal person mid-conflict, this reads as 'done' when it isn't — I could walk away thinking the debt is closed when it's still pending her approval.  
  ↳ _evidence:_ `Localizable.strings pay_action_record_cash_payment = 'Record cash payment'; pay_cash_confirmation_desc = 'The receiver must confirm the cash handover before the balance is settled.'`
- `[MEDIUM/trust]` **Payment flow — Unavailable screen** — Payments can be entirely turned off by a backend flag that defaults to off, in which case tapping Pay just says payments are unavailable. On my first serious attempt to close a debt, hitting a dead 'Payments are unavailable' wall would make me doubt whether the app actually works at all.  
  ↳ _evidence:_ `AppEnumsModels.swift:188 paymentsDirectEnabled: false (default); Localizable.strings payments_unavailable_message = 'Payments aren’t available right now. You can still record a cash handover in the chat.'`

**Unmet needs:** Block / mute / archive / leave a 1:1 relationship while keeping the ledger; A unilateral way to close, forgive or write off a contentious debt when the other side won't cooperate; Export or a shareable, timestamped receipt for a single person's ledger as dispute proof; A way to stop seeing / hide a person without deleting my own history

### 29. Davron, 33 — Power lender with 50+ active debts  ·  ★★☆☆☆ (2/5)
_UZ/RU · high tech · would NOT recommend · first value: under 2 min to see my totals; gave up trying to jump to one specific debtor_

**"Ledger's fine, but at 50 debts there is nowhere to type a name"**

I run money out to a lot of people, so the first thing I do in any app is look for the search box. In Qarz-Qurs there isn't one where it matters. I opened Home — nice green "Вам должны" card — but the direct-chats strip only shows 10 people (HomeView.swift:66 .prefix(10)) and Recent Activity 6, so with my list that screen tells me almost nothing. Fine, I tap Receive → "Вам должны". This is THE list of everyone who owes me, and it has no search, no sort, no filter — just a wall of cards loaded 20 at a time, sorted newest-first only (BalanceListViewModel.swift:158). To find one guy, Jasur, I scroll and wait for pages to load. Same in Chats: 50+ threads in one recency list, zero search (the only .searchable in the whole app is on the Contacts screen). So my workaround is Profile → Contacts → search — but that only searches phone contacts that matched, shows no balances, and if I added someone as "Someone else" they aren't even there. Activity's All/Open/Settled chips only filter the pages I've already loaded, not my real ledger (ActivityView.swift:31), and the counts stay a "floor" until everything loads. The bones are good and Uzbek/Russian are fully translated — but for a power user this is built for someone with five friends, not fifty debtors.

**Friction points:**
- `[BLOCKER/missing-feature]` **Balance List (You are owed / You owe)** — This is the exact screen I live in - everyone who owes me - and there is no search, no sort control, and no filter anywhere on it. To find one specific debtor I have to scroll and lazy-load 20 rows at a time through the whole list, which is fixed to newest-first order only.  
  ↳ _evidence:_ `BalanceListView.swift:105-126 is just a LazyVStack ForEach over viewModel.items with no search/sort/filter UI; BalanceListViewModel.swift:158-177 sortedItems orders solely by createdAt descending`
- `[BLOCKER/missing-feature]` **Chats list** — My 50+ pair and group threads are merged into one recency-ordered list with no way to type a name. The toolbar '+' only creates new chats. Finding one existing conversation means scrolling the entire list every time.  
  ↳ _evidence:_ `ChatsView.swift:72-101 renders conversationItems in a LazyVStack with only a '+' Menu in the toolbar; grep shows the sole .searchable in the app is ContactsView.swift:215; conversationItems is sorted by recency only (ChatsView.swift:44-46)`
- `[HIGH/logic-mismatch]` **Contacts** — The only search in the app is here, so I use it as my find-a-person tool, but it only filters phone contacts that matched Qarz-Qurs and shows no balances. Anyone I recorded via 'Someone else' or who isn't in my phonebook simply isn't searchable, and even when I find them I see no owed amount - I have to open the chat to learn anything.  
  ↳ _evidence:_ `ContactsViewSections.swift:101-110 filteredContacts filters the matched `contacts` roster by name/phone only; ContactsView.swift:166-167 a tap just opens the pair chat, no balance is surfaced`
- `[MEDIUM/logic-mismatch]` **Activity** — I wanted 'show me everyone still open.' The Open/Settled chips only filter the pages already loaded, not my whole ledger, and if nothing on the loaded pages matches it just tells me to Load more. The summary counts are explicitly a floor until every page is fetched, so I can't trust 'Open: N' as a real number.  
  ↳ _evidence:_ `ActivityView.swift:31-46 filteredSections filters viewModel.sections (loaded pages) client-side; ActivityViewSections.swift:285-306 shows a filter-gap 'Load more' card when a filter has no loaded match; summaryCounts isComplete only when !hasMorePages (ActivityView.swift:21-29)`
- `[MEDIUM/ui-gap]` **Home** — With 50+ relationships the front door is nearly useless for navigation: the direct-chats avatar strip is capped at 10 people and Recent Activity at 6 rows, and the hero can say I'm owed by many while showing me a handful. There's no way to reach a specific person from Home.  
  ↳ _evidence:_ `HomeView.swift:66 Array(pairsViewModel.pairs.prefix(10)); HomeView.swift:85 Array(viewModel.obligations.prefix(6))`
- `[MEDIUM/performance]` **Chats list (load)** — On a cold load with my many pairs, if the list payload is missing per-pair balances the app fans out an extra detail fetch for each one in batches of 8. That's dozens of requests before my chat list settles, which on mobile data feels slow and heats the phone.  
  ↳ _evidence:_ `PairsViewModel.swift:181-221 enrichPairsWithDetailBalancesIfNeeded issues per-pair snapshotRepository.fetchPair calls in batchSize 8 for every pair needing hydration; pairs are collected across up to maxPages 20 x pageSize 40 (PairsViewModel.swift:14-15,148-158)`

**Unmet needs:** A search field on the Balance List and Chats to jump straight to one person; Sort options - by amount, by due date, by how long it has been open; Filter the balance list to a single person or the biggest debtors; A real server-side 'who still owes me / who is overdue' filter, not a client-side chip over loaded pages; An A-Z index or alphabetical mode for very long lists

### 30. Gavhar, 29 — Wants family lending to feel kind  ·  ★★☆☆☆ (2/5)
_UZ/RU · med tech · would NOT recommend · first value: 10+ min, then blocked — my real goal was never reachable_

**"I wanted to help my sister, not open a case file against her"**

I gave my sister some money and just wanted to keep a friendly note of it. First it made me scan my passport and my face with MyID before I could even start — for money between sisters, that already felt cold. Fine, I'm Uzbek, I have my passport, I got through it. Then I tapped the obvious button, "Qarzni yozib qoʻyish" (Record a Debt), picked my sister, and the form told me "Bu summani suhbatdoshingizga siz qarz boʻlasiz" — that I owe HER. There is no switch to say she owes me. The one thing I came to do, I literally cannot do from my own phone. Everywhere in Uzbek it calls her "qarzdor" (my debtor) — "sizga qarzdor," "kim sizdan qarzdor." That word between family stings. And to make it real my sister has to formally "accept" the debt, like signing a contract. There isn't even a little note field on a loan to write "for the wedding, take your time" (the borrow screen has a note, the lending one doesn't). Credit where due: the name Qarz-Qurs is a warm, everyday phrase, it's fully in Uzbek and Russian, and the chat-style thread is nicer than a spreadsheet. But the tone is a bank, not a family. I won't trust it for the people I love.

**Friction points:**
- `[BLOCKER/logic-mismatch]` **Create Pair Debt (Record a Debt)** — I lent money TO my sister, so she owes ME. I tapped 'Record a Debt', picked her, and the sheet only lets me record that I owe her — the direction is fixed with no toggle. My exact goal is impossible from my own phone; only my sister could record it, or I'd have to misuse the 'Expense' screen with a custom split.  
  ↳ _evidence:_ `CreatePairDebtView.swift:77 renders the hardcoded label 'pair_debt_direction' = "You will owe your partner this amount." (uz: "Bu summani suhbatdoshingizga siz qarz boʻlasiz."); comment at :5 "the lender who must accept this debt"`
- `[HIGH/cultural-fit]` **Pair chat / Balance list (Uzbek)** — Reading in Uzbek, the app keeps calling my sister my 'qarzdor' — a debtor. 'X sizga qarzdor', 'Kim va qayerdan sizdan qarzdor'. Between family that word is heavy; it reads like I'm keeping a debtors' list, not helping my sister.  
  ↳ _evidence:_ `uz.lproj/Localizable.strings:1065 history_person_owes_you = "%@ sizga qarzdor"; :323 who_owes_you = "Kim va qayerdan sizdan qarzdor"; :786 label_debtor = "Qarzdor"`
- `[HIGH/cultural-fit]` **Create Pair Debt — 'Saved as a draft' approval alert** — After I fill it in, it doesn't just save — it says the debt only becomes 'active' once my sister formally accepts it. Asking my sister to 'accept' a debt like a contract is exactly the cold, transactional feeling I was trying to avoid with family.  
  ↳ _evidence:_ `debt_must_accept_named (en:1116) = "%@ must accept before this debt becomes active."; debt_created_draft_title (en:1111) = "Saved as a draft", debt_send_for_approval = "Send for approval"`
- `[MEDIUM/ui-gap]` **Create Pair Debt (Record a Debt)** — There's nowhere to write a kind human reason on the loan — no 'for the wedding, take your time' note. Ironically the 'Ask to Borrow Cash' sheet DOES have a note field, but the lending sheet I actually needed has only title, amount, currency, period, due date and 'Mode'.  
  ↳ _evidence:_ `CreatePairDebtView.swift fields end at Mode (no note); by contrast PairChatPresentations.swift:216-218 gives the Borrow request a 'label_note_optional' field with placeholder_note`
- `[MEDIUM/trust]` **Onboarding — MyID details & face scan (Step 3/4)** — Before I could record a single som between sisters, it demanded my date of birth, passport number and a MyID face scan. For a wallet that admits it never even moves money, gating family bookkeeping behind a state identity scan felt disproportionate and unfriendly.  
  ↳ _evidence:_ `auth_myid_details_subtitle + passport field prompt 'AD1234567' and the face-scan step in AuthMyIDDetailsView.swift / AuthVerifyOTPView.swift; there is no email/password or lighter path`
- `[LOW/comprehension]` **Create Pair Debt — More Options** — The one warm option — 'no exact repayment required' — is hidden inside a collapsed 'More Options', labelled with jargon 'Faqat yigʻish / Aniq toʻlash' (Collect Only / Repay Exact). And its explanation talks about what 'lenders' track, while the same sheet insists I'm the one who owes, which contradicts itself.  
  ↳ _evidence:_ `CreatePairDebtView.swift:82 DisclosureGroup starts collapsed (showsOptions=false); debt_mode_collect_only (uz:758)="Faqat yigʻish"; debt_mode_collect_only_desc="Lenders only track what they gave; no exact repayment is required."`

**Unmet needs:** A way for the person who LENT the money to record it from their own phone ("my sister owes me"), not only "I owe my partner"; A warm, human note/reason on a loan ("for your wedding, no rush"); Softer, family-appropriate wording instead of qarzdor / долг / обязательство / debtor; Recording family money without turning it into a formal accept-required contract

### 31. Bakhtiyor, 52 — Legal/tax-minded, wants evidence-grade records  ·  ★★☆☆☆ (2/5)
_RU · med tech · would NOT recommend · first value: 10+ min (MyID/паспорт), и ради моей цели ценность так и не наступила_

**"Аккуратный учёт, но для спора у меня на руках почти ничего"**

Русский язык сделан честно — не машинный перевод, а нормальные фразы: «Записать оплату наличными», «Что дальше», «Ожидается подтверждение наличных». Приятно, что вход через MyID и паспорт: значит, на той стороне не выдуманный человек. Это единственное, что внушает доверие. Но я пришёл за доказательствами, которые можно показать аксакалу или в суд, и вот тут приложение меня подводит. Нигде нет точного времени: запись показывает «Сегодня», «Вчера» или «9 мар.» — без часов и часто без года. Для спора это бесполезно: я не докажу, в какой день и час возник долг или прошла оплата. Экспорт есть только один — CSV всей «Активности» целиком, без выбора периода и без конкретного человека, и его содержимое формирует сервер, я его даже не вижу до открытия. Хуже того — экспорт может быть вообще выключен. Моя «оплата» не считается погашенной, пока получатель сам не нажмёт «Подтвердить», а может нажать «Оспорить». То есть моё доказательство платежа в руках должника. И имя на записи — то, которое человек сам себе поставил в профиле, его можно поменять в любой момент; паспортное имя из MyID приложение не показывает. Учёт для своих — да. Документ для спора — нет.

**Friction points:**
- `[BLOCKER/missing-feature]` **Activity / Recent Activity / record rows** — Я открыл историю, чтобы найти дату и время долга для спора, а вижу только «Сегодня», «Вчера» или «9 мар.» — без времени, часто без года. Ни на одной записи нет точной временной метки, хотя это первое, что спрашивают в любом разбирательстве.  
  ↳ _evidence:_ `ActivitySectionTitleSupport.title: isDateInToday→"today", isDateInYesterday→"yesterday", иначе AppDateFormat.day (Features/Activity/ActivityViewSupport.swift:141-146); AppDateFormat.day использует шаблон "MMMd" — без года и без времени (Core/Extensions.swift:508-510); shortDateLabel тоже даёт только today/yesterday/день (Core/Extensions.swift:425-430)`
- `[HIGH/missing-feature]` **Activity — экспорт CSV** — Мне нужна выписка по конкретному человеку за конкретный период. А кнопка экспортирует всю ленту целиком: нет выбора периода, нет выбора собеседника, нет PDF. И сама кнопка вообще может отсутствовать.  
  ↳ _evidence:_ `exportActivity() вызывается без аргументов — contextType/contextId/dateFrom/dateTo все nil (Features/Activity/ActivityView.swift:300), хотя ViewModel их поддерживает (Features/Activity/ActivityViewModel.swift:409-424); кнопка показана только если appState.capabilities.activityCSVExportEnabled (ActivityView.swift:147)`
- `[HIGH/trust]` **Activity — экспорт CSV** — Даже когда файл выгрузился, я не знаю, что в нём: приложение просто пишет байты от сервера. Нет предпросмотра, нет гарантии, что там есть время, стороны, подписи. Доверять такому «документу» вслепую я не готов.  
  ↳ _evidence:_ `exportActivity: data = try await apiClient.requestData(.activityExportCSV(...)); data.write(to: destinationURL) — содержимое целиком серверное, приложение его не формирует и не проверяет (Features/Activity/ActivityViewModel.swift:418-434)`
- `[HIGH/trust]` **Payment flow — Review / результат** — Я записал, что отдал наличные, но баланс не гасится, пока получатель сам не подтвердит, а он может нажать «Оспорить». Значит, доказательство моей оплаты находится в руках должника — это переворачивает всю идею записи в мою пользу.  
  ↳ _evidence:_ `«Получатель должен подтвердить передачу наличных до погашения баланса» (pay_cash_confirmation_desc, ru.lproj); статусы cash_status_pending «Ожидает» / cash_status_disputed «Оспорено» (Resources/ru.lproj/Localizable.strings); действия кнопок button_dispute в PayFlow (Features/Payments/PayFlowActionComponents.swift)`
- `[HIGH/trust]` **Profile / Edit Name — имя на записях** — Личность проверяют через MyID и паспорт, но на записях стоит имя, которое человек сам себе вписал в профиле и может в любой момент поменять. Паспортное имя приложение не показывает. Для суда «имя» ничего не стоит, если его можно переписать.  
  ↳ _evidence:_ `fullName собирается из свободно редактируемых firstName/lastName (Models/User.swift:450-451, поля 297-298), меняются в Edit Name; при MyID сказано «ваши данные уходят только в MyID» (auth_myid_details_subtitle) — паспортное имя нигде в UI не выводится`
- `[HIGH/cultural-fit]` **Onboarding — телефон +998 + обязательный MyID** — Чтобы вести с кем-то учёт, он тоже должен установить приложение и пройти скан лица MyID по узбекскому паспорту. Мои пожилые родственники и часть клиентов этого не сделают — значит записать долг с ними я вообще не смогу.  
  ↳ _evidence:_ `Единственный путь регистрации — телефон +998 + обязательный MyID/паспорт (2 латинские буквы + 7 цифр); из заметок кластера: «A user without an Uzbek passport/MyID cannot complete onboarding»; фиксированный префикс +998 в Step 1 (Features/Auth/AuthStep1PhoneView.swift)`
- `[MEDIUM/missing-feature]` **Debt/Expense Detail — карточка принятия условий** — Долг стал активным после того, как вторая сторона приняла условия, но нигде не написано «принято кем и когда». Даже двустороннее согласие не оставляет видимой метки с датой и временем.  
  ↳ _evidence:_ `Поле accepted_at есть в модели, но используется только при декодировании и нигде не отображается (Models/User.swift:106,112); карточка условий показывает текст/чекбокс/юр.примечание без строки «принято X, дата» (Features/Debts/DebtDetailSections.swift:132-144)`
- `[MEDIUM/trust]` **Profile — Delete Account** — Предупреждение честное, но тревожное: удаление стирает мою историю долгов, а «записи, которыми я делился, могут остаться у друзей». Непонятно, что именно уцелеет как доказательство, если одна из сторон удалит аккаунт.  
  ↳ _evidence:_ `«Ваш профиль, чаты и история долгов будут удалены навсегда. Записи, которыми вы делились, могут остаться видимыми друзьям. Отменить это нельзя.» (delete_account_confirm_message, Resources/ru.lproj/Localizable.strings)`
- `[LOW/comprehension]` **Consolidation — карточка/детали, «Код соглашения»** — Единственное, что похоже на документ — раскрывающийся «Код соглашения» с длинным техническим хешем. Мне-то это интересно как подпись, но без пояснения, что это и как этим пользоваться в споре, толку от него мало.  
  ↳ _evidence:_ `DisclosureGroup «consolidation_agreement_reference» = «Код соглашения» показывает document.contentHash моноширинным текстом (Features/Pairs/PairChatPresentations.swift:760-770; ru: «Код соглашения»)`

**Unmet needs:** Точная временная метка (дата + время + часовой пояс) на каждой записи и платеже; Экспорт/выписка по одному человеку или одному долгу, с выбором периода, в понятном формате (PDF), а не только CSV всей ленты; Заверенная выписка, которую можно предъявить как доказательство: с подтверждением личности (паспортное имя из MyID), а не самоназванным именем; Видимая запись «кто и когда принял условия» (данные accepted_at есть в модели, но на экране их нет); Способ вести учёт с человеком без смартфона/паспорта/MyID (пожилой родственник, клиент)

### 33. Elyor, 39 — Migrating from a paper daftar / Excel  ·  ★★☆☆☆ (2/5)
_UZ/RU · med tech · would NOT recommend · first value: got into the app in ~6 min, but blocked at first real value — could not record a single ledger entry_

**"Chiroyli qilingan, lekin mening daftarimni bu yerga koʻchira olmadim"**

I keep a daftar and an Excel sheet of who owes my shop money — about 40 names. I wanted to see if this replaces them. Getting in was heavier than I expected: phone, SMS, and then suddenly it wants my passport (AD1234567) and a face scan through MyID. The welcome only promised "Ведите долги и делите расходы с теми, кому доверяете" — nothing warned me I'd hand over my passport just to write down debts. I have a passport so I finished, maybe 6-7 minutes. Then the real problem started. I tapped the + to record my first debt and it said "У долга две стороны. Сначала начните чат с контактом" — none of my customers are on this app. I can't just write "Akmal, 500 000". Worse: when I opened the debt form it says "Вы будете должны эту сумму собеседнику" — it records that *I* owe *them*. I am the one people owe! There is no way to say a customer owes me without him installing the app, doing MyID, and approving it. And nothing imports my Excel — I'd retype 40 entries by hand, each needing the other side to accept. The Uzbek and Russian are genuinely good, and soʻm is shown properly. But as a ledger for a shopkeeper, it does the opposite of my daftar. My paper is faster and mine alone.

**Friction points:**
- `[BLOCKER/logic-mismatch]` **New Debt — counterparty picker (Home +)** — I opened + to record my first debt and was told I must have the person as an app contact first. My customers are not on Qarz-Qurs, so I literally cannot write down what they owe me. 'Someone else' just dumps me into Contacts to invite them, not into a debt form.  
  ↳ _evidence:_ `home_new_debt_no_contacts_desc = "A debt has two sides. Start a chat with a contact first, then record it here."; HomeView.swift:241-259 picker requires contact.pairId, onStartChat routes to ContactsView`
- `[BLOCKER/logic-mismatch]` **Create Pair Debt sheet** — As a shop owner people owe ME, but the only debt form records that I owe the partner. The direction is fixed and stated in words; there is no toggle to say the other person is the debtor. This is backwards for a creditor's ledger.  
  ↳ _evidence:_ `CreatePairDebtView.swift:5 comment 'the lender who must accept this debt'; pair_debt_direction = "You will owe your partner this amount." (ru: "Вы будете должны эту сумму собеседнику.")`
- `[HIGH/missing-feature]` **Migration / bulk entry (absent)** — I came to move my Excel sheet of 40 debtors. There is no import of any kind — I'd retype every entry one at a time. The only data-transfer feature is CSV export, which is the wrong direction for someone migrating in.  
  ↳ _evidence:_ `Repo-wide search for import/bulk/CSV in Features/ returns only ActivityViewModel.swift:419 activityExportCSV — export only, no import path anywhere`
- `[HIGH/trust]` **Onboarding — MyID details (Step 3 of 6)** — To just write down debts I had to give my passport number and do a MyID face scan. There is no skip and no email/simpler path. Nothing on the welcome screen warned me; it appeared only after I'd already given my phone and SMS code. For a private ledger this feels like too much to ask before I've seen any value.  
  ↳ _evidence:_ `AuthMyIDDetailsView.swift:36-84 step 3 has back only, no skip; auth_passport_format_error = "Enter two Latin letters and seven digits, for example AD1234567."; welcome copy auth_welcome_value never mentions passport/MyID`
- `[MEDIUM/logic-mismatch]` **Create Pair Debt — 'Saved as a draft' approval** — Even if I get a customer onto the app, tapping Create only saves a draft and then asks to send it for the OTHER person to accept before it counts. I don't want to ask my customer's permission to record that he owes me — in my daftar I just write it.  
  ↳ _evidence:_ `debt_must_accept_named = "%@ must accept before this debt becomes active." (ru: "Долг станет активным после подтверждения: %@.")`
- `[LOW/comprehension]` **Home** — The two big tiles say 'Получить'/'Оплатить' (Receive/Pay) but open screens titled 'Вам должны'/'Вы должны'. Small thing, but as a new user I hesitated whether these were the same thing or different actions.  
  ↳ _evidence:_ `button_receive/button_pay = "Получить"/"Оплатить" vs home_balance_receivable/payable = "Вам должны"/"Вы должны" (BalanceListView.swift:17-20)`

**Unmet needs:** Record that someone owes ME without their permission or app account (a one-sided creditor ledger, like my daftar); Bulk/CSV import to migrate my existing Excel sheet of debtors; Track debts for people who are NOT on the app (customers, family who won't install anything); Sign up and start writing debts without a passport + face scan

### 2. Akmal, 45 — Grocery shop owner giving nasiya (store credit)  ·  ★☆☆☆☆ (1/5)
_UZ · med-low tech · would NOT recommend · first value: gave up — recorded 0 customer debts_

**"Chiroyli o'zbekcha, lekin mening nasiya daftarimni almashtira olmaydi"**

I keep a paper daftar for my nasiya customers — thirty-plus names, small sums, ten times a day. I opened this hoping to throw the notebook away. It cannot do my job. First, to write that Dilshod owes me 15,000 so'm for bread, Dilshod himself must be on the app — and to get on the app he must enter his passport and do a MyID face scan ("MyID orqali tasdiqlash"). My customers will laugh at me. Nobody does a state-ID check to buy bread on credit. Then when I finally open "Yangi qarz", the form says "Bu summani suhbatdoshingizga siz qarz boʻlasiz" — I will owe HIM. There is no button to say he owes me. And after I press "Qarz yaratish" it only saves a "qoralama" and waits for the customer to accept on his own phone before it counts. My notebook never asks anyone's permission. Every entry also forces a title. On paper I write two things: name and sum, three seconds. Here it is five taps, two people, and a face scan — and still backwards. The Uzbek is beautiful, honestly, everything is in my language. But a beautiful app that cannot record even one customer's tab is useless to me. I keep my daftar.

**Friction points:**
- `[BLOCKER/logic-mismatch]` **Create Pair Debt sheet** — I opened New Debt to record that a customer owes ME for goods taken on credit, but the form only lets me say I owe HIM. The direction line is fixed and there is no I-owe / they-owe switch, so my entire use case (shop credit, one direction, always in my favour) cannot be expressed.  
  ↳ _evidence:_ `CreatePairDebtView.swift:69 — Label("pair_debt_direction") = "Bu summani suhbatdoshingizga siz qarz boʻlasiz." ("You will owe your partner this amount."), hardcoded, no toggle`
- `[BLOCKER/missing-feature]` **New Debt — counterparty picker / Contacts** — The picker only lists people already on Qarz-Qurs, and the only way to add someone is createPair(with: contact.id) against a matched registered user. My 30+ nasiya customers are ordinary walk-ins who are not on the app, and there is no way to add a plain name. So I literally cannot create a debtor.  
  ↳ _evidence:_ `ContactsView.swift:333 openPairChat → pairsViewModel.createPair(with: contact.id); no manual/offline contact creation exists; picker empty-state subtitle home_new_debt_no_contacts_desc = "Qarzning ikki tomoni boʻladi. Avval kontakt bilan chat boshlang..."`
- `[BLOCKER/trust]` **Step 3/4 — MyID identity verification** — Just to use a debt notebook — an app that admits it does not move real money — I and every customer must scan a real Uzbek passport and do a face scan through MyID. There is no skip. My customers will refuse a government ID check to buy bread on credit, and honestly so would I for a note-taking app.  
  ↳ _evidence:_ `auth_verify_with_myid = "MyID orqali tasdiqlash"; auth_myid_details_rationale = "MyID — Oʻzbekistonning davlat identifikatsiya xizmati... qisqa yuz skanerini soʻraydi"; AuthViewModel has only skipProfileSetup (Step 5), no MyID skip`
- `[HIGH/logic-mismatch]` **Create Pair Debt — 'Saved as a draft' approval alert** — After I tap Create, the debt is only a draft and the customer must accept it on their own phone before it becomes real. My paper daftar needs nobody's permission — I write it, it is written. Waiting on 30 customers to approve tabs is impossible.  
  ↳ _evidence:_ `CreatePairDebtView.swift:219-231; debt_created_draft_title = "Qoralama sifatida saqlandi"; debt_must_accept_partner = "Qarz kuchga kirishi uchun suhbatdoshingiz uni qabul qilishi kerak."`
- `[HIGH/ui-gap]` **Create Pair Debt sheet** — Every tiny entry forces me to type a Title before the button will work; the disabled button blocks submit until I invent one. On paper I write only a name and a number in three seconds. Ten times a day this title requirement alone kills the speed.  
  ↳ _evidence:_ `CreatePairDebtView.swift:328-337 disabledReason → form_reason_enter_title = "Enter a title to continue" (UZ: gates on empty title before submit)`
- `[MEDIUM/missing-feature]` **Home** — The home hero proudly shows 'Siz olishingiz kerak' (You are owed) with a count, which is exactly what I want to see — but there is no fast per-customer quick-add and no bulk entry, and because of everything above I can never populate that number with real customer tabs.  
  ↳ _evidence:_ `HomeView '+' and 'Record a debt' (home_record_first_debt = "Qarzni yozib qoʻyish") both open the same slow two-sheet counterparty→form flow; no quick-add path in HomeViewSections.swift`

**Unmet needs:** Record that a CUSTOMER owes ME (one-directional credit given), not that I owe them; Add a debtor who is NOT on the app — just a name and a sum, like my daftar; Enter a small debt in 3 seconds, no title, no approval, no waiting on the customer; Track a running tab per customer that I control alone, without their acceptance; Scale to 30+ regular customers without making every one of them install and MyID-verify

### 23. Ulugbek, 48 — Refuses to verify identity via MyID  ·  ★☆☆☆☆ (1/5)
_UZ/RU · low tech · would NOT recommend · first value: gave up at onboarding (MyID passport step)_

**"I only wanted to write down a 50 000 som loan, not hand over my passport and my face"**

My nephew owes me 50 000 som. I wanted a small program to remember it, like a notebook in the phone. I open the app. Nice green screen: "Qarzlarni yozib boring va xarajatlarni ishongan odamlaringiz bilan boʻlishing." I press "Boshlash". Immediately it wants my telefon raqami. Fine, everyone wants that now. I type it, SMS comes, I put the code. Then — MyID. It wants my tugʻilgan sana AND my pasport (AD1234567), and after that a face scan, like when I open a bank account or Soliq. For a notebook! To write one number that my own nephew owes me. Why does a debt notebook need the state to scan my face? I do not trust giving pasport to some app I opened five minutes ago. And I cannot even read what they do with it first — the maxfiylik siyosati is hidden somewhere after you already sign in, not before. There is no "hozircha oʻtkazib yuborish", no look-around mode, no back button on the phone screen. It is all or nothing: pasport + yuz skaneri or you see nothing. I closed it. At least the Uzbek and Russian are proper, not machine-translated. But I will keep my paper notebook. This is a bank pretending to be a notebook.

**Friction points:**
- `[BLOCKER/missing-feature]` **Step 3 — MyID Details & Legal Consent** — To record one small informal loan I am forced to enter my Uzbek passport series+number and date of birth and then pass a live face scan. There is no lighter path — canStartMyIDSession will not enable 'Continue' unless legal terms are accepted AND a valid passport AND birth date are entered. No guest, demo, phone-only, or read-only mode exists anywhere in the flow.  
  ↳ _evidence:_ `AuthViewModel.swift:192-193 — canStartMyIDSession requires acceptedLegalTerms && isMyIDBirthDateValid && isMyIDPassDataValid; the only skip in the flow is skipProfileSetup (line 780), which is AFTER MyID`
- `[BLOCKER/cultural-fit]` **Step 4 — MyID Identity Verification (camera)** — A mandatory live face scan through the state MyID service to track a tiny personal debt feels wildly disproportionate — MyID is what I use for banking and government, not for reminding myself what my nephew owes. A 48-year-old with low tech comfort finds a forced selfie/liveness check intimidating and invasive for this purpose, and there is no document-only or manual alternative.  
  ↳ _evidence:_ `MyID face scan is a required step (auth_myid_details_rationale: '...then asks for a short face scan'); if the SDK is absent the flow hard-fails with auth_myid_not_linked = 'Bu versiyada MyID mavjud emas.', blocking every user with no fallback`
- `[HIGH/trust]` **Welcome / Value Proposition** — The first screen sells a friendly notebook — 'Track debts and split expenses with people you trust' + 'Get Started' — and says nothing about a phone number, passport, or face scan. I tapped Get Started expecting a notebook and only discovered the passport/biometric demand two steps deep. It feels like bait.  
  ↳ _evidence:_ `AuthViews.swift:93 renders only auth_welcome_value ('Qarzlarni yozib boring...') and AuthViews.swift:118 the auth_get_started button; nothing discloses the MyID/passport requirement before commitment`
- `[HIGH/ui-gap]` **Step 1 — Phone Number** — On the very first real step there is no back button and no skip — only 'Send Code'. I cannot look around the app or reach any content without first surrendering my phone number. For someone who is unsure, there is no way to browse before deciding.  
  ↳ _evidence:_ `AuthStep1PhoneView.swift:33 (showBackButton: false, onBack: nil); bottom bar offers only send_code / continue (lines 93-99)`
- `[HIGH/trust]` **Step 3 — MyID Details & Legal Consent** — I am asked to toggle acceptance of legal terms and hand over passport data, but I cannot read the privacy policy beforehand — the only Privacy policy link lives in Profile, which is unreachable until after I've already signed in and passed MyID. I'm asked to consent blind.  
  ↳ _evidence:_ `Privacy policy link is a Profile-only row (ProfileView cluster, pref_privacy_policy); on Step 3 the only legal text is the in-card 'Full terms' sheet (auth_full_terms, AuthMyIDDetailsView.swift:260) gated behind the same consent card, and acceptance is required by AuthViewModel.swift:193`
- `[MEDIUM/comprehension]` **Step 1 — Phone Number** — The progress bar says 'Step 1 of 6' but nothing tells me steps 3 and 4 are passport data and a face scan. I only learn the real price of admission when I'm already halfway in, which feels like being led further than I agreed to.  
  ↳ _evidence:_ `AuthScaffold hardcodes totalSteps: 6 (AuthStep1PhoneView.swift:32) but the passport/face-scan requirement is not revealed until AuthMyIDDetailsView (step 3, AuthViews.swift:29-33)`

**Unmet needs:** A way to jot down a single debt (who owes me, how much) without any identity verification; A guest / read-only / demo mode to see what the app does before committing personal data; A path to use the app with only a phone number, deferring or skipping MyID; Ability to read the privacy policy BEFORE being forced to accept terms and hand over passport/face data; A non-biometric alternative to a live face scan
