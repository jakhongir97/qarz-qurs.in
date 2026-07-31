# Cohort 07 — Freelancers and small-business receivables

_18 synthetic personas · 30 simulated days each · grounded in the verified build-45 ledger at HEAD `b3f9bfc`_

> **THIS IS A SYNTHETIC PRE-MORTEM, NOT REAL USER RESEARCH.** Every person below is a fictional
> composite. No one named here exists, no review below was written by a human, and none of it is
> evidence that real Uzbek freelancers like or dislike Qarz-Qurs. It exists to find risk before a
> TestFlight beta, and it must never be quoted as a testimonial or a retention forecast.

---

## 0. Simulation premise — read this before any number below

The ledger records three **auth-chain blockers** that, taken literally, terminate every persona on
day 1 at the same pixel:

| Blocker | Effect at HEAD |
|---|---|
| **ONB-2** | The backend has no SMS integration at all. In production the OTP is hashed and discarded; in dev/staging it is the constant `111111`. |
| **ONB-1** | `POST /auth/verify-otp` returns `{phone, phone_confirmed, phone_confirmation_token, expires_at}`; the client decodes `{token, user}`. The decode fails, the six boxes blank, and the user sees "Something went wrong. Please try again." forever. |
| **ONB-3** | `POST /auth/myid/session` requires `phone_number` and `phone_confirmation_token`; the client has no code to send either. Every MyID Continue is a 422 whose two rejected fields have no entry in the field-label map, so the banner names nothing. |
| **ONB-4** | The only `createToken` call in the whole backend is behind a **SUCCEEDED** MyID completion, so "Skip for now" leads to a session the server cannot issue. |

If the study were run against an unpatched HEAD, this cohort's output would be a single sentence:
*18/18 personas stopped at step 2/6, mean 1.0 stars, zero first value, zero findings about anything
else.* That is a true result and it is already recorded — but it hides everything downstream.

**So this cohort simulates a beta build carrying auth-chain hotfixes ONLY:** OTP delivery bridged for
enrolled testers, the `verify-otp` payload mapped to a real session, and the two missing MyID session
fields wired up. **Nothing else is patched.** Every other friction in the ledger — DEBT-1, FIT-GATE-1,
FLOW-01, EFF-01, EFF-03, ACT-1, PAY-B1, NET-01, LOC-N5, EDIT-1, GRP-1 — is live exactly as verified.

Two consequences to hold onto:

1. **Every star below is conditional on three blockers being fixed.** The real-world day-1 number is 0%.
2. **MyID failures modelled below are the human kind, not ONB-3:** no biometric passport, refusal to
   give biometrics to a private app, and liveness failing on a 2017 front camera in bad light. Those
   are unpatched and they take 4 of 18 personas out on their own.

### Why this cohort matters more than its size

This is the cohort with money. IT freelancers at 15–40 mln UZS/month, a printing shop at 14 mln, a
furniture workshop at 15 mln, a remont brigadir moving 20 mln through his own hands — these are the
people who would pay a subscription for something invoice-shaped. They are also the cohort whose
counterparties are **customers**, not family. And a customer will not create a government-e-ID-verified
account in a private debt app in order to be recorded as owing you money.

That single sentence is the cohort's whole result.

### Cohort funnel

| | |
|---|---:|
| Personas | 18 |
| MyID verified | 14 |
| MyID refused / failed / not attempted | 1 / 2 / 1 |
| Reached first value at all | 12 / 18 (67%) |
| …by day 7 | 5 / 18 (28%) |
| Churned before day 30 | 7 / 18 (39%) |
| Counterparties reachable in-app | **29 / 173 (17%)** |
| Week mean / month mean | **2.56 / 2.33** |
| Would recommend: yes / maybe / no | 3 / 5 / 10 |
| Language chosen: uz / ru / en | 13 / 3 / 2 |

The 17% counterparty coverage is the number to take to the release meeting. Everything else in this
document is downstream of it.

---

## 1. Personas

---

### 07-freelance-receivables-01 — Bekzod Rustamov

| | |
|---|---|
| **Age / gender** | 31 · m |
| **Region** | Toshkent shahri (Yunusobod) |
| **Occupation** | Full-stack freelance developer — two local studios, one Kazakh agency, three foreign clients via Upwork |
| **Income** | ≈32 000 000 UZS/month equivalent |
| **Device** | iPhone 14 Pro, iOS 26.0, 256 GB, Ucell 4G + home fibre |
| **Language in app** | English |
| **MyID** | Verified, day 1, no friction — biometric passport, travels twice a year |
| **Counterparties** | 6 needed · **1 installed** |

**How he heard about it / what he was replacing.** A Telegram channel about Uzbek startups posted the
TestFlight link. Bekzod has 3 unpaid invoices totalling 41 mln UZS sitting in a Notion table and a
Google Sheet named `debitorka_2026`. He wanted something that would let him send a client a link and
have the client acknowledge the amount — an acknowledgement, not a payment.

**Days 1–30.**

- **Day 1.** Welcome screen; he taps the globe pill immediately and picks English (2 taps, works, tree
  re-renders instantly — he notices and approves). Phone, OTP, MyID in about four minutes. The
  notification permission alert fires the instant the sixth digit lands, over a blurred signup screen
  (**ONB-8**, **ONB-14**); he allows it because he always does. Contacts sync: 3 matches, none of them
  clients.
- **Day 1, later.** Taps "Record a debt" from Home. "Who is this debt with?" → an empty state. His
  clients are not in the app and never will be. Reads the "Someone else" row, lands in Contacts, finds
  **DEBT-3**: a registered friend not saved in his iOS phonebook is unreachable; the invite path
  returns 409 for anyone who already has an account and tells him to "add them from your contacts",
  which Contacts offers no way to do.
- **Day 2.** Tries "Invite a Friend" on a client's number. Gets a share message with his own phone
  number in it and a footer admitting invite codes cannot be redeemed (**FIT-04**, **DEBT-2**). He
  reads the footer, says out loud "so it's not an invite", and closes it.
- **Day 3–8.** Sends the TestFlight link to five clients in Telegram with a short pitch. One replies
  asking why he needs a passport scan. Four do not reply.
- **Day 9.** Ulugʻbek, a friend who runs a small studio and owes him 12 mln for a two-month contract,
  installs and passes MyID because Bekzod asked him personally. They open a pair chat. Bekzod records
  12 000 000 UZS, "They owe me", Collect Only. The direction sentence names Ulugʻbek in words; he
  photographs the screen and sends it to Ulugʻbek. **First value, day 9.**
- **Day 10.** Wants to attach the signed contract PDF and the acceptance email to the debt. There is
  no attachment control anywhere and no endpoint that would take one (**NO-PHOTO**). There is no note
  field either — only a 1-line title (**DEBT-9**). His invoice number, scope, and payment terms have
  nowhere to live.
- **Day 12.** Notices the "Recorded with legal evidence" wording is absent on his pair debt and present
  on a test group expense he made. Reads the ledger behaviour the hard way: pair debts default the flag
  off, group debts hardcode it on (**DEBT-10**, **GRP-4**). He wanted it ON for the 12 mln one.
- **Day 14.** Ulugʻbek pays 4 mln by Payme. Bekzod cannot record that he received it — the receive row
  offers only "Copy amount" and "Share" (**FLOW-01**). He has to message Ulugʻbek: "open the app and
  press Pay". Ulugʻbek does, three days later.
- **Day 17.** Confirms the cash handover in the pair chat. This works cleanly and he likes it: a dated
  bubble, an amount, a confirm dialog that names the sum. He says so in his review.
- **Day 18.** Realises the app moves no money. The pay sheet says "Cash" and the server says "No bank
  transfer was initiated by Qarz-Qurs" (**PAY-20**). For a freelancer paid by Payme/Click card-to-card,
  every settlement is a lie by omission that both sides have to hand-correct.
- **Day 20–29.** Opens it about twice a week to look at one row. Tries the CSV export once; it works,
  he opens it in Numbers, and it is a flat obligation list with no invoice number, no client name
  column he can pivot on, and no payment dates.
- **Day 30.** Still installed. Not deleted, not used. His Google Sheet is still the source of truth.

**Day 7 review** (English, 3★)

> Clean app, honestly built. The direction picker ("they owe me / I owe them") is the clearest I've
> seen anywhere. Problem: I've asked five clients to install it and none of them will scan their face
> into a private app just to confirm they owe me money.

**Day 30 review** (English, 2★)

> One client out of six. That's the review. Everything else — no attachments, no note field, no invoice
> number, no PDF, no Payme — I could live with if the other side were reachable. They aren't. It's a
> beautifully made two-person notebook and my receivables are a six-person problem.

**What he did instead.** Google Sheets + a manually numbered PDF invoice made in Pages, sent in
Telegram, chased in Telegram.

**Frictions hit:** FIT-01, DEBT-1, DEBT-3, FIT-04, NO-PHOTO, DEBT-9, PAY-20, FLOW-01, DEBT-10.

---

### 07-freelance-receivables-02 — Kamila Tsoy

| | |
|---|---|
| **Age / gender** | 27 · f · Korean-Uzbekistani |
| **Region** | Toshkent shahri (Mirzo Ulugʻbek) |
| **Occupation** | Freelance SMM / targetolog — 5 small brands on retainer |
| **Income** | ≈14 000 000 UZS/month |
| **Device** | iPhone 13, iOS 26.0, Beeline 4G |
| **Language in app** | Русский |
| **MyID** | Verified, day 1 |
| **Counterparties** | 5 needed · **2 installed** |

**How she heard about it / what she was replacing.** A friend in a designers' Telegram chat. Kamila
bills monthly and is chronically paid late — two clients are 6 and 9 weeks overdue on 3.5 mln and
2.8 mln. Her current system is a pinned message in her own Saved Messages.

**Days 1–30.**

- **Day 1.** The app opens in Russian by itself (her phone is `ru-UZ`), which she likes. Onboarding is
  fast. MyID passes on the first face scan.
- **Day 2.** The English consent card in the middle of the Russian MyID step registers with her
  (**ONB-5**) — she reads English fine, so she ticks it, but she notes it as "странно" that the one
  legally binding sentence is the only untranslated one.
- **Day 3–9.** Pitches it to all five clients. Two say yes: a coffee-shop owner and a small clothing
  brand, both of whom she is friends with. Three do not: one is a company (there is no legal-entity
  model at all), one refuses the passport step, one just never opens the link.
- **Day 11.** Records 3 500 000 UZS against the coffee-shop owner. She has to type the title as
  "Июнь SMM" because there is no note, no period field she trusts, and no invoice reference. She opens
  "More Options", sees **Period** (free text, placeholder "April 2026") next to **Due date** (a real
  date field) with no explanation of the difference (**DEBT-17**), fills both, and later discovers
  Period is decorative — nothing reads it (**EXP-3**, **EFF-01**). **First value, day 11.**
- **Day 13.** The due date arrives. Nothing happens. No push, no badge, no email. She checks whether
  she missed a setting. There is no reminder mechanism anywhere in the product (**DUE-1**, **EFF-03**)
  and no way to nudge from inside — the "chat" has no message composer (**CHAT-1**).
- **Day 14.** Sends the reminder in Telegram, as always. Realises this is the part she actually wanted
  automated.
- **Day 16.** Client pays 2 mln in cash at a meeting. The client records it, Kamila confirms. Good
  moment: the confirm dialog names the amount and says "Only confirm after receiving 2 000 000 soʻm in
  cash." She screenshots it.
- **Day 18.** Month 2 invoice. She has to retype everything from an empty form — no repeat-last, no
  template, no duplicate, no recurring (**EFF-01**). For a retainer business this is the whole workflow.
- **Day 21.** Opens Activity to show a client the history. Every row sits under one bold heading:
  **"Неизвестная дата"** (**ACT-1**). She stops showing it.
- **Day 22–30.** Uses it for the two clients only. Does not add anyone else.

**Day 7 review** (Russian, 3★)

> Идея нормальная, интерфейс приятный. Но из пяти клиентов поставили двое, остальным нужен паспорт и
> скан лица — они просто не будут.

> *Decent idea, pleasant interface. But two of five clients installed it; the rest need a passport and
> a face scan and they simply won't.*

**Day 30 review** (Russian, 3★)

> Для двух клиентов работает, подтверждение оплаты обеими сторонами — это правда удобно. Но
> напоминаний нет вообще, счёт заново набираешь каждый месяц с нуля, и в «Активности» у всех записей
> дата «Неизвестная дата». Пока Телеграм быстрее.

> *It works for two clients, and two-sided payment confirmation is genuinely convenient. But there are
> no reminders at all, you retype the invoice from scratch every month, and in Activity every record
> has the date "Unknown date". For now Telegram is faster.*

**What she did instead.** Kept the Saved Messages pin; used Qarz-Qurs as a shared receipt with two
friendly clients only.

**Frictions hit:** FIT-01, EFF-01, EFF-03, DUE-1, CHAT-1, ACT-1, ONB-5, DEBT-17.

---

### 07-freelance-receivables-03 — Denis Filatov

| | |
|---|---|
| **Age / gender** | 35 · m · Russian-Uzbekistani |
| **Region** | Toshkent shahri (Chilonzor) |
| **Occupation** | Freelance commercial photographer / videographer — brand shoots, catalogue work |
| **Income** | ≈18 000 000 UZS/month |
| **Device** | iPhone 15, iOS 26.0, Ucell |
| **Language in app** | Русский |
| **MyID** | **Refused** |
| **Counterparties** | 4 needed · **0 installed** |

**How he heard about it / what he was replacing.** Instagram ad reshared by a colleague. He wanted to
stop arguing about who agreed to what advance.

**Days 1–30.**

- **Day 1.** Installs. Welcome screen tells him MyID is required for chats, groups, recording and
  settling. He reads it and continues anyway to see how far he gets.
- **Day 1.** Phone, OTP. Step 3/6 asks for birth date, passport series and number, and a consent
  toggle, then a live camera face scan. He stops. He is a photographer; he understands exactly what a
  liveness capture is and what it can be reused for. He taps "Skip for now" — the outlined button
  directly under Continue that the Welcome screen implied was a real option (**ONB-4**).
- **Day 1.** Lands on Home. Zero balance hero, an inert receive/pay bento, and where Direct chats
  should be, a shield glyph and a "Verify" card. Chats tab: one full-screen "Подтвердить через MyID"
  card with one button (**FIT-GATE-1**, **ONB-7**). Every money surface is a gate. He taps "Record a
  debt" — it opens the MyID sheet, not a form.
- **Day 2.** Opens it once more to check whether he missed something. He hasn't. Deletes it.
  **Churn, day 2.**

He never learns that no wepay route actually enforces the identity check — the gate is a client-side
policy the server does not require (**FIT-GATE-2**). From his side it is simply a wall.

**Day 7 review** (Russian, 1★)

> паспорт и скан лица ради того чтобы записать кто мне должен? серьёзно? удалил в первый же день

> *passport and a face scan just to write down who owes me? seriously? deleted it on the first day*

**Day 30 review** (Russian, 1★)

> Не установлено. Биометрию частному приложению не отдам, тем более ради блокнота долгов. Напишите,
> когда можно будет вести записи без госпроверки — тогда посмотрю.

> *Not installed. I will not hand biometrics to a private app, least of all for a debt notebook. Write
> to me when it's possible to keep records without a government check — then I'll look.*

**What he did instead.** Contract templates in Google Docs, 50% prepay enforced verbally, disputes
handled by refusing to deliver files.

**Frictions hit:** FIT-GATE-1, FIT-GATE-2, ONB-4, ONB-7, ONBOARD-6.

---

### 07-freelance-receivables-04 — Nigora Yusupova

| | |
|---|---|
| **Age / gender** | 38 · f |
| **Region** | Toshkent shahri (Sergeli) |
| **Occupation** | Beauty master renting a chair in a salon — hair colouring, brides |
| **Income** | ≈7 000 000 UZS/month after chair rent |
| **Device** | iPhone XR, iOS 18.6 (cannot run iOS 26 — never sees the glass UI), 64 GB, storage 4 GB free, Mobiuz |
| **Language in app** | Oʻzbekcha |
| **MyID** | Verified, day 2 (second face-scan attempt, first failed under the salon's ring light) |
| **Counterparties** | 6 needed · **2 installed** |

**How she heard about it / what she was replacing.** Her salon owner mentioned it. She rents her chair
for 2 500 000 UZS a month, pays in instalments across the month whenever cash comes in, and both of
them have lost track twice this year. She also carries about 20 clients on "next time" credit for
150–400k each.

**Days 1–30.**

- **Day 1.** Onboarding in Uzbek. The face scan fails once under the ring light; she moves to the
  window and it passes on day 2. Notification permission alert fires mid-signup with the screen
  blurred behind it (**ONB-8**, **ONB-14**); she taps Don't Allow reflexively, which quietly costs her
  the app's only out-of-app signal for the rest of the month.
- **Day 3.** Salon owner installs. Pair chat opens.
- **Day 6.** Records the chair rent: 2 500 000, "I owe them". Footnote changes to say *she* must accept
  it. Create → "Saved as a draft" alert → "Send for approval" → open the debt → scroll → Accept. She
  signs her own IOU (**DEBT-13**) and finds it strange but does it. **First value, day 6.** For the
  first time both of them are looking at the same number.
- **Day 8–24.** Pays it down in four cash instalments: 700k, 800k, 500k, 500k. Each time she opens Pay,
  types the amount, reviews, records; the owner confirms. This works and she likes it. The overpayment
  clamp catches her once ("Adjusted to the amount still owed") and she reads the caption and accepts it.
- **Day 12.** Tries to record a client's 300 000 debt. Client is not on the app and will not be. The
  form has no free-text name and no placeholder person (**DEBT-1**, **FIT-01**). The canonical case —
  the woman who will pay next Thursday — cannot be entered at all.
- **Day 14.** A colleague borrows 200 000 for a taxi and installs to settle it. Second counterparty.
- **Day 26.** Month 2 rent. Empty form again, retype everything (**EFF-01**). She asks the salon owner
  whether there's a "same as last month" button. There isn't.
- **Day 29.** Notices in Profile that the row says **"Push habarnomalar"** — misspelt, and a different
  word from the one the chat menu uses (**LOC-N1**). She doesn't complain about it, but she notices,
  and she is the kind of user who notices.
- **Day 30.** Still using it, for exactly two people.

**Day 7 review** (Uzbek, 4★)

> ijara pulini xoʻjayin bilan shu yerda yuritamiz, endi janjal yoʻq. lekin mijozlarni yozib
> boʻlmaydi, ular ilovani oʻrnatmaydi

> *We keep the chair rent with the owner in here now, no more arguing. But you can't record clients —
> they won't install the app.*

**Day 30 review** (Uzbek, 3★)

> Xoʻjayin bilan yaxshi ishlaydi, pul berganimni u tasdiqlaydi, ikkalamizda bir xil raqam turadi. Shu
> uchun 3 emas 4 qoʻyardim, lekin har oy hammasini boshidan yozish kerak va mijozlarimni umuman
> kiritib boʻlmaydi. Daftar hali ham stolimda turibdi.

> *It works well with the owner — he confirms when I give money and we both have the same number. For
> that I'd give 4 not 3, but every month you have to write it all from the start, and my clients can't
> be entered at all. The notebook is still on my table.*

**What she did instead.** Kept the paper daftar for the ~20 client credits; used the app only for the
salon owner and one colleague.

**Frictions hit:** DEBT-1, FIT-01, DEBT-13, EFF-01, ONB-8, ONB-14, LOC-N1.

---

### 07-freelance-receivables-05 — Rustam Xolmatov

| | |
|---|---|
| **Age / gender** | 46 · m |
| **Region** | Toshkent shahri (Yakkasaroy) |
| **Occupation** | Yandex Go driver on an *arenda* (rented) Cobalt — 180 000 UZS/day to the car owner |
| **Income** | ≈9 000 000 UZS/month gross, ≈3.5 mln net |
| **Device** | iPhone 8, iOS 16.7.10, 64 GB, storage full, worn battery, Beeline |
| **Language in app** | Oʻzbekcha |
| **MyID** | **Failed** — liveness rejected 5 times |
| **Counterparties** | 3 needed · **0 installed** |

**How he heard about it / what he was replacing.** A driver in the Yandex park Telegram chat posted it
as "qarzlarni yozadigan ilova". He owes the car owner daily arenda and lends 50–200k to two other
drivers most weeks. He writes it in the Notes app.

**Days 1–30.**

- **Day 1.** Installs in the car between orders. The app opens in Russian (his phone locale is `ru-UZ`
  from the shop that set it up) — he does not find the small grey globe pill in the corner for two
  days (**LOC-N16**, **ONB-18**).
- **Day 1.** Phone + OTP fine. Step 3: he does have a biometric passport. He fills the fields, ticks
  the English consent card he cannot read (**ONB-5**), and starts the face scan.
- **Day 1–3.** Five attempts. Twice at night in the car (dashboard light only), twice in the park
  office, once at home. The iPhone 8 front camera plus poor light plus his glasses defeat it. Between
  attempts he switches to Messages to check something and comes back to a full-screen **"App Locked"**
  over an unfinished signup — app lock is on by default and nobody asked him (**ONB-9**). His phone
  has no Face ID and he never set a passcode, so he has to find and press "Turn off app lock" to get
  back in.
- **Day 3.** After the last failure he taps Back from the MyID step and lands on a screen reading
  **"1 / 6"** with a "Send Code" button — it looks exactly like being thrown back to the start
  (**ONB-13**). He presses it and burns another SMS from the hourly allowance.
- **Day 4.** Asks in the park chat. Someone says "support ga yoz". There is no support address, email,
  phone or Telegram anywhere in the app (**FIT-SUPPORT**). He deletes it. **Churn, day 4.**

**Day 7 review** (Uzbek, 1★)

> yuzni skanerlay olmadi. 5 marta urindim. eski telefonda ishlamas ekan

> *It couldn't scan my face. I tried 5 times. Apparently it doesn't work on an old phone.*

**Day 30 review** (Uzbek, 1★)

> Ilova ochilmadi ham. Yuz tekshiruvidan oʻtolmadim, kimga murojaat qilishni ham yozmagan. Telefoni
> yangi boʻlganlarga yaxshidir, menga toʻgʻri kelmadi.

> *The app didn't even open for me. I couldn't pass the face check, and it doesn't even say who to
> contact. Maybe it's good for people with a new phone; it wasn't for me.*

**What he did instead.** iPhone Notes, one line per driver, cleared monthly.

**Frictions hit:** ONB-9, ONB-13, ONB-18, LOC-N16, ONB-5, FIT-SUPPORT, FIT-GATE-1, A11Y-N4.

---

### 07-freelance-receivables-06 — Oybek Nurmatov

| | |
|---|---|
| **Age / gender** | 34 · m |
| **Region** | Toshkent viloyati (Yangiyoʻl) |
| **Occupation** | Remont brigadir — 5-man finishing brigade (plaster, tile, electrics), residential jobs |
| **Income** | ≈20 000 000 UZS/month through his hands; ≈8 mln personal |
| **Device** | iPhone 11, iOS 18.5 (has not updated to 26 — 6 GB free), Ucell 4G |
| **Language in app** | Oʻzbekcha |
| **MyID** | Verified, day 1 |
| **Counterparties** | 5 needed · **3 installed** |

**How he heard about it / what he was replacing.** His younger brother sent it. Oybek's real problem is
not customers — it is **advances to his own workers**. He hands out 300k–1.5 mln during a job and
settles at the end. He keeps it in a school exercise book that got wet in April and cost him an
argument with a tiler.

**Days 1–30.**

- **Day 1.** Onboarding in Uzbek, no trouble. He is exactly the audience MyID reassures rather than
  worries: it is government, it is official, so the record must count for something.
- **Day 2.** Two workers install that evening at the site. A third the next day. The fourth has a
  Redmi (no iOS build), the fifth has no biometric passport. **3 of 5.**
- **Day 3.** Records his first advance: 800 000 to Aziz, "They owe me", Collect Only. Pair chat, 2 taps
  to the form, done in under a minute. Aziz accepts on his phone. **First value, day 3.** Oybek
  screenshots it and posts it in the brigade Telegram group.
- **Day 4–7.** Six more advances. He is fast at it now. He particularly likes that the direction
  sentence names the person in words underneath the picker and that the mode caption spells out that
  nothing comes back the other way.
- **Day 8.** Tries a group for the whole brigade. Adds members by directory search — and adds the wrong
  "Aziz" (a stranger with the same 3-letter prefix), who is created ACTIVE immediately with no
  invitation (**DEBT-14**). There is **no way to remove a member and no way to rename the group**
  (**GRP-1**). The stranger stays in the group, pre-selected in every participant picker, for the rest
  of the month. Oybek abandons the group and goes back to pair chats.
- **Day 11.** Discovers "Record a Debt" in a group is one level deeper than in a 1:1 chat, under "More
  ways to record…" (**DEBT-15**). Another reason the group is dead to him.
- **Day 13.** A worker repays 400 000 in cash. The worker records it, Oybek confirms in the pair chat.
  This is the moment he decides the app is real: two people, one number, a dated confirmation neither
  can quietly edit.
- **Day 16.** Wants to record that a worker is owed *wages* — money flowing the other way. He can, via
  "I owe them", but then he has to accept his own IOU and the worker is never asked (**DEBT-13**).
- **Day 19.** Opens Activity to review the month. One heading: **"Nomaʼlum sana"** (**ACT-1**). Every
  row under it. He assumes it is a bug and stops using that tab.
- **Day 22.** Settled advances have vanished from Home and Activity (**ACT-2**). He is relieved to find
  the confirmed cash cards still sitting dated in each pair thread — for a pair-only user the history
  does survive, and it is the only receipt in the product.
- **Day 24–30.** New job starts. He retypes the same three advance rows from an empty form
  (**EFF-01**). Grumbles, does it anyway.

**Day 7 review** (Uzbek, 5★)

> brigadaga zoʻr. avans berganimni yozib qoʻyaman, bolalar ham telefonida koʻrib turibdi, keyin
> "bermagansiz" degan gap yoʻq. daftardan ancha yaxshi

> *Great for the brigade. I write down the advance I gave, the lads see it on their phones too, and
> then there's no "you didn't give it to me". Much better than the notebook.*

**Day 30 review** (Uzbek, 4★)

> Bir oy ishlatdim, ishonchim ortdi. Pul berganda ikkalamiz ham tasdiqlaymiz, sana turadi, bahs
> tugadi. Ikkita kamchilik: guruhga xato odam qoʻshib qoʻydim — oʻchirib boʻlmas ekan, guruh nomini
> ham oʻzgartirib boʻlmaydi. Va "Faoliyat" boʻlimida hamma yozuv "Nomaʼlum sana" ostida turibdi. Shuni
> tuzatsangiz 5 ta yulduz.

> *I used it for a month and my trust grew. When money is handed over we both confirm, the date stays,
> the argument is over. Two shortcomings: I added the wrong person to a group — turns out you can't
> remove them, and you can't rename the group either. And in the Activity section every record sits
> under "Unknown date". Fix that and it's 5 stars.*

**What he did instead.** Nothing — he replaced the exercise book, but only for the 3 workers who
installed. The other two are still on paper.

**Frictions hit:** GRP-1, DEBT-14, DEBT-15, ACT-1, ACT-2, EFF-01, DEBT-13, ACCEPT-1.

---

### 07-freelance-receivables-07 — Islom Xudoyberdiyev

| | |
|---|---|
| **Age / gender** | 27 · m |
| **Region** | Jizzax |
| **Occupation** | Freelance electrician / santexnik — household jobs, materials fronted by him |
| **Income** | ≈6 000 000 UZS/month |
| **Device** | iPhone 11, iOS 26.0, Uzmobile 4G in town / 3G in the qishloqs |
| **Language in app** | Oʻzbekcha |
| **MyID** | Verified, day 1 |
| **Counterparties** | 7 needed · **0 installed** |

**How he heard about it / what he was replacing.** Facebook post. His problem: he buys cable, sockets
and pipe out of his own pocket, installs, and gets paid "when the salary comes". Right now seven
households owe him between 400 000 and 2 100 000.

**Days 1–30.**

- **Day 1.** Signs up cleanly. Passes MyID first try. Likes the glass UI (he is on iOS 26).
- **Day 1.** Taps "+" on Home → "Pick a person" → empty. Taps "Someone else" → Contacts → syncs the
  phonebook → **zero matches**. The server discards every unmatched number, so the screen shows nothing
  (**DEBT-1**).
- **Day 2.** Tries "Invite a Friend" for the household that owes him 2.1 mln. Types the number, taps
  "Prepare Invitation", gets a share message containing his own phone number and an install request
  (**DEBT-20**, **FIT-04**). Sends it in SMS. The customer — a 58-year-old pensioner's family — does
  not install anything.
- **Day 3–6.** Sends it to four more. One installs, opens the MyID screen, and messages him: "Bu nima,
  pasport soʻrayapti?" and stops. **0 of 7 usable.**
- **Day 5.** Wants to at least photograph the materials receipt against the job. No camera, no attach,
  no gallery anywhere (**NO-PHOTO**). The only camera in the product is MyID liveness.
- **Day 7.** Tries to write the debts to himself as a private note — record them one-sided and just
  have the number. Not possible: every path terminates in a picker of registered users.
- **Day 8.** Deletes it. **Churn, day 8.** First value: never.

**Day 7 review** (Uzbek, 2★)

> ilova yaxshi qilingan lekin men hech kimni yozolmadim. mijozlarim ilova oʻrnatmaydi, pasport
> soʻrasa umuman

> *The app is well made but I couldn't record a single person. My clients don't install apps, and
> certainly not if it asks for a passport.*

**Day 30 review** (Uzbek, 1★)

> Bir oy davomida bitta ham qarz yozolmaganman. Qarzni yozish uchun qarzdor ham ilovani oʻrnatib,
> pasportini tekshirtirib, keyin tasdiqlashi kerak ekan. Mening mijozlarim buni qilmaydi. Daftarga
> yozsam 3 soniya, bunga bir hafta ketdi va hech narsa boʻlmadi.

> *In a whole month I couldn't record a single debt. To record a debt the debtor also has to install
> the app, get their passport checked, and then accept it. My clients won't do that. Writing it in a
> notebook takes 3 seconds; this took me a week and nothing happened.*

**What he did instead.** A5 notebook in the tool bag; photos of receipts in the phone gallery; chasing
by phone call.

**Frictions hit:** DEBT-1, FIT-01, FIT-04, DEBT-2, DEBT-20, NO-PHOTO, ONB-16.

---

### 07-freelance-receivables-08 — Firuza Sharipova

| | |
|---|---|
| **Age / gender** | 33 · f · Tajik-Uzbek family |
| **Region** | Samarqand |
| **Occupation** | Instagram clothing shop (`@firuza_style_smrk`) — ~18 instalment customers |
| **Income** | ≈11 000 000 UZS/month turnover, ≈4 mln profit |
| **Device** | iPhone 13, iOS 26.0, Beeline |
| **Language in app** | Oʻzbekcha (speaks Tajik at home, Russian with suppliers) |
| **MyID** | Verified, day 1 |
| **Counterparties** | 18 needed · **2 installed** |

**How she heard about it / what she was replacing.** A reseller she follows posted about it. Her system
is a Telegram channel for the shop, DMs for orders, and a green notebook with a page per customer:
item, price, instalments, dates. Amounts 600 000 – 3 200 000 over 3–4 months.

**Days 1–30.**

- **Day 1–2.** Signs up, verifies, syncs contacts. Four matches, two of whom are actual customers (her
  sister-in-law and a neighbour who buys constantly).
- **Day 3.** Broadcasts the link to her channel with a note that it's for tracking instalments.
  Response: three "?" replies and one voice message asking whether she is going to sell their passport
  data. Nobody installs from the broadcast.
- **Day 5–11.** DMs 11 customers individually. Two say they'll try, neither does. Her honest read:
  a customer's incentive is exactly opposite to hers. **2 of 18.**
- **Day 12.** Records her sister-in-law's coat: 1 800 000, they owe me, Collect Only, due date set.
  **First value, day 12** — and immediately it feels wrong, because the whole point is the *schedule*
  (450 000 × 4 months) and the app has one amount and one due date. There is no instalment plan, no
  recurring, no schedule (**EFF-01**).
- **Day 14.** Wants to attach the photo of the coat and the screenshot of the deposit. No attachments
  (**NO-PHOTO**). Photos of the item are the single most important record in her business, because
  disputes are about *which* coat.
- **Day 16.** Sister-in-law pays 450 000 in cash at a family gathering. Firuza cannot record receiving
  it (**FLOW-01**). She has to stand there and coach her sister-in-law through five taps on her own
  phone. It works, but she thinks about doing that 40 times a month and stops.
- **Day 18.** First due date passes on the neighbour's row. No reminder, no push, no badge
  (**DUE-1**, **EFF-03**). She sends the reminder in Telegram as always.
- **Day 20.** Looks for a way to import the green notebook. There is an Export button and no import
  anywhere (**EFF-02**).
- **Day 23–30.** Uses it for the two rows. Opens it maybe four times. Keeps the notebook.

**Day 7 review** (Uzbek, 2★)

> mijozlarim oʻrnatmaydi. 18 tadan 2 tasi. shu holda daftardan farqi yoʻq, aksincha sekinroq

> *My clients don't install it. 2 out of 18. Like this there's no difference from the notebook — in
> fact it's slower.*

**Day 30 review** (Uzbek, 2★)

> Boʻlib-boʻlib toʻlashga moʻljallanmagan ekan. Bitta summa, bitta muddat — mening mijozim esa 4 oyga
> 4 marta toʻlaydi. Rasm ham qoʻshib boʻlmaydi, qaysi mahsulot ekani yozilmaydi. Eng yomoni — pulni
> men olganimni oʻzim yoza olmayman, mijoz oʻzi yozishi kerak. Ular buni qilmaydi.

> *It turns out it isn't made for instalments. One amount, one deadline — but my customer pays 4 times
> over 4 months. You can't add a photo either, so which item it was isn't recorded. Worst of all — I
> can't record that I received the money myself, the customer has to record it. They won't do that.*

**What she did instead.** The green notebook, plus a pinned message per customer in their DM thread.

**Frictions hit:** FIT-01, DEBT-1, EFF-01, EFF-02, EFF-03, DUE-1, FLOW-01, NO-PHOTO.

---

### 07-freelance-receivables-09 — Sadriddin Nazarov

| | |
|---|---|
| **Age / gender** | 41 · m · Tajik-Uzbek family |
| **Region** | Samarqand |
| **Occupation** | Toʻy photographer — 12–18 weddings a season, 50% advance / 50% on delivery |
| **Income** | ≈12 000 000 UZS/month in season, near zero in winter |
| **Device** | iPhone 12, iOS 18.6, Ucell |
| **Language in app** | Oʻzbekcha |
| **MyID** | Verified, day 3 (two failed scans, third from a car window in daylight) |
| **Counterparties** | 9 needed · **2 installed** |

**How he heard about it / what he was replacing.** His videographer showed him. His pain is twofold:
families who never pay the second half, and his own team (videographer, second shooter, retoucher) who
he pays out of the balance.

**Days 1–30.**

- **Day 1–3.** Onboarding. Two liveness failures indoors; passes outdoors on day 3.
- **Day 4.** Realises immediately that wedding families are one-time counterparties. A family that
  hires him once in their lives is not installing a government-verified app to record that they owe
  him 4 mln (**FIT-01**). He does not even try.
- **Day 6.** Turns the app on his team instead. Videographer and retoucher install; the second shooter
  is a 19-year-old with an Android.
- **Day 14.** Records what he owes the videographer for three weddings: 2 400 000, "I owe them". Draft
  → send for approval → he accepts his own IOU (**DEBT-13**); the videographer is never asked to
  confirm anything, which strikes him as backwards — the person who is owed should be the one who
  agrees. **First value, day 14.**
- **Day 16.** Pays 1 200 000 cash. Videographer confirms. Good. This part he likes and says so.
- **Day 19.** Types the title for the second batch as a long description of which weddings it covers.
  Refused on submit by the server with "Check the details" — no length cap, no counter on the field
  (**DEBT-19**). He shortens it. There is no note field to put the detail in (**DEBT-9**).
- **Day 21.** Wants to attach the delivery list / contract photo. Nothing (**NO-PHOTO**).
- **Day 24.** Peak season. Retypes the same three-line structure for the fourth time (**EFF-01**).
- **Day 27.** Second shooter's Android is the reason a third of his team is off-ledger. He asks in a
  photographers' chat whether there is an Android version.
- **Day 30.** Still using it for two people, weekly.

**Day 7 review** (Uzbek, 2★)

> toʻy egalari buni oʻrnatmaydi, bu aniq. hozircha faqat oʻz jamoam bilan sinab koʻryapman

> *Wedding hosts won't install this, that's certain. For now I'm only trying it with my own team.*

**Day 30 review** (Uzbek, 3★)

> Mijozlar uchun emas, jamoa uchun ishlaydi. Operatorga qancha qarzim borligi endi ikkalamizda ham bir
> xil, pul berganimda u tasdiqlaydi — bu yaxshi. Lekin izoh yozadigan joy yoʻq, shartnoma rasmini ham
> qoʻyib boʻlmaydi, va har safar hammasini boshidan yozaman. Android yoʻqligi ham muammo.

> *It works for the team, not for clients. How much I owe the videographer is now the same number for
> both of us, and he confirms when I hand over money — that's good. But there's nowhere to write a
> note, you can't attach a photo of the contract, and every time I write it all from scratch. No
> Android is also a problem.*

**What he did instead.** Advance amounts still tracked in a Telegram note to himself; contracts on
paper in a folder.

**Frictions hit:** FIT-01, DEBT-13, DEBT-9, DEBT-19, NO-PHOTO, EFF-01, A11Y-N4.

---

### 07-freelance-receivables-10 — Jasurbek Abdullayev

| | |
|---|---|
| **Age / gender** | 26 · m |
| **Region** | Fargʻona |
| **Occupation** | Freelance iOS/Flutter developer — Upwork plus local subcontracting to 3 other devs |
| **Income** | ≈22 000 000 UZS/month |
| **Device** | iPhone 15, iOS 26.0, Ucell 4G |
| **Language in app** | English |
| **MyID** | Verified, day 1 |
| **Counterparties** | 4 needed · **3 installed** |

**How he heard about it / what he was replacing.** Saw the TestFlight link in a dev chat and joined
partly out of professional curiosity. He subcontracts pieces of his projects to three friends and pays
them in tranches; that money is currently tracked in a shared Google Sheet nobody trusts.

**Days 1–30.**

- **Day 1.** Signs up in English in three minutes. All three subcontractors install the same day —
  they are 22–28-year-old developers, MyID is nothing to them, and one of them installs it *because*
  it uses MyID.
- **Day 4.** Records three "I owe them" obligations, 3.2 / 1.8 / 2.6 mln. **First value, day 4.**
- **Day 6.** Pays one tranche in cash, one by Uzcard. The cash one works end to end. The card one has
  nowhere to live — the only payment method that exists is cash (**PAY-20**), so he records the card
  transfer as "cash" and both of them know it's a fiction.
- **Day 9.** Notices the app makes no live updates: his subcontractor accepts a debt while Jasurbek has
  the chat open, and nothing moves until he pulls to refresh (**PUSH-N4**, **REALTIME-OFF**). He checks
  and confirms realtime is off.
- **Day 11.** The lock-screen push reads "Jasurbek Abdullayev created a debt." in English, on a
  colleague's Uzbek phone (**PUSH-LANG**, **ACCEPT-2**). He flags it to the group as a bug.
- **Day 13.** Activity tab: one heading, **"Unknown date"**, over everything (**ACT-1**). As a developer
  he immediately guesses the balances endpoint sends no `created_at`, and he is right.
- **Day 15.** Exports the CSV. It is genuinely well made — UTF-8 BOM, CRLF, formula-injection guarded.
  He notices and appreciates it. There is no import counterpart (**EFF-02**) and no API.
- **Day 18.** A settled tranche disappears from every list (**ACT-2**). The pair thread keeps the dated
  confirmation card, which saves it for him.
- **Day 21.** Tries to add a fourth counterparty — a designer he works with. She is not in his
  phonebook, so Contacts cannot reach her, and there is no in-app directory search outside the group
  member picker (**DEBT-3**). He saves her number in iOS Contacts and re-syncs: still nothing, because
  she has no account at all, and the invite path produces an install message rather than a link
  (**FIT-04**). She does not install. **3 of 4.** He notes, correctly, that a working directory search
  exists in the codebase and is wired only to the group member picker.
- **Day 24–30.** Uses it steadily for the three subcontractors. Second project starts; he retypes
  everything (**EFF-01**).

**Day 7 review** (English, 4★)

> Works. All three of my subcontractors installed in one evening, which I did not expect. Two-sided
> cash confirmation is the right primitive. Needs a "repeat last" badly.

**Day 30 review** (English, 4★)

> Month in, still using it daily for my subcontractors — that's more than I can say for most apps I try.
> The honesty is what sold me: it says it records cash and doesn't move money, and the receipt card
> refuses to claim "paid" until the other side confirms. Real complaints: every row in Activity is
> filed under "Unknown date" (the balances endpoint clearly doesn't send a created_at), no recurring or
> duplicate so I retype the same three rows every project, no card/Payme, no import, and push
> notifications arrive in English on my colleague's Uzbek phone. Fix those four and this is a 5.

**What he did instead.** Retired the Google Sheet for the three subcontractors; kept it for
foreign-client invoicing.

**Frictions hit:** ACT-1, ACT-2, EFF-01, EFF-02, PAY-20, PUSH-LANG, PUSH-N4, REALTIME-OFF, DEBT-3.

---

### 07-freelance-receivables-11 — Muattar Tursunova

| | |
|---|---|
| **Age / gender** | 30 · f |
| **Region** | Fargʻona (Quva tumani) |
| **Occupation** | Nail master, home studio — 60–80 clients/month, some on "next visit" credit |
| **Income** | ≈5 000 000 UZS/month |
| **Device** | iPhone 11, iOS 18.5, Mobiuz, 4G in town, 3G at her parents' |
| **Language in app** | Oʻzbekcha |
| **MyID** | Verified, day 2 |
| **Counterparties** | 8 needed · **1 installed** |

**How she heard about it / what she was replacing.** Instagram. Her receivables are small (50–250k) and
numerous; her payables are two — the woman who brings her gel and tips from Tashkent, and her sister.

**Days 1–30.**

- **Day 2.** Verified. Contacts sync gives her one match: her sister.
- **Day 4–12.** Mentions it to four clients. Nobody installs. She does not push it; asking a client to
  scan her face to owe 80 000 soʻm is socially impossible and she knows it after the first attempt
  (**FIT-01**, **DEBT-1**).
- **Day 16.** Uses it for the one thing that fits: she owes her materials supplier 1 350 000 for a gel
  order. The supplier is not on the app, so she records it against her sister? No — she records nothing.
  Instead she records the 600 000 her sister lent her for the order, "I owe them", and accepts it
  herself (**DEBT-13**). **First value, day 16**, and it is a family loan, not a business receivable.
- **Day 18.** Reads the Receive/Pay screens and is confused by the word **"element"** — "Toʻlov uchun
  elementlar yoʻq", "Nomsiz element" (**LOC-N4**). In Uzbek that word means a chemical element or a
  component. She thinks the app is showing her something technical.
- **Day 19.** Also notices "Siz opam ga qarzdorsiz" with the suffix detached (**LOC-N5**). She reads it
  twice.
- **Day 20.** Pays 300 000 back in cash. Sister confirms. Works fine.
- **Day 22.** Stops opening it. **Churn, day 22.** Nothing broke; there is simply one row in it and her
  actual business is invisible to the product.

**Day 7 review** (Uzbek, 2★)

> mijozlarga aytsam kulishdi. 80 ming soʻm uchun pasport skanerlash? yoʻq

> *When I told my clients they laughed. Scan a passport for 80 thousand soʻm? No.*

**Day 30 review** (Uzbek, 2★)

> Faqat opam bilan bitta yozuv qildim, boshqa hech kim yoʻq. Kichik summalar uchun bu ilova ogʻir. Yana
> "element" degan soʻz nima ekanini tushunmadim, oʻzbekchada bunday yozilmaydi.

> *I only made one record, with my sister — nobody else. For small amounts this app is heavy. Also I
> didn't understand what the word "element" is supposed to mean; you don't write it like that in Uzbek.*

**What she did instead.** A note in her phone per client, cleared when they pay; supplier debt in
Telegram DMs.

**Frictions hit:** FIT-01, DEBT-1, DEBT-13, LOC-N4, LOC-N5, EFF-01.

---

### 07-freelance-receivables-12 — Dilnoza Raximova ⭐ *the required Telegram reseller*

| | |
|---|---|
| **Age / gender** | 32 · f |
| **Region** | Andijon (Qumtepa bozori orbit) |
| **Occupation** | Telegram clothing reseller — a 2 400-subscriber channel, **40 active instalment customers** |
| **Income** | ≈13 000 000 UZS/month turnover, ≈8 mln profit |
| **Device** | iPhone 12, iOS 18.6 (won't update — 1.2 GB free, phone full of product photos), Beeline |
| **Language in app** | Oʻzbekcha |
| **MyID** | Verified, day 1 |
| **Counterparties** | **40 needed · 3 installed** |

**How she heard about it / what she was replacing.** Another reseller in a wholesalers' Telegram group.
Dilnoza's business *is* the receivable: she sells a 1.2–3 mln coat or suit for 4 monthly payments,
tracked in an Excel file on her laptop with 40 rows and 4 payment columns, plus a Telegram folder with
one saved thread per customer, plus a paper book she carries to the bozor. She has wanted a proper app
for two years and would pay 50 000 UZS/month for one without blinking.

**Days 1–30.**

- **Day 1.** Signs up in eleven minutes including a storage panic (she deletes 40 photos to install).
  MyID passes first try; she is relieved it is government-backed, because half her risk is customers
  denying the debt.
- **Day 1.** Contacts sync: 6 matches out of 900+ contacts. Two are customers.
- **Day 2.** Posts the link in her channel with a friendly explanation: "endi hammasi ilovada boʻladi,
  ikkalamiz ham koʻrib turamiz". 2 400 subscribers. **Zero installs on day 2.**
- **Day 3.** Two replies, both variations of "opa, pasportimni nima qilasiz?" She writes a longer post
  explaining MyID is the same thing as at the bank. Still nothing.
- **Day 4–9.** DMs her 12 best customers one by one. One installs (a schoolteacher who buys twice a
  year and is comfortable with government apps). Her cousin installs to support her. **3 of 40**, and
  the third is a family member who owes nothing.
- **Day 6.** Discovers there is no import (**EFF-02**). Her Excel has 40 customers × 4 instalments =
  160 lines of history. There is an Export button and nothing pointing inward.
- **Day 8.** Records the schoolteacher's suit: 2 000 000, they owe me, Collect Only, due date = the
  final payment date. Then looks for the instalment schedule. There is none. One amount, one due date,
  a decorative free-text "Period" (**EFF-01**, **EXP-3**). She would need to create four separate debts
  per customer, by hand, every time — 160 debts.
- **Day 10.** The schoolteacher pays her first 500 000 in cash at the bozor. Dilnoza cannot record it —
  a receive row offers only "Copy amount" and "Share" (**FLOW-01**). She has to hand the customer her
  own phone? No — the customer must do it on *their* phone. It takes four minutes and a lesson. She
  thinks: forty customers × four payments × four minutes.
- **Day 10.** She also wants to photograph the item and the handover — the single most common dispute in
  her business is "that's not the coat I ordered". No attachments exist anywhere (**NO-PHOTO**).
- **Day 11.** Due date passes on the second row. Nothing happens. No reminder, no push, no nudge button,
  and no way to send a message inside the app (**DUE-1**, **EFF-03**, **CHAT-1**). Chasing is
  **the entire job** and the app does none of it. She goes back to Telegram to send the reminder she
  has sent 40 times before, and while she is there she realises Telegram already has the customer, the
  photos, the thread and the reminder — and the app has one row.
- **Day 11.** Deletes it. **Churn, day 11.** First value: never — one row entered for one customer is
  not value at 40 customers.
- **Day 24.** Reinstalls for one evening after a wholesaler mentions it again, looks at the same walls,
  and removes it again.

**Day 7 review** (Uzbek, 2★)

> 40 ta mijozim bor. 2 tasi oʻrnatdi. qolganlari pasport soʻraganidan qoʻrqdi

> *I have 40 customers. 2 installed it. The rest got scared when it asked for a passport.*

**Day 30 review** (Uzbek, 1★, long)

> Bir yildan beri shunaqa ilova qidiryapman va pul toʻlashga ham tayyorman. Lekin bu men uchun emas
> ekan. Sabablari:
>
> 1. Qarzni yozish uchun mijoz ham ilovani oʻrnatib, pasportini tekshirtirib, keyin tasdiqlashi kerak.
>    40 ta mijozdan 3 tasi oʻrnatdi, ulardan bittasi — amakimning qizi.
> 2. Boʻlib toʻlash yoʻq. Bitta summa, bitta muddat. Menda esa har bir mijoz 4 oyga 4 marta toʻlaydi.
> 3. Excel faylimni koʻchirib boʻlmaydi. Chiqarish tugmasi bor, kiritish yoʻq.
> 4. Mahsulot rasmini qoʻshib boʻlmaydi. Janjalning yarmi "men bu paltoni buyurmaganman" degan gapdan
>    chiqadi.
> 5. Eng asosiysi: pul olganimni oʻzim yoza olmayman. Mijoz oʻzi yozishi kerak. Mijoz buni qilmaydi.
> 6. Eslatma yubormaydi. Mening ishim — eslatib turish. Buni ilova qilmasa, unda nimaga kerak?
>
> Telegramda mijoz ham bor, rasm ham bor, yozishma ham bor, eslatma ham oʻzim yuboraman. Shuning uchun
> Telegramda qoldim.

> *I've been looking for an app like this for a year and I'm even ready to pay for one. But this one
> isn't for me. Reasons:*
> *1. To record a debt the customer also has to install the app, get their passport checked and then
> accept it. Out of 40 customers, 3 installed — and one of those is my cousin.*
> *2. There are no instalments. One amount, one deadline. Every one of my customers pays 4 times over
> 4 months.*
> *3. You can't move my Excel file in. There's an Export button, no import.*
> *4. You can't add a photo of the item. Half the arguments come from "I didn't order this coat".*
> *5. Most important: I can't record that I received money myself. The customer has to record it. The
> customer won't.*
> *6. It doesn't send reminders. Reminding people IS my job. If the app doesn't do that, what is it for?*
> *In Telegram I already have the customer, the photos, the conversation, and I send the reminder
> myself. So I stayed on Telegram.*

**What she did instead.** Excel on the laptop, a Telegram folder with 40 pinned threads, and the paper
book at the bozor. Unchanged.

**Frictions hit:** FIT-01, DEBT-1, EFF-01, EFF-02, EFF-03, DUE-1, FLOW-01, NO-PHOTO, CHAT-1, FIT-04.

---

### 07-freelance-receivables-13 — Sarvarbek Toshmatov

| | |
|---|---|
| **Age / gender** | 35 · m |
| **Region** | Namangan |
| **Occupation** | Furniture workshop (*mebel ustaxona*) — bespoke kitchens and wardrobes, 50% prepay |
| **Income** | ≈15 000 000 UZS/month |
| **Device** | iPhone XR, iOS 18.6, Ucell |
| **Language in app** | Oʻzbekcha (schooled in Cyrillic; reads Latin slowly and dislikes it) |
| **MyID** | Verified, day 2 |
| **Counterparties** | 12 needed · **2 installed** |

**How he heard about it / what he was replacing.** His nephew installed it for him. Sarvarbek's problem
is the second half of every order — customers who take delivery and then pay "next month" — plus two
workers he advances against wages.

**Days 1–30.**

- **Day 2.** Verified, second attempt. He finds the Latin script tiring and looks for a Cyrillic
  option. There isn't one; the three languages are Uzbek Latin, Russian and English. He tries Russian,
  finds it easier to read than Latin Uzbek, and switches back and forth twice before settling on Uzbek.
- **Day 4–8.** Asks four customers. One installs — a man who ordered a 22 mln kitchen and is honest
  about owing the balance. One worker installs. **2 of 12.**
- **Day 9.** Records 11 000 000 remaining on the kitchen, they owe me, Collect Only, due date in three
  weeks. **First value, day 9.** He is genuinely pleased: this is his largest single receivable and it
  is now a shared number rather than a claim.
- **Day 11.** Reads "Siz Anvar ga qarzdorsiz" on a test entry and stops. The case suffix is detached
  (**LOC-N5**) — in Uzbek it must be "Anvarga". He shows his nephew and says "buni oʻzbek yozmagan".
- **Day 13.** Notices the same state is called four different things across screens — "Toʻlangan" here,
  "Hisob-kitob qilingan" there, "Hisoblashtirilgan" on the expense chip (**LOC-N3**). He is not sure
  whether they mean the same thing.
- **Day 17.** Customer pays 5 mln by Uzcard transfer. There is no bank rail; he records it as cash
  (**PAY-20**), customer confirms. Works, but the record now says something untrue about how the money
  moved.
- **Day 20.** Due date passes on the remaining 6 mln. No reminder (**DUE-1**, **EFF-03**). He calls, as
  always.
- **Day 24.** Two new orders. He would like a template — same structure, different name and amount.
  Empty form each time (**EFF-01**).
- **Day 28–30.** Still using it for the one big customer and the one worker. He keeps saying he will
  ask more customers and does not.

**Day 7 review** (Uzbek, 3★)

> katta buyurtma uchun ishlatyapman, qulay. lekin 12 ta mijozdan 1 tasi oʻrnatdi xolos

> *I'm using it for a big order, convenient. But only 1 out of 12 customers installed it.*

**Day 30 review** (Uzbek, 3★)

> Bitta katta mijoz bilan foydali boʻldi — 11 million qarz ikkalamizda ham bir xil turibdi, bu yaxshi.
> Kamchiliklari: "Siz Anvar ga qarzdorsiz" deb yozadi, oʻzbekchada "Anvarga" boʻladi, buni oʻzbek
> yozmagan koʻrinadi. Bir holatni toʻrt xil nom bilan atashadi. Kirill yozuv yoʻq, menga lotinni
> oʻqish qiyin. Eslatma ham yubormaydi.

> *It turned out useful with one big customer — 11 million is now the same number for both of us,
> that's good. Shortcomings: it writes "Siz Anvar ga qarzdorsiz", but in Uzbek it's "Anvarga" — it
> looks like an Uzbek didn't write this. One state is called by four different names. There's no
> Cyrillic and Latin is hard for me to read. And it doesn't send reminders.*

**What he did instead.** Order book on the workshop wall; the app for one customer and one worker.

**Frictions hit:** FIT-01, LOC-N5, LOC-N3, LOC-N16, EFF-01, DUE-1, EFF-03, PAY-20.

---

### 07-freelance-receivables-14 — Bahodir Ergashev

| | |
|---|---|
| **Age / gender** | 39 · m |
| **Region** | Qashqadaryo (Qarshi, works the Guzor–Muborak run) |
| **Occupation** | Isuzu delivery freelancer — hauls for three wholesalers, paid weekly in arrears |
| **Income** | ≈10 000 000 UZS/month gross |
| **Device** | iPhone 8 Plus, iOS 16.7.10, storage full, battery health 71%, Uzmobile |
| **Network** | 4G in Qarshi, 3G or nothing on the route |
| **Language in app** | Oʻzbekcha |
| **MyID** | **Failed** |
| **Counterparties** | 5 needed · **0 installed** |

**How he heard about it / what he was replacing.** A wholesaler mentioned it while they argued about
last week's haul money. Bahodir tracks it on the back of waybills.

**Days 1–30.**

- **Day 1.** Installs at the warehouse on 4G. Phone step is fine. He steps outside to read the SMS on
  his memory-tight phone; iOS kills the app in the background; when he reopens it he is back on step
  1/6 with an **empty** phone field and an info line about starting over — and the perfectly valid
  10-minute code sitting in his Messages is unreachable, because there is no "Enter code" affordance
  (**ONB-11**). He retypes 9 digits, taps Send Code, and the button relabels itself "Resend code in
  47 s".
- **Day 1.** Second attempt succeeds. He mistypes one OTP digit; all six boxes wipe and there is no
  Verify button to retry with, so he must reopen Messages and retype all six (**ONB-12**).
- **Day 2.** MyID: fails the face scan twice in the truck cabin. Once at the warehouse door in glare.
  Once at home at night.
- **Day 3.** Fourth attempt, on the road, on 3G. The request hangs. The button greys and spins for the
  full 60 seconds — no timeout is configured and there is no cancel — then says the request took too
  long (**NET-N1**). He force-quits.
- **Day 4.** Reopens in a basement warehouse with no signal. The launch animation plays, Home paints
  grey placeholders, then "Internet aloqasi yoʻq." Nothing is cached; the app has no offline state at
  all and does not even know it is offline until each screen fails separately (**NET-01**, **NET-N2**,
  **NET-N3**).
- **Day 5.** Fifth face scan fails. He is told nothing actionable; the app has no support route
  (**FIT-SUPPORT**). Deletes it. **Churn, day 5.**

**Day 7 review** (Uzbek, 1★)

> yoʻlda ishlamaydi. internet boʻlmasa hech narsa koʻrsatmaydi, hatto oldin yozilganini ham

> *It doesn't work on the road. With no internet it shows nothing at all, not even what was written
> before.*

**Day 30 review** (Uzbek, 1★)

> Roʻyxatdan ham oʻtolmadim. Yuz tekshiruvi 5 marta oʻtmadi, tugma bir daqiqa aylanib turdi va
> "soʻrov uzoq davom etdi" dedi. Sklad podvalida ilova umuman ochilmaydi. Daftar podvalda ham ishlaydi.

> *I couldn't even register. The face check failed 5 times, the button spun for a minute and said "the
> request took too long". In the warehouse basement the app doesn't open at all. A notebook works in a
> basement too.*

**What he did instead.** Waybill backs, and a weekly voice message to each wholesaler summarising the
runs.

**Frictions hit:** ONB-11, ONB-12, NET-N1, NET-01, NET-N2, NET-N3, FIT-SUPPORT, ONB-9.

---

### 07-freelance-receivables-15 — Zulfiya Norqulova

| | |
|---|---|
| **Age / gender** | 36 · f |
| **Region** | Surxondaryo (Termiz) |
| **Occupation** | Private English tutor (*repetitor*) — 22 students, monthly fees 250–400k |
| **Income** | ≈4 500 000 UZS/month |
| **Device** | iPhone 11, iOS 18.6, Beeline |
| **Language in app** | Oʻzbekcha |
| **MyID** | Verified, day 1 |
| **Counterparties** | 22 needed · **4 installed** |

**How she heard about it / what she was replacing.** A parent showed it to her. Her problem is the
monthly fee that arrives late, in parts, or in the child's pocket. Currently: a table in a notebook,
one column per month, ticks.

**Days 1–30.**

- **Day 1.** Verified quickly. Contacts sync: 9 matches, 4 of them parents.
- **Day 5.** Explains it at the end of a lesson to two parents. Both are teachers themselves and
  install; one passes MyID immediately, one on the third try.
- **Day 7.** Records July fees for four students: 300 000 each, they owe me, due date the 5th.
  **First value, day 7.** The parents accept. This is the first month in three years where nobody can
  say "men bergandim".
- **Day 9.** Realises she needs this to repeat every month for 22 students. There is no recurring, no
  template, no duplicate (**EFF-01**). Four rows is fine; 22 rows every month by hand is not, and the
  18 who have not installed cannot be entered at all (**FIT-01**, **DEBT-1**).
- **Day 12.** A parent pays 150 000 in cash at the door. Zulfiya cannot record receiving it
  (**FLOW-01**); she coaches the parent through the pay sheet on the doorstep. It works and both find
  it awkward.
- **Day 15.** Due date on one row passes. No reminder to the parent, no way to nudge from the app
  (**DUE-1**, **EFF-03**, **CHAT-1**). She sends a polite Telegram message, which is precisely the task
  she hoped to delegate.
- **Day 19.** Activity tab shows every row under **"Nomaʼlum sana"** (**ACT-1**) and the empty state
  earlier said "Ochiq qarzlar yoʻq" even though she thinks of them as fees, not debts (**LOC-N14**).
- **Day 22.** One parent pays by Click. No bank rail; recorded as cash (**PAY-20**).
- **Day 26–30.** August fees. Retypes four rows. Considers whether to ask the other 18 parents and
  decides the passport step makes it a bad conversation to have with a client's family.

**Day 7 review** (Uzbek, 4★)

> 4 ta ota-ona oʻrnatdi va birinchi marta hech kim "toʻlagandim" demadi. qolgan 18 tasi oʻrnatmaydi
> deb oʻylayman

> *4 parents installed it and for the first time nobody said "I already paid". I think the other 18
> won't install it.*

**Day 30 review** (Uzbek, 3★)

> 4 ta oʻquvchi uchun juda foydali boʻldi. Lekin 22 ta oʻquvchim bor va qolganlarini yozib boʻlmaydi.
> Har oy toʻrtta yozuvni qaytadan qoʻlda kiritaman, "oʻtgan oydagidek" degan tugma yoʻq. Eslatmani ham
> baribir oʻzim Telegramda yuboraman. Ota-onadan pasport soʻrash — bu men uchun noqulay suhbat.

> *It was really useful for 4 students. But I have 22 and the rest can't be entered. Every month I
> re-enter four records by hand; there's no "same as last month" button. And I still send the reminder
> myself in Telegram. Asking a parent for a passport is an awkward conversation for me to have.*

**What she did instead.** The notebook table stayed; the app covered 4 of 22 rows.

**Frictions hit:** FIT-01, DEBT-1, EFF-01, EFF-03, DUE-1, FLOW-01, ACT-1, LOC-N14, PAY-20, CHAT-1.

---

### 07-freelance-receivables-16 — Anvar Sadullayev

| | |
|---|---|
| **Age / gender** | 44 · m |
| **Region** | Buxoro |
| **Occupation** | Small printing shop (*poligrafiya*) — banners, menus, wedding invitations; B2B clients pay 30–60 days |
| **Income** | ≈14 000 000 UZS/month |
| **Device** | iPhone 12, iOS 26.0, Ucell |
| **Language in app** | Русский |
| **MyID** | Verified, day 1 |
| **Counterparties** | 9 needed · **1 installed** |

**How he heard about it / what he was replacing.** His accountant's son. Anvar's receivables are
restaurants, tour agencies and two schools — organisations, not people. He invoices on a 1C printout
and chases the office manager.

**Days 1–30.**

- **Day 1.** Signs up in Russian, verified same day.
- **Day 3.** First structural discovery: **there is no legal entity anywhere in the product.** Every
  counterparty is a natural person with a MyID-verified passport. His debtor is "Restoran Chinar", not
  a human being, and the human who signs is an office manager who will not put a company's debt on her
  personal passport-verified account (**FIT-01**). Seven of his nine clients are eliminated by this
  alone.
- **Day 6.** One friend — a tour agency owner who is also personally the payer — installs.
- **Day 13.** Records 5 400 000 for a season of menus and city maps. **First value, day 13.**
- **Day 14.** **The expensive mistake.** Entering a second job he types 5 000 000 instead of 500 000
  and finalizes. There is no Edit, no Cancel, no Void — the overflow menu offers "Copy amount" and, for
  an untouched draft only, "Delete draft" (**EDIT-1**). The wrong figure is now permanent in the thread
  and his client is being asked to accept it. He has to phone the client and ask him to reject it, then
  re-enter. He is angry about this for the rest of the month and it is the core of his review.
- **Day 17.** Wants to attach the print-order PDF and the delivery note photo. Nothing (**NO-PHOTO**).
  For a B2B receivable the paperwork *is* the claim.
- **Day 19.** Notices the "Recorded with legal evidence" seal on a group item and asks his accountant
  what it means legally. Nothing in the app is downloadable, shareable as a document, or presentable —
  the only artifact is a plain-text share-sheet receipt (**LEGAL-CLAIM**). His accountant tells him not
  to rely on it.
- **Day 22.** No invoice number field, no note, no VAT line, no company details (**DEBT-9**). For a
  business receivable the product records an amount and a name and nothing that identifies the
  transaction.
- **Day 25–30.** One live row. He checks it twice.

**Day 7 review** (Russian, 2★)

> Для юрлиц не подходит вообще. Мои должники — рестораны и агентства, а тут нужен паспорт живого
> человека.

> *Completely unsuitable for legal entities. My debtors are restaurants and agencies, and here you need
> a living person's passport.*

**Day 30 review** (Russian, 2★)

> Ошибся на один ноль — 5 000 000 вместо 500 000 — и всё, исправить нельзя никак. Ни редактирования,
> ни отмены, ни удаления после подтверждения. Пришлось звонить клиенту и просить, чтобы он отклонил.
> Плюс ни счёта, ни номера договора, ни файла приложить нельзя. Как бизнес-инструмент — нет.

> *I got one zero wrong — 5,000,000 instead of 500,000 — and that's it, there's no way to correct it.
> No editing, no cancelling, no deleting after it's finalized. I had to phone the client and ask him to
> reject it. On top of that there's no invoice, no contract number, and you can't attach a file. As a
> business tool — no.*

**What he did instead.** 1C printouts, a debtor list in Excel, chasing by phone.

**Frictions hit:** FIT-01, EDIT-1, NO-PHOTO, DEBT-9, LEGAL-CLAIM, PAY-20, DEBT-19.

---

### 07-freelance-receivables-17 — Gulnora Yoʻldosheva

| | |
|---|---|
| **Age / gender** | 42 · f |
| **Region** | Xorazm (Urganch) |
| **Occupation** | Salon owner — rents 3 chairs to independent masters at 1 800 000/month each |
| **Income** | ≈12 000 000 UZS/month |
| **Device** | iPhone 11, iOS 26.0, Mobiuz |
| **Language in app** | Oʻzbekcha |
| **MyID** | Verified, day 1 |
| **Counterparties** | 4 needed · **3 installed** |

**How she heard about it / what she was replacing.** Her daughter, a student in Tashkent. Gulnora's
receivable is the cleanest possible fit for the product as built: **a small, fixed, closed set of
counterparties who are physically in her building every day and who want the record as much as she
does.** Chair rent is paid in dribs — 300k here, 500k there — and by month end nobody remembers.

**Days 1–30.**

- **Day 1.** Verified. Her three masters install over two days; she stands next to each of them while
  they do MyID. All three pass. The fourth counterparty is her cosmetics supplier in Tashkent, who does
  not install.
- **Day 5.** Records three rent obligations of 1 800 000 each, "They owe me", Collect Only, due the 1st.
  All three accept the same evening. **First value, day 5.**
- **Day 7–28.** Eleven cash payments across the three masters. Each time the master records it in the
  pay sheet and Gulnora confirms from the pair chat. The confirm dialog names the amount and says to
  confirm only after receiving the cash; she reads it every single time and likes that it does not let
  her tap through blind. Twice the overpayment clamp adjusts a typed figure down to the remaining
  balance with a stated reason, and once the "Not applied" line explains a leftover — she trusts the
  numbers more because the app refuses to over-claim.
- **Day 14.** Discovers that a settled row disappears from Home and Activity (**ACT-2**) — then finds
  the dated "Confirmed" cards still sitting in each pair thread. Because she is a pair-only user, her
  history is intact, and this is the difference between her outcome and a group user's.
- **Day 19.** Tries a group for all three masters to see if it is easier. It is not: "Record a Debt" is
  buried under "More ways to record…" (**DEBT-15**), group debts are always owed to whoever opened the
  form (which happens to suit her, **DEBT-5**), and she cannot remove anyone if she adds them wrong
  (**GRP-1**). She goes back to pair chats and never opens the group again.
- **Day 23.** Activity is useless to her: one heading, "Nomaʼlum sana" (**ACT-1**). She does not need it
  — the chats have everything.
- **Day 29.** Month 2 rent. Three identical rows, retyped from an empty form (**EFF-01**). Twelve times
  a year. This is her one real complaint by day 30 and she says so.
- **Day 30.** Actively recommending it to two other salon owners in Urganch.

**Day 7 review** (Uzbek, 4★)

> 3 ta ustam bilan ijara pulini shu yerda yuritamiz. pul berganda men tasdiqlayman, hammasi
> koʻrinib turadi. yaxshi

> *We keep the chair rent with my 3 masters in here. When they hand money over I confirm it and
> everything is visible. Good.*

**Day 30 review** (Uzbek, 5★)

> Bir oy toʻliq ishlatdim va oyning oxirida birinchi marta hech kim bilan bahslashmadim. Uch ustam
> qancha toʻlagani, qaysi kuni toʻlagani — hammasi suhbatda sana bilan turibdi, ikkalamiz ham
> koʻrayapmiz. Pul olganimni oʻzim tasdiqlayman, shu ishonch beradi. Bitta iltimos: har oy bir xil
> ijara summasini qaytadan yozmasdan, "oʻtgan oydagidek" degan tugma qoʻysangiz. Boshqa gapim yoʻq,
> tanishlarimga ham aytdim.

> *I used it for a full month and at month end, for the first time, I didn't argue with anyone. How
> much each of my three masters paid and on which day — it's all in the chat with a date, and we both
> see it. I confirm myself that I received the money, and that gives confidence. One request: instead
> of writing the same rent amount from scratch every month, add a "same as last month" button. Nothing
> else — I've told my acquaintances about it too.*

**What she did instead.** Nothing — she genuinely replaced her method. The supplier debt stayed in
Telegram.

**Frictions hit:** EFF-01, ACT-1, ACT-2, GRP-1, DEBT-15, DUE-1, FIT-01 (supplier only).

---

### 07-freelance-receivables-18 — Ayjamal Seytnazarova

| | |
|---|---|
| **Age / gender** | 31 · f · Karakalpak |
| **Region** | Qoraqalpogʻiston (Nukus) |
| **Occupation** | Online cosmetics reseller — Instagram + Telegram, small instalments |
| **Income** | ≈4 000 000 UZS/month |
| **Device** | iPhone X, iOS 16.7.10, 64 GB, Uzmobile, patchy 4G |
| **Language in app** | Oʻzbekcha (first language Karakalpak — not offered) |
| **MyID** | **Not attempted** — no biometric passport |
| **Counterparties** | 6 needed · **0 installed** |

**How she heard about it / what she was replacing.** An Instagram reseller in Tashkent. Ayjamal keeps
her records in the Notes app, in Karakalpak, in Latin.

**Days 1–30.**

- **Day 1.** Installs. The app opens in **Russian** — her phone reports `ru-UZ`, iOS offers no Uzbek and
  certainly no Karakalpak display language, so the default lands on Russian (**LOC-N16**). She finds
  the small grey globe pill after about a minute of hunting and switches to Uzbek, which is her second
  language, not her first. There is no Karakalpak.
- **Day 1.** Phone, OTP fine. Step 3/6 asks for a passport series and number in a strict two-letter,
  seven-digit format and asserts residency (**ONB-10**). Her passport is the **old non-biometric
  booklet**; she has an ID-card appointment in six weeks. MyID cannot run at all.
- **Day 2.** Taps "Skip for now" on step 3 and again on step 4, exactly as the outlined buttons and the
  Welcome copy invite (**ONB-4**). Reaches Home. Zero balance, a shield card where chats should be, and
  the Chats tab replaced by a single "MyID orqali tasdiqlash" card (**FIT-GATE-1**, **ONB-7**). She taps
  "Record a debt" and gets the MyID sheet.
- **Day 3.** Understands that "skip" was not a way in. Deletes it. **Churn, day 3.**

**Day 7 review** (Uzbek, 1★)

> biometrik pasportim yoʻq. "keyinroq" tugmasini bosdim lekin baribir hech narsa ochilmadi

> *I don't have a biometric passport. I pressed the "later" button but nothing opened anyway.*

**Day 30 review** (Uzbek, 1★)

> "Keyinroq" degan tugma bor, lekin bosgandan keyin ilovada hech narsa qilib boʻlmaydi. Unda nega u
> tugma turibdi? Yangi pasport olishimga hali ikki oy bor. Qoraqalpoq tili ham yoʻq.

> *There's a "later" button, but after you press it you can't do anything in the app. So why is that
> button there? I still have two months before I get the new passport. There's no Karakalpak language
> either.*

**What she did instead.** iPhone Notes, in Karakalpak.

**Frictions hit:** ONB-10, ONB-4, FIT-GATE-1, ONB-7, LOC-N16, ONBOARD-6.

---

## 2. What this cohort says about the product

### 2.1 The counterparty wall is the product's ceiling, and this cohort measures it precisely

**29 of 173 needed counterparties (16.8%) were reachable in-app.** The distribution is the finding, not
the average:

| Counterparty type | Installed / needed | Why |
|---|---:|---|
| Family used as a counterparty | **2/2 (100%)** | Will install because you asked, whether or not it helps them |
| Friends who happen to be clients | **4/5 (80%)** | A personal ask works — once, per friend |
| Your own crew: workers, subcontractors, chair-renters, colleagues, the landlord | **14/24 (58%)** | Present daily, want the shared record as much as you do, socially obliged, and mostly young enough that MyID is unremarkable |
| Ordinary retail / household / instalment customers, parents, suppliers | **9/112 (8%)** | Their incentive is the exact opposite of yours, and they are being asked for a passport and a live face scan in order to be recorded as a debtor |
| Organisations — restaurant, school, agency, wholesaler, studio | **0/24 (0%)** | No legal-entity model exists anywhere in the product; the human who signs will not put a company's debt on their personal passport-verified account |
| One-time counterparties (wedding families) | **0/6 (0%)** | Will never install anything, for anyone, ever |
| **Total** | **29/173 (16.8%)** | |

Read the two ends of that table together. The product's install rate is 58–100% among people who are
already in a standing daily relationship with the user, and **8% or less among everyone the user
actually issues an invoice to.**

The three personas who succeeded (Oybek, Gulnora, Jasurbek — and partly Nigora) all share one shape:
**a small closed set of counterparties who are already in a standing relationship with them and who
benefit from the record.** That is not a freelancer-receivables product. That is a *crew ledger*. The
product as built is excellent at crew ledgers and structurally cannot do receivables.

If there is one strategic recommendation from this cohort, it is that: **stop calling this receivables
and ship the crew ledger deliberately** — or ship a one-sided record (an unconfirmed IOU against a
free-text name, upgradeable when the person joins) and unlock the other 83%.

### 2.2 Six gaps that turn a working app into an unused one, ranked by how often they decided the outcome

Counts are personas whose `top_frictions` row carries the id — i.e. the friction materially shaped
their month, not merely that they saw it.

| Rank | Ledger id | Personas | What it cost this cohort |
|---|---|---:|---|
| 1 | **FIT-01 / DEBT-1** | 12/18 | No placeholder counterparty; no free-text name; no one-sided IOU. Killed Islom, Dilnoza, Firuza, Anvar, Sadriddin and Muattar outright, and capped everyone else. |
| 2 | **EFF-01** | 11/18 | No recurring, no template, no duplicate, no instalment plan. Every retainer, rent, tuition and instalment business retypes from an empty form. It is the most-requested thing in this cohort's reviews and the *only* complaint left in the 5-star one. |
| 3 | **DUE-1 / EFF-03** | 6/18 | Chasing is the job. A due date paints a pill on your own screen and nothing else — no push, no nudge, no scheduled job — and CHAT-1 means you cannot even type "salom, eslatib qoʻyaman" inside the app. Kamila, Dilnoza, Zulfiya and Sarvarbek all went back to Telegram for the one task they most wanted automated. |
| 4 | **NO-PHOTO** | 6/18 | For a printing shop, a clothes reseller and an electrician, the proof *is* a photograph. There is no attach control and no endpoint that would accept one. Half of Dilnoza's disputes are "that isn't the coat I ordered". |
| 5 | **PAY-20** | 5/18 | Cash is the only payment method that exists. Three personas recorded a Payme/Click/Uzcard transfer as "cash" because there was nowhere else to put it, so the ledger now says something untrue about how the money moved. |
| 6 | **ACT-1** | 5/18 | The Activity tab renders every row under one heading, "Nomaʼlum sana" / "Unknown date". Three of the five stopped using the tab; one stopped showing it to clients. Most visible bug in the cohort. |
| 7 | **FLOW-01** | 4/18 | **The creditor cannot record that they received cash.** For a receivables product this is upside-down: the motivated party is a spectator and the unmotivated party must perform five taps. Dilnoza did the arithmetic — 40 customers × 4 payments × 4 minutes of coaching — and deleted the app that day. |
| 8 | **FIT-GATE-1 / ONB-4 / ONB-10** | 4/18 churned without recording anything | Three were stopped by the identity wall (refusal, no biometric passport, "Skip for now" leading nowhere) and one by five consecutive liveness failures on a 2017 front camera. A face scan for a notebook is an acceptable trade for a brigadir; it is not one for a photographer with privacy instincts or a Karakalpak reseller holding the old passport booklet. |

### 2.3 Two defects that cost specific, nameable money

- **EDIT-1** — Anvar typed 5 000 000 instead of 500 000, finalized, and had no Edit, Cancel or Void. He
  had to telephone a client and ask him to reject the debt. This is the only finding in the cohort that
  produced a phone call of pure embarrassment, and it is a two-star review on its own.
- **GRP-1 + DEBT-14** — Oybek added a stranger to his brigade group via a 3-letter prefix search. The
  stranger became an ACTIVE member instantly with no consent step and could not be removed. Oybek
  abandoned groups entirely. The app's 5-star user and its 4-star user both stopped using groups for
  the same reason.

### 2.4 What genuinely worked, in this cohort's own words

- **Two-sided cash confirmation.** Named positively by eight personas, and it is what converted Oybek and
  Gulnora. The dialog that says "Only confirm after receiving 1 800 000 soʻm in cash" is the single
  most trust-generating string in the product.
- **The direction picker plus the plain-language sentence.** Bekzod, the most critical technical user,
  called it "the clearest I've seen anywhere". Nobody in this cohort recorded a debt in the wrong
  direction.
- **Refusal to over-claim.** The receipt card reserving "Recorded" for a confirmed leg, the "Not
  applied" line, the overpayment clamp with a stated reason, and the honest "No bank transfer was
  initiated" all raised trust rather than lowering it. Gulnora explicitly said she trusts the numbers
  *because* the app refuses to over-claim.
- **The pair thread as a receipt book.** Because pair history is server-fed, confirmed handovers stay
  dated in the thread forever. For a pair-only user this quietly solves ACT-2, and it is the mechanism
  behind the only 5-star month review here.

### 2.5 Localization and polish, as this cohort actually hit it

- **LOC-N5** (detached case suffixes — "Siz Anvar ga qarzdorsiz") was noticed and named by Sarvarbek and
  Muattar. It is the kind of error a native speaker reads as *"an Uzbek didn't write this"*, which in a
  money app is a trust signal, not a typo.
- **LOC-N4** ("element" for a ledger entry) confused Muattar on the Receive/Pay screens — two taps from
  launch.
- **LOC-N3** (five renderings of "settled", one of them not a word) made Sarvarbek unsure whether the
  states were the same state.
- **ACT-1** ("Nomaʼlum sana" / "Unknown date" over the entire Activity tab) was hit by 5 personas and
  caused 3 of them to stop using the tab. It is the single most visible bug in the cohort.
- **LOC-N16** put two Uzbek-first users into a Russian first launch; both found the globe pill, but one
  took a minute and one took two days.
- **PUSH-LANG / ACCEPT-2**: English lock-screen prose on Uzbek phones was flagged by the developer
  persona as a bug and simply not understood by anyone else.

### 2.6 Device and network reality

7 of 18 personas were on iOS 26 and saw the glass UI; 11 were not, including everyone on an iPhone 8,
8 Plus, X or XR. Three personas were on devices that **cannot** run iOS 26 at all. Two were on phones
too full to update. None of this broke anything — but it means the glass design language reaches under
half of this cohort, and the two personas whose MyID liveness failed were both on 2017-era front
cameras.

**NET-01 / NET-N2** (nothing cached, no offline state) ended one persona's month in a warehouse
basement. **NET-N1** (no request timeout, 60-second spin, no cancel, disabled Cancel button) hit him on
a stalled 3G radio on the Guzor road. A paper daftar works in a basement.

### 2.7 The willingness-to-pay finding

Three personas said unprompted that they would pay for the right version of this: Dilnoza (explicitly,
"pul toʻlashga ham tayyorman"), Anvar, and Jasurbek. All three are in the cohort's bottom half by month
stars. **The people most willing to pay are the ones the product currently serves worst**, because
willingness to pay tracks receivable volume, and receivable volume tracks number of counterparties,
which is exactly the axis the counterparty wall punishes.

---

## 3. Cohort scoreboard

| # | Persona | Region | Occupation | MyID | CP inst/need | 1st value | Wk | Mo | Churn |
|---|---|---|---|---|---:|---:|---:|---:|---:|
| 01 | Bekzod Rustamov | Toshkent sh. | Full-stack IT freelancer | verified | 1/6 | d9 | 3 | 2 | — |
| 02 | Kamila Tsoy | Toshkent sh. | SMM freelancer | verified | 2/5 | d11 | 3 | 3 | — |
| 03 | Denis Filatov | Toshkent sh. | Commercial photographer | **refused** | 0/4 | never | 1 | 1 | d2 |
| 04 | Nigora Yusupova | Toshkent sh. | Beauty master (rents a chair) | verified | 2/6 | d6 | 4 | 3 | — |
| 05 | Rustam Xolmatov | Toshkent sh. | Yandex taxi (arenda) | **failed** | 0/3 | never | 1 | 1 | d4 |
| 06 | Oybek Nurmatov | Toshkent vil. | Remont brigadir | verified | 3/5 | d3 | 5 | 4 | — |
| 07 | Islom Xudoyberdiyev | Jizzax | Freelance electrician | verified | 0/7 | never | 2 | 1 | d8 |
| 08 | Firuza Sharipova | Samarqand | Instagram clothing shop | verified | 2/18 | d12 | 2 | 2 | — |
| 09 | Sadriddin Nazarov | Samarqand | Toʻy photographer | verified | 2/9 | d14 | 2 | 3 | — |
| 10 | Jasurbek Abdullayev | Fargʻona | Mobile dev freelancer | verified | 3/4 | d4 | 4 | 4 | — |
| 11 | Muattar Tursunova | Fargʻona | Nail master | verified | 1/8 | d16 | 2 | 2 | d22 |
| 12 | **Dilnoza Raximova** | Andijon | **Telegram reseller, 40 instalment clients** | verified | 3/40 | never | 2 | 1 | d11 |
| 13 | Sarvarbek Toshmatov | Namangan | Furniture workshop | verified | 2/12 | d9 | 3 | 3 | — |
| 14 | Bahodir Ergashev | Qashqadaryo | Isuzu delivery freelancer | **failed** | 0/5 | never | 1 | 1 | d5 |
| 15 | Zulfiya Norqulova | Surxondaryo | English repetitor | verified | 4/22 | d7 | 4 | 3 | — |
| 16 | Anvar Sadullayev | Buxoro | Printing shop | verified | 1/9 | d13 | 2 | 2 | — |
| 17 | Gulnora Yoʻldosheva | Xorazm | Salon owner (3 chairs) | verified | 3/4 | d5 | 4 | **5** | — |
| 18 | Ayjamal Seytnazarova | Qoraqalpogʻiston | Online cosmetics reseller | **not attempted** | 0/6 | never | 1 | 1 | d3 |

**Week mean 2.56 · Month mean 2.33 · First value 12/18 · Churn 7/18 · Counterparty coverage 29/173 (17%)**

Week→month movement: **up 2** (Sadriddin 2→3, Gulnora 4→5), **flat 10**, **down 6**, mean delta
**−0.22**. The drop is not disillusionment with the interface. In all six cases it is the second cycle
of use exposing EFF-01 (retyping the same rows from an empty form) plus the counterparty wall not
moving after four weeks of asking — Bekzod, Nigora, Oybek, Islom, Dilnoza and Zulfiya each spent weeks
2–4 recruiting counterparties and each ended the month with the same number they had on day 10.

---

## 4. Recommended reading order for the team

1. **07-freelance-receivables-12 (Dilnoza)** — the required persona, and the clearest statement of why
   a receivables product cannot be built on a mandatory two-sided verified graph. Her six-point month
   review is effectively a product spec.
2. **07-freelance-receivables-17 (Gulnora)** — the 5★. Read it to see exactly what shape of customer the
   product already serves perfectly, and how small that shape is.
3. **07-freelance-receivables-16 (Anvar)** — EDIT-1 costing a real phone call, plus the legal-entity gap.
4. **07-freelance-receivables-06 (Oybek)** — the crew-ledger case, and GRP-1 killing groups for the
   product's most enthusiastic user.
