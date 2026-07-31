# Cohort 05 — Household, ijara and utilities

_222-persona synthetic longitudinal simulation · 2026-07-31 · HEAD `b3f9bfc` · build 1.0.0 (45)_

> **SYNTHETIC PRE-MORTEM — NOT REAL USER RESEARCH.**
> All 18 people below are fictional composites. Their diaries, ratings and reviews are invented to
> stress the product against the verified build-45 ledger. They are not testimonials, not retention
> predictions, and not evidence that anyone likes or dislikes Qarz-Qurs. Nothing here may be quoted
> as user feedback, published, or used in marketing.

---

## Simulation baseline (read this before the numbers)

The verified ledger contains three **total** blockers on the way in:

| id | what it does |
|---|---|
| `ONB-1` | `POST /auth/verify-otp` returns a payload the client cannot decode, so **100% of new users stop at step 2/6** |
| `ONB-2` | wepay has no SMS integration at all — the code is never transmitted |
| `ONB-3` | `POST /auth/myid/session` requires two fields the client has no code to send, so MyID 422s on Continue |
| `ONB-4` | the only bearer token wepay mints comes from a SUCCEEDED MyID, so "skip" leads to a session the server cannot issue |

Taken literally, every one of these 18 personas ends on day 1 at an OTP box that never fills, and this
cohort produces no data at all. That is a true statement about the build and it is already recorded as
four blockers — re-deriving it eighteen times teaches nothing.

**So this simulation assumes `ONB-1`, `ONB-2` and `ONB-3` are patched** (they sit at the top of the
remediation queue; there is no cohort to study behind them). Everything else in the ledger is live and
biting. Specifically:

- `ONB-4`'s *consequence* is kept: there is still no unverified session, so a persona who refuses or
  fails MyID is walled out of the entire product (`FIT-GATE-1`, `ONB-7`). Four personas here die that way.
- Every DEBT, SPLIT, PAY, ACCEPT, BUNDLE, NET, ACT, EDIT, GRP, DUE, CHAT, LOC, PUSH, NET-N, PERF and
  FIT finding is treated as live.
- No friction is invented. Every `top_frictions` id in the TSV is a verified ledger id.

Two further honesty notes:

- **The app is iPhone-only.** That is not a ledger finding — the ledger describes an iOS client — but in a
  market that is majority Android it was the single largest counterparty blocker in this cohort, ahead of
  MyID. Six of the seventeen unreachable counterparties below are on a Samsung, a Redmi or an Infinix and
  could not have installed at any price. It is recorded in the narratives and in the Surprises section.
- **Region spread is cohort-local.** The brief pins three nurses in Yunusobod, an eldest son in Tashkent
  and a Tashkent landlord, which fixes 7 of 18 slots in the capital before anything else is chosen.
  Surxondaryo, Jizzax and Navoiy therefore fall outside this cohort's 18 and are carried by other cohorts.

---

## Cohort summary

| | |
|---|---:|
| Personas | 18 |
| Day-7 mean | **2.78** (median 3.0) |
| Day-30 mean | **2.50** (median 2.5) |
| Reached first value at all | 12/18 (67%) |
| …by day 7 | 9/18 (50%) |
| Churned before day 30 | 8/18 (44%) |
| Counterparty coverage | 15 of 32 needed counterparties were reachable in-app (47%) |
| Recommend: yes / maybe / no | 3 / 6 / 9 |
| MyID: verified / refused / failed / not attempted | 14 / 1 / 2 / 1 |
| Ran the app in uz / ru | 13 / 5 |
| Saw the iOS 26 glass UI at all | 2/18 |

**Star distribution**

| Stars | Day 7 | Day 30 |
|---:|---:|---:|
| 5 | 1 | 1 |
| 4 | 5 | 4 |
| 3 | 5 | 4 |
| 2 | 3 | 3 |
| 1 | 4 | 6 |

Week → month movement: up 3, flat 7, down 8 (mean delta −0.28). This cohort **gets worse with time**,
and the reason is structural rather than emotional: the value proposition is monthly, and every friction
that only bites on the second cycle (`EFF-01` retyping, `ACT-2` no history, `DUE-1` no reminder,
`FLOW-01` the collector can never close a line) fires for the first time somewhere around day 24–30.

---

## Frictions ranked by personas hit

Counts are the `top_frictions` column of the TSV — the dominant ids per persona, which is what the
aggregator reads. Each persona section below carries a fuller `Ledger:` line listing everything they hit.

| id | personas | why it dominates this cohort specifically |
|---|---:|---|
| `EFF-01` | 12 | Ijara and kommunal are the definition of a recurring identical amount. No recurring debt, no repeat-last, no template, no duplicate. Month two is month one retyped from an empty form. The `Period` free-text field actively misled two personas into believing recurrence existed. |
| `FIT-01` | 7 | The counterparty must already be a registered, MyID-verified user who then accepts. Household counterparties are spouses, siblings, in-laws and 50-something landlords — the least app-installable population in the country. |
| `FLOW-01` | 5 | **The cohort-fatal one.** "One payer fronts everything" is the cohort premise, and that payer is the creditor. There is no receiver-initiated "I got the money" anywhere in the product. The person the cohort is built around is the one role the app cannot serve. |
| `FIT-GATE-1` | 5 | Refuse or fail MyID and the Chats tab collapses to one Verify card. Four personas never saw a single feature. |
| `SPLIT-1` | 4 | An equal split is refused unless the soʻm total divides exactly by the head count. 2 500 000, 2 800 000 and 3 500 000 all fail on a 3-way flat — roughly two thirds of all 3-way splits. The preview promises `≈ 933 333 soʻm` and the button then refuses it (`SPLIT-2`), and the only workaround is manual long division (`SPLIT-3`). |
| `DUE-1` | 4 | Rent day is the 5th. The app paints an overdue pill on your own screen and tells nobody (`EFF-03`). |
| `PUSH-LANG` | 4 | Every lock-screen banner is English prose on phones running the app in Uzbek or Russian, and no Notification Service Extension exists to rewrite it. |
| `DEBT-1` | 4 | No placeholder counterparty, no free-text name, no unsent IOU. The three personas with zero installed counterparties had literally nothing to type into. |
| `ONB-4` | 4 | "MyID is optional" is false; there is no unverified session, so refusing or failing it ends the product. |
| `NET-N2` | 4 | Nothing is cached. A basement stockroom, a metro carriage and a Fargʻona classroom all produce an empty app. |
| `PAY-B1` | 3 | Every roommate household models itself as a group. Group cash handovers can never be confirmed by the receiver, so the settlement half of the product is dead in exactly the scope this cohort reaches for first. |
| `DEBT-9` | 3 | One Title field for "svet 214 000 + gaz 168 000 + suv 61 000". The API already carries `note` into the signed acceptance document; every call site sends `nil`. |
| `ACT-1` / `ACT-2` | 3 each | Every row lives under one heading, "Nomaʼlum sana". And a settled month vanishes entirely — "Did Dilnoza pay for June?" is unanswerable in-app. |
| `PAY-20` | 2 | Tashkent roommates and siblings settle rent by Click / Payme / Uzcard p2p, not by handing over notes. Cash is the only method that exists, so every real transfer has to be entered as a cash handover. Two personas independently described this as lying in their own ledger. |
| `NO-PHOTO` / `CHAT-1` | 2 each | The kommunal kvitansiya is a photograph. There is no attachment, no note field and no message, so Telegram survives and the app becomes a second place to look. |

---

## The one thing that works

Across all 18, exactly one role produced an unambiguously good experience:

> **The debtor in a 1:1 pair chat whose creditor is engaged and verified.**

That person can record the handover themselves, the creditor confirms it in the pair thread, the row
survives, the pair scope nets reciprocal amounts automatically, and the receipt is real. Every persona
who occupied that role — Sevara (02), Vadim (07), and partially Malika (11) — rated 4 or 5. Every
persona who occupied the mirror role — the collector — rated 3 or below.

---

# Personas

---

### 05-household-rent-01 — Nilufar Rahmonova, 29, F
**Toshkent shahri, Yunusobod · hamshira, 5-son oilaviy poliklinika · 3 100 000 soʻm/oy**
iPhone 11 · iOS 18.6 · Ucell · app language **Oʻzbekcha**

**Setup.** Three nurses share a 3-room flat off Yunusobod-4. Nilufar signed the ijara contract, so
she pays the landlord Odil aka **2 800 000 soʻm** in cash on the 5th and roughly **520 000 soʻm** of
kommunal when the kvitansiyalar arrive, then collects a third from each of the other two. She has been
keeping it in a school exercise book and, since March, a pinned message in their three-person Telegram
group that she edits every month.

**Counterparties needed: 3** (Sevara, Gulbahor, landlord Odil aka, 63, Nokia button phone).
**Installed: 1.**

**30 days**

- **D1** Heard about it from Sevara, who saw it on a Telegram channel. Installs at the poliklinika. Phone
  reports `ru-UZ`, so the app opens in Russian (`LOC-N16`); she spots the small grey globe in the
  top-right of the welcome screen only because Sevara points at it. Switches to Oʻzbekcha.
- **D1** MyID. She has a biometric passport from a Turkey trip. Steps 3 and 4 go through. The English
  consent card in the middle of an Uzbek screen (`ONB-5`) she ticks without reading — "hamma shunday
  qiladi". Notification permission fires the instant the code is accepted, mid-signup, with the screen
  behind it blurred (`ONB-8`, `ONB-14`); she allows it.
- **D2** Creates a group, "Yunusobod kvartira". Adds Sevara by phone search. Gulbahor is not in the
  directory yet.
- **D3** First attempt at the rent. Group → Add → More ways to record… → New expense. Types
  `2 800 000`, ticks herself + Sevara, sets Equal. The preview says **"Teng boʻlinadi — 3 kishidan
  har biri ≈ 933 333 soʻm"** with no warning underneath. She taps Create. Error buzz, red banner:
  *"Teng boʻlishish uchun umumiy summa ishtirokchilar oʻrtasida teng taqsimlanishi kerak."*
  (`SPLIT-1`, `SPLIT-2`). Nothing tells her the fix is Custom. She tries `2 800 000` twice more,
  thinking she mistyped.
- **D4** Sevara works it out. Custom split, three fields, long division on the phone calculator:
  933 334 + 933 333 + 933 333 (`SPLIT-3`). Accepted. Nilufar's note in the diary: *"kalkulyator bilan
  boʻlishni ilova qilishi kerak edi."*
- **D5** Kommunal. 520 000 / 3 is refused for exactly the same reason. She does the division again.
  Fifteen minutes of her evening for what the pinned Telegram message took forty seconds.
- **D6** **First value.** Sevara accepts both shares. For the first time there is a screen that says,
  in Uzbek, what each nurse owes without Nilufar having to defend it. She screenshots it into the
  Telegram group.
- **D7** Gulbahor installs, refuses the face scan, uninstalls the same evening. Nilufar re-invites her
  through Contacts → Invite a Friend; the share sheet produces an install message with no link
  (`FIT-04`, `DEBT-20`). Gulbahor does not reinstall.
- **D9** Sevara hands over 933 333 soʻm in cash in the kitchen. Nilufar opens the app to record it and
  finds **no way to do so** — she is the creditor, and on a row she is owed money on the long-press menu
  offers only "Copy amount" and "Share" (`FLOW-01`). Sevara ends up doing it from her own phone.
  Nilufar confirms in the pair chat. It works, but the choreography is backwards from how the money
  actually moved.
- **D12** Gulbahor gives her 933 000 in cash. There is no way to represent this at all. Gulbahor is not
  a user; there is no placeholder person, no free-text name (`DEBT-1`, `FIT-01`). Two thirds of the
  flat's ledger stays on paper.
- **D14** She discovers the group expense she recorded a cash payment against is stuck: the group
  handover she started for the landlord's share never got confirmed and nothing in the group thread
  names it (`PAY-B1`). She cancels it from the pending card.
- **D16–D23** Stops using the group. Moves everything to the 1:1 chat with Sevara, where the cash
  confirmation actually renders. Half a ledger, but a working half.
- **D26** Second month's rent. Opens the form and realises she is about to type `2 800 000`, the same
  title, the same three custom shares, from an empty form, again (`EFF-01`). Looks for a duplicate on the
  previous month's row. There is none.
- **D28** Notices the paid June rows are simply gone from Activity and from Home (`ACT-2`). "Iyun
  toʻlanganini qayerdan koʻraman?" — nowhere.
- **D30** Still installed. Uses it for Sevara only, and still edits the pinned Telegram message for
  Gulbahor and Odil aka.

**Day 7 review — uz**
> guruh ochdim, ijara 2 800 000 ni 3 ga boʻlolmadim. har safar qizil yozuv chiqadi. custom qilib oʻzim hisobladim.

_"I made a group, but it wouldn't split 2 800 000 three ways. Every time a red message comes up. I switched to custom and did the maths myself."_ — ★★★☆☆

**Day 30 review — uz**
> Sevara bilan ishlayapti, Gulbahor umuman kirmadi. Eng yomoni — pulni men olaman, lekin ilovada "oldim" degan tugma yoʻq. Har oy hammasini boshidan qayta yozaman.

_"It works with Sevara, Gulbahor never got in at all. The worst part — I'm the one who takes the money, but there's no 'received' button in the app. Every month I retype everything from the start."_ — ★★★☆☆

**What she did instead.** Kept the pinned Telegram message. Kept the exercise book for Gulbahor and the
landlord. Used Qarz-Qurs as a second, partial copy she trusts for one of three people.

**Ledger:** `SPLIT-1` `SPLIT-2` `SPLIT-3` `FLOW-01` `EFF-01` `PAY-B1` `FIT-01` `DEBT-1` `FIT-04` `ACT-2` `ONB-5` `ONB-8` `ONB-14` `LOC-N16`

---

### 05-household-rent-02 — Sevara Toshpoʻlatova, 26, F
**Toshkent shahri, Yunusobod · hamshira · 2 700 000 soʻm/oy**
iPhone XR · iOS 18.4 · Beeline · app language **Oʻzbekcha**

**Setup.** The flatmate who **pays**. Every month she hands Nilufar 933 333 for rent plus her third of
kommunal. In February there was a fight — Nilufar was certain Sevara had skipped a month, Sevara was
certain she had not, and neither had anything but memory. Sevara wants a receipt, not a ledger.

**Counterparties needed: 1** (Nilufar). **Installed: 1.**

**30 days**

- **D1** Found it herself on a Telegram tech channel and pushed it on Nilufar. Onboarding clean.
  MyID verified in one attempt — she has a biometric passport and did MyID last year for a bank card.
- **D3** **First value.** Nilufar records her share in the pair chat; Sevara accepts. Two taps.
- **D9** Hands over cash in the kitchen, records it herself from the Pay pill, hits "Record cash
  payment". Nilufar's phone shows the handover in the pair thread with Confirm / Dispute; she taps
  Confirm. The row settles. **This is the single cleanest end-to-end path in the whole cohort.**
- **D9** The push that told Nilufar cash was waiting read *"There is a new update in your account."* in
  English on an all-Uzbek phone (`PAY-6`, `PUSH-LANG`). Nilufar only saw it because Sevara said "qara".
- **D11** Small annoyance: Nilufar's equal-split refusals mean the amounts Sevara accepts are odd
  (933 334 one month, 933 333 the next). She does not mind; she can see why.
- **D18** Realises the app never reminds her that the 5th is coming (`DUE-1`). She sets a repeating
  iPhone reminder instead.
- **D26** Second cycle. Same amount, same title, typed again (`EFF-01`). She raises it with Nilufar:
  "takrorlash tugmasi boʻlsa boʻldi-da."
- **D29** Asked by a colleague whether it is worth installing. Says yes, with one condition: "sherigingiz
  ham oʻrnatsa."

**Day 7 review — uz**
> nihoyat toʻlaganimni isbotlash mumkin. Nilufar telefonida tasdiqladi, chek qoldi 👍

_"Finally I can prove I paid. Nilufar confirmed it on her phone and the receipt stayed. 👍"_ — ★★★★☆

**Day 30 review — uz**
> 3 oy davomida "men berdim" / "yoʻq bermading" deb janjallashardik. Endi yoʻq. Faqat har oy bir xil summani qaytadan yozish charchatadi, takrorlash tugmasi kerak.

_"For three months we argued 'I gave it' / 'no you didn't'. Not anymore. Only retyping the same amount every month is tiring — it needs a repeat button."_ — ★★★★★

**What she did instead.** Nothing. She stopped screenshotting her Click history into Telegram as proof,
which was the point. She still keeps an iPhone reminder for the 5th because the app has none.

**Ledger:** `EFF-01` `SPLIT-1` `DUE-1` `PUSH-LANG` `PAY-6`

---

### 05-household-rent-03 — Gulbahor Ismoilova, 33, F
**Toshkent shahri, Yunusobod · katta hamshira · 3 400 000 soʻm/oy**
iPhone 8 (used, Malika bozor) · iOS 16.7 · Uzmobile · app language **Русский**

**Setup.** The third nurse. Schooled in Russian, reads Cyrillic comfortably and Latin-script Uzbek
slowly and unwillingly. Pays her third to Nilufar in cash. Has no complaint about the current
arrangement and installed only because Nilufar asked twice.

**Counterparties needed: 2** (Nilufar, Sevara). **Installed: 0** — she never reached a state where
anyone counted as reachable.

**30 days**

- **D2** Installs. The phone is on Russian so the app opens in Russian, which suits her. Note: the
  iPhone 8 cannot run iOS 26, so none of the glass surfaces exist for her — the language pill on the
  welcome screen renders as a plain grey capsule she does not notice as a control (`ONB-18`).
- **D2** Step 3/6. Birth date and passport go green. Then the consent card: an **English** heading,
  three English bullets, and a toggle whose label is the sentence she is legally agreeing to — on an
  otherwise Russian screen (`ONB-5`). She reads enough English to recognise "biometric" and "personal
  data consent" and stops.
- **D3** Asks a doctor at work to read it. He shrugs. She decides she is not giving a face scan and a
  passport to what she calls "тетрадь для квартплаты".
- **D3** Taps **"Skip for now"** on step 3 and again on step 4, because the welcome screen told her MyID
  was optional (`ONB-4`, `ONBOARD-6`). Reaches Home.
- **D3** Home shows a 0 balance, an inert receive/pay bento, and a shield card where direct chats should
  be. The Chats tab is one full-screen "Подтвердить через MyID" card with one button. Activity is empty.
  Tapping "Record a debt" does not open a form — it opens the MyID sheet (`FIT-GATE-1`, `ONB-7`).
- **D4** Concludes the app is broken, not gated. Deletes it. Tells Nilufar the app "не работает".
- **D4–D30** Continues paying cash and saying so out loud, as before. **Churned day 4.**

**Day 7 review — ru**
> чтобы записать за квартиру надо паспорт и скан лица. это же тетрадь а не банк. удалила

_"To write down the rent you need a passport and a face scan. It's a notebook, not a bank. Deleted."_ — ★☆☆☆☆

**Day 30 review — ru**
> не пользуюсь. соглашение на английском, а я по-русски читаю. и без myid вообще ничего не открывается — пустое приложение, кнопки есть а не работают.

_"Not using it. The agreement is in English and I read Russian. And without MyID nothing opens at all — an empty app, the buttons are there but they don't work."_ — ★☆☆☆☆

**What she did instead.** Cash, out loud, in the kitchen. Exactly as before.

**Ledger:** `FIT-GATE-1` `ONB-4` `ONB-5` `ONB-7` `ONBOARD-6` `ONB-18`

---

### 05-household-rent-04 — Sardor Yoʻldoshev, 41, M
**Toshkent shahri, Chilonzor · maktab oʻqituvchisi + kechki repetitorlik · 4 200 000 soʻm/oy**
iPhone 12 · iOS 18.6 · Ucell · app language **Oʻzbekcha**

**Setup.** The archetype the brief asked for. His father's house in Chilonzor has one gas meter, one
electricity meter and one water account, and three married sons' families live in it. Sardor, the
eldest, pays the lot — this month **svet 214 000 + gaz 168 000 + suv 61 000 + internet 149 000 =
592 000 soʻm** — and then collects a third from each brother and from his married sister. He has been
photographing the kvitansiyalar into a family Telegram group called "Uy" for four years and every month
somebody argues about the electricity because one household has an air conditioner.

**Counterparties needed: 3** (sister Dilnoza; brother Bekzod; brother Otabek in Moscow).
**Installed: 1.**

**30 days**

- **D1** Heard about it from a colleague at school. Installs, verifies MyID cleanly — he is comfortable
  with it, he did MyID for the teachers' payroll portal.
- **D2** Creates a group "Uy — kommunal". Adds Dilnoza by phone. Tries to add Otabek and cannot: Otabek
  has lived in Moscow for six years on a **+7** SIM, and step 1 is a fixed non-tappable `+998` beside a
  9-digit field with no country control anywhere (`ONB-10`). Otabek is structurally excluded from the
  product. Bekzod is on a Redmi Note.
- **D3** Records the June kommunal as a group debt. Discovers the group form's "Record a Debt" is one
  level deeper than "New expense" (`DEBT-15`), then finds something that finally fits: group debts are
  always owed to whoever opened the form, and **he is always the creditor** (`FIT-03`, `DEBT-5`). For
  once the model matches his life.
- **D4** Cannot attach the kvitansiya photo. There is no camera button, no attach button, no gallery
  picker anywhere in the app (`NO-PHOTO`). This is the entire reason the Telegram group exists.
- **D4** Cannot break the total down either. One Title field, no note, no description, no message
  (`DEBT-9`, `CHAT-1`). He types `Iyun kommunal 592 000` into the title and the itemisation stays in
  Telegram.
- **D5** The 592 000 will not divide by three (`SPLIT-1` on the expense path). He switches to recording
  it as a debt with a member picker instead, which derives shares from the total and states a range —
  workable, but he does not understand why one screen refuses what another accepts.
- **D8** **First value.** Dilnoza accepts her share after he walks her through it on the phone. One of
  three siblings is now on the ledger.
- **D11** Bekzod is asked to install and says he will "keyinroq". He never does. Sardor cannot record
  Bekzod's share at all — no placeholder, no free-text name (`DEBT-1`, `FIT-01`).
- **D14** Dilnoza gives him 197 000 in cash at a family lunch. He cannot record receiving it
  (`FLOW-01`). He calls her that evening and talks her through recording it from her side.
- **D19** July bills arrive. He opens the app and types the whole thing again from an empty form
  (`EFF-01`). He had assumed the "Davr" field he filled in with "2026-yil iyun" would make it recur; it
  is decorative free text that nothing reads (`EXP-3`, `DEBT-17`).
- **D22** Nobody is reminded that the 10th is the electricity deadline. The app paints an overdue pill on
  his own screen and sends nothing (`DUE-1`, `EFF-03`). He posts in Telegram, as always.
- **D30** Still installed. Uses it for Dilnoza. The Telegram group is unchanged.

**Day 7 review — uz**
> kvitansiya rasmini qoʻyib boʻlmaydi. svet, gaz, suvni alohida yozib ham boʻlmaydi — faqat bitta sarlavha. akam Moskvada, +7 raqami bilan roʻyxatdan oʻtolmaydi.

_"You can't attach a photo of the bill. You also can't write electricity, gas and water separately — only one title. My brother is in Moscow, he can't register with a +7 number."_ — ★★☆☆☆

**Day 30 review — uz**
> Bitta singlim bilan ishladi, qolgan ikkitasi kirolmadi. Telegramdan voz kecholmadim — kvitansiya rasmi baribir oʻsha yerda. Ilova faqat jami summani saqlaydi, u ham bir oyda yoʻqoladi.

_"It worked with one sister, the other two couldn't get in. I couldn't give up Telegram — the receipt photo still lives there. The app only holds the total, and even that disappears after a month."_ — ★★★☆☆

**What he did instead.** Kept the "Uy" Telegram group as the primary record, because the photograph is
the record. Used Qarz-Qurs as a formal-looking total for the one sibling who installed it, mostly
because it made her pay faster.

**Ledger:** `NO-PHOTO` `CHAT-1` `DEBT-9` `ONB-10` `EFF-01` `FLOW-01` `FIT-01` `DEBT-1` `DEBT-15` `SPLIT-1` `DUE-1` `EFF-03` `EXP-3` `ACT-2`

---

### 05-household-rent-05 — Dilnoza Yoʻldosheva, 34, F
**Toshkent shahri, Sergeli · bogʻcha tarbiyachisi · 2 600 000 soʻm/oy**
iPhone 11 · iOS 18.5 · Mobiuz · app language **Oʻzbekcha**

**Setup.** Sardor's sister. Her family occupies two rooms in the father's house. She pays her third of
the kommunal to Sardor, usually late, usually after a reminder in the Telegram group that she finds
mildly humiliating in front of the brothers' wives. A private one-to-one record would suit her.

**Counterparties needed: 1** (Sardor). **Installed: 1.**

**30 days**

- **D3** Installs because Sardor asked. MyID verified — biometric passport from an Umra trip.
- **D5** Sardor records the June kommunal in the group. Her phone shows a push: **"Sardor Yoʻldoshev
  finalized an expense."** — English, on an all-Uzbek phone (`ACCEPT-2`, `PUSH-LANG`). She is at work,
  swipes it away.
- **D6** Opens the app to accept. Cannot find how. The group bubble shows the amount and "Siz
  qarzdorsiz…"; tapping it raises a Review sheet whose only button is **Done**. Long-press offers Pay /
  Details / Copy / Share, and Details opens the same dead sheet. Home is empty and Activity is empty,
  because no obligation exists until she accepts (`ACCEPT-1`). She concludes she has already accepted.
- **D7** Sardor calls. He cannot see her acceptance. Neither of them can work out where the button is.
- **D9** **First value.** Sardor re-sends it and she taps the *new* push immediately, which routes her
  to the expense detail with the Accept card. It works. She now understands that the notification is the
  only door, and she stops swiping them away.
- **D14** Hands Sardor 197 000 in cash. He cannot record it; she records it from her side and he
  confirms. Fine, but she notes the app made the person who received the money the passive one.
- **D21** Wants to check whether May was ever settled. It is not in Activity, not on Home, not in either
  balance list — settled rows are gone (`ACT-2`). She scrolls the Telegram group instead.
- **D24** Notices the Activity tab has exactly one section heading and it reads **"Nomaʼlum sana"**
  (`ACT-1`). "Sana qani?"
- **D30** Still using it, for Sardor only. Prefers it to the Telegram group specifically because it is
  private.

**Day 7 review — uz**
> akam yozdi deb inglizcha xabar keldi, bosmadim. keyin ilovada qabul qilish tugmasini topolmadim, hech qayerda yoʻq.

_"An English notification came saying my brother had recorded something, I didn't tap it. Then I couldn't find the accept button in the app — it isn't anywhere."_ — ★★★☆☆

**Day 30 review — uz**
> akam tushuntirgandan keyin ishlatyapman, telegramda hamma oldida yozishdan koʻra yaxshi. lekin toʻlangani butunlay yoʻqolib ketadi, may oyini tekshirolmadim. va sanasi "Nomaʼlum sana" deb turibdi.

_"I've been using it since my brother explained, and it's better than being written about in Telegram in front of everyone. But once it's paid it disappears completely — I couldn't check May. And the date just says 'Unknown date'."_ — ★★★★☆

**What she did instead.** Kept scrolling the Telegram group for history, because the app has none.

**Ledger:** `ACCEPT-1` `ACCEPT-2` `PUSH-LANG` `ACT-1` `ACT-2` `EFF-01` `DEBT-9` `FLOW-01`

---

### 05-household-rent-06 — Rustam Gaynutdinov, 57, M
**Toshkent shahri, Mirzo Ulugʻbek · nafaqadagi muhandis; ikkita kvartirani ijaraga beradi · ≈7 000 000 soʻm/oy**
iPhone 13 · iOS 18.6 · Beeline · app language **Русский**

**Setup.** Tatar-Uzbekistani, third generation in Tashkent. Two flats let out: one to Vadim Tsoy at
**3 500 000/oy**, one to a young family at **2 900 000/oy**. He wants one place that says who has paid,
who owes, and which month the shared water bill was split in. He has used a hardback notebook for
eleven years and it works; his son told him to try an app.

**Counterparties needed: 2** (Vadim; Nodira, flat 2). **Installed: 1.**

**30 days**

- **D2** Installs. MyID without hesitation — "это же государственное, я через my.gov.uz пенсию оформлял."
  Verified first attempt.
- **D4** Finds Vadim in contacts, opens a 1:1 chat, records July rent as a pair debt, "They owe me".
  The direction control and the plain-language sentence beneath it he calls "понятно, хорошо сделано".
- **D6** Nodira, flat 2, is asked to install. She is 26, on an iPhone XR, and refuses the face scan for
  a landlord's app. Half his portfolio is now unrepresentable (`FIT-01`, `FIT-GATE-1` on her side).
- **D8** Looks for a way to record that Nodira paid him 2 900 000 in cash, as a note if nothing else.
  There is no placeholder counterparty, no free-text name, and no receive-side action of any kind
  (`DEBT-1`, `FLOW-01`).
- **D11** **First value.** Vadim pays the rent, records the handover himself, and Rustam confirms it in
  the pair thread. It settles. Rustam is genuinely impressed by the two-sided confirmation and says so
  to his son.
- **D13** Then the realisation that ends it for him: **that only worked because the tenant did it.** On
  every row he is owed money on, there is no settlement action at all — the Pay affordance is computed
  for debtors only, and the long-press menu offers "Копировать сумму" and "Поделиться" (`FLOW-01`). A
  landlord is a creditor by definition. The app has no concept of him.
- **D17** Nothing reminded either party that the 1st had arrived (`DUE-1`, `EFF-03`). He phoned, as
  always.
- **D20** August. Types `3 500 000` and the same title into an empty form again. Looks for "повторить",
  "копировать", "шаблон". None exist (`EFF-01`).
- **D22** Tries to check June. June is settled, so it is gone (`ACT-2`). The notebook still has June.
- **D24** **Churns.** Goes back to the notebook. Leaves the app installed but stops opening it.

**Day 7 review — ru**
> я арендодатель. деньги получаю я. кнопки "получил" нет вообще — только жилец может отметить. это как?

_"I'm the landlord. I'm the one who receives the money. There's no 'received' button at all — only the tenant can mark it. How is that supposed to work?"_ — ★★★☆☆

**Day 30 review — ru**
> один жилец записал сам, второй отказался ставить myid. вернулся в тетрадь. сумма каждый месяц одна и та же, а вбивать заново. и оплаченный месяц просто исчезает — в тетради он остаётся.

_"One tenant recorded it himself, the second refused to do MyID. I went back to my notebook. The amount is the same every month yet you type it in from scratch. And a paid month simply disappears — in the notebook it stays."_ — ★★☆☆☆

**What he did instead.** The hardback notebook, unchanged. One line per flat per month, in pen.

**Ledger:** `FLOW-01` `EFF-01` `FIT-01` `DEBT-1` `DUE-1` `EFF-03` `ACT-2` `FIT-GATE-1`

---

### 05-household-rent-07 — Vadim Tsoy, 31, M
**Toshkent shahri, Yakkasaroy · backend dasturchi (outsource) · ≈32 000 000 soʻm/oy**
iPhone 15 Pro · iOS 26.1 · Ucell · app language **Русский**

**Setup.** Korean-Uzbek, Russian-schooled, works remotely for a Polish company. Rents Rustam's flat at
3 500 000 plus kommunal, and splits the internet and a food delivery habit with his girlfriend. He is
the only persona in this cohort running iOS 26, so he is one of two who ever sees the glass surfaces.

**Counterparties needed: 2** (Rustam; girlfriend Kamila, on a Samsung S23). **Installed: 1.**

**30 days**

- **D1** Rustam asked him to install it. Onboarding in Russian, MyID in one pass. He notes approvingly
  that the resend button carries the server's own cooldown and relabels itself.
- **D2** **First value.** Rustam records the July rent, Vadim accepts, pays cash on the 1st, records the
  handover, Rustam confirms. The receipt card, the "Cash confirmation pending" state and the
  quote-vs-executed reconciliation line all behave. He calls it "лучшая часть приложения".
- **D5** Kamila is on Android. No app exists for her. Their internet split stays in Telegram.
- **D9** Tries to record his rent payment the way he actually pays it in months when he is travelling —
  an Uzcard p2p transfer. There is no method but cash (`PAY-20`). He records the transfer as a cash
  handover and dislikes it: "я вру в собственном журнале."
- **D12** On the metro with no signal, opens the app to check what he owes. Skeleton, then an error
  card. Nothing is cached — no last-known balance, no chat list, nothing (`NET-N2`, `NET-01`).
- **D14** Opens Activity. Every row in his ledger sits under one heading: **"Неизвестная дата"**
  (`ACT-1`). As a backend developer he immediately guesses the balances endpoint sends no `created_at`,
  and writes exactly that in his diary entry.
- **D16** Exports the CSV. It works, entirely on-device, with a BOM and proper quoting. He is impressed
  and slightly puzzled that this is better engineered than the date grouping.
- **D19** Notes every push arrives in English on a phone whose everything is Russian (`PUSH-LANG`,
  `PUSH-N1`), including *"Rustam Gaynutdinov created a debt."*
- **D24** August rent. Types it from scratch (`EFF-01`). Searches the repo of his own patience for a
  template button.
- **D30** Still using it, for Rustam only. Would recommend it to a tenant, not to a landlord.

**Day 7 review — ru**
> нормально. записал аренду, хозяин подтвердил наличку в чате — это реально хорошо сделано.

_"Normal. I recorded the rent, the landlord confirmed the cash in the chat — that part is genuinely well done."_ — ★★★★☆

**Day 30 review — ru**
> Месяц пользуюсь. Плюсы: двустороннее подтверждение наличных — лучшее что тут есть, никто задним числом не скажет "ты не платил". CSV-экспорт работает. Минусы: 1) одна и та же аренда 3 500 000 каждый месяц вбивается с нуля, нет ни шаблона ни повтора; 2) я плачу переводом на Uzcard, а приложение знает только "наличные" — приходится врать в своём же журнале; 3) пуши всегда на английском, хотя у меня всё на русском; 4) во вкладке активности всё лежит под одним заголовком "Неизвестная дата"; 5) без интернета пустой экран, кэша нет вообще. Как записная книжка — ок, как продукт — сырое.

_"I've used it for a month. Pluses: two-sided cash confirmation is the best thing here — nobody can say afterwards 'you didn't pay'. CSV export works. Minuses: 1) the same 3 500 000 rent is typed from scratch every month, there's neither a template nor a repeat; 2) I pay by Uzcard transfer and the app only knows 'cash' — I have to lie in my own ledger; 3) pushes are always in English although everything of mine is in Russian; 4) in the Activity tab everything sits under one heading, 'Unknown date'; 5) with no internet the screen is empty, there's no cache at all. As a notebook — OK. As a product — raw."_ — ★★★★☆

**What he did instead.** Telegram for Kamila (Android). The app for Rustam. A calendar entry for the 1st.

**Ledger:** `EFF-01` `PAY-20` `PUSH-LANG` `PUSH-N1` `ACT-1` `NET-N2` `NET-01` `FIT-01`

---

### 05-household-rent-08 — Jamshid Ochilov, 21, M
**Toshkent shahri, Olmazor · TATU talabasi + kichik frontend ishlari · ≈2 200 000 soʻm/oy**
iPhone 12 (used) · iOS 26.0 · Humans · app language **Oʻzbekcha**

**Setup.** Four students share a 3-room flat near TATU. **Ijara 4 000 000 / 4 = 1 000 000** — it divides,
which turns out to matter more than anything else in this cohort. Internet 280 000 / 4 = 70 000. Plus an
"oshxona fondi" everyone throws money into. Today it is a 400-message Telegram group and a running
argument.

**Counterparties needed: 3.** **Installed: 3** — the only persona in the cohort with full coverage. All
four are students, all have biometric passports (two have travelled), all are on iPhones, all verified
MyID inside 48 hours.

**30 days**

- **D1** Installs, verifies, creates "Kvartira 4-uy". The glass surfaces render properly for him — he is
  one of two personas on iOS 26.
- **D2** **First value.** Records the rent as an equal-split group expense. `4 000 000 / 4` divides
  cleanly, the per-head preview says 1 000 000, Create works first time. The internet at 280 000 works
  too. He is delighted — this is the fastest happy path in the cohort and it happened *only* because his
  numbers were divisible.
- **D4** The oshxona fondi does not divide. 137 000 / 4 = 34 250 is fine; 205 000 / 3 (one flatmate was
  away) is refused (`SPLIT-1`). He learns Custom split and stops caring.
- **D6** All three flatmates accept. A working four-person ledger exists. He posts a screenshot in the
  Telegram group with "endi janjal yoʻq".
- **D10** First cash settlement. Islom hands him 1 000 000 in the kitchen. Jamshid records it as a
  group cash payment. It goes to "Cash confirmation pending". Islom's phone gets a push reading *"There
  is a new update in your account."* and deep-links to the group chat — **where nothing about the
  handover renders at all**. No Confirm button exists anywhere for him. The Activity badge stays 0
  (`PAY-B1`, `PAY-12`, `PUSH-GENERIC`). The debt stays fully owed on both sides.
- **D11** They try three more times, on three phones, convinced they are doing it wrong.
- **D13** Jamshid cancels the pending requests and they agree to settle "the old way" — say it out loud
  and mark it in Telegram. The app is now a recorder with no settlement.
- **D17** Sherzod, one of the four, moves out. There is no way to remove him from the group; the member
  rows do not respond to tap, swipe or long-press, and the toolbar menu has Add / Archive / Leave only
  (`GRP-1`). He keeps appearing pre-selected in every new expense.
- **D19** Also cannot rename the group after they take a new flatmate (`GRP-1`).
- **D21** Notices that Islom owes him 300 000 and he owes Islom 180 000 and the two never cancel out —
  a group never nets, though a 1:1 chat does (`NET-1`).
- **D25** August rent, typed again (`EFF-01`).
- **D30** Still using it. Recommends it, with a warning.

**Day 7 review — uz**
> 4 kishimiz 4 mln ijarani tekis boʻldik, ishladi. telegramdagi 300 ta xabardan yaxshi 🔥

_"The four of us split 4 mln rent evenly and it worked. Better than 300 messages in Telegram. 🔥"_ — ★★★★★

**Day 30 review — uz**
> yozish qismi zoʻr. lekin guruhda naqd pul topshirilganda hech kim tasdiqlay olmaydi — bildirishnoma keladi, chatda esa hech narsa yoʻq. bitta bola chiqib ketdi, uni guruhdan oʻchirib ham boʻlmaydi, nomini ham oʻzgartirib boʻlmaydi.

_"The recording part is great. But in a group nobody can confirm a cash handover — a notification comes and there's nothing in the chat. One guy moved out and you can't remove him from the group, and you can't even rename it."_ — ★★★★☆

**What he did instead.** Kept the Telegram group for settlement announcements. Used the app as the
authoritative record of who owes what, which is the half that works.

**Ledger:** `PAY-B1` `PAY-12` `PUSH-GENERIC` `GRP-1` `NET-1` `EFF-01` `SPLIT-1` `ACT-1`

---

### 05-household-rent-09 — Shohrux Nurmatov, 36, M
**Toshkent viloyati, Chirchiq · kimyo zavodida smena ustasi · 5 500 000 soʻm/oy**
iPhone 12 · iOS 18.5 · Uzmobile · app language **Oʻzbekcha**

**Setup.** He and his wife share a rented 2-room flat near the plant with his brother-in-law's family.
Ijara 3 200 000 split 60/40 (they have the bigger room), kommunal split by heads, ~1 900 000 and
~640 000 respectively. The split is uneven and often disputed, which is exactly the case a ledger should
own.

**Counterparties needed: 1** (brother-in-law Aliqul, 48). **Installed: 0.**

**30 days**

- **D1** Saw it in a Telegram channel about "yangi oʻzbek ilovalari". Installs, MyID verified in one go.
- **D2** Opens the app. Home is a zero balance with a "Record a debt" button. Taps it. The sheet asks
  "Who is this debt with?" over an empty state: *"No direct chats yet / A debt has two sides. Start a
  chat with a contact first, then record it here."* (`ONB-16`).
- **D2** Taps "Start chat" → Contacts → Sync contacts → grants permission. His entire phonebook comes
  back with **zero** Friends, because the server keeps only numbers that already have accounts and
  nobody he knows has one (`DEBT-1`, `FIT-01`).
- **D3** Asks Aliqul. Aliqul is on a Samsung A24 and works nights. There is no Android app. This is
  terminal and neither of them knew it before installing.
- **D4** Tries Contacts → Invite a Friend anyway. Types Aliqul's number, taps "Prepare Invitation", and
  gets an "Invite message" section with a Share button. The message contains no link — the URL the server
  minted is deliberately never shared because it resolves to nothing — just an install request and
  Shohrux's own phone number, over a footer stating that invite codes cannot be redeemed in the app yet
  (`FIT-04`, `DEBT-20`). He sends it to a man who cannot install the app.
- **D6** Opens the app on the plant floor, in a basement corridor with no signal. Blank, then an error
  card, then nothing. No cached balance, no cached anything (`NET-01`, `NET-N2`, `NET-N3`).
- **D9** Records nothing, because there is nothing he can record. His ledger has one member.
- **D13** **Churns.** Deletes it.
- **D13–D30** Back to a WhatsApp note-to-self and a monthly conversation.

**Day 7 review — uz**
> pochcham Samsungda. ilova faqat iPhone uchun ekan, buni oldindan bilmagan ekanman. yozadigan odam yoʻq.

_"My brother-in-law is on a Samsung. Turns out the app is iPhone-only, I didn't know that beforehand. There's nobody to record with."_ — ★★☆☆☆

**Day 30 review — uz**
> boʻsh ilova. qarz yozish uchun narigi odam ham oʻrnatishi, MyID qilishi va tasdiqlashi kerak ekan. bitta odam uchun umuman foydasi yoʻq.

_"An empty app. To record a debt the other person also has to install it, do MyID and accept, it turns out. For one person it's of no use at all."_ — ★☆☆☆☆

**What he did instead.** A note-to-self in WhatsApp, which is what he had before.

**Ledger:** `FIT-01` `DEBT-1` `ONB-16` `FIT-04` `DEBT-20` `NET-01` `NET-N2` `NET-N3`

---

### 05-household-rent-10 — Farrux Sharipov, 44, M
**Samarqand shahri, Bogʻishamol · taksi haydovchi; hovli sohibi · ≈4 800 000 soʻm/oy**
iPhone 11 · iOS 18.3 · Beeline · app language **Oʻzbekcha** (Tajik at home)

**Setup.** A courtyard house in Samarqand shared with his married brother Anvar's family. One gas meter,
one electricity meter, one water pipe, two households. Every month they split the bill roughly in half
and every few months they argue about the winter gas. They write it on the wall of the shed in pencil.

**Counterparties needed: 1** (Anvar, 39). **Installed: 1 — and it still did not work.**

**30 days**

- **D1** A passenger told him about it. Installs, MyID verified in one attempt.
- **D2** Anvar installs the same evening. Both brothers are now users. Farrux considers the hard part
  done.
- **D2** Anvar's MyID: birth date and passport go green, consent ticked, camera opens. The face scan
  fails. He is in the kitchen at 21:00 under one bulb, on a used iPhone 8 with a worn front camera. He
  tries five times, goes outside, tries again.
- **D3** Anvar hits the terminal wall: *"This account can't be verified — Trying again won't change
  this. Use a different number or contact support."* Back is disabled, the button reads Close
  (`ONB-15`). There is no phone number, no email, no Telegram handle and no support row anywhere in the
  app to act on that instruction (`FIT-SUPPORT`).
- **D4** Farrux goes to Contacts to open a chat with Anvar. Anvar's row is **disabled** with the caption
  *"They need to verify with MyID before you can start a money chat."* (`DEBT-3`). Installing was not
  enough; the app requires the counterparty to have passed a government face scan.
- **D7** Tries to find a way to record it as a note, a placeholder, anything. There is none (`DEBT-1`).
- **D9** Asks a cousin at the passport office. The cousin says Anvar's document is fine and it is
  probably the camera. There is no way to retry from a different device — MyID is bound to the number
  and the wall is terminal.
- **D15** **Churns.** Both brothers uninstall. Back to the pencil on the shed wall.

**Day 7 review — uz**
> akam ilovani oʻrnatdi, lekin yuzini skaner qilolmadi. 5 marta urindi. keyin "qoʻllab-quvvatlash xizmatiga murojaat qiling" deydi — murojaat qiladigan joy yoʻq, na raqam bor na email.

_"My brother installed the app but the face scan wouldn't take. He tried five times. Then it says 'contact support' — and there's nowhere to contact, no number and no email."_ — ★★☆☆☆

**Day 30 review — uz**
> oʻrnatgan bilan ish bitmas ekan. u tasdiqlanmagani uchun men u bilan chat ham ocholmayman, ismi kulrang boʻlib turadi. gaz pulini yana omborxona devoriga yozamiz.

_"Installing turned out not to be enough. Because he isn't verified I can't even open a chat with him — his name just sits there greyed out. We're writing the gas money on the shed wall again."_ — ★☆☆☆☆

**What he did instead.** Pencil on the shed wall. Unchanged for eleven years and still working.

**Ledger:** `DEBT-3` `ONB-15` `FIT-SUPPORT` `FIT-GATE-1` `FIT-01` `DEBT-1`

---

### 05-household-rent-11 — Malika Yusupova, 27, F
**Fargʻona shahri · ingliz tili oʻqituvchisi + onlayn darslar · 3 600 000 soʻm/oy**
iPhone 13 · iOS 18.6 · Ucell · app language **Oʻzbekcha**

**Setup.** Shares a 2-room flat with a colleague from the same school. **Ijara 1 800 000, kommunal
~320 000, split exactly 50/50.** Alternating months, one of them pays the whole thing and the other
settles up. Two people, even numbers, both engaged: the best-case configuration this product supports.

**Counterparties needed: 1** (Nozima, 29). **Installed: 1.**

**30 days**

- **D2** Both install after Malika reads about it in an English-teacher Telegram group. Both verify MyID
  — both have biometric passports from an IELTS-examiner trip.
- **D4** **First value.** A 1:1 pair chat, "They owe me" / "I owe them" stated in words, mode left at
  Collect Only. 1 800 000 / 2 = 900 000 divides. Nozima accepts. It takes four minutes.
- **D6** They discover pair netting: Malika owed Nozima 140 000 from a bill, Nozima owed her 900 000, and
  the app nets it to 760 000 automatically. Malika calls this the moment she understood the app
  (`NET-1` is a *group* defect; the pair behaviour is what she got).
- **D8** Fargʻona 4G is unreliable at school. She taps "Yaratish" on a stalled radio and the button greys
  out and spins for **a full minute** before an error appears. There is no cancel; the sheet's Cancel
  button is disabled while loading (`NET-N1`). She does this three times over the month and once
  force-quits.
- **D12** With no signal at all, the app shows an error banner on every tab and nothing else — four
  separate failure cards demanding four separate Retry taps, with no single "you are offline" state
  (`NET-N2`, `NET-N3`).
- **D16** No reminder for the 5th (`DUE-1`). She adds a shared iPhone reminder.
- **D19** Push arrives in English: *"Nozima Alimova created a debt."* Malika reads English fine and is
  amused rather than blocked, but notes that her mother would not (`PUSH-LANG`).
- **D24** Second cycle. Retypes everything (`EFF-01`). Writes in her diary: "why is there no 'oʻtgan
  oydagidek' button".
- **D30** Still using it, weekly. Would recommend, with the caveat that both people have to be on it.

**Day 7 review — uz**
> ikkovimiz 50/50, muammosiz boʻlindi. tugma bosganda baʼzan bir daqiqa kutadi, internet sekin boʻlsa.

_"The two of us are 50/50 and it split without a problem. When you press the button it sometimes waits a whole minute if the internet is slow."_ — ★★★★☆

**Day 30 review — uz**
> sherigim bilan yaxshi ishlayapti, tavsiya qilaman. eslatma yoʻqligi yomon — 5-sanani hech kim eslatmaydi. va har oy bir xil summani qoʻlda qayta yozaman, "oʻtgan oydagidek" degan tugma boʻlsa besh yulduz berardim.

_"It works well with my flatmate, I recommend it. The lack of reminders is bad — nobody reminds you of the 5th. And every month I retype the same amount by hand; if there were a 'same as last month' button I'd give five stars."_ — ★★★★☆

**What she did instead.** Kept a shared iPhone reminder for the 5th. Otherwise fully migrated off her
notes app.

**Ledger:** `EFF-01` `NET-N1` `NET-N2` `NET-N3` `DUE-1` `PUSH-LANG`

---

### 05-household-rent-12 — Ozoda Qodirova, 25, F
**Andijon shahri · tikuvchilik sexida usta · 3 200 000 soʻm/oy**
iPhone XR (used) · iOS 18.2 · Mobiuz · app language **Oʻzbekcha**

**Setup.** Married eight months. She and her husband Sanjarbek rent a 2-room flat for **2 200 000** and
send **400 000** a month to his mother for the gas at the family house. She earns slightly more than he
does and wants a private record of who actually put in what — not to argue, but because she has watched
her sister's marriage go wrong over exactly this.

**Counterparties needed: 2** (husband; qaynona). **Installed: 1.**

**30 days**

- **D2** Installs after a friend mentions it. MyID verified.
- **D3** Persuades Sanjarbek to install. He does, grudgingly, and verifies.
- **D5** Records the first thing: her 1 100 000 half of the rent. Uses **"I owe them"** because she
  thinks of the rent as owed to the household. The footnote changes to *"Bu qarz faollashishidan oldin
  uni siz qabul qilishingiz kerak."* She creates it, gets the "Saved as a draft" alert, sends it for
  approval — and then has to open the debt, scroll to the terms card, and **accept her own IOU**.
  Sanjarbek is never asked and never sees a decision (`DEBT-13`). Five steps for what she experienced as
  one act.
- **D7** **First value, of a sort.** A month's contributions are recorded. But nothing about it feels
  like a shared record; it feels like she is filing claims against her husband.
- **D9** Tries to annotate a 340 000 entry: it was the gas plus a plumber. One Title field, no note, no
  message, no photo (`DEBT-9`, `CHAT-1`, `NO-PHOTO`). She types "gaz + santexnik" into the title and
  loses the breakdown.
- **D11** The qaynona is 58, on a Nokia. Nothing is possible there (`FIT-01`).
- **D14** Sanjarbek sees a notification, asks what it means, and reads the debt title as an accusation.
  A short argument.
- **D18** She stops recording his contributions and records only hers, which makes the ledger useless.
- **D21** **Churns.** Deletes it. Notes in her diary that the app was not wrong, the *idea* of a formal
  obligation between spouses was wrong, and the app has no lighter register — no "shared note", only
  a legally-framed obligation with an acceptance document.
- **D21–D30** Back to a note in her phone that only she reads.

**Day 7 review — uz**
> erimga qarz yozish gʻalati ekan. yozdim, keyin oʻzim qabul qilishim kerak boʻldi. erim hech narsa koʻrmadi ham.

_"Writing down a debt against my husband turned out to be odd. I recorded it and then I had to accept it myself. My husband didn't even see anything."_ — ★★★☆☆

**Day 30 review — uz**
> oilada bunday ishlamas ekan — "qarz" degan soʻzning oʻzi janjal chiqaradi. izoh yozadigan joy yoʻq, rasm ham qoʻyib boʻlmaydi. oʻchirdim.

_"It turns out this doesn't work in a family — the word 'debt' itself starts an argument. There's no place to write a comment and you can't attach a photo either. I deleted it."_ — ★★☆☆☆

**What she did instead.** A private note in the iPhone Notes app. Nobody else sees it, which is what she
actually wanted.

**Ledger:** `DEBT-13` `CHAT-1` `NO-PHOTO` `DEBT-9` `EFF-01` `FIT-01`

---

### 05-household-rent-13 — Ulugʻbek Mamadaliyev, 38, M
**Namangan shahri · qurilish ustasi (brigada boshligʻi) · 6 500 000 soʻm/oy**
iPhone 12 · iOS 18.4 · Ucell · app language **Oʻzbekcha**

**Setup.** Three married brothers in their late father's house. Ulugʻbek pays the whole kommunal —
gas, electricity, water, rubbish, roughly **1 100 000 a month in winter** — and chases the other two
for their thirds. This has been going on for five years and it is the most reliable source of friction
in the family.

**Counterparties needed: 2** (brothers Ravshan and Doston). **Installed: 0.**
**MyID: not attempted.**

**30 days**

- **D1** A supplier showed him the app on a site visit. Installs that night.
- **D1** Step 3/6 asks for a birth date, passport series and number, and then a live camera face scan.
  He is on a building site, does not have his passport with him, and decides to do it later. Taps
  **"Skip for now"** — the welcome screen said MyID was optional (`ONB-4`, `ONBOARD-6`).
- **D2** Home is a zero-balance shell. Chats is one full-screen "MyID orqali tasdiqlang" card. Activity
  is empty. Every button he presses opens the same MyID sheet (`FIT-GATE-1`, `ONB-7`). He does not read
  it as a gate; he reads it as the app being broken.
- **D4** Asks Ravshan to install so they can "try it". Ravshan is on a Redmi Note 12. Doston has an
  Infinix. Neither can install anything.
- **D6** Decides there is no point doing a passport scan and a face scan for an app his brothers
  cannot use.
- **D9** **Churns.** Deletes it. **First value: never.**
- **D9–D30** Continues the five-year-old arrangement: pays the bills, photographs the kvitansiya, posts
  it in the brothers' Telegram group, and asks twice.

**Day 7 review — uz**
> "keyinroq" deb bosdim, ochilmadi. qayerni bossam bitta oyna chiqadi — "MyID orqali tasdiqlang". ilova buzuqmi deb oʻyladim.

_"I pressed 'later' and it didn't open. Wherever I press, one window comes up — 'verify with MyID'. I thought the app was broken."_ — ★☆☆☆☆

**Day 30 review — uz**
> akalarim oʻrnatmadi, biri Redmi'da, biri Infinix'da. iPhone'i boʻlmagan odam uchun umuman yoʻq ekan. bitta odam uchun foydasi yoʻq, daftar yaxshiroq.

_"My brothers didn't install it, one is on a Redmi and one on an Infinix. It turns out there's nothing for a person without an iPhone. For one person there's no use in it — a notebook is better."_ — ★☆☆☆☆

**What he did instead.** Photograph the kvitansiya, post it in the Telegram group, ask twice. Unchanged.

**Ledger:** `FIT-GATE-1` `ONB-4` `ONB-7` `ONBOARD-6` `FIT-01` `DEBT-1`

---

### 05-household-rent-14 — Zulfiya Ergasheva, 46, F
**Qashqadaryo viloyati, Qarshi shahri · tuman shifoxonasida hamshira · 2 600 000 soʻm/oy**
iPhone 8 (used, from her son) · iOS 16.7 · Uzmobile · app language **Oʻzbekcha**

**Setup.** Lives in a house with her married son's family. They split the gas and electricity, and she
collects 60 000 a month from each of two households for the internet. Small money, monthly, and a
constant low-grade misunderstanding.

**Counterparties needed: 2** (son Jahongir; neighbour Muattar). **Installed: 0.**
**MyID: failed.**

**30 days**

- **D1** Her son installed it for her after seeing it on Instagram.
- **D2** Step 3/6. She has a biometric passport, obtained for hajj. Enters the details; both fields go
  green.
- **D2** She needs the passport number and leaves the app to open the photo of the passport her son took.
  When she comes back the app is showing a full-screen **"Ilova qulflangan"** over her unfinished signup
  — app lock is on by default and the onboarding session already counts as logged in (`ONB-9`). She has
  Touch ID on the iPhone 8, so she gets back in, but she does not understand what happened and does it
  twice more.
- **D3** The camera step. The iPhone 8's front camera is 7 MP and scratched, the room is lit by one
  bulb, and it is 20:30 because that is when her shift ends. The liveness check fails. She tries at the
  window the next morning. It fails again.
- **D4** Attempt five. Then the terminal card: *"Bu hisobni tasdiqlab boʻlmaydi — Qayta urinish natija
  bermaydi. Boshqa raqamdan foydalaning yoki qoʻllab-quvvatlash xizmatiga murojaat qiling."* Back is
  disabled (`ONB-15`).
- **D4** She looks for the support contact. Profile has exactly two legal rows — Terms and Privacy
  Policy — and no email, no phone, no Telegram, no help row anywhere in the app (`FIT-SUPPORT`). And she
  cannot reach Profile anyway, because she never completed onboarding.
- **D5** Her son tries on his phone using her number. Same wall.
- **D6** **Churns.** He deletes it for her. **First value: never.**
- **D6–D30** Back to a school exercise book on the fridge.

**Day 7 review — uz**
> yuz skaneri ishlamadi. xonada yorugʻlik kam deb oʻyladim, ertalab derazaga chiqdim, baribir boʻlmadi.

_"The face scan didn't work. I thought there wasn't enough light in the room, in the morning I went over to the window, and it still didn't work."_ — ★☆☆☆☆

**Day 30 review — uz**
> telefonim eski, kamerasi yaxshi emas. "qoʻllab-quvvatlashga murojaat qiling" deydi, lekin ilovada na raqam bor na pochta. tasdiqlanmasang ichida hech narsa yoʻq. oʻgʻlim oʻchirib tashladi.

_"My phone is old and the camera isn't good. It says 'contact support' but there's no number and no email in the app. If you're not verified there's nothing inside it. My son deleted it."_ — ★☆☆☆☆

**What she did instead.** The exercise book on the fridge, as before.

**Ledger:** `ONB-15` `FIT-SUPPORT` `FIT-GATE-1` `ONB-9` `ONB-4` `ONB-14`

---

### 05-household-rent-15 — Doniyor Rasulov, 49, M
**Buxoro shahri · oziq-ovqat doʻkoni egasi · ≈11 000 000 soʻm/oy**
iPhone 13 · iOS 18.5 · Beeline · app language **Oʻzbekcha**

**Setup.** Owns a shop with a flat above it, which he lets to his shop assistant Sanjar's family for
**1 900 000/oy**. The shop and the flat share one water account and one electricity meter, so every
month he apportions the bill and deducts the flat's share. Two moving parts, one counterparty, done
monthly for six years on the back of a delivery pad.

**Counterparties needed: 1** (Sanjar, 24). **Installed: 1.**

**30 days**

- **D2** Installs after Sanjar shows him. MyID verified without fuss.
- **D3** Sanjar installs and verifies — he is 24, on an iPhone 11, and has a biometric passport.
- **D5** **First value.** Records July rent as a pair debt. Sanjar accepts the same afternoon. Doniyor
  likes that the direction is stated in words and that the acceptance is explicit; it is closer to a
  tilxat than his delivery pad.
- **D8** Records the flat's share of the electricity: he apportions 340 000 of a 1 260 000 bill. Types
  the title `Iyul svet (kvartira ulushi)` and wishes he could write the meter readings somewhere.
  There is no note field (`DEBT-9`) and no photo slot for the kvitansiya (`NO-PHOTO`).
- **D12** **The mistake.** Typing quickly on the shop counter, he enters **19 000 000** instead of
  1 900 000 for August rent and finalizes it. Then: the overflow menu offers "Copy amount" and, only
  while it is still an untouched draft, "Delete draft". After finalize there is no Edit, no Cancel and
  no Void — the backend exposes no update route (`EDIT-1`). The wrong figure sits in the thread
  permanently. He has to ask Sanjar to reject it, then re-record.
- **D14** The shop's stockroom is a half-basement with no signal. He opens the app there twice and gets
  nothing — no cache, no last-known figure (`NET-N2`, `NET-01`).
- **D18** Sanjar hands him the rent in cash. Doniyor cannot record receiving it (`FLOW-01`); Sanjar
  records it and Doniyor confirms in the pair chat. It works, but Doniyor observes that the app made
  the tenant the responsible party for the landlord's book.
- **D26** August. Retypes everything (`EFF-01`).
- **D30** Still using it, once a month, for Sanjar only.

**Day 7 review — uz**
> ijarani yozdim, Sanjar qabul qildi. normalniy, tilxatga oʻxshab qoladi.

_"I recorded the rent and Sanjar accepted it. Normal — it comes out looking a bit like a written IOU."_ — ★★★★☆

**Day 30 review — uz**
> bir marta 1 900 000 oʻrniga 19 000 000 yozib yuborganman. tuzatib ham, oʻchirib ham boʻlmaydi — oʻsha yerda turibdi, faqat u rad etsa boʻlarkan. doʻkonning pastida internet yoʻq, u yerda umuman ochilmaydi.

_"Once I typed 19 000 000 instead of 1 900 000. You can't fix it and you can't delete it — it just sits there, the only way out is for him to reject it. There's no internet downstairs in the shop, it doesn't open there at all."_ — ★★★☆☆

**What he did instead.** Kept the delivery pad as a backup specifically because of the 19 000 000
incident. "Qogʻozni oʻchirib boʻladi."

**Ledger:** `EDIT-1` `NET-N2` `NET-01` `FLOW-01` `EFF-01` `DEBT-9` `NO-PHOTO`

---

### 05-household-rent-16 — Nodirabegim Otajonova, 30, F
**Xorazm viloyati, Urganch · turizm agentligida menejer · 4 000 000 soʻm/oy**
iPhone 12 · iOS 18.3 · Ucell · app language **Oʻzbekcha**

**Setup.** During the Xiva season, three colleagues share a rented flat in Urganch. **Ijara 2 400 000 /
3 = 800 000** — it divides. What does not divide is everything else: a shared kitchen fund that runs at
**137 000, 205 000, 92 000, 318 000** a week depending on who cooked, plus the internet.

**Counterparties needed: 2.** **Installed: 1** (Feruza; the third, Shahnoza, refused MyID).

**30 days**

- **D2** Installs, MyID verified. Creates a group, adds Feruza. Shahnoza installs, reads the passport +
  face-scan step and declines — "ish uchun kvartira-ku, pasportim nega kerak" (`FIT-GATE-1` on her side).
- **D6** **First value.** Rent recorded, 2 400 000 / 3 = 800 000, equal split accepted first try. Feruza
  accepts. The two-thirds of the flat that is on the app is working.
- **D7** The kitchen fund. `137 000 / 3` → the preview says **"≈ 45 666 soʻm"**, she taps Create, error
  buzz, red banner (`SPLIT-1`, `SPLIT-2`). She tries 205 000: refused. 92 000: refused. 318 000: works
  (318 000 % 3 = 0). She cannot see the pattern and concludes the app is randomly broken.
- **D9** Feruza works out that Custom split gets through, so for a week they do long division for every
  bag of groceries (`SPLIT-3`). Three amount fields per shop, on a decimalPad, with a total that must
  match exactly. She once types `45 666,67` because the ru keyboard offers a comma and gets a server 422:
  *"Bu valyutada kasr qism ishlatilmaydi."* (`DEBT-7`).
- **D12** They give up on the kitchen fund entirely and keep it in Telegram. The app holds rent only.
- **D16** A cash settlement in the group never gets confirmed by Feruza — no card, no button, nothing in
  the thread (`PAY-B1`). They stop trying.
- **D20** Notices Activity has one heading, "Nomaʼlum sana" (`ACT-1`).
- **D25** Next month's rent, typed again (`EFF-01`).
- **D30** Still installed. Opens it once a month. Would not recommend.

**Day 7 review — uz**
> ijara 800 000 dan boʻlindi, yaxshi. lekin oshxona puli 137 000 ni uchga boʻlmaydi, rad etadi. nega — tushunmadim.

_"The rent divided into 800 000, good. But it won't split the 137 000 kitchen money three ways, it refuses. Why — I don't understand."_ — ★★★☆☆

**Day 30 review — uz**
> faqat ijara uchun ishlataman. mayda xarajatlarga umuman toʻgʻri kelmaydi — har safar kalkulyator bilan oʻzim boʻlaman, keyin uchta katakka yozaman. oshxona pulini yana telegramga koʻchirdik.

_"I only use it for the rent. It's completely unsuitable for small expenses — every time I divide it with a calculator myself and then type it into three boxes. We moved the kitchen money back to Telegram."_ — ★★☆☆☆

**What she did instead.** Telegram for the kitchen fund, which is 90% of the transactions and 20% of the
money.

**Ledger:** `SPLIT-1` `SPLIT-2` `SPLIT-3` `DEBT-7` `PAY-B1` `EFF-01` `ACT-1` `FIT-GATE-1`

---

### 05-household-rent-17 — Ayjamal Qalliyeva, 52, F
**Qoraqalpogʻiston Respublikasi, Nukus · maktab oshpazi · 2 400 000 soʻm/oy**
iPhone X (used, set up by her nephew) · iOS 16.7 · Uzmobile · app language **Русский** (default)

**Setup.** Karakalpak first language, Karakalpak Cyrillic reading, some Russian, spoken Uzbek. Lives in
half a duplex; she and the family in the other half share a water pump and a gas line and split the
bills every month, always in cash, always after a short negotiation.

**Counterparties needed: 2** (neighbour Qurbanbay; her daughter). **Installed: 0.**
**MyID: failed.**

**30 days**

- **D1** Her nephew installed it, saying it would "stop the arguing with Qurbanbay aka".
- **D1** The phone reports `ru-UZ` because the nephew set it up, so the app opens in Russian
  (`LOC-N16`). She reads Russian slowly. **There is no Karakalpak option** — the app offers en / ru / uz
  only, and Latin-script Uzbek is not a script she reads. She never finds the small grey globe pill in
  the corner (`ONB-18`).
- **D2** Step 3/6. Her passport is the old non-biometric booklet — she has never travelled abroad and
  renewed the paper one at the mahalla. She enters the series and number; the format check passes
  (two Latin capitals and seven digits), so the client lets her continue.
- **D2** The server rejects it. The card turns red. The consent text above it was in **English** on a
  Russian screen and she had ticked it without being able to read it (`ONB-5`).
- **D3** Her nephew tries three times, then reads the requirement properly: MyID needs a biometric
  passport. She does not have one and would need to apply for one, pay the fee and wait — for an app
  that records the water bill (`ONB-4`).
- **D3** Without MyID there is no session at all. **Churns day 3. First value: never.**
- **D3–D30** Continues the monthly negotiation with Qurbanbay aka at the gate, in Karakalpak, in cash.

**Day 7 review — uz**
> pasportim eski, biometrik emas. ilova ichkariga qoʻymadi. suv pulini yozish uchun yangi pasport olishim kerak ekan.

_"My passport is old, not biometric. The app wouldn't let me in. It turns out I need to get a new passport in order to write down the water money."_ — ★☆☆☆☆

**Day 30 review — uz**
> qoraqalpoqcha yoʻq, ruscha ochildi, oʻzbekchasi lotin — men oʻqiy olmayman. va pasportsiz umuman hech narsa. men uchun emas ekan.

_"There's no Karakalpak, it opened in Russian, and the Uzbek is Latin — I can't read that. And without a passport, nothing at all. It turns out it isn't for me."_ — ★☆☆☆☆

**What she did instead.** Nothing changed. Cash and a conversation at the gate.

**Ledger:** `ONB-4` `FIT-GATE-1` `LOC-N16` `ONB-5` `ONB-18` `ONB-10`

---

### 05-household-rent-18 — Aziza Xolmatova, 34, F
**Sirdaryo viloyati, Guliston · bank operatsionisti · 4 500 000 soʻm/oy**
iPhone 13 · iOS 18.6 · Mobiuz · app language **Русский**

**Setup.** She and her older sister Mahliyo (in Tashkent) rent a flat in Guliston for their mother:
**1 600 000 ijara + ~280 000 kommunal, split exactly in half.** Neither of them lives there. Everything
is settled by **Uzcard p2p and Click** — Aziza pays the landlord, Mahliyo transfers her half. Nobody has
handed anybody cash in two years.

**Counterparties needed: 1** (Mahliyo). **Installed: 1.**

**30 days**

- **D2** Installs. As a bank teller she is fluent in this kind of product and MyID does not bother her at
  all. Verified in one pass.
- **D3** Mahliyo installs and verifies.
- **D5** **First value.** Pair debt, 1 600 000 / 2, "They owe me". Mahliyo accepts. Clean.
- **D5** **Then the problem that defines her month.** Mahliyo sends 940 000 by Uzcard. Aziza opens the
  pay flow to record it and finds the sheet is titled "Записать платёж", carries a **Наличные** badge, a
  "What happens next" card saying no bank transfer was initiated, and no other method — `PaymentMethodEnum`
  has one case (`PAY-20`). There is no Payme, no Click, no Uzum, no Humo, no Uzcard. Every real
  settlement in her household has to be recorded as a cash handover that never happened.
- **D7** She raises this in her diary with the specificity of someone who processes card transactions for
  a living: "в моём журнале написана неправда, и это журнал долгов."
- **D9** Also notes she is the creditor and cannot record receiving the transfer at all — Mahliyo has to
  (`FLOW-01`). So the untruth has to be entered by the other person.
- **D14** Wants to check whether June was settled. It is gone (`ACT-2`). Her bank instincts are offended:
  a ledger with no history is not a ledger.
- **D17** Opens Activity. One heading: **"Неизвестная дата"** (`ACT-1`).
- **D22** No reminder on the 3rd, which is when the landlord expects the money (`DUE-1`).
- **D27** July. Typed from scratch (`EFF-01`).
- **D30** Still using it. Says she will keep it until something better appears, and describes it as
  "черновик приложения".

**Day 7 review — ru**
> с сестрой пополам, записалось нормально. но мы переводим через Click, а тут только "наличные".

_"Half and half with my sister, it recorded fine. But we transfer through Click and here there's only 'cash'."_ — ★★★★☆

**Day 30 review — ru**
> каждый перевод приходится отмечать как наличные — это неправда в моём же журнале долгов. оплаченное исчезает совсем, истории за прошлые месяцы нет. и во вкладке активности всё под одним заголовком "Неизвестная дата". пока пользуюсь, но это черновик.

_"Every transfer has to be marked as cash — that's a lie in my own debt ledger. Paid items disappear completely, there's no history for past months. And in the activity tab everything is under one heading, 'Unknown date'. I'm still using it, but this is a draft."_ — ★★★☆☆

**What she did instead.** Kept her Click transfer history as the real proof, and used Qarz-Qurs as the
agreement layer only.

**Ledger:** `PAY-20` `FLOW-01` `EFF-01` `ACT-1` `ACT-2` `DUE-1`

---

## Surprises — things the ledger did not predict

1. **Android was the biggest counterparty blocker, ahead of MyID.** Six of the seventeen unreachable
   counterparties — Aliqul (09), Ravshan and Doston (13), Bekzod (04), Kamila (07) and Muattar (14) —
   are on a Samsung, a Redmi or an Infinix. No amount of onboarding work reaches them. Three personas
   discovered this only *after* installing and verifying, which is the worst possible ordering. `FIT-01`
   under-states the problem: the counterparty must not only be registered and verified, they must own an
   iPhone.

2. **Households settle by card, not cash.** Aziza and Vadim independently described recording a
   Click/Uzcard transfer as a cash handover as **lying in their own ledger**. `PAY-20` is filed as
   "nothing in payments moves money", which is a fair description of a missing rail. The sharper harm is
   that the one method that does exist is *factually wrong* for a large share of this cohort's real
   settlements, and the app forces the user to assert it.

3. **The cohort's defining role is the one the product cannot serve.** "One payer fronts everything and
   collects" *is* the household/ijara pattern. That person is the creditor. `FLOW-01` means there is no
   receive-side action anywhere: no "I got it", no collect-all, no write-off. Five personas hit it and
   Rustam churned over it specifically. The app models the debtor's world completely and the collector's
   world not at all.

4. **Rent numbers do not divide by three.** This is not an edge case, it is arithmetic. With
   `major_amount % participant_count == 0` as the rule, roughly two thirds of three-way splits are
   refused, and Tashkent ijara clusters on round millions and half-millions that fail. 2 500 000,
   2 800 000, 3 500 000, 520 000, 137 000, 205 000, 92 000 — every one refused. Meanwhile the preview
   says `≈ 933 333 soʻm` with no warning, so the careful user is the one misled (`SPLIT-2`).

5. **Nobody wanted a chat. Everybody wanted one photo slot.** Not one of the eighteen asked for messaging
   — they all have Telegram and are content with it. What three asked for, unprompted, was somewhere to
   put the kvitansiya (Sardor, Ozoda, Doniyor). The product has the chat *shape* (bubbles, avatars, a
   composer bar) and neither the messages nor the attachments, which reads as a half-built messenger
   rather than a deliberate ledger.

6. **"Recurring" is not a feature request here, it is the product.** Twelve of eighteen hit `EFF-01`.
   Four named a repeat or template button unprompted (Sevara, Malika, Rustam, Vadim) and Malika said it
   would have made her rating five stars. The free-text `Period` field made this worse rather than
   better — two personas filled in "2026-yil iyun" believing it would generate next month, and it is
   decorative.

7. **Karakalpak does not exist in the app, and nobody had noticed.** The three-language set (en/ru/uz)
   silently excludes the first language of ~2 million people, and the Uzbek that is offered is Latin,
   which older Cyrillic-schooled readers in Nukus and Qarshi cannot use. This is not in the ledger at all.

8. **A formal obligation is the wrong register for a household.** Ozoda deleted the app with no technical
   failure whatsoever. The problem was that recording a spouse's contribution produced a hashed acceptance
   document, a legally-framed consent sentence and the word *qarz*. There is no lighter mode — no shared
   note, no informal tally. In a family, formality is the friction.

9. **Installing is not joining.** Farrux's brother installed the app and it changed nothing, because
   `DEBT-3` disables the contact row until the counterparty passes MyID. Two households in this cohort
   had 100% install coverage and 0% usable coverage. Any funnel that counts installs will read this
   cohort as a success.

10. **The iOS 26 glass work is invisible to 16 of 18.** Only Vadim (iPhone 15 Pro) and Jamshid (iPhone 12,
    updated) run iOS 26. Everyone else is on 18.x or, for two personas, 16.7 on an iPhone 8/X. Whatever
    the glass surfaces cost to build and to make hit-testable, this cohort did not see them.

---

## What would move this cohort's number

Ranked by personas whose rating would plausibly change, using only fixes the ledger shows are possible:

| Fix | Personas affected | Note |
|---|---:|---|
| Repeat-last / duplicate a debt or expense | 12 | Purely client-side. Four personas named it unprompted. |
| A receive-side "I got the money" for the creditor | 5 | Needs a backend route; `FLOW-01` is a genuine API gap, not a client hardcode. |
| Distribute the equal-split remainder instead of refusing | 4 | The **server already does this** (`intdiv` + one-minor-unit remainder). The refusal is a client-only guard. Removing it fixes `SPLIT-1`, `SPLIT-2` and `SPLIT-3` at once. |
| Localized push bodies | 4 | Needs a server change *and* a Notification Service Extension; today nothing on the device can rewrite a locked-screen banner. |
| A note field | 3 | The API already carries `note` into the signed acceptance document; every call site sends `nil`. |
| Group cash confirmation (`PAY-B1`) | 3 | Blocks the settlement half of the product in the scope roommates reach for first. |
| Keep settled rows visible (`ACT-2`) | 3 | `/me/balances` is OPEN-only; a monthly ledger with no history is not a ledger. |
| One photo attachment per item | 2 | Not possible today — no endpoint accepts a file. |
| Any non-cash payment method | 2 | Card-to-card is how this cohort actually settles. |
