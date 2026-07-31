# Cohort 03 — Family and relative loans

_222-persona longitudinal simulation · 2026-07-31 · build 1.0.0 (45) at HEAD `b3f9bfc` · n = 19_

> **SYNTHETIC PRE-MORTEM — NOT REAL USER RESEARCH.** Every person below is a fictional composite built to stress the verified build-45 ledger. Nothing here is a testimonial, a retention forecast, or evidence that real Uzbek users like or dislike Qarz-Qurs. The reviews are written to sound real precisely so that the failure modes are legible; they are not quotes from anyone.

---

## 0. Study-arm design — read this before any number below

The build-45 ledger carries two independent sign-in blockers:

- **ONB-1** — `POST /auth/verify-otp` returns `{phone, phone_confirmed, phone_confirmation_token, expires_at}` and the client decodes `OTPVerificationPayload { token, user }`. Any correct code produces a decode failure, six blanked boxes and "Something went wrong. Please try again." No attempt is consumed, so the user can retype a correct code forever.
- **ONB-2** — no SMS sender exists anywhere in wepay. In production the code is hashed and discarded; in dev/staging it is the constant `111111`.

Run literally, a 30-day cohort of this build produces nineteen identical one-line transcripts ending at step 2/6. That is the true fact about the shipped binary and it is stated again in the outcome, but it yields no product-fit signal at all.

So this cohort was modelled as a **seated, operator-assisted arm**, which is the only way a pilot of this build could physically happen: the study operator sat with each participant, ran sign-in against a locally patched staging client (the two-field decode corrected, `111111` used in place of an SMS), and handed the phone back at the Home screen. **Everything from step 3/6 onward is simulated against shipped, unpatched build-45 behaviour** — MyID, the identity gate, contact sync, the debt forms, cash handovers, groups, splits, pushes, offline behaviour.

Four personas still never reached the ledger even with the operator sitting next to them, for reasons the patch does not touch: no biometric passport (06), a counterparty on a `+7` SIM (17), a counterparty with a button phone (15), and a refusal to hand biometrics to a private app after reading the English-only consent (12).

**Every rating in this file is therefore an upper bound.** On the shipped Release build, which points at `https://qarz-qurs.uz/api`, all nineteen personas are a 1★ at day 1 with `first_value_day = 0`.

---

## 1. Why this cohort matters more than its size

Family and relative loans is structurally the **best-fit segment in the entire product**, and it is worth being explicit about why, because it changes how the failures should be read.

- The loans are large, single, and one-to-one — the exact shape `CreatePairDebtView` was built for.
- They are interest-free by cultural norm (riba is avoided), so `COLLECT_ONLY` — now the default on both forms — is semantically correct with no explanation needed.
- Repayment is slow, partial and in cash over months, which is exactly what the pair cash-handover loop with receiver confirmation models well.
- Above all: **the counterparty is motivated.** A bazaar customer will not install an app to owe you 40 000 soʻm. A son-in-law who owes his wife's father 60 million will install anything, complete MyID, and thank you for it.

That last point is measurable here. Across the cohort, **20 of 28 needed counterparties (71%) actually got onto the app** — the highest reachability of any cohort in the study. FIT-01 is a much weaker constraint on family money than it is anywhere else.

Which means the failures recorded below are almost entirely **product** failures, not adoption failures. Where these nineteen people fell over, they fell over on things the app does or does not do — not on the social problem of getting the other person to install.

---

## 2. Cohort composition

| Region | n | Notes |
|---|---:|---|
| Toshkent shahri | 4 | incl. one Korean-Uzbek, one Russian-schooled bank employee |
| Toshkent viloyati | 1 | Chirchiq |
| Samarqand | 2 | one Tajik-Uzbek household |
| Fargʻona | 2 | Qoʻqon, Fargʻona shahri |
| Andijon | 1 | Asaka |
| Namangan | 1 | Chust |
| Qashqadaryo | 1 | Qarshi |
| Surxondaryo | 1 | Denov |
| Buxoro | 1 | Tajik-Uzbek |
| Xorazm | 1 | Urganch |
| Jizzax | 1 | student |
| Navoiy | 1 | Zarafshon |
| Qoraqalpogʻiston | 1 | Nukus, Karakalpak |
| Andijon (2nd) | 1 | — |

Devices: eleven of nineteen are on hardware that **cannot run iOS 26** (iPhone 8, 8 Plus, X, XR, XS, SE 2020, 11), so a majority of this cohort never sees the glass UI at all. Four phones were at or near full storage at install time; two installs failed on the first attempt because of it.

Language at day 30: 12 Oʻzbekcha, 6 Русский, 1 English. Two personas run Russian *by accident* — LOC-N16 is real here, their phones report `ru-UZ` and neither noticed the globe pill on Welcome.

---

## 3. Outcome

| Metric | Result |
|---|---:|
| Day-7 mean | **2.63** (sum 50 / 19) |
| Day-30 mean | **2.68** (sum 51 / 19) |
| Week → month | up 5, flat 8, down 6; mean delta +0.05 |
| Reached first value at all | 15 / 19 |
| ...by day 7 | 8 / 19 |
| Churned before day 30 | 7 / 19 |
| Recommend = yes | 4 / 19 |
| MyID verified | 16 · failed 1 · refused 2 |
| Counterparty reachability | 20 / 28 (71%) |

The week→month movement is near-flat but it is not stable underneath: **five people rose because they abandoned groups and re-recorded everything as one-to-one debts**, and six fell because a cash handover, a due date or a group settlement failed on them in weeks 3–4. The product's one strong loop and its one broken loop are pulling in opposite directions and roughly cancelling.

**The single most damaging finding in this cohort is PAY-B1** — a group cash handover can never be confirmed, because the receiver's app is never told it exists. Three personas hit it, and it destroyed two of them, because "siblings splitting a parent's hospital costs" is inherently a group scenario with cash moving in both directions.

**The single strongest finding is the pair loop.** Two personas (01, 14) rated 5★ at day 30, and both did the same thing: one big COLLECT_ONLY debt, a verified counterparty, monthly cash handovers confirmed in the 1:1 thread. That loop works, and it solves a real and painful problem — the awkwardness of asking a relative for money back. It should be the product.

---

## 4. Personas

---

### 03-family-loans-01 — Rustam Yoʻldoshev

**58, m · Chirchiq, Toshkent viloyati · retired factory foreman, now runs an avtozapchast point · ~9 000 000 soʻm/oy · iPhone 11, iOS 18.6 · Ucell, 4G · Oʻzbekcha**

**The father who lent 60 million to his son-in-law.** Two years ago he gave his kuyov Sardor 60 mln for a Cobalt. There was no paper. Since then he has not once been able to raise it at a dasturxon without his daughter's face changing. His actual goal is not accounting — it is **never having to ask again**.

Heard about it from his daughter, who read about it in a Telegram channel.

**Days 1–3.** Operator-assisted sign-in. MyID: his passport is a 2021 biometric one, the series/number match `^[A-Z]{2}[0-9]{7}$`, the face scan works on the second attempt in daylight by the window. The unprompted iOS notification alert lands the instant the OTP is accepted (**ONB-8**) — he taps Allow because he taps Allow on everything. On day 2 he leaves the app to find his passport in the sandiq and comes back to "App Locked" over an unfinished signup (**ONB-9**); Face ID gets him back in but he did not understand what happened. Sardor installs on day 2 (iPhone 13, verifies in four minutes). Day 3: Rustam records **60 000 000 soʻm, "Mashina uchun", They owe me, Collect Only**, due date set to next March, Period left blank. Sardor accepts within the hour.

**Days 4–30.** Sardor pays 5 000 000 in cash on the 8th, the 17th and the 28th. Each time Sardor records the handover, Rustam gets a push, opens the 1:1 thread, sees "Cash from Sardor · 5 000 000 soʻm · Pending receiver confirmation", and taps Confirm. It works every time. The balance moves. **This is the loop the product is for and it is intact.**

What annoys him: there is nowhere to write *what the loan was* (**DEBT-9** — no note field; the title carries "Mashina uchun" and nothing else, no mention of the agreed 12 months). The pushes are in English (**PUSH-LANG**) and say nothing useful. He set a due date and nothing ever happens on it (**DUE-1**). He never learns that his 1:1 debt carries no legal-evidence marking while a casual group dinner split would (**DEBT-10**) — which is the one thing that would have mattered to him if he had known.

**What he did instead:** nothing. He stopped keeping the parallel note in his phone's Notes app on day 11.

> **Day 7 (uz, 4★)** — "kuyovim bilan 60 mln ni yozib qoʻydim, ikkalamiz ham koʻrib turibmiz. endi soʻrashim shart emas. myid biroz uzoq boʻldi."
> *"I wrote down the 60 million with my son-in-law, both of us can see it. Now I don't have to ask. MyID took a while."*

> **Day 30 (uz, 5★)** — "besh oy gapirolmagan narsani ilova gapirdi. har oy pul beradi, men tasdiqlayman, tamom. faqat izoh yozadigan joy yoʻq — mashina qaysi, qanday kelishganimiz — buni yozolmadim. baribir besh yulduz."
> *"The app said the thing I couldn't say for five months. Every month he pays, I confirm, done. Only there's no place to write a note — which car, what we agreed — I couldn't write that. Five stars anyway."*

---

### 03-family-loans-02 — Sardor Ismoilov

**31, m · Yunusobod, Toshkent shahri · junior backend developer · 22 000 000 soʻm/oy · iPhone 13, iOS 26.1 (sees the glass UI) · Beeline · Русский**

The kuyov from persona 01. Russian-schooled, runs everything in Russian. He is the **debtor**, and his motivation is the mirror of his father-in-law's: he wants a record so that in three years nobody can say he only paid back thirty.

**Days 2–5.** Installs the day after Rustam asks. Verifies in four minutes. Accepts the 60 mln debt. As a developer he immediately notices that the Activity tab renders every row under a single heading, "Неизвестная дата" (**ACT-1**), and assumes his account is broken. He also notices Period and Due date sitting next to each other with nothing explaining the difference (**DEBT-17**) and picks Due date on the correct guess.

**Day 17 — the confusing hour.** He hands over 5 000 000, records the cash payment, and then out of habit opens the debt itself to check. The debt detail shows the **full 60 000 000 remaining and a live "Record Repayment" button** (**PAY-16**). He taps it, it prefills, he taps Review Payment, and the sheet answers **"Всё оплачено — по этому пункту платить нечего"** with the CTA greyed to "All settled" (**PAY-B2**). Two screens, one tap apart, asserting opposite facts. He assumes he double-paid and phones Rustam, who has not confirmed yet. Once Rustam confirms, everything reconciles.

**Days 18–30.** He notices that with the chat open in front of him, nothing ever arrives live (**PUSH-N4** — realtime is `NO` in both configurations); he has to pull to refresh. He keeps using it because the underlying record is correct and it is doing its job with his father-in-law.

**What he did instead:** he keeps a screenshot of each confirmed handover in a Telegram "Saved Messages" chat, because he does not fully trust an app that shows him two different remaining balances.

> **Day 7 (ru, 4★)** — "нормально, направление долга понятное, спорить не о чем. дата везде «Неизвестная дата» — это баг?"
> *"Normal, the debt direction is clear, nothing to argue about. The date everywhere says 'Unknown date' — is that a bug?"*

> **Day 30 (ru, 4★)** — "внёс наличку, экран долга всё равно показывает полную сумму, жму оплатить — пишет «Всё оплачено». два разных ответа на одном экране. в остальном пользуюсь."
> *"I recorded the cash, the debt screen still shows the full amount, I tap pay — it says 'All settled'. Two different answers one screen apart. Otherwise I use it."*

---

### 03-family-loans-03 — Dilnoza Raximova

**36, f · Samarqand shahri · school English teacher, plus private tutoring · 3 400 000 soʻm/oy · iPhone XR, iOS 18.7.2 · Mobiuz · Oʻzbekcha**

**The woman lending to her brother without telling her husband.** Over eight months of tutoring money she saved 14 million and gave it to her brother Bekzod for an ijara deposit in Urgut. Her husband does not know and must not. She is not hiding theft — the money is hers — but the conversation would be impossible.

What she wants from the app is **a private, accurate record that her husband will never see**, and a way to not have to nag her brother.

**Days 1–4.** Signs in with the operator, verifies. She specifically likes that app lock is on by default and that the app switcher shows a blur. Bekzod installs day 3. Day 4 she records 14 000 000, They owe me, Collect Only.

**Day 4, 21:40 — the incident.** Her phone is face-up on the dasturxon during oshxona clean-up. It lights: **"Qarz Qurs — Bekzod Raximov created a debt."** in English (**PUSH-LANG**, **PUSH-GENERIC**). Her husband, who reads enough English for that, asks what Qarz Qurs is and who Bekzod owes. She says it is a group chat about school. She does not sleep well.

The notification permission she never consciously granted was requested unprompted the second her OTP was accepted (**ONB-8**) — she has no memory of allowing it.

**Days 5–9.** She turns push off entirely from Profile. Now she gets no signal at all, and because realtime is disabled (**PUSH-N4**) the app is only ever as fresh as her last manual pull. On day 9 she discovers per-chat mute on a long-press in Chats and re-enables push with Bekzod's thread muted. That is the right answer and it took her five days to find.

**Days 10–30.** The ledger itself is fine. Bekzod repays 1 500 000 twice; she confirms both. Then on **day 26** she idly opens Profile → Delete Account, thinking about what happens if this ever gets found, and reads: **"Settle every open amount before deleting your account."** with a single OK button (**FIT-DEL**). She cannot leave the product until her brother finishes repaying — a fact nobody told her before she put a secret into it. That is the thing she remembers at day 30.

**What she did instead:** she keeps a folded paper in her passport cover with the four figures on it, and always did. She has not thrown it away.

> **Day 7 (uz, 2★)** — "akamga bergan pulimni yozdim. lekin kechqurun telefonimda inglizcha xabar chiqdi va erim koʻrdi. bunday boʻlishini kutmagandim."
> *"I recorded the money I gave my brother. But in the evening an English notification came up on my phone and my husband saw it. I didn't expect that."*

> **Day 30 (uz, 3★)** — "ovozsiz qilgandan keyin yaxshi boʻldi. hisob toʻgʻri turibdi. lekin qarz yopilmaguncha akkauntni oʻchira olmas ekanman — buni oldindan aytish kerak edi."
> *"After I muted it, it got better. The record is accurate. But it turns out I can't delete my account until the debt is closed — they should say that up front."*

---

### 03-family-loans-04 — Feruza Qodirova

**44, f · Qoʻqon, Fargʻona · nurse at a tuman polyclinic · 3 100 000 soʻm/oy · iPhone 11, iOS 18.6 · Ucell · Oʻzbekcha**

**Siblings splitting a parent's hospital costs.** Her father had a stroke on 2 July. Five siblings; roughly 19 million in medicines, a private MRI, transport and a nurse over the month; different siblings pay different bills at different times, and nobody is keeping track. She is the eldest daughter and by default the organiser. She installed because a colleague at the polyclinic mentioned it.

**Days 1–2.** Signs in, verifies, creates a group **"Ota davolanishi"**.

**Day 2 — the counterparty wall.** Of four siblings she needs:
- Otabek (Qoʻqon, iPhone 12) — installs, verifies. ✅
- Nilufar (Qoʻqon, iPhone XR) — installs, verifies. ✅
- Akmal (Moscow, migrant) — has a **+7 Beeline RU number**. Step 1/6 shows a fixed, non-tappable `+998` and a 9-digit field (**ONB-10**). His Uzbek SIM is in a drawer in Qoʻqon. He cannot create an account at all. ❌
- Zilola (Qoʻqon) — Samsung Galaxy A15. The app is iPhone-only. ❌

**Days 3–7.** Group works with three of five. Day 5 she records a 3 800 000 share and Otabek accepts — her one moment of real value.

Day 5 also breaks her twice:
- She tries to split the 4 700 000 pharmacy run three ways. The preview says "Teng boʻlinadi — 3 kishidan har biri ≈ 1 566 666 soʻm" with an approximation sign and **the Create button fully enabled** (**SPLIT-2**). She taps it, feels the error buzz, and gets a red banner saying the total must divide equally (**SPLIT-1**). Nothing tells her the fix is Custom. She spends twenty minutes and gives up on that bill.
- Otabek paid 4 000 000 for the MRI. Feruza tries to record it and finds the group debt form has **no creditor field** — it silently records everything as owed to *her* (**FIT-03 / DEBT-5**), with a caption telling her to open a direct chat with him instead, which no group screen provides a route to (**DEBT-4**). Otabek is not going to sit down and record his own; he is a welder and he is at the hospital.

**Day 11 — Nilufar never accepts.** The push arrived in English ("Feruza Qodirova finalized an expense.", **ACCEPT-2**), Nilufar swiped it away on the bus, and there is **no in-app route to the Accept card for a standalone group expense** (**ACCEPT-1**). Feruza spends a phone call trying to talk her to a screen that does not exist.

**Day 14 — the blocker.** Otabek hands Feruza 2 000 000 in cash at the hospital and records it in the group as a cash payment. Feruza's phone shows **nothing**. No card, no row, no badge — a group cash handover is never delivered to the receiver (**PAY-B1**), the Activity badge is structurally always zero for the person who has to act (**PAY-12**), and the `/me/cash-payment-requests` route does not exist (**CASH-INBOX**). The 4 000 000 debt stays fully owed on both sides. Otabek shows her his screen saying "Cash confirmation pending". She has no button.

Also across the month: reciprocal amounts between her and Otabek never cancel, because group netting ships disabled while the identical pair feature is on (**NET-1**).

**Day 18 — churn.** She stops opening it. She tells the family group it "does not work properly".

**What she did instead:** a Telegram group called "Ota" where each sibling sends a photo of every receipt and she posts a running total as a pinned message once a week. It is worse in every way except that it works with five people, two operating systems and a +7 number.

> **Day 7 (uz, 2★)** — "5 aka-uka, 2 tasi ilovaga kira olmadi. rossiyadagi akamning raqami +7, umuman yozib boʻlmaydi. teng boʻlish ham ishlamadi."
> *"5 siblings, 2 of them couldn't get into the app. My brother in Russia has a +7 number, you can't enter it at all. The equal split didn't work either."*

> **Day 30 (uz, 1★)** — "ukam 2 million naqd berdi va ilovada belgiladi, men hech narsa koʻrmadim, tasdiqlay olmadim. otamning davolanishi shunday hisobga muhtoj emas. telegramga qaytdik."
> *"My brother handed over 2 million in cash and marked it in the app; I saw nothing and couldn't confirm it. My father's treatment doesn't need a ledger like that. We went back to Telegram."*

---

### 03-family-loans-05 — Oybek Nurmatov

**41, m · Asaka, Andijon · assembly-line worker at UzAuto · 6 500 000 soʻm/oy · iPhone 12, iOS 26.0 · Beeline · Oʻzbekcha**

Borrowed 45 million from his older brother Ulugʻbek for a Cobalt down payment. The reason he wants it written down is not his brother — it is their **wives**, who have a running disagreement about how much has actually been returned. He is the debtor and he installed first.

**Days 1–6.** Verifies day 1. Ulugʻbek (49, greenhouse farmer, Andijon tuman) has an **iPhone 8 on iOS 16.7 with 14 GB of 16 used** — the install fails twice before he deletes three years of to'y videos. Then the MyID face scan fails three times in the ayvon in the evening; on day 5 he does it outside in the morning and it passes on the fourth attempt. Nothing in the app tells him "try it in better light".

**Day 6 — the self-signing loop.** Oybek records **45 000 000, I owe them**. The footnote changes to "Bu qarz faollashishidan oldin uni siz qabul qilishingiz kerak" — *you* must accept this debt. He taps Create Debt, gets "Qoralama sifatida saqlandi", taps "Tasdiqlashga yuborish", opens the debt, scrolls to the terms card, and **accepts his own IOU** (**DEBT-13**). Five steps for what he experienced as one decision. His brother — the actual creditor, the person whose claim this is — is never asked to confirm anything. Which is precisely the thing his brother's wife wanted.

**Days 7–30.** He repays 3–4 million most weeks in cash and records it; Ulugʻbek confirms, usually a day or two late because he opens the app rarely. That part works.

What does not: there is no reminder of any kind (**DUE-1 / EFF-03**), and there is no way to write anything to his brother inside the "chat" — no text field, no photo, no attachment (**CHAT-1**). So the coordination still all happens on the phone, and the app is a passive record of it. On day 12, at the mahalla with 3G, the "Kod yuborish"-style spinner on a create action hung for a full minute with no cancel (**NET-N1**) and he force-quit.

**What he did instead:** the family still uses a Telegram voice-message exchange to agree each payment; the app records it afterwards. He is honest that this is a duplication.

> **Day 7 (uz, 3★)** — "akamdan olgan pulni yozdim, keyin ilova mendan oʻzim yozgan qarzni oʻzim qabul qilishimni soʻradi. gʻalati."
> *"I recorded the money I took from my brother, then the app asked me to accept my own debt myself. Strange."*

> **Day 30 (uz, 3★)** — "yozib qoʻyish uchun boʻladi. eslatma yoʻq, xabar yozib boʻlmaydi, baribir telefon qilaman. daftardan koʻra chiroyli, foydasi bir xil."
> *"It works for writing things down. No reminders, you can't write a message, I still have to call. Prettier than a notebook, same usefulness."*

---

### 03-family-loans-06 — Gulnora Yoʻldosheva

**63, f · Chust, Namangan · retired teacher; pension 1 900 000 plus dried-fruit and knife sales at the bozor · ~3 000 000 soʻm/oy · iPhone X (handed down from her son), iOS 16.7 · Uzmobile, 3G · Русский (by accident)**

Lent 8 million to her nephew for a private-university tuition instalment. She reads **Cyrillic** fluently and Latin Uzbek slowly and grudgingly, like most of her generation — so a Latin-only Oʻzbekcha build is not usable for her at reading speed. Her phone reports `ru-UZ`, the app opens in Russian (**LOC-N16**), and she never notices the footnote-sized globe pill on Welcome (**ONB-18**). The accident is a mercy: Russian is the language she can actually read.

**Day 1.** On 3G at the edge of Chust, the primary button spins for the **full 60-second URLSession default** with no cancel and no timeout configured (**NET-N1**). She thinks the phone has frozen and restarts it. Second attempt, with the operator, gets her through.

**Day 2 — the wall.** Step 3/6 asks for a passport series and number in the format `AD1234567` — exactly two capital Latin letters and seven digits (**ONB-10**), with `is_resident: true` hardcoded. Her passport is the **old non-biometric booklet renewed in 2014**. The number does not fit the mask, and even if it did there is no biometric document behind it to face-scan against. The field refuses with "Check the format of the passport data." She tries her nephew's passport number by mistake, then her own again.

She taps "Skip for now", which the Welcome screen had told her was allowed, and lands on a Home with a zero balance, a shield glyph where the chats belong, and a "Record a debt" button that opens the MyID sheet instead of a form (**ONB-4**, **ONB-7**, **FIT-GATE-1**). Every money surface in the app is a gate card.

**Day 3 — churn.** She phones her son in Tashkent. He cannot fix it. On the MyID card the app tells her to **contact support**; there is no phone number, email, Telegram handle or help row anywhere in the product (**FIT-SUPPORT**, **ONB-15**). She deletes it.

Her nephew, meanwhile, had installed and verified on day 2 in eleven minutes — the 24-year-old with a 2023 biometric passport had no trouble at all. The relationship still cannot be recorded, because the *lender* is the one who is locked out.

**What she did instead:** the same green school exercise book she has used since 2009, one line per person, a date and an amount, kept in the drawer under the television.

> **Day 7 (ru, 1★)** — "паспорт старый, не биометрический. дальше не пускает. кнопка отправки кода висела минуту, думала телефон завис."
> *"My passport is old, not biometric. It won't let me go further. The send-code button hung for a minute, I thought the phone had frozen."*

> **Day 30 (ru, 1★)** — "не смогла войти вообще. написано обратиться в поддержку, а поддержки в приложении нет."
> *"I couldn't get in at all. It says contact support, and there is no support in the app."*

---

### 03-family-loans-07 — Jasurbek Abdullayev

**29, m · Qarshi, Qashqadaryo · driver/contractor on a gas-field service crew · 8 000 000 soʻm/oy · iPhone 12, iOS 26.1 · Ucell · Oʻzbekcha**

Lent 12 million to his qaynogʻa (wife's brother) toward a to'y. This is a **quda-adjacent** debt — money between two families joined by marriage — which is the most socially expensive kind to chase. He wants a neutral third thing to point at.

**Days 1–3.** He verifies fine. Then he asks his qaynogʻa to install, and gets the single most common Uzbek objection to this product, stated plainly: *"nega pasportimni skaner qilishim kerak, bu davlat ilovasimi?"* — why do I have to scan my passport, is this a government app? A face scan and a passport number, handed to a private company, to record a family matter that has always been handled by word. He refuses (**FIT-01**).

**Days 4–8.** Jasurbek tries every bridge the app offers:
- **Contacts → Invite a Friend** → types the number → "Prepare Invitation" → a share sheet with an install message and his own phone number. The URL the server minted is deliberately never shared because it resolves to nothing (**FIT-04**, **DEBT-20**). The qaynogʻa reads it on Telegram and does not reply.
- **Contacts → Enter Invite Code** — a live, chevroned row that opens a sheet, accepts a 16-character string, and answers "Invite codes aren't available yet" (**DEBT-2**). He had assumed this was the way in.

He also reads the consent document at step 3 and notices it is in English on an otherwise fully Uzbek screen (**ONB-5**) — which, when he later tries to reassure his qaynogʻa that it is safe, he cannot actually do, because he does not know what he agreed to either.

**Days 9–30.** On day 11 his own younger brother installs to settle a 2 000 000 loan for a phone. That gets recorded and works fine — his only first value, and not the debt he cared about. He opens the app perhaps twice a week after that. The 12 million exists nowhere.

**What he did instead:** nothing changed. The 12 million lives where it lived: in his head, in his wife's head, and in one Telegram message from March that he has starred.

> **Day 7 (uz, 2★)** — "qaynogʻam pasportini skanerlashdan bosh tortdi. «bu davlat ilovasimi?» dedi. men uni majburlay olmayman."
> *"My brother-in-law refused to scan his passport. 'Is this a government app?' he said. I can't force him."*

> **Day 30 (uz, 2★)** — "taklif kodini yubordim — ishlamaydi ekan, oʻzi yozib turibdi. faqat ukam bilan bitta kichik qarz yozdim. asosiy 12 million hech qayerda yoʻq."
> *"I sent an invite code — turns out it doesn't work, it says so itself. I only recorded one small debt with my younger brother. The main 12 million isn't anywhere."*

---

### 03-family-loans-08 — Nodira Ergasheva

**33, f · Chilonzor, Toshkent shahri · operations specialist at Uzum Bank · 14 000 000 soʻm/oy · iPhone 15, iOS 26.1 · Beeline · Русский**

Lent her cousin **$2 500** toward a beauty salon fit-out. Dollar-denominated family lending is entirely normal in Tashkent for anything above roughly 20 million. She does KYC for a living, so MyID does not bother her in the slightest — she is, if anything, reassured by it.

**Days 1–2.** Both verify same-day; cousin installs on her recommendation. She records the debt on day 2. Getting to USD is the first irritation: currency lives under "More Options", and once `/enums` widens the list the **pair** form becomes a plain 76-row `.menu` pull-down with no search, while the group form one screen family over gets a searchable sheet (**DEBT-16**). She scrolls.

**Days 3–20.** Fine. She likes the receipt discipline and the fact that "Recorded" is reserved for a confirmed leg.

**Day 21 — the dispute she cannot undo.** Her cousin repays the equivalent of $500 **in soʻm** — 6 350 000 — because that is what the salon took that week. The cousin records the handover against the USD leg. Nodira's confirm dialog reads: **"Only confirm after receiving $500 in cash."** No tender amount, no tender currency, no rate is on the wire or on any screen (**PAY-3**). She did not receive dollars. As a bank person her instinct is to not attest to something false, so she taps **Dispute** — and it is terminal. She is given no field to say why, the stored reason is the server's canned string, there is no appeal and no re-open (**PAY-15**). The cousin sees "Not recorded" and nothing else.

They resolve it by phone in four minutes and re-record it as a soʻm leg. But she has now permanently marked her cousin's honest repayment as disputed in a ledger that presents itself as evidence.

She also notices the currency card's promise — "we convert at the rate shown when you review" — is not kept: `POST /pay` re-derives its own rate (**PAY-8**), and the receipt only catches the drift after she has committed. And the Activity tab is one heading, "Неизвестная дата" (**ACT-1**).

**Days 22–30.** Still using it, for the record rather than for the settlement flow.

**What she did instead:** she moved the actual repayment coordination to a Payme/Uzum transfer with a comment field, and uses the app only to hold the headline number.

> **Day 7 (ru, 4★)** — "удобно, но валюту искать в списке из семидесяти строк без поиска — это издевательство."
> *"Convenient, but hunting for the currency in a seventy-line list with no search is a joke."*

> **Day 30 (ru, 3★)** — "сестра отдала сумами по долларовому долгу, а мне окно предлагает подтвердить получение 500 долларов. я нажала «оспорить» и это уже не отменить. для банковского человека это несерьёзно."
> *"My cousin repaid in soʻm against a dollar debt, and the dialog asks me to confirm receiving 500 dollars. I tapped 'dispute' and that can't be undone. For someone who works in a bank this is not serious."*

---

### 03-family-loans-09 — Shuhrat Ochilov

**47, m · Denov, Surxondaryo · owns a small qurilish/lumber doʻkon · 11 000 000 soʻm/oy · iPhone XR (used, bought at Malika) · Mobiuz, 4G in town, nothing at the yard · Oʻzbekcha**

Lent 25 million to his younger sister's husband for an operation in Tashkent. He is not worried about being repaid; he is worried about **the two families remembering different numbers in a year**.

**Days 1–4.** MyID fails twice (the XR front camera in a dim office) and passes on day 3 in the yard at noon. The kuyov installs and verifies quickly — he is motivated, he wants proof he is repaying. Day 4 the 25 000 000 is recorded and accepted.

**Days 5–14.** Two things erode it.

First, **offline**. His lumber yard and the container row behind it have no usable signal. The app has no cache of any kind — an ephemeral `URLSession` with `urlCache = nil`, no CoreData, no SwiftData, no file store (**NET-01**, **NET-N2**). Standing at the yard with his kuyov in front of him, wanting to check one number, the app shows grey placeholder blocks and then an error card. His daftar works in that exact spot. He mentions this in both reviews.

Second, **nothing chases anybody**. He set a due date. Nothing happened on it — no push, no badge, no SMS, no in-app nudge, and no "Remind" button anywhere (**DUE-1**, **EFF-03**). And he cannot improvise one, because the thread has no message composer (**CHAT-1**).

**Day 15 — the finding that ends it.** At a to'y his kuyov presses 3 000 000 in cash into his hand between the plov and the dessert, as these things happen. Shuhrat, the **creditor**, opens the app to record that he received it — and there is no such action. A receive row's long-press menu offers "Copy amount" and "Share"; the only settlement action in the entire product is payer-initiated (**FLOW-01**). All three cash routes act on a request the payer must create first. His kuyov does not open the app for nine days. For nine days Shuhrat's ledger says he is owed money he is holding.

**Day 24 — churn.** He stops.

**What he did instead:** back to the A5 daftar under the till, which he never actually stopped keeping. His kuyov keeps the app because his side of it works.

> **Day 7 (uz, 3★)** — "yozdim, kuyov qabul qildi, yaxshi. lekin omborda internet yoʻq, ilova boʻsh turadi. daftar u yerda ham ishlaydi."
> *"I recorded it, my brother-in-law accepted, good. But there's no internet at the warehouse, the app just sits empty. The notebook works there too."*

> **Day 30 (uz, 2★)** — "toʻyda menga 3 million naqd berdi. men olganimni ilovaga yoza olmayman — faqat pul beruvchi yozarkan. u esa ilovani ochmaydi. 9 kun kutdim, keyin daftarga yozdim."
> *"At a wedding he gave me 3 million in cash. I can't record that I received it — only the payer can. And he doesn't open the app. I waited 9 days, then wrote it in the notebook."*

---

### 03-family-loans-10 — Zulfiya Xolmatova

**39, f · Buxoro shahri · hotel front-desk supervisor; Tajik-Uzbek household, Tajik at home · 4 500 000 soʻm/oy · iPhone 11, iOS 18.6 · Ucell · Oʻzbekcha**

Split her mother's cataract surgery — 6 000 000 — with her two sisters, one in Buxoro and one in Tashkent. Front-desk work makes her comfortable with software; she found it in the App Store herself while looking for "qarz daftar".

**Days 1–7 — the group attempt.** All three verify (the Tashkent sister on an iPhone 13, the Buxoro sister on an XR). She creates a group and an expense. **6 000 000 / 3 = 2 000 000 exactly**, so the equal split is accepted — a rare clean case, and worth noting: SPLIT-1 spared her only because her number happened to divide.

Then it stalls. The Tashkent sister gets an English push ("Zulfiya Xolmatova finalized an expense.", **ACCEPT-2**), swipes it away on the metro, and **there is no in-app route back to the Accept card** (**ACCEPT-1**). Zulfiya spends two phone calls describing a button that does not exist on her sister's screen. The expense sits unaccepted, so no obligation exists, so it appears nowhere on Home or Activity either.

**Day 8 — the workaround, and the day she gets value.** She gives up on the group and records the same money as **two separate 1:1 debts**, 2 000 000 each. In a 1:1 chat, tapping the item opens the full screen *with* the Accept card — so both sisters accept within an hour. Everything works from that point.

She cannot delete the abandoned group, or rename it, or remove anyone from it (**GRP-1**), so she archives it and it sits in her Chats list forever.

**Days 9–30.** Both sisters repay in two instalments; the pair cash-handover loop confirms cleanly each time. She notes with irritation that between her and her Buxoro sister, small amounts owing in both directions never cancel inside a group but do in a 1:1 (**NET-1**) — she found the right shape by accident.

**What she did instead:** nothing, in the end. Her workaround *is* the product working. But she arrived at it by abandoning the feature the app pushed her toward.

> **Day 7 (uz, 2★)** — "guruh qildim, opam xabarni oʻchirib yuborgan va endi qabul qiladigan tugmani topolmayapti. inglizcha kelgan ekan xabar."
> *"I made a group, my sister deleted the notification and now she can't find the accept button. The notification came in English."*

> **Day 30 (uz, 4★)** — "guruhni tashladim, ikkita alohida suhbatda yozdim — shunda ishladi. onamning operatsiyasi puli endi aniq. guruhni oʻchirib boʻlmaydi, arxivladim."
> *"I gave up on the group and recorded it in two separate chats — then it worked. My mother's operation money is clear now. You can't delete a group, so I archived it."*

---

### 03-family-loans-11 — Bekzod Raximov

**30, m · Urgut, Samarqand · marble workshop labourer · ~5 000 000 soʻm/oy, variable · iPhone 12 mini, iOS 26.0 · Ucell · Oʻzbekcha**

Dilnoza's brother (persona 03). The **debtor** on 14 million for an ijara deposit. His sister asked him to install and he did it the same evening, because the alternative was her asking him about it in person, which neither of them wants.

**Days 3–5.** Verifies on the first attempt. Accepts the debt on day 5.

**Days 6–30.** He repays 1 500 000 twice, in cash, at his mother's house. Both times he records the handover and Dilnoza confirms it. He genuinely likes the two-sided confirmation — it means his repayments are not just his word. This is the same loop as personas 01/02 and it holds.

His complaints are narrow and fair:
- He wanted to photograph the ijara shartnoma and attach it. There is no camera button, no attach button, no gallery picker anywhere in the product, and no endpoint that would take a file — the camera is used in exactly one place, MyID liveness (**NO-PHOTO**).
- There is nowhere to write context (**DEBT-9**).
- Once the sheet is dismissed the receipt is gone; there is no payment history list (**PAY-18**), though the pair thread keeps the confirmed card, which mostly saves it.
- He hit the PAY-B2 contradiction once on day 14 and phoned his sister about it (**PAY-B2**).
- The thread looks like a messenger and cannot carry a message (**CHAT-1**).

**What he did instead:** he still sends his sister a Telegram message before each repayment, because the app cannot carry "I'll bring it Saturday".

> **Day 7 (uz, 4★)** — "opamdan olgan pulni yozib qoʻydik. qaytarganimni u tasdiqlaydi, shu narsa yoqdi."
> *"We wrote down the money I took from my sister. She confirms what I return — I liked that."*

> **Day 30 (uz, 4★)** — "normalniy. shartnoma rasmini qoʻyadigan joy boʻlsa yaxshi edi. qolgani joyida."
> *"Normal. It would be good if there were somewhere to put a photo of the contract. The rest is fine."*

---

### 03-family-loans-12 — Aziza Tursunova

**27, f · Mirzo Ulugʻbek, Toshkent shahri · product designer at a local studio · 19 000 000 soʻm/oy · iPhone 15 Pro, iOS 26.1 · Beeline · English**

Lent her parents 18 million for a roof repair before the autumn rain. She is the most design-literate person in the cohort and came in wanting to like it — she had seen the app's screens on a Telegram design channel and thought they were the best-looking local product she had seen.

**Day 1 — the refusal.** She runs the app in English, so the consent document at step 3/6 is in her language and she actually **reads it**: roughly ten paragraphs of markdown covering **biometric and liveness processing**, with a toggle whose label is the sentence being legally agreed to, and Continue disabled until it is on (**ONB-5**, and its consequence for everyone else — an English-only legal card dropped into an Uzbek screen, which she notices and calls out).

She weighs it: a government-grade face scan and a passport number, given to a private consumer app, in order to write down that she gave her mother and father money for a roof. She declines. **MyID refused.** She then discovers the Welcome screen's promise that MyID is optional is false — Skip lands her on a shell where every money surface is a shield card (**ONB-4**, **FIT-GATE-1**), and there is no support route to ask anyone about it (**FIT-SUPPORT**).

**Day 2 — churn.** Deletes the app.

**Days 3–30 (secondary observation).** She kept following it because she is a designer and it interests her. She watched her **parents** — 62 and 64, sharing an iPhone 8 — try to install it at her insistence the following weekend. Her father failed the liveness check four times in the dim mehmonxona; nothing in the flow suggested moving to a window. He gave up. On the fourth failure the app told him to contact support.

She writes the one long, structured review in the cohort, and it is the most useful single artefact this cohort produced.

**What she did instead:** a shared Apple Note with her sister, three lines long, which she describes as "objectively worse and completely sufficient".

> **Day 7 (en, 1★)** — "Beautiful onboarding until step 3, where a fully Uzbek screen drops an English-only legal consent on you and the toggle you must switch on is the sentence you're legally agreeing to. I read it: biometric and liveness processing, by a private app, before I can write down that I lent my parents money for a roof. No. Uninstalled."

> **Day 30 (en, 1★)** — "I came back to this because I wanted to like it — it is genuinely the best-looking local product I've used, and the direction picker and the mode captions are better thought through than anything from a bank here. The blocker isn't the design. The blocker is the deal. A face scan and a passport number to use a notebook. An English consent document sitting in the middle of an Uzbek screen. My 62-year-old father failing the liveness check four times on an iPhone 8 in a dim room, being told to contact a support line that does not exist anywhere in the app. Ship a mode where I can write a name and an amount with no counterparty and no MyID, and I will be your loudest customer. Until then this is a beautiful shell around a door I'm not allowed through."

---

### 03-family-loans-13 — Islom Yusupov

**35, m · Urganch, Xorazm · taxi driver plus a small poultry shed · 6 000 000 soʻm/oy · iPhone XS, iOS 17.6.1 · Uzmobile, patchy 4G · Oʻzbekcha**

Lent 9 million to his amakivachcha in Tashkent for medical bills. He drives the Urganch–Xiva road all day, which means his network is genuinely intermittent, and that turns out to be the whole story.

**Days 1–6.** Verifies day 2 (one retry). The cousin installs and verifies day 5. The debt is recorded and accepted day 6.

**Days 7–20 — network attrition.** He uses the app in the car between fares, which means every session starts in a partial dead zone. Three separate problems compound:
- The app has **no timeout configured** — a stalled-but-alive radio spins the primary button for the full 60-second `URLSession` default with the CTA disabled and no cancel (**NET-N1**). Twice he force-quit thinking it had hung.
- Nothing is cached, so an offline launch is grey blocks and then an error (**NET-01**).
- There is **no reachability monitor at all**, so the app never says "you are offline" — instead Home, Chats, Activity and the thread each fail independently and show four different error banners, each wanting its own Retry tap (**NET-N3**).

**Days 21 — churn.** The thing that actually decided it was smaller and dumber: he opened Activity to look at what was owed when, and every single row sat under one heading — **"Nomaʼlum sana"**, Unknown date (**ACT-1**). No Bugun, no Kecha, ever, because `/me/balances` sends no creation date for any row. A debt ledger with no dates is, to him, not a debt ledger. He assumed his data was corrupted.

Nothing ever reminded him of the due date either (**DUE-1**).

**What he did instead:** Telegram Saved Messages, one line per payment with the date typed by hand, which he had been doing for four years and never stopped.

> **Day 7 (uz, 3★)** — "yoʻlda ochsam, tugma bir daqiqa aylanadi keyin xato beradi. har ekranda boshqa xato yozuvi."
> *"When I open it on the road the button spins for a minute then gives an error. Every screen has a different error message."*

> **Day 30 (uz, 2★)** — "hammasi «nomaʼlum sana» ostida turadi, sanasi yoʻq. qarz daftarida sana boʻlmasa nima keragi bor. tashladim."
> *"Everything sits under 'unknown date', there is no date. What's the point of a debt notebook with no dates. I dropped it."*

---

### 03-family-loans-14 — Marina Tsoy

**52, f · Yakkasaroy, Toshkent shahri · Korean-Uzbek; owns two flower kiosks · 16 000 000 soʻm/oy · iPhone 14 Pro, iOS 26.1 · Beeline · Русский**

Two live family loans: **55 million to her son-in-law** for a car and **20 million to her younger sister** for a shop deposit. She has been carrying both in her head for two years and it has cost her two arguments. She is decisive, mildly bossy, and pays for people's taxis to make things happen — which is exactly the profile that beats FIT-01.

**Days 1–2.** Verifies immediately (she has renewed her passport recently for travel). Both counterparties install within 48 hours because she asked them to in person and waited. Both verify. Both debts recorded day 2, both **COLLECT_ONLY**, both accepted the same day.

She reads the mode caption carefully — "The debtor pays this amount to the person collecting and the debt is closed — nothing comes back the other way" — and confirms it is what she wants. The inline consequence caption and the plain-language direction sentence naming the person are the two things she praises unprompted.

**Days 3–30.** Three cash repayments across the month, all recorded by the payer and confirmed by her in the 1:1 threads. The confirm dialog names the amount and requires her to attest after receiving it; she likes this a great deal and says so. The confirmed cards stay in the thread as dated receipts.

Her complaints are the mature ones — the ones you only get from someone the product is actually working for:
- **No reminders of any kind** (**DUE-1**). She set due dates and nothing ever happened.
- **Nowhere to attach a photo** of the handwritten tilxat she and her son-in-law already signed in 2024 (**NO-PHOTO**).
- Her nephew is a lawyer and mentioned the app's "legal evidence" marking. She went looking for it on her two debts and it is **not there** — the badge is hardcoded on for group expenses and defaults off for pair debts, with no control and no disclosure (**DEBT-10**, **LEGAL-CLAIM**). Her two 75-million-soʻm family loans carry the weaker record; a casual group dinner split would carry the stronger one.
- The thread cannot carry a message (**CHAT-1**).

None of it outweighs the core thing.

**What she did instead:** she stopped. The notebook page for these two loans has not been updated since day 4, and she is fine with that.

> **Day 7 (ru, 5★)** — "зятю 55 млн, сестре 20 млн — записала оба, оба подтвердили. первый раз за два года у меня это не в голове."
> *"55 million to my son-in-law, 20 million to my sister — recorded both, both confirmed. For the first time in two years this isn't just in my head."*

> **Day 30 (ru, 5★)** — "работает. наличные он отдаёт, я подтверждаю, история остаётся в переписке. минус: напоминаний нет вообще и расписку сфотографировать некуда. но спрашивать деньги больше не надо — за это пять."
> *"It works. He hands over the cash, I confirm, the history stays in the thread. Minus: there are no reminders at all and nowhere to photograph the IOU. But I don't have to ask for money any more — five stars for that."*

---

### 03-family-loans-15 — Umid Rahmatov

**24, m · Jizzax shahri · fourth-year agronomy student · no salary; family sends ~1 500 000 soʻm/oy · iPhone 8 Plus, iOS 16.7.10, 98% storage full · Humans · Oʻzbekcha**

His father lent 7 million to an uncle in the tuman and asked Umid — "the one who understands phones" — to keep it on the phone. That is the entire brief.

**Days 1–3.** The install fails twice on storage; he deletes TikTok and 4 GB of photos. Signs in with the operator. MyID passes on the first attempt — he is 24 with a 2022 biometric passport, and this is the demographic MyID actually serves well.

**Day 3 — the wall.** He opens Home, taps "+", and gets "New Debt → Pick a person": a list of his existing 1:1 partners (empty) plus a "Someone else" row into Contacts. Contacts is empty too, because the server discards every unmatched number on sync and **his uncle has a button phone** (**FIT-01**, **DEBT-1**, **ONB-16**). There is no free-text name field, no placeholder person, no unsent IOU anywhere in the product. The one debt he was asked to record cannot be typed in at all.

**Day 4.** He tries the invite path. "Invite a Friend" produces an install message, which is meaningless for a Nokia. "Enter Invite Code" answers that codes are not redeemable yet (**FIT-04**, **DEBT-2**).

**Day 5 — churn.** He deletes it, reclaims the 180 MB, and reports back to his father in one sentence.

He is the cleanest statement of the cohort's central structural problem: a young, verified, technically capable user with a real debt to record, defeated entirely by the fact that the app has no concept of a person who is not a registered user.

**What he did instead:** the Notes app on his own phone, one line, and he told his father to also write it on the back of an envelope.

> **Day 7 (uz, 1★)** — "amakimda tugmali telefon. ilovaga uni qoʻsholmadim. qarzni yozadigan joy yoʻq ekan."
> *"My uncle has a button phone. I couldn't add him to the app. Turns out there's nowhere to write the debt."*

> **Day 30 (uz, 1★)** — "otam bergan 7 millionni yozolmadim. odam roʻyxatdan oʻtmasa hech narsa yozib boʻlmaydi. bu qarz daftari emas."
> *"I couldn't record the 7 million my father lent. If the person isn't registered you can't write anything. This isn't a debt notebook."*

---

### 03-family-loans-16 — Kamola Sattorova

**31, f · Fargʻona shahri · owns a small pharmacy · 9 000 000 soʻm/oy · iPhone 13, iOS 26.0 · Ucell · Oʻzbekcha**

Funding her qaynsingil's (husband's sister's) private-university tuition: **22 million total, paid in four tranches of 5 500 000** across the semester. That instalment structure is the whole of her experience with the app.

**Days 1–3.** Both verify; the qaynsingil is 20 and does it in six minutes. Tranche one recorded and accepted on day 3.

**Days 3–28 — four identical forms.** There is no recurring debt, no repeat-last, no template and no duplicate anywhere in the app or on the server (**EFF-01**). Every tranche means the empty form again: title, amount, direction, mode, then expand "More Options" for the due date. Same debt, same person, same amount, four times.

The one field that looks like it might help — **Period**, free text, placeholder "2026-yil aprel" — is decorative. Nothing parses it, groups by it, filters on it or generates anything from it (**EFF-01**, **EXP-3**), and it sits directly beside Due date with no caption explaining the difference (**DEBT-17**). She filled both, differently, each time.

On tranche two she pasted the semester description into the title field, which has no cap and no counter; the server refused it at 255 characters and she got "Check the details" with a field name (**DEBT-19**). She wanted a note field and there isn't one (**DEBT-9**).

Nothing ever reminded her that a tranche was due (**DUE-1**); she runs it off her own pharmacy calendar.

**Days 29–30.** Still active, mildly positive, clearly stating the one feature that would change her rating.

**What she did instead:** a repeating reminder in the iOS Calendar for the tranche dates, because the app will not do it.

> **Day 7 (uz, 4★)** — "ishlaydi, qaynsinglim qabul qildi. har safar boshidan toʻldirish kerak, nusxa olish tugmasi yoʻq."
> *"It works, my sister-in-law accepted. Every time you have to fill it from the start, there's no copy button."*

> **Day 30 (uz, 3★)** — "toʻrt marta bir xil formani toʻldirdim. bir xil qarz, bir xil odam, bir xil summa. takrorlash tugmasi qoʻyilsa besh yulduz beraman."
> *"I filled the same form four times. Same debt, same person, same amount. Put in a repeat button and I'll give five stars."*

---

### 03-family-loans-17 — Sanjar Qurbonov

**38, m · Zarafshon, Navoiy · shift worker at NGMK · 12 000 000 soʻm/oy · iPhone 13, iOS 26.0 · Ucell · Oʻzbekcha**

Lent 40 million to his pochchoyi (sister's husband), who is a labour migrant in Novosibirsk earning about 95 000 RUB a month and repaying in irregular chunks whenever he transfers money home. This is the **highest-value remittance-tracking case in the whole study** and the app cannot touch it.

**Day 1.** Sanjar signs in with the operator and reaches the MyID step.

**Days 2–5 — the counterparty is unenterable.** His pochchoyi's working number is a **+7 Beeline RU line**. Step 1/6 renders a fixed grey `+998` with no chevron, no tap target and no VoiceOver presence, beside a 9-digit numeric field; the wire value is always `998` + 9 digits (**ONB-10**). There is no country control anywhere. His Uzbek SIM is in a drawer in Zarafshon, so even the theoretical path — sign up on the Uzbek number — cannot receive an OTP in Novosibirsk.

They discuss it over three video calls. There is no workaround.

He also learns, second-hand from the operator, that even if his pochchoyi had got in, repayments arriving as roubles would have been unsupported: the currency picker offers 76 codes but the FX fallback covers exactly one, USD, so **RUB** — the currency of the country most Uzbek remittances come from — returns 503 "The exchange rate is unavailable right now" with no hint that a different currency would work (**PAY-9**).

**Day 7 — refusal and churn.** With no counterparty left to record against, he looks at the MyID screen asking for his passport series and a live face scan and decides there is nothing on the other side of it worth that. **MyID refused.** He deletes the app.

**What he did instead:** unchanged — a Telegram chat with his pochchoyi where each transfer gets a screenshot of the Korona/Zolotaya Korona receipt, and a running total that Sanjar retypes by hand about once a month.

> **Day 7 (uz, 1★)** — "+998 dan boshqa raqam kiritib boʻlmaydi. pochchoyim Novosibirskda, +7 raqami bor. shu yerda tugadi."
> *"You can't enter a number other than +998. My brother-in-law is in Novosibirsk, he has a +7 number. It ended right there."*

> **Day 30 (uz, 1★)** — "yozadigan odamim yoʻq boʻlgach, pasport va yuz skanerini berishning maʼnosi qolmadi. oʻchirdim."
> *"Once I had no one to record with, there was no point handing over my passport and a face scan. Deleted it."*

---

### 03-family-loans-18 — Aigul Seitniyazova

**45, f · Nukus, Qoraqalpogʻiston · Karakalpak; midwife at a rayon maternity house · 3 200 000 soʻm/oy · iPhone 11 (used, Mega Planet) · Uzmobile, 3G outside Nukus · Русский**

Three siblings covering their mother's dialysis transport and medicines — about **4 700 000 soʻm a month**, recurring. She organises it because she is the medical one.

**Day 1 — language.** There is no Karakalpak in the app; the choices are English, Oʻzbekcha and Русский. Her schooling was Russian-adjacent so she picks Русский, but she notes the absence in her month review. It is a real gap for a region of two million people.

**Days 2–6.** All three verify. She creates a group.

**Days 6–11 — the split fight.** **4 700 000 / 3.** The preview says each of 3 people pays approximately 1 566 666 soʻm, with the "≈" reading as reassurance and **no leftover note shown** — the notice is suppressed precisely when the remainder is below one soʻm, which is exactly the case the validator will reject (**SPLIT-2**). The Create button is fully enabled. She taps it, gets the error buzz, and a red banner telling her the total must divide equally (**SPLIT-1**). Nothing names the fix.

Because a soʻm has a minor step of 100, this rule refuses **two thirds of all three-way soʻm amounts**. Hers is one of them, every month.

She works it out: switch to Custom, where the total hero goes read-only and she must enter a figure for every person, doing the long division herself (**SPLIT-3**) — 1 566 700 + 1 566 700 + 1 566 600. She is a midwife; she can divide. She resents having to. And she has to do it again next month, because there is no repeat (**EFF-01**).

She also reads the Receive and Pay lists calling every entry an "element" (**LOC-N4**) — in the Russian build it is cleaner, but she switched to Oʻzbekcha for two days to compare and found "Nomsiz element", "Toʻlov uchun elementlar yoʻq" reading as chemistry rather than a ledger.

**Day 14 — the blocker.** Her brother hands her 1 500 000 in cash at the dialysis centre and records it in the group. **She sees nothing** (**PAY-B1**). No card, no row, no badge (**PAY-12**). He shows her "Cash confirmation pending" on his screen; she has no confirm button anywhere in the app. The debt stays fully owed.

**Days 15–30 — recovery.** In week 3 she does what Zulfiya did: abandons the group and re-records everything as two 1:1 debts. Pair cash handovers appear in the thread with working Confirm buttons, and it starts working. She rates it back up, but only to 3, and she is explicit that she is rating the workaround.

**What she did instead:** the group survives in Telegram for photos of pharmacy receipts; the app now holds only the two pairwise numbers.

> **Day 7 (ru, 2★)** — "4 700 000 на троих приложение отказывается делить. считала руками и вбивала каждому отдельно."
> *"The app refuses to divide 4,700,000 by three. I did the arithmetic by hand and typed it in for each person separately."*

> **Day 30 (ru, 3★)** — "перенесла всё в личные чаты и стало работать. в группе брат отметил наличные, а я их не вижу и подтвердить не могу. и каракалпакского языка нет."
> *"I moved everything to one-to-one chats and it started working. In the group my brother marked the cash and I can't see it or confirm it. And there's no Karakalpak language."*

---

### 03-family-loans-19 — Muzaffar Toshpoʻlatov

**55, m · Sergeli, Toshkent shahri · retired militsiya, now security at a biznes-markaz · 4 500 000 soʻm/oy · iPhone SE 2020, iOS 18.6 · Ucell · Oʻzbekcha**

He and his **quda** — his son's father-in-law — co-financed the to'y and are 35 million apart, with Muzaffar owed. The quda relationship is the single most delicately balanced money relationship in Uzbek family life: you cannot ask, you cannot chase, and you cannot forget. A neutral ledger is genuinely what he wants, and as an ex-policeman he wants it to *count for something*.

**Days 1–14 — getting the other man in.** Muzaffar verifies day 2 (biometric passport, no trouble; his generation renewed for hajj and for Russia travel). Getting the quda registered takes twelve days:
- The quda's own phone is an iPhone 7 with no space.
- His wife's iPhone 12 is already signed in as her account, and there is no account switching and no second-profile concept anywhere in the product.
- On day 11 the quda borrows his son's old iPhone X. Storage cleared, install, operator-assisted sign-in, MyID passes on the second attempt.
- Day 14: the 35 000 000 is recorded, direction "They owe me", Collect Only, accepted the same evening.

That is **fourteen days to first value** for the most motivated counterparty pair imaginable — two heads of family who both want this written down.

**Days 15–30 — the evidentiary disappointment.** He asks the question an ex-militsiya man asks: *if this ever has to be shown to anyone, does it count?*

- He wanted to photograph the handwritten tilxat the two of them already signed at the to'y and attach it. There is no attachment capability anywhere in the product (**NO-PHOTO**).
- He looked for the "Huquqiy dalil bilan qayd etilgan" marking he had heard about. It is not on his debt — it is hardcoded on for group expenses and off by default for pair debts, with no toggle and no disclosure (**DEBT-10**).
- Even where it does appear, it is a caption and not a control; nothing behind it is displayable, downloadable or shareable, and the only artefact he can produce is a plain-text share-sheet receipt (**LEGAL-CLAIM**).

His conclusion at day 30 is measured and, given the ledger, correct: it is a good shared memory for two people who trust each other, and it is not evidence.

**What he did instead:** the signed paper tilxat stays in the safe at home. The app is a convenience on top of it, not a replacement for it — which is precisely the opposite of the product's stated promise.

> **Day 7 (uz, 2★)** — "bir hafta boʻldi, qudam hali kira olmadi. telefonida xotini kirgan, ikkinchi hisob yoʻq. hech narsa yozolmayapman."
> *"It's been a week and my quda still can't get in. His wife is signed in on his phone, there's no second account. I can't record anything."*

> **Day 30 (uz, 3★)** — "yozuv bor, ammo tilxatning rasmini qoʻyib boʻlmaydi va «huquqiy dalil» degan yozuv bizning qarzda yoʻq. sudda kerak boʻlsa baribir qogʻoz kerak. ikkalamizga esdalik uchun boʻladi, xolos."
> *"There's a record, but you can't attach a photo of the written IOU and the 'legal evidence' line isn't on our debt. If it's ever needed in court you'll still need paper. It's just a reminder for the two of us."*

---

## 5. What the ledger did not predict

1. **Personas escaped the group model by hand and their ratings recovered.** Two independent people (10, 18) — a hotel supervisor in Buxoro and a midwife in Nukus, with no contact between them — abandoned groups in week 2/3 and re-recorded the same money as parallel 1:1 debts, and it worked. Every group-scope defect (PAY-B1, ACCEPT-1, NET-1, SPLIT-1, FIT-03) has a pair-scope counterpart that is fine. The product has one good scope and one broken one, and users can find that out on their own in about ten days. **Groups should probably not ship.**

2. **The "problem" this cohort actually pays for is social, not arithmetic.** Neither 5★ persona praised accuracy. Rustam's line is "the app said the thing I couldn't say for five months"; Marina's is "I don't have to ask for money any more". The value is that a shared record **removes the need to raise the subject**. Nothing in the product is designed around that — there is no "nudge without asking", no reminder, no way to make the ledger speak on your behalf (DUE-1/EFF-03/CHAT-1 all sit exactly on top of the one thing people would pay for).

3. **FIT-01 is much weaker here than the ledger implies, and MyID is much stronger a filter than expected.** 71% of needed counterparties installed. But two personas were stopped by MyID on *their own side* (06 no biometric passport, 12 refused) and one counterparty refused outright (07). The gate that kills family lending is not "will they install" — it is "will they hand a private app a face scan for a family matter", and for one in five the answer is no. The refusal is not irrational and it will not be argued away by copy.

4. **The lock screen is a privacy surface nobody designed.** Persona 03's entire scenario turns on a push that named her brother in English on a phone lying face-up on the dasturxon. PUSH-LANG and PUSH-GENERIC are filed as localization and quality defects; in a family-money product they are a **confidentiality** defect. "Who owes whom" is exactly the class of fact that must not appear on a lock screen unprompted, and the app requests the notification permission unprompted mid-signup before the user has any idea what it will say.

5. **Two personas ran the app in Russian by accident and were better off for it.** LOC-N16 is real — `ru-UZ` phones fall through to Russian, and neither older user found the footnote-sized globe pill. For a 63-year-old Cyrillic reader, being dropped into Russian instead of Latin Uzbek was a *usability win*. Latin-only Oʻzbekcha is not the accessible option for the over-55 audience this product keeps invoking, and there is no Cyrillic Uzbek at all.

6. **No Karakalpak.** One region, two million people, and the app offers three languages, none of them theirs. Nobody has filed this.

7. **Time-to-first-value in the best-fit cohort is bimodal and brutal at the tail.** Eight of nineteen reached value by day 7; the median for those who got there at all was day 5.5, but the tail runs to day 14 (persona 19: two heads of family, both willing, twelve days lost to storage, a shared device with no account switching, and a face scan). There is no multi-account or account-switch concept in the product, and shared iPhones are common in this demographic.

8. **Nobody in this cohort ever used a currency other than UZS except one person, and it broke on her.** Nodira's dollar loan is the normal shape for larger Tashkent family money, and PAY-3 made the confirm dialog ask her to attest to a figure in a currency that never changed hands. The one cross-currency user in nineteen hit the one cross-currency blocker.

---

## 6. Frictions ranked by damage in this cohort

| Rank | ID | Personas hit | Why it mattered here |
|---:|---|---:|---|
| 1 | **ONB-1 / ONB-2** | 19/19 (suppressed by the assisted arm) | Nobody signs in unassisted. Every number above is an upper bound. |
| 2 | **PAY-B1** | 3 | Killed the hospital-cost scenario outright. Group cash cannot be confirmed, ever. |
| 3 | **FIT-01 / DEBT-1** | 5 | No placeholder counterparty. A button phone or an Android sibling ends it. |
| 4 | **DUE-1 / EFF-03** | 6 | The product's actual value proposition — not having to ask — has no feature. |
| 5 | **FIT-GATE-1 / ONB-4** | 4 | "MyID is optional" is false; Skip leads to a shell. |
| 6 | **ONB-10** | 3 | +998-only kills the migrant remittance case, the highest-value one. |
| 7 | **CHAT-1** | 4 | A messenger-shaped thread that cannot carry a message. All coordination stays in Telegram. |
| 8 | **SPLIT-1 / SPLIT-2** | 2 | Two thirds of three-way soʻm splits are refused, after the tap, with no named fix. |
| 9 | **FLOW-01** | 1 | The creditor cannot record cash they received. One persona churned on this alone. |
| 10 | **DEBT-10 / LEGAL-CLAIM** | 3 | The serious 1:1 family loan gets the weaker evidentiary record than a group dinner split. |
| 11 | **NO-PHOTO** | 3 | Every one of these people has a paper tilxat they wanted to photograph. |
| 12 | **ACT-1** | 3 | One churn was decided by "Nomaʼlum sana" over the entire ledger. |
| 13 | **PUSH-LANG / PUSH-GENERIC** | 3 | English lock-screen prose; in one case a confidentiality incident. |
| 14 | **ACCEPT-1 / ACCEPT-2** | 2 | A swiped-away English push permanently strands a group expense. |
| 15 | **EFF-01** | 2 | Instalment lending — the normal family shape — means retyping the same form N times. |

---

_End of cohort 03. Machine-readable rows in `03-family-loans.tsv`._
