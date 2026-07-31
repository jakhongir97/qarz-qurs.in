# Cohort 08 — Labour migrants and multi-currency family money

_Synthetic longitudinal simulation · 30 days · 19 personas · build 1.0.0 (45), HEAD `b3f9bfc` · written 2026-07-31_

> **THIS IS A SYNTHETIC PRE-MORTEM, NOT REAL USER RESEARCH.** Every person below is a fictional composite
> constructed to stress the verified build-45 ledger. Nothing here is a testimonial, a retention prediction,
> or evidence that anyone likes or dislikes Qarz-Qurs. Ratings are derived from the simulated 30 days, not
> assigned in advance.

---

## Harness assumption (read this before any number below)

The ledger records two 100% blockers in the sign-in path — **ONB-1** (`POST /auth/verify-otp` returns
`phone_confirmation_token`, the client decodes `{token, user}`, so the sixth digit dead-ends at
"Something went wrong") and **ONB-3** (`POST /auth/myid/session` requires `phone_number` and
`phone_confirmation_token`, which the client has no code to send, so Continue 422s). Against wepay
@`7d7e9f7` **nobody** gets past step 2/6, and every friction downstream describes a screen no user can reach.

A 19-person longitudinal study of a screen nobody can open produces 19 identical one-star rows and no
information. So this cohort is simulated as a **pilot build carrying a two-line contract hotfix for ONB-1 and
ONB-3 only**, pointed at `dev.qarz-qurs.uz`, with the OTP hand-delivered out of band (ONB-2: no SMS sender
exists in wepay at all — in dev the code is the constant `111111` for every number in the country).

Consequences, stated plainly:

- **ONB-1, ONB-2 and ONB-3 are not tested by this cohort.** They remain unfixed blockers and no rating below
  is evidence about them. In a real TestFlight against prod (Release → `https://qarz-qurs.uz/api`, ONB-20)
  the true result for all 19 personas is one star and churn on day 1.
- Every **other** friction is simulated strictly as the ledger describes it, including the ones the ledger
  marks OVERSTATED — those are modelled at their corrected, narrower severity.
- MyID outcomes below are therefore real-world outcomes (no biometric passport, refusal, face-scan failure,
  a PINFL already bound to another account), never ONB-3.
- The out-of-band OTP means every persona still has to hold a **live +998 SIM**, which is where this cohort
  starts bleeding (ONB-10).

## What makes this cohort structurally different

Nine of the nineteen live outside Uzbekistan. The money in this cohort moves the way it actually moves:
Zolotaya Korona and Korona Pay from Russia, Sadopay and Hanpass from Korea, hand-carried dollars from Dubai
and Istanbul, and Kaspi ↔ Uzcard for the Kazakh border. **None of that is a cash handover between two people
standing together**, and the app models nothing else:

| Reality of a remittance | What build 45 provides | Ledger |
|---|---|---|
| Money is sent remotely via a transfer rail | `PaymentMethodEnum` has one case: CASH. "No bank transfer was initiated by Qarz-Qurs." | PAY-20 |
| The **receiver** is the one who knows the money landed | Only the payer can open a settlement; the three cash routes all act on a request the payer already created | FLOW-01 |
| The debt is in RUB/KRW/KZT/AED, the repayment lands in UZS | 76 currency codes in the picker; the FX fallback covers exactly one (USD @ hardcoded 12 700) | PAY-9 |
| The rate is the thing families argue about | "we convert at the rate shown when you review" — `POST /pay` re-derives its own rate; the receipt confesses the drift afterwards | PAY-8 |
| The receiver counts the notes they were handed | The confirm dialog names only the som figure; no tender amount, no tender currency, no rate on the wire | PAY-3 |
| The same 30 000 RUB goes home on the 5th of every month | No recurring, no repeat-last, no template, no duplicate. "Period" is decorative free text | EFF-01 |
| A migrant's working SIM is +7 / +82 / +90 / +971 | `"998\(phone)"` is hardcoded; the "+998" label has no tap target and no chevron | ONB-10 |
| The lock screen is the only channel that reaches someone in another time zone | "Qarz Qurs — There is a new update in your account.", in English, for all four cash events | PUSH-GENERIC, PUSH-LANG |

The **one** configuration that works end to end is: *both* parties verified, debt denominated in **UZS or
USD**, payer disciplined enough to open the app after sending and record a fictional "cash payment", receiver
disciplined enough to confirm it. Three of nineteen personas landed in that configuration. They are the
cohort's 5- and 4-star rows and their satisfaction is genuine.

## Cohort result

| | |
|---|---:|
| Personas | 19 |
| Day-7 mean | **2.42** (median 2) |
| Day-30 mean | **2.42** (median 3) |
| Reached first value at all | 14/19 (74%) |
| ...by day 7 | 6/19 (32%) |
| Churned before day 30 | 8/19 (42%) |
| Would recommend | 2 yes / 7 maybe / 10 no |
| Counterparty coverage | 20 of 52 needed counterparties were reachable in-app (38%) |
| MyID | 15 verified · 2 failed · 1 refused · 1 not attempted |

Week→month movement is bimodal, not flat. Six personas rose (they found a workaround and it held); six fell
(the workaround did not survive the second remittance cycle); seven were unchanged. The identical means hide
a widening spread: the day-30 distribution has more 1s **and** more 5s than day 7.

---

# The personas

---

## 08-migrant-currency-01 — Sardorbek Qurbonov

**34, male · from Asaka, Andijon · lives in Kotelniki, Moscow oblast · warehouse loader / bozor porter**
95 000 RUB/month (≈14.2 mln UZS), sends 30 000 RUB home on the 5th
**iPhone 11, iOS 18.5** (bought refurbished at Malika in 2023, 64 GB, 1.1 GB free, battery health 79%)
**Beeline RU** primary + **Ucell** on eSIM, kept alive only for bank OTPs · **Oʻzbekcha** · **MyID: verified**

### What he was replacing

A Telegram "Saved Messages" thread where he pastes the Korona Pay receipt photo every month and his mother
sends back a voice message saying "keldi, bolam". His brother Diyor keeps a paper column of what Sardorbek
has sent since 2024 because their mother does not trust numbers she cannot see.

### Days 1–30

- **D1** Heard about it in the `@migrantlar_uz` Telegram channel. Downloaded on the Moscow metro. Welcome
  screen came up in **Russian** — his iPhone reports `ru-RU`, so `deviceDefaultLanguage()` matched `ru`
  before it ever reached `uz` (**LOC-N16**). He found the little grey globe pill top-right on the second
  look and switched to Oʻzbekcha. Two taps, but he nearly missed it.
- **D1** Phone screen: fixed grey `+998`, no chevron, no way to enter his Beeline RU number (**ONB-10**).
  His actual working number is +7. He switched the SIM selector to the Ucell eSIM, typed his nine digits.
- **D1** The out-of-band code took four minutes to reach him on roaming. He backgrounded the app to read it,
  came back, and step 1 had reset with an **empty phone field** and the line "For your security, verification
  starts over." He retyped all nine digits, pressed Send Code, and got **"Resend code in 41 s"**
  (**ONB-11**). Second attempt worked.
- **D1** iOS notification alert fired the instant the code was accepted, mid-signup, over a blurred screen
  (**ONB-8**, **ONB-14**). He allowed it — he wanted to know when his mother confirmed.
- **D2** MyID: passed on the second face-scan attempt. He has a biometric passport because Russia requires it
  for the patent. The consent card on step 3/6 was in **English** on an otherwise Uzbek screen (**ONB-5**);
  he ticked it without reading it. "Ingliz tilida yozilgan narsani nima qilaman?"
- **D2–D6** His mother Xurshida (persona 02) installs and **fails MyID** — her PINFL is already bound to an
  old account. Six days of phone calls. The app tells her to contact support; there is no support
  (**ONB-15**, **FIT-SUPPORT**). She gives up on D4.
- **D7** He pivots: he pairs with his **brother Diyor** instead, who is on the app after two calls. Contacts
  sync found him immediately (Diyor's number was already in Sardorbek's phonebook).
- **D9** **First value.** Sends 30 000 RUB via Korona, then opens the pair chat, `+` → **Record a Debt**,
  types "Iyul — onamga", picks **I owe them** — then stops. He is not in debt to Diyor. He flips to
  **They owe me**, which is also wrong. He settles on recording it as a debt Diyor owes him and immediately
  marking it settled, "chunki boshqa yo'li yo'q ekan". Diyor accepts. It works, in the sense that a number
  now exists in a place they both see.
- **D9** He tries to record the handover in **RUB**. "Pay in" → he scrolls the pair form's currency control,
  which after `/enums` lands is a **76-row unsearchable pull-down** (**DEBT-16**), finds RUB, and gets
  **"Ayirboshlash kursi hozir mavjud emas"** — 503, because the CBU fetch was cold and the only fallback the
  server holds is USD (**PAY-9**). He tries again on D10. Same.
- **D11** Gives up on RUB, does the arithmetic himself at the Korona counter rate, records 4 620 000 soʻm.
  Diyor confirms from Asaka. The bubble goes to "Recorded".
- **D14** He notices the push that told Diyor to confirm read **"Qarz Qurs — There is a new update in your
  account."** in English (**PUSH-GENERIC**, **PUSH-LANG**). Diyor only saw it because he happened to open
  the app.
- **D20** Sends an extra 8 000 RUB for his mother's medicine. Has to type the whole form again from empty —
  no repeat, no duplicate, no template (**EFF-01**). Two minutes on a phone with 1.1 GB free.
- **D24** Metro, no signal. The app shows redacted grey blocks and then "Internet aloqasi yoʻq" — no cached
  balance, nothing (**NET-01**, **NET-N2**). He wanted to show a workmate what he had sent. He showed the
  Korona receipt instead.
- **D28** Still using it, once a week, for the Diyor column only. His mother — the actual recipient, the
  reason he installed — is not in it and never will be.

### Day-7 review · 2★

> moskvadan raqam kiritolmadim, faqat ucell simkam bilan bo'ldi. onam ro'yxatdan o'tolmadi. rubl bilan
> to'lash ishlamayapti — «kurs mavjud emas» deb turadi.

_"I couldn't enter my number from Moscow, only my Ucell SIM worked. My mother couldn't register. Paying in
roubles doesn't work — it just says the rate is unavailable."_

### Day-30 review · 3★

> Ukam bilan yozib boryapman, shu yaxshi, ikkalamiz bir xil raqamni ko'ramiz. Lekin onam telefonda o'tolmadi,
> men esa har oy rublni o'zim so'mga aylantirib yozaman. Aslida shuning uchun ilova kerak edi-ku.

_"I keep the record with my brother now, that part is good — we both see the same number. But my mother
couldn't get through on her phone, and every month I convert roubles to som myself before writing it. That
is the exact thing I wanted the app for."_

### What he did instead

Korona Pay receipt photos into the family Telegram group, as before. The app is now a second, tidier copy of
Diyor's paper column — useful, but not a replacement for anything, and it does not contain his mother.

**Frictions:** ONB-10, ONB-11, PAY-9, EFF-01, PUSH-LANG, NET-01, LOC-N16, DEBT-16

---

## 08-migrant-currency-02 — Xurshida Qurbonova

**58, female · Asaka, Andijon · retired seamstress, pension ≈1.1 mln UZS**
**iPhone 8, iOS 16.7.10** (her son's old phone; cannot run iOS 26, so she never sees the glass UI at all)
**Ucell** · **Oʻzbekcha**, but she reads Cyrillic and stumbles over Latin script · **MyID: failed**

### What she was replacing

Nothing. She did not want an app. Sardorbek installed it for her over a video call.

### Days 1–30

- **D1** Sardorbek walked her through the phone screen by video. She typed her number twice wrong (the
  invisible-field OTP row on step 2/6 has no Verify button; the six boxes cleared themselves each time and
  she had no idea whether she had pressed anything — **ONB-12**).
- **D2** Step 3/6. Birth date, passport series, then the English consent card in the middle of an Uzbek
  screen (**ONB-5**). She read none of it and asked her neighbour's daughter to look at it.
- **D2** She left the app to find her passport in the cupboard. Came back to a full-screen **"App Locked —
  Confirm it's you with Face ID, Touch ID, or your device passcode"** over an unfinished signup
  (**ONB-9**). Her iPhone 8 has Touch ID but she had never enrolled a fingerprint on it. The screen offered
  "Turn off app lock", which she found on the third look after Sardorbek told her where it was.
- **D3** Face scan. Bad light, kitchen window behind her, a front camera with a scratch. Four attempts.
- **D3** Fifth attempt returned a §2.5 refusal: her PINFL is already bound to an account — her son opened one
  with her passport for a bank three years ago. The card turned into **"This account can't be verified /
  Trying again won't change this. Use a different number or contact support."** Back is disabled. The CTA
  became "Close" (**ONB-15**).
- **D3–D4** She looked for a support number. Profile → Legal & Privacy has exactly two rows, Terms and an
  external Privacy Policy link. No email, no phone, no Telegram (**FIT-SUPPORT**). Sardorbek could not find
  one either.
- **D4** **Churned.** Deleted the app. Her verdict, relayed by her son: "kirolmadim".

### Day-7 review · 1★

> rasmga oldi, keyin «bu hisobni tasdiqlab bo'lmaydi» dedi. qo'llab-quvvatlash xizmati deydi, telefon raqami
> yo'q. o'g'lim ham tushunmadi.

_"It took my picture, then it said this account can't be verified. It says contact support but there is no
phone number. Even my son couldn't work it out."_

### Day-30 review · 1★

> kira olmadim. o'chirib tashladim.

_"I couldn't get in. I deleted it."_

### What she did instead

Voice messages on Telegram, as always. When Sardorbek's money lands she calls him.

**Frictions:** ONB-15, FIT-SUPPORT, ONB-9, ONB-5, ONB-12

---

## 08-migrant-currency-03 — Jasurbek Ergashev

**27, male · Chust, Namangan · lives in Ansan, South Korea · EPS-visa factory worker (auto parts)**
2.2 mln KRW/month (≈24 mln UZS) · repaying the **40 mln UZS** his uncle lent for the ticket, agency fee and visa
**iPhone 13, iOS 26.0** (bought new in Ansan) · **KT** + **Mobiuz** eSIM · **Oʻzbekcha** · **MyID: verified**

### What he was replacing

A photo of a handwritten page his uncle signed at the airport in 2025, and a running argument every time he
sends money about whether it is 34 or 35 million left.

### Days 1–30

- **D1** Installed after a cousin posted it in a Namangan Telegram group. Mobiuz eSIM was live for exactly
  this kind of thing; the OTP arrived. MyID passed first try — good phone, good light, and he had already
  done MyID twice for the EPS process, so he trusted it. "Davlatniki, qo'rqadigan joyi yo'q."
- **D2–D3** Three phone calls to persuade his uncle Rustam (persona 04), who did not want to scan his face
  into "prilojeniya". Rustam installed on D3 and verified on D3.
- **D4** **First value.** Pair chat → `+` → **Record a Debt** is the *first* item in the menu (this is the
  pair path, not the group path — **DEBT-15** does not bite him). Title "Yo'l va viza", amount 40 000 000,
  direction **I owe them**. The live sentence read "Siz Rustam ga qarzdor boʻlasiz" — the detached case
  suffix (**LOC-N5**) made him read it twice, but the meaning was unambiguous.
- **D4** Mode picker was inline, both options captioned. He read the **Repay Exact** caption, understood it
  meant money comes back the other way, and left **Collect Only** — the default (this is the fixed behaviour;
  the old REPAY_EXACT default would have quietly created a reverse claim against his uncle).
- **D4** "Saved as a draft — Send it for approval now?" He sent it. Then discovered that because he chose
  "I owe them", **he** is the one who has to accept it (**DEBT-13**): create → alert → send → open → scroll
  → Accept, five steps for one decision, and his uncle — the person actually owed 40 million — was never
  asked anything. He found this odd but not fatal.
- **D6** Sent 5 mln UZS worth via Sadopay. Opened Pay, tried **KRW** as the pay currency: 503,
  "Ayirboshlash kursi hozir mavjud emas" (**PAY-9**). Switched to UZS, typed 5 000 000. The field capped
  itself at the remaining amount with "Adjusted to the amount still owed" — he liked that.
- **D6** "Record cash payment" → "Cash confirmation pending — The receiver must confirm." His uncle got a
  push reading **"There is a new update in your account."** in English (**PUSH-GENERIC**). Jasurbek had to
  send a Telegram message telling him what the English notification meant.
- **D7** Uncle confirmed. Balance moved to 35 000 000. Both phones show the same number. This is the moment
  the product worked.
- **D12** Wanted to add a note — the money was actually 4.9 mln plus 100k for his uncle's phone bill — and
  found there is no note field on either debt form, only a title (**DEBT-9**).
- **D18** Overtime cut. He could not send that month's amount and wanted to tell the ledger. There is no
  message field in the "chat" (**CHAT-1**) and no way to change a due date after the fact. He called.
- **D22** Second payment, 6 mln. Recorded, confirmed same evening. Balance 29 000 000.
- **D25** He looked for a reminder for the 5th of next month. Nothing — no reminder, no nudge, no chase
  button anywhere (**EFF-03**, **DUE-1**). He set a repeating alarm in the iOS Clock app instead.
- **D30** Still active, opens it after every transfer. His uncle opens it about twice a week.

### Day-7 review · 4★

> Amakimga 40 mln qarzim bor edi, qog'ozda yozib qo'yilgandi. Ikkalamiz o'rnatdik, qarz yozildi, u qabul
> qildi, birinchi to'lovni tasdiqladi. Nihoyat ikkalamiz bir xil raqamni ko'ramiz.

_"I owed my uncle 40 million and it was written on paper. We both installed it, the debt was recorded, he
accepted it and confirmed the first payment. Finally we both see the same number."_

### Day-30 review · 5★

> Ikki marta pul yubordim, ikkalasini ham yozdim, amakim tasdiqladi. 40 mln dan 29 mln ga tushdi va bahs
> tugadi. Kamchiliklari bor: bildirishnomalar inglizcha keladi, vonni so'mga o'girib bo'lmaydi, izoh yozish
> uchun joy yo'q. Lekin men shu ish uchun o'rnatgandim va u ishladi. 5.

_"I sent money twice, recorded both, my uncle confirmed them. It went from 40 million to 29 million and the
argument is over. There are shortcomings: the notifications come in English, you can't convert won to som,
there is nowhere to write a note. But I installed it for this one job and it did it. 5."_

### What he did instead

Nothing — this is the one persona for whom the app replaced the thing it was meant to replace. He still uses
Sadopay to move the money; Qarz-Qurs is the ledger on top of it.

**Frictions:** PAY-9, PUSH-GENERIC, DEBT-9, DEBT-13, EFF-03, CHAT-1, LOC-N5

---

## 08-migrant-currency-04 — Rustam Ergashev

**51, male · Chust, Namangan · owns a small oziq-ovqat doʻkon · ≈9 mln UZS/month**
**iPhone 12, iOS 18.6** (never updates; storage 92% full) · **Beeline** · **Oʻzbekcha** · **MyID: verified (reluctantly)**

### What he was replacing

Two things at once, and only one of them was a fit. (a) The airport page with his nephew's 40 million on it.
(b) The blue school notebook behind the counter with 34 names in it — the doʻkon daftar.

### Days 1–30

- **D3** Installed under pressure from Jasurbek. He did not want the face scan: "Bankka boshqa gap, bu kimniki
  bo'lgan prilojeniya?" He did it because 40 million is 40 million.
- **D3** MyID passed. The English consent block on an Uzbek screen annoyed him (**ONB-5**) and he made his
  daughter read it.
- **D5** **First value.** Accepted Jasurbek's 40 mln debt. The acceptance document was legible and named the
  parties. He liked that it existed. He did not notice that a 1:1 debt is **not** marked for legal evidence
  while an identical group debt always is (**DEBT-10**) — nobody told him either way.
- **D7** Tried the doʻkon. `+` on Home → "Pick a person" → the list contains exactly one person, Jasurbek,
  plus a "Someone else" row. Someone else → Contacts → sync → **six** of his 34 debtors have Qarz-Qurs
  accounts, and of those six, four are unverified so their rows do nothing. There is no free-text name, no
  placeholder person, no unsent IOU anywhere in the app (**DEBT-1**, **FIT-01**).
- **D8** Tried "Invite a Friend" on four numbers. Got an "Invite message" and a Share button — no link, and a
  footer admitting invite codes cannot be redeemed in the app yet (**FIT-04**, **DEBT-2**, **DEBT-20**). One
  customer installed. She then had to do MyID. She did not.
- **D11** Jasurbek's cousin brought 2 mln in cash from Namangan on Jasurbek's behalf. Rustam opened the app
  to record that he had **received** it — and there is no such action. A row you are owed money on offers
  only "Copy amount" and "Share" on long-press; the Pay affordance is computed as `type == .pay`
  (**FLOW-01**). He had to call Korea and ask his nephew to record a handover that Jasurbek was not present
  for.
- **D19** Storage full; iOS evicted the app while he was mid-form. Nothing was saved — there is no draft
  store and no write queue (**NET-01**).
- **D30** Still installed, used only for the nephew. The blue notebook is still behind the counter.

### Day-7 review · 3★

> Jiyanim uchun yaxshi ishlaydi, 40 million yozilgan, ikkalamiz ko'ramiz. Do'konimdagi qarzdorlar uchun
> umuman ishlamaydi — hammasi ilovada ro'yxatdan o'tgan bo'lishi kerak ekan.

_"It works well for my nephew — 40 million is written down and we both see it. Completely useless for my
shop debtors: apparently everyone has to be registered in the app."_

### Day-30 review · 3★

> Bitta odam bilan ishladi, o'ttiz kishi bilan ishlamaydi. Daftarni tashlolmadim. Yana bir narsa: pulni men
> olganimni o'zim yozolmayman — jiyanim yozmasa, ilovada qarz turaveradi.

_"It worked with one person, it doesn't work with thirty. I couldn't throw away the notebook. One more thing:
I can't record that I received the money myself — if my nephew doesn't record it, the debt just sits there in
the app."_

### What he did instead

The blue notebook, unchanged, for the shop. Qarz-Qurs for exactly one relationship.

**Frictions:** DEBT-1, FIT-01, FIT-04, FLOW-01, NET-01, ONB-5

---

## 08-migrant-currency-05 — Dilshod Rahmonov

**41, male · Samarqand (Tajik-Uzbek family) · lives in Zeytinburnu, Istanbul · cutter in a textile atelye**
≈$1 300/month (≈16.5 mln UZS) · repaying **$3 000** borrowed from his brother-in-law to buy into the atelye
**iPhone XR, iOS 18.7** (maxed out — cannot run iOS 26) · **Turkcell** + **Uzmobile** · **Русский** · **MyID: verified**

### What he was replacing

A WhatsApp thread with his brother-in-law Anvar and a permanent low-grade dispute about whether the last
$400 was $400 or $380.

### Days 1–30

- **D1** Uzmobile SIM still active for his Uzcard app. OTP fine. He picked **Русский** deliberately — he went
  to a Russian school and finds the Latin Uzbek slower to read.
- **D2** MyID passed. His only complaint: the consent document is English even on the Russian build
  (**ONB-5**).
- **D4** Anvar and his wife Nodira (persona 06) both installed. Contact sync matched both.
- **D6** **First value.** Recorded the $3 000 as a single pair debt with Anvar, currency **USD** — chosen from
  the pair form's collapsed "More Options" via a 76-row menu with no search (**DEBT-16**), which took him
  about forty seconds of scrolling to find "USD" near the bottom. Anvar accepted.
- **D6** Paid $300. Debt currency USD, pay currency USD — **no conversion involved**, which is the one path
  the FX layer never breaks. Anvar confirmed the same evening.
- **D13** Second payment, $400. Same, clean.
- **D17** He was in Samarqand for eight days and paid 5 200 000 soʻm in cash against the USD debt. The review
  card showed "FX kursi" — untranslated trading jargon in the Uzbek build, "Обменный курс" in his Russian
  one, so he actually got the better label (**PAY-19**, **LOC-N9** affect the uz build only). The rate row
  read "1 USD = 12 700 UZS" with **no timestamp**, which he could not distinguish from a live rate
  (**PAY-9**).
- **D17** Anvar's confirm dialog said: "Only confirm after receiving 5 200 000 soʻm in cash." Dilshod had
  handed him **dollars converted at the Registon rate**, not som. Anvar called to check what he was
  confirming (**PAY-3** — no tender amount, tender currency or rate reaches the receiver).
- **D22** Third payment. Debt at $2 100. He and Anvar have stopped arguing.
- **D26** The receipt caught a rate drift: "You reviewed handing over $39.37; at the rate when this was sent
  it is $38.90." He noticed and thought it was honest, but also noticed the currency card had promised
  "we convert at the rate shown when you review" (**PAY-8**).
- **D30** Active, weekly. This is the second working configuration in the cohort: **USD debt, USD payment,
  both parties verified, payer disciplined.**

### Day-7 review · 4★

> Доллар работает нормально, брат жены подтвердил перевод в тот же вечер. Удобно, что видно сколько осталось.
> Согласие на английском на русском экране — странно.

_"Dollars work fine, my wife's brother confirmed the transfer the same evening. Convenient that you can see
how much is left. The consent form in English on a Russian screen is odd."_

### Day-30 review · 4★

> За месяц три платежа, все подтверждены, долг с 3000 упал до 2100 и споров больше нет. Работает. Минусы:
> уведомления приходят на английском, и когда я платил сумами, ему пришло подтвердить сумму в сумах, хотя я
> отдавал доллары — звонил уточнять. Курс 12700 без даты, непонятно живой он или нет.

_"Three payments in a month, all confirmed, the debt went from 3000 down to 2100 and there are no more
arguments. It works. Downsides: notifications arrive in English, and when I paid in som he was asked to
confirm a som figure even though I handed over dollars — he called to check. The 12700 rate has no date, you
can't tell whether it's live."_

### What he did instead

Nothing for the Anvar debt. Still uses WhatsApp for everything else, because the app has no message field
(**CHAT-1**).

**Frictions:** PAY-3, PAY-8, PAY-9, DEBT-16, ONB-5, PUSH-LANG, CHAT-1

---

## 08-migrant-currency-06 — Nodira Rahmonova

**36, female · Samarqand city · school teacher (boshlangʻich sinf) · 3.2 mln UZS/month**
**iPhone 11, iOS 26.0** · **Ucell** · **Oʻzbekcha** · **MyID: verified (after initially refusing)**

### What she was replacing

The household side of the same ledger: what Dilshod sends, what she owes the two colleagues who covered her
in June, and the school's *gap* collection she is the treasurer of.

### Days 1–30

- **D2** Installed at Dilshod's request. Reached step 3/6 and **refused** — she did not want to give her face
  to an app she had heard of the day before. Closed it.
- **D9** Reopened after her husband explained MyID is the same government system her bank uses. Verified on
  the second attempt. This seven-day gap is a real conversion cost and it happened because nothing on the
  MyID screen explains what MyID is or who runs it.
- **D9** Notification permission alert fired mid-signup over a blurred screen (**ONB-8**, **ONB-14**). She
  reflexively pressed "Don't Allow". She then did not receive a single push for the rest of the month. She
  discovered this on D16 and had to be shown the Profile row that deep-links to iOS Settings.
- **D10** **First value** (day 7 of her own use, day 10 of the study). Confirmed Dilshod's handover to Anvar
  from the pair thread — a bubble headlined "Cash from Dilshod", 44pt Confirm/Dispute capsules, an
  amount-bearing confirm dialog. Clean, and she said so.
- **D12** Her own use case. She lent 800 000 soʻm to a colleague in June. Home `+` → "Pick a person" → the
  only names are Dilshod and Anvar, plus "Someone else" → Contacts → her colleague is not on the app
  (**DEBT-1**, **FIT-01**). No free-text name anywhere.
- **D14** The school *gap*: eleven teachers, 200 000 each, rotating pot. She created a group. Then found
  there is no fund, no target amount, no contribution progress — the enum for it exists in the binary and is
  wired to nothing (**FIT-02**). She would have had to model it as eleven separate debts owed personally to
  her, and each of the eleven would have to install and verify. She abandoned it.
- **D14** She also could not add two of the teachers to the group at all — directory search needs a name
  prefix or a full phone number and neither of them has an account (**GRP-2**).
- **D21** Noticed the same word for "settled" rendered differently on two screens — "Toʻlangan" in Activity,
  "Hisoblashtirilgan" on an expense chip (**LOC-N3**). Being a teacher, this bothered her more than it would
  most people. "Hisoblashtirilgan degan so'z yo'q."
- **D30** Active but passive. She opens it when her husband tells her to confirm something.

### Day-7 review · 3★

> Erim yozgan pullarni tasdiqlash oson, shunisi tushunarli. O'zim ishxonadagi qarzni yozmoqchi edim —
> hamkasbim ilovada yo'q ekan, bo'lmadi.

_"Confirming the money my husband records is easy, that part is clear. I wanted to record a workplace loan of
my own — my colleague isn't in the app, so it didn't work."_

### Day-30 review · 3★

> Erim uchun ishlaydi, men uchun yo'q. Maktabdagi gap puliga umuman to'g'ri kelmadi — jamg'arma degan narsa
> yo'q ekan, hammasini alohida qarz qilib yozish kerak, o'n bir kishi esa ro'yxatdan o'tishi kerak.

_"It works for my husband, not for me. It didn't fit our school gap collection at all — there's no such thing
as a fund, you'd have to record everything as separate debts, and eleven people would have to register."_

### What she did instead

The gap stays in a Telegram group with a pinned message she edits by hand. The colleague loan stays in her
head.

**Frictions:** FIT-02, DEBT-1, FIT-01, GRP-2, ONB-8, LOC-N3

---

## 08-migrant-currency-07 — Otabek Yoʻldoshev

**30, male · Koson, Qashqadaryo · lives in Al Quoz, Dubai · construction site supervisor**
≈AED 6 500/month (≈21 mln UZS) · sends home in cash with returning workmates, plus Western Union
**iPhone 14, iOS 26.0** · **Etisalat** + **Ucell** (roaming) · **Oʻzbekcha** · **MyID: verified**

### What he was replacing

A rolling arrangement where three different workmates carry envelopes home to Koson, and nobody quite
remembers which envelope was whose.

### Days 1–30

- **D1** Downloaded. The +998-only field forced him onto the roaming Ucell SIM (**ONB-10**). SMS from
  Uzbekistan to a UAE-roaming handset took six minutes.
- **D1** He backgrounded the app three times waiting. Each time, step 1 came back **empty** with "For your
  security, verification starts over", and each Send Code cost him another message from the 5-per-hour
  allowance. By the fourth attempt the button read **"Resend code in about 60 min"** (**ONB-11**). He put
  the phone down and came back the next day.
- **D2** In. MyID passed first try. Notification alert mid-signup; he allowed it (**ONB-8**).
- **D3–D10** Counterparty hunt. His mother Gulnora (persona 08) refused MyID outright. His cousin in Qarshi
  has an Android. His younger brother Sanjar installed on D10 after four calls.
- **D11** **First value.** Recorded 12 mln soʻm sent home with a workmate, brother confirmed it that night.
- **D12** Tried to record the next one in **AED**. AED is in the 76-code picker; the FX layer answered 503,
  "Ayirboshlash kursi hozir mavjud emas" (**PAY-9**). He tried USD — that worked, because USD is the one
  currency with a hardcoded fallback. He now records everything in USD and converts in his head.
- **D16** Sent money with a workmate who is not on the app. There is no way to say who carried it — no note
  field (**DEBT-9**), no message field (**CHAT-1**), no photo of the envelope (**NO-PHOTO**).
- **D19** Mis-typed 120 000 000 instead of 12 000 000 on a group expense for the site kitty and finalized it.
  No edit, no cancel, no void — the overflow menu offers "Copy amount" and nothing else (**EDIT-1**). The
  wrong figure is permanently in the thread.
- **D23** Second remittance recorded and confirmed.
- **D30** Active, low frequency. Uses it for the brother only.

### Day-7 review · 2★

> Kod kelguncha ilovadan chiqdim, qaytsam raqamni boshqatdan yozdirdi va «60 soniyadan keyin» deb turdi.
> Dubaydan sms sekin keladi, uch marta urindim, keyin «60 daqiqadan keyin» bo'ldi. Bir kun yo'qotdim.

_"I left the app while waiting for the code, and when I came back it made me type the number again and said
'in 60 seconds'. SMS is slow from Dubai; I tried three times and then it said 'in about 60 minutes'. I lost a
day."_

### Day-30 review · 3★

> Ukam bilan ishlayapti, shunisi yaxshi. Dirham yo'q, shuning uchun dollarda yozib, o'zim hisoblab yuraman.
> Onam yuz skanerdan o'tishni istamadi. Bir marta noto'g'ri summa yozib yubordim — tuzatib bo'lmas ekan,
> shundoq turibdi.

_"It works with my brother, that's good. There's no dirham, so I record in dollars and do the maths myself.
My mother didn't want to do the face scan. Once I entered the wrong amount — turns out you can't correct it,
it's just sitting there."_

### What he did instead

Still the envelope-and-workmate system; the app records only the leg his brother is on.

**Frictions:** ONB-11, ONB-10, PAY-9, EDIT-1, DEBT-9, NO-PHOTO, ONB-8

---

## 08-migrant-currency-08 — Gulnora Yoʻldosheva

**62, female · Koson, Qashqadaryo · retired, keeps a garden · pension ≈0.9 mln UZS**
**iPhone 8 Plus, iOS 16.7.10** (her son's old phone; no iOS 26, no glass UI) · **Uzmobile** · **Oʻzbekcha**, Cyrillic reader · **MyID: refused**

### Days 1–30

- **D1** Otabek installed it for her over a call and got her through the phone step.
- **D2** Step 3/6 asked for her passport series and number and then explained she would need to scan her
  face. She stopped. Her reasoning was not confused — it was a considered refusal: MyID is a government
  system she has used at the bank with a person sitting opposite her; this is an application on a telephone
  her son gave her, with an English legal card in the middle of the screen she cannot read (**ONB-5**).
- **D3** **Churned.** She left the app installed for a week so as not to upset her son, then deleted it.
- Nothing else happened. She could not have reached anything if she had continued: after Skip, Home is a
  zero-balance shell, the Chats tab is a single "Verify with MyID" card, and "Record a debt" opens the MyID
  sheet rather than a form (**ONB-7**, **FIT-GATE-1**).

### Day-7 review · 1★

> Yuzimni skanerlash kerak ekan. Bankka boshqa gap, u yerda odam o'tiradi. Bu shunchaki prilojeniya. Kirmadim.

_"It wants to scan my face. A bank is a different matter — there's a person sitting there. This is just an
app. I didn't go in."_

### Day-30 review · 1★

> O'g'lim o'rnatdi, men ishlatmadim. Yuz skaner talab qiladi, men rozimasman. Ingliz tilidagi shartnomani ham
> o'qiyolmadim.

_"My son installed it, I didn't use it. It demands a face scan and I don't agree to that. I couldn't read the
English agreement either."_

### What she did instead

Her son calls her when he sends money. That is the whole system and it has worked since 2019.

**Frictions:** FIT-GATE-1, ONB-5, ONB-7, ONB-4

---

## 08-migrant-currency-09 — Bekzod Toshmatov

**33, male · Guliston, Sirdaryo · cross-border trader, Yallama crossing → Shymkent (Atameken bozor)**
Variable, ≈11 mln UZS/month · buys in KZT, sells in UZS, occasionally settles in USD
**iPhone 13 mini, iOS 26.0** · **Beeline UZ** + **Kcell** prepaid · **Oʻzbekcha** · **MyID: verified**

### What he was replacing

A Kaspi transfer history, an Uzcard statement, and a notebook with two columns headed **тг** and **сум**.

### Days 1–30

- **D2** Installed, verified fast — he does MyID at customs anyway.
- **D3** First problem, immediately. His two Kazakh wholesalers have **+7** numbers. The phone field is
  hardcoded `"998\(phone)"` with no country control at all (**ONB-10**). They cannot register. They are 70%
  of his ledger.
- **D5** Tried anyway with a Uzbek reseller who did install. Recorded two debts, one in **KZT**, one in UZS.
  The KZT one recorded fine — currency validation accepts it — but when he tried to settle it: 503,
  "Ayirboshlash kursi hozir mavjud emas" (**PAY-9**). KZT has no fallback; USD is the only one.
- **D6** Tried "Pay everything" in the pair scope, which held one som debt and one tenge debt. 409:
  **"The selected items use different currencies. Choose one currency to pay in."** He went to the
  prominent **"Pay in"** picker and changed it. Nothing happened; the 409 is decided by the obligations' own
  currencies and only the **"Debt currency (optional)"** row one line below filters them (**PAY-7**). He
  tried four times over two days before giving up.
- **D8** In his container at Atameken, no signal at all. The app shows redacted grey placeholders and then an
  error card. There is no cached balance, no cached chat, nothing (**NET-01**, **NET-N2**). The one place he
  needs a ledger is the one place it does not exist.
- **D9** On the Yallama crossing queue on a stalled 3G radio, he tapped "Toʻlash" and the button spun for a
  full minute before "Soʻrov juda uzoq davom etdi" — no timeout is configured, no cancel is offered, and the
  toolbar Cancel is disabled while loading (**NET-N1**). He force-quit.
- **D11** Realised the ledger sorts by amount across currencies using raw minor units, so a 10 000 soʻm row
  outranked a $500 one (**ACT-3**). For a trader holding three currencies this made the sort actively
  misleading.
- **D12** **Churned.** Deleted it. First value: never.

### Day-7 review · 2★

> Konteynerda internet yo'q, ilova umuman ochilmaydi — bir dona ham raqam ko'rsatmaydi. Tenge bilan to'lash
> ham ishlamaydi.

_"There's no internet in the container, the app just won't open — it doesn't show a single number. Paying in
tenge doesn't work either."_

### Day-30 review · 1★

> Qozog'istonlik sheriklarim +7 raqam bilan ro'yxatdan o'tolmaydi, demak men uchun bu ilova yo'q. So'm va
> tengeni birga to'lamoqchi bo'lsang xato beradi, qaysi tugmani bosish kerakligini ham yozmaydi — men uni
> to'rt marta izladim. Bozorda aloqa yo'q, ilova bo'sh. O'chirdim.

_"My Kazakh partners can't register with a +7 number, so this app doesn't exist for me. If you try to pay som
and tenge together it errors and doesn't even say which control to use — I looked for it four times. There's
no signal at the bazaar and the app is empty. I deleted it."_

### What he did instead

The two-column notebook and Kaspi's own transfer history, exactly as before.

**Frictions:** ONB-10, PAY-9, PAY-7, NET-01, NET-N1, ACT-3, FIT-01

---

## 08-migrant-currency-10 — Aziza Karimova

**29, female · Tashkent city (Yunusobod) · operations specialist at a commercial bank · 12 mln UZS/month**
**iPhone 15, iOS 26.0** · **Humans** · **Русский** · **MyID: verified**

### What she was replacing

A Google Sheet called *семейный бюджет* with a RUB column, a UZS column, and a rate cell she updates by hand
from the CBU site. She is the family's bookkeeper.

### Days 1–30

- **D1** Installed the day her husband Sherzod (persona 11) mentioned it. Verified in nine minutes. She is
  the fastest onboarding in the cohort.
- **D4** **First value.** She and Sherzod recorded the month's transfer as a pair debt and settled it the
  same day. Both sides confirmed. She was impressed by the confirm dialog naming the amount before the tap,
  and by the "Cash confirmation pending" hourglass on Home while she had not yet confirmed.
- **D6** Tried to record it herself the next time, before Sherzod had. She could not. Every settlement is
  payer-initiated; a row she is owed money on offers "Copy amount" and "Share" (**FLOW-01**). As the
  receiver — the person who actually watches the Uzcard SMS land — she is structurally a passenger.
- **D9** Sherzod recorded a RUB payment; it failed with the rate error (**PAY-9**) and he re-recorded in UZS
  at his own rate, which was 3% off her CBU cell. She now has two numbers again, which is the problem she
  installed the app to remove.
- **D13** Added her sister and mother-in-law to a group to track a shared purchase. Both had to install; only
  her sister did, and her sister then hit the MyID wall for four days. She could not remove the placeholder
  member she added by mistake — there is no remove-member action anywhere and no rename for the group
  (**GRP-1**, **GRP-REMOVE**).
- **D18** **The disqualifying moment.** Activity → Eksport → CSV, opened in Numbers. Every single row's date
  column is empty and the whole list sits under one heading, **"Nomaʼlum sana"** (**ACT-1**) — `/me/balances`
  sends no `created_at`, so there is nothing to group or sort by. For a bank operations specialist a dated
  ledger is the entire artefact. She said, accurately, that an undated export is not a ledger.
- **D20** Also noticed a settled item vanishes completely — no history, no receipt list (**ACT-2**,
  **PAY-18**). The pair thread keeps a confirmed handover card, which is something, but there is no
  consolidated statement anywhere.
- **D30** Still installed and still used, once a week, but the Google Sheet is back and is authoritative.

### Day-7 review · 4★

> С мужем работает — записали перевод, он подтвердил, обе стороны видят одну сумму. Пока нормально, удобно
> что видно ожидающее подтверждение.

_"It works with my husband — we recorded the transfer, he confirmed, both sides see one figure. So far fine,
and it's convenient that pending confirmation is visible."_

### Day-30 review · 3★

> Выгрузила в CSV для домашней бухгалтерии — у всех строк дата «Nomaʼlum sana», то есть даты нет вообще.
> Для отчёта бесполезно. И я, как получатель, не могу отметить что деньги пришли — только он может. Я сижу и
> жду пока муж в Москве вспомнит открыть приложение. Идея правильная, реализация наполовину.

_"I exported to CSV for our home bookkeeping — every row's date is 'Unknown date', i.e. there is no date at
all. Useless for a report. And as the receiver I can't mark that the money arrived — only he can. I sit and
wait for my husband in Moscow to remember to open the app. Right idea, half-built."_

### What she did instead

The Google Sheet, restored to primary on D18.

**Frictions:** ACT-1, FLOW-01, PAY-9, ACT-2, GRP-1, PAY-18

---

## 08-migrant-currency-11 — Sherzod Karimov

**35, male · from Tashkent city · lives in Moscow (Khimki) · backend developer at an outsourcing firm**
≈220 000 RUB/month (≈33 mln UZS) · sends 60–80 000 RUB home monthly
**iPhone 16 Pro, iOS 26.1** · **MTS** + **Uzmobile** eSIM · **English** · **MyID: verified**

### What he was replacing

Nothing, really — he installed it to evaluate it, then found himself using it. He is the most technically
literate persona in the cohort and his review reads like a bug report because that is how he thinks.

### Days 1–30

- **D1** In and verified in eleven minutes. Picked English because his phone is English.
- **D5** **First value.** Recorded the month's transfer in UZS with Aziza, settled it, she confirmed. The UZS
  leg is clean and he said so.
- **D6** Tried RUB. 503 the first time, worked the second, 503 the third — the CBU fetch is cold-cached and
  the only hardcoded fallback is USD at a flat 12 700 (**PAY-9**). He read this as a rate service with no
  SLA behind a UI that offers 76 currencies.
- **D8** Noticed the currency card promises "If the two differ, we convert at the rate shown when you review
  the payment." He reviewed at one rate and the receipt afterwards told him "You reviewed handing over
  ₽4 720; at the rate when this was sent it is ₽4 690." (**PAY-8**). He was more annoyed by the promise than
  by the drift: the honest disclosure comes *after* the commit.
- **D10** Killed the app mid-execute deliberately to see what happened. Reopened, tapped again — the server
  returned the original request as an idempotent replay rather than opening a second handover
  (persisted 24h fingerprint key). He praised this specifically and it is the only implementation detail
  anyone in the cohort praised.
- **D14** Looked for a rate timestamp. There is none, and the analytics event hardcodes `fx_provider:
  "unknown"` (**PAY-9**). He could not tell a live CBU rate from the static 12 700.
- **D17** Aziza asked him to record a transfer while he was on a train. He did; the push that told her read
  "There is a new update in your account." in English on her Russian phone (**PUSH-GENERIC**, **PUSH-LANG**).
  He checked and found the payload carries no `mutable-content` and the project has no Notification Service
  Extension, so nothing on the device can rewrite it.
- **D24** Concluded the product is a **single-currency ledger with a currency picker bolted on**, which for a
  cohort defined by cross-border money is the wrong shape.
- **D30** Still installed. Records in UZS only, which means he is doing the FX by hand — the exact task he
  hoped to delegate.

### Day-7 review · 3★

> Records fine in UZS between two verified users. RUB payment returns "exchange rate unavailable" maybe half
> the time. Idempotent retry is solid though — killed the app mid-payment, no duplicate.

### Day-30 review · 2★

> A month in. The core two-party ledger works and the idempotency handling is genuinely well done — I killed
> the app mid-execute and the replay resolved to the same request instead of opening a second handover.
> Credit where it's due.
>
> But this is sold as multi-currency and it isn't. RUB, KZT and KRW all fail with "exchange rate unavailable"
> whenever the rate fetch is cold, and the only rate the server can always produce is a flat 12700 UZS/USD
> displayed with no timestamp and no source, so I can't tell a live rate from a hardcoded constant. The
> currency card promises "we convert at the rate shown when you review" and then re-derives the rate on send
> — it does tell you afterwards, on the receipt, which is honest but is the wrong order of operations for
> money. There's also no way for my wife, who is the one who actually sees the money arrive, to record
> anything at all; only the payer can start a settlement.
>
> For a remittance ledger the currency layer is the product. Two stars until it is.

### What he did instead

Records in UZS in the app; keeps the FX arithmetic in a Shortcuts automation he wrote himself.

**Frictions:** PAY-9, PAY-8, FLOW-01, PUSH-LANG, PUSH-GENERIC, PAY-20

---

## 08-migrant-currency-12 — Feruza Nazarova

**44, female · Qoʻqon, Fargʻona · nurse at a district polyclinic · 3.0 mln UZS/month**
Two sons in Russia (Kazan and Yekaterinburg). She lent Sanjar **12 mln** for his ticket and documents in 2025.
**iPhone XR, iOS 18.7** (no iOS 26) · **Ucell** · **Oʻzbekcha** · **MyID: verified**

### Days 1–30

- **D2** Installed after her neighbour mentioned it. MyID passed on the third attempt — the first two failed
  on lighting in the polyclinic corridor.
- **D3** Notification alert mid-signup; she allowed it (**ONB-8**).
- **D4** Contacts sync. Neither son appeared, because neither had installed yet.
- **D6** **First value.** Sanjar (persona 13) installed and verified. They recorded the 12 mln and he made
  the first repayment, 1.5 mln, which she confirmed. She was pleased. This is the app working.
- **D7** Her other son, Ulugʻbek in Yekaterinburg, could not install it: his Apple ID is Russian and the app
  is only in the Uzbekistan storefront. Even if he had, his working number is +7 (**ONB-10**). He is
  permanently outside the product. Half her ledger cannot exist.
- **D11** Sanjar sent 1.2 mln via Korona and forgot to open the app. Feruza watched the Uzcard SMS arrive and
  then looked at Qarz-Qurs, which still said he owed the full 10.5 mln. There is **no receiver-initiated
  "record received"** anywhere (**FLOW-01**), no delete, no way to mark it herself. She waited four days for
  him to remember.
- **D15** Same again. She called him about it and he apologised. There is no reminder, no nudge, no chase
  button — not for the debtor, not for her (**EFF-03**, **DUE-1**).
- **D17** She tried to write "1.2 mln keldi, Sanjar hali yozmagan" somewhere in the thread. There is no text
  field in the chat at all (**CHAT-1**).
- **D19** **Churned.** Her summary: an app where the person receiving the money cannot say the money arrived
  is worse than the notebook, because the notebook does not confidently display a wrong number.

### Day-7 review · 3★

> Bir o'g'lim o'rnatdi, u bilan ishlayapti, birinchi to'lovni tasdiqladim. Ikkinchisi rossiyalik Apple bilan
> yuklab ololmadi, raqami ham +7.

_"One son installed it and it works with him — I confirmed the first payment. The other couldn't download it
with his Russian Apple account, and his number is +7 as well."_

### Day-30 review · 2★

> Pul keldi, Uzcard sms keldi, lekin o'g'lim ilovaga yozmagani uchun ilovada hali qarzdor turibdi. To'rt kun
> shunday turdi. Men o'zim «oldim» deb yozolmasam, bu daftardan yomonroq ekan — daftar hech bo'lmasa noto'g'ri
> raqam ko'rsatib turmaydi. O'chirdim.

_"The money arrived, the Uzcard SMS arrived, but because my son didn't record it in the app it still showed
him owing. It stayed like that for four days. If I can't write 'I received it' myself, this is worse than a
notebook — at least a notebook doesn't sit there displaying a wrong number. I deleted it."_

### What she did instead

Uzcard SMS notifications plus a phone call. Sanjar's repayments are back in her head.

**Frictions:** FLOW-01, ONB-10, EFF-03, CHAT-1, DUE-1, FIT-01

---

## 08-migrant-currency-13 — Sanjar Nazarov

**24, male · from Qoʻqon, Fargʻona · lives in Kazan · Yandex courier**
≈70 000 RUB/month (≈10.5 mln UZS) · repaying his mother 12 mln
**iPhone 12, iOS 18.6** · **Tele2** + **Ucell** eSIM · **Oʻzbekcha** · **MyID: verified**

### Days 1–30

- **D5** Installed after his mother asked twice. OTP on the Ucell eSIM; MyID first try.
- **D6** **First value.** Recorded the 12 mln debt his mother had already created — actually she created it
  and he accepted, which is the correct flow and took him two taps from the push.
- **D6** First repayment recorded and confirmed same day.
- **D11** Sent 1.2 mln and forgot to record it. He was on a shift. Nothing in the app reminds anyone of
  anything (**EFF-03**).
- **D15** Same again. His mother called; he recorded it four days late.
- **D18** Tried to pay in RUB once, out of curiosity. 503 (**PAY-9**). Went back to converting himself.
- **D19** His mother deleted the app. He did not know until D22.
- **D26** Still opens it occasionally out of habit. He is honest that Telegram is faster: he already has the
  Korona receipt in his hand, and forwarding a photo takes one second versus six taps and two typed fields.
- **D30** Active but drifting.

### Day-7 review · 3★

> Ishlaydi. Onam tasdiqladi, ikkalamiz ko'rib turibmiz.

_"It works. My mother confirmed it, we can both see it."_

### Day-30 review · 3★

> Yomon emas, lekin hech narsa eslatmaydi. Ikki marta yozishni unutdim, onam xavotir oldi va oxiri o'chirib
> tashladi. Kvitansiyani Telegramga tashlash baribir tezroq — bir soniya, bu yerda esa olti bosish.

_"Not bad, but nothing reminds you. I forgot to record it twice, my mother got worried and in the end she
deleted it. Throwing the receipt into Telegram is still faster — one second, versus six taps here."_

### What he did instead

Forwards the Korona Pay receipt into the family Telegram group, as he always did.

**Frictions:** EFF-03, PAY-9, DUE-1, PUSH-GENERIC, EFF-01

---

## 08-migrant-currency-14 — Muhammadali Xolmatov

**22, male · Termiz, Surxondaryo · pre-departure; passed the EPS Korean exam, leaves in September**
Odd jobs, ≈1.5 mln UZS/month · borrowed **18 mln total** from three people for the course, medical and ticket:
7 mln from his cousin Shohruh, 8 mln from his mother's brother (60, button phone), 3 mln from a neighbour (Android)
**iPhone SE (2020), iOS 18.6** (storage full, 32 GB) · **Mobiuz** · **Oʻzbekcha** · **MyID: verified**

### Days 1–30

- **D3** Installed. He wanted exactly one thing: a record of who he owes what, so that when he starts sending
  money from Ansan nobody argues about the order of repayment.
- **D4** MyID verified — he had just done it for the EPS process, so he knew the flow.
- **D5** Contacts sync. One of his three creditors is on the app.
- **D6–D9** Tried to bring in the other two. His uncle has a button phone: structurally impossible. His
  neighbour has an Android: structurally impossible. Neither fact is the app's fault, but the app offers no
  degraded mode at all — there is no placeholder person, no free-text name, no unsent IOU (**DEBT-1**,
  **FIT-01**). He cannot even write "amakimga 8 mln" as a private note to himself.
- **D8** Tried "Invite a Friend" on the neighbour's number. Got a share message with no link and a footer
  saying invite codes cannot be redeemed yet (**FIT-04**, **DEBT-2**). His neighbour has an Android anyway.
- **D10** **First value.** Recorded 7 mln with Shohruh. Shohruh accepted. That leg is real and it is correct.
- **D14** Realised his ledger is 7 of 18 million — 39% of the thing he installed it for — and that the
  missing 11 million is the part most likely to be argued about, because those two creditors have nothing
  written down at all.
- **D20** Opened it, looked at the single row, closed it.
- **D22** **Churned.** He wrote the whole 18 million on a sheet of paper and photographed it into his own
  Telegram Saved Messages.

### Day-7 review · 2★

> Uch kishidan qarz oldim, faqat bittasi ilovaga kira oldi. Amakimda oddiy telefon, qo'shnimda android.
> Taklif yubordim — kod ishlamas ekan, o'zi ham yozib qo'ygan.

_"I borrowed from three people, only one of them could get into the app. My uncle has a basic phone and my
neighbour has an Android. I sent an invite — turns out the code doesn't work, it says so itself."_

### Day-30 review · 2★

> Bitta amakivachcham bilan ishladi, qolgan ikkitasi bilan yo'q. 18 milliondan 7 millioni yozildi. Yarim
> daftar — daftar emas. Hech bo'lmasa o'zim uchun ism yozib qo'yish imkoni bo'lsa edi.

_"It worked with one cousin, not with the other two. 7 million out of 18 got recorded. Half a notebook is not
a notebook. If only there were at least a way to type a name in for myself."_

### What he did instead

A sheet of paper photographed into Telegram Saved Messages.

**Frictions:** DEBT-1, FIT-01, FIT-04, DEBT-2, ONBOARD-6

---

## 08-migrant-currency-15 — Zulfiya Ismoilova

**38, female · Urganch, Xorazm · home tailoring (tikuvchilik) · ≈2.2 mln UZS/month**
Husband works in Moscow; she manages the household and a small buyum-savdo circle.
**iPhone 11, iOS 18.4** (bought used at Mega Planet, front glass cracked across the camera) · **Ucell**, 3G outside the city · **Oʻzbekcha** · **MyID: failed**

### Days 1–30

- **D1** Installed on her husband's instruction.
- **D2** Phone step fine. Step 3/6: passport series and number entered correctly, both rows went green.
- **D2–D4** Face scan. Six attempts across three days. The living room has one window; the front camera has a
  crack directly across it; the 3G connection dropped the liveness upload twice with the 60-second no-timeout
  hang and no cancel (**NET-N1**).
- **D4** Sixth attempt produced the terminal wall — back disabled, CTA "Close", the sentence "Trying again
  won't change this. Use a different number or contact support." (**ONB-15**). There is no support route in
  the app (**FIT-SUPPORT**).
- **D5** **Churned.** She never saw a single screen of the actual product. Home, Chats, Activity, the debt
  form — none of it exists for her.
- Worth stating: nothing in the app told her the face scan needed light, or offered a retry with guidance, or
  a human alternative. Her failure is a device-and-lighting failure that the flow treats as a fraud signal.

### Day-7 review · 1★

> Yuzni olmayapti. Oltinchi marta «bu hisobni tasdiqlab bo'lmaydi» chiqdi va orqaga qaytarmaydi ham. Uyda
> yorug'lik shunaqa, telefonning oynasi ham singan.

_"It won't take my face. On the sixth try it said this account can't be verified and it won't even let you go
back. That's the light we have at home, and the phone's glass is cracked."_

### Day-30 review · 1★

> Hech qachon ichkariga kirolmadim. Nima ilova ekanini ham bilmayman.

_"I never got inside. I don't even know what kind of app it is."_

### What she did instead

Her husband tells her by phone. She writes it in a school exercise book.

**Frictions:** ONB-15, FIT-SUPPORT, NET-N1, ONB-4, FIT-GATE-1

---

## 08-migrant-currency-16 — Aybek Seytnazarov

**31, male · Nukus, Qoraqalpogʻiston · seasonal construction in Aktau, Kazakhstan (5 months on, 3 off)**
≈9.5 mln UZS/month in season · sends KZT home to his father, who distributes it
**iPhone X, iOS 16.7.10** (cannot run iOS 26 — never sees the glass UI) · **Uzmobile**, 3G in Nukus · **Oʻzbekcha** · **MyID: verified**

### Days 1–30

- **D3** Installed in Aktau. Uzmobile roaming; OTP took three minutes.
- **D4** MyID passed on the fourth attempt — the iPhone X front camera plus a site portakabin.
- **D5–D13** Nobody to pair with. His father is 64, has an iPhone 8 his son sent him, and reads **Karakalpak
  in Cyrillic**. The app has three languages — en, ru, uz-Latin — and no Karakalpak. His father can decode
  Latin Uzbek slowly, which is not the same as reading it.
- **D14** **First value.** His father installed and verified (with a neighbour's help, and it took two days).
  Aybek recorded 4 mln soʻm sent home. His father confirmed.
- **D15** Tried KZT for the second one. 503 (**PAY-9**). Records in UZS, converts at the Kaspi rate himself.
- **D17** On Nukus 3G every tap costs 4–8 seconds and the pair thread reloads on every foreground return.
  Opening it in the evening on a worn battery is a real cost he notices (**NET-N1**, **PERF-N1**).
- **D21** His father read "Siz Aybek ga qarzdorsiz" and asked what "ga" on its own meant (**LOC-N5** — the
  dative is written detached from the interpolated name in 16 strings). Small, but it is the sentence that
  states who owes whom, in the app whose whole job is stating who owes whom.
- **D23** Second remittance recorded; his father did not confirm for five days because the push said
  "There is a new update in your account." in English and he ignored it (**PUSH-LANG**).
- **D30** Active but marginal. He uses it because he set it up, not because it is better than calling.

### Day-7 review · 2★

> Nukusda 3G, har bosganda bir daqiqa kutasan. Tenge ham yo'q. Hozircha hech kim bilan yozolmadim.

_"3G in Nukus, you wait a minute for every tap. No tenge either. So far I haven't been able to record
anything with anyone."_

### Day-30 review · 2★

> So'mda yozsang ishlaydi, otam tasdiqlaydi. Lekin otam lotincha o'zbekchani zo'rg'a o'qiydi, qoraqalpoqcha
> yo'q. Bildirishnoma inglizcha kelgani uchun besh kun tasdiqlamay yurdi. Eski telefonda sekin.

_"If you record in som it works and my father confirms it. But my father can barely read Latin Uzbek and
there's no Karakalpak. He went five days without confirming because the notification came in English. It's
slow on an old phone."_

### What he did instead

Phone calls. The app is a second copy his father does not read.

**Frictions:** PAY-9, PUSH-LANG, NET-N1, LOC-N5, PERF-N1, LOC-N15

---

## 08-migrant-currency-17 — Ozoda Toʻrayeva

**26, female · Gʻijduvon, Buxoro · kindergarten teacher (tarbiyachi) · 2.8 mln UZS/month**
Her fiancé Aziz works in Bursa, Turkey; they are saving for a to'y in spring. He sends money in batches for her
family to hold.
**iPhone 12 mini, iOS 26.0** · **Beeline** · **Oʻzbekcha** · **MyID: verified**

### Days 1–30

- **D2** Installed. Verified same day.
- **D5** Aziz installed. Turkcell + his still-live Ucell number for the OTP.
- **D9** **First value.** Their arrangement: Aziz records each transfer, she confirms it, and the running
  total is the to'y fund. Because there is **no fund or pool model** (**FIT-02**), they had to model it as a
  debt Aziz owes her — semantically wrong, socially a bit odd, and both of them commented on it. But the
  running total is correct and visible to both, which is what they actually wanted.
- **D9** He records in **UZS** because he tried TRY once and got the rate error (**PAY-9**). He converts at
  the Bursa döviz counter rate himself.
- **D9–D28** Six transfers recorded and confirmed across the month. Not one failed. This is the highest
  transaction count in the cohort and the reason her rating rose.
- **D14** She wanted a target — "12 mln" — and a progress bar. There isn't one; `DebtFundingMode` with
  `.totalTarget` is in the binary, translated into all three languages, and referenced by nothing
  (**FIT-02**).
- **D19** Wanted to attach a photo of the wedding-hall deposit receipt. No camera button, no attach button
  anywhere in the product (**NO-PHOTO**).
- **D22** Noticed the pair scope is labelled **"Juftlik"** in the filters and badges (**LOC-N8**) and found it
  funny rather than offensive — "biz haqiqatan juftlikmiz-ku" — but flagged it because it would be strange
  for her colleague and her landlord.
- **D30** Active, and the most consistent user in the cohort after Jasurbek.

### Day-7 review · 3★

> Kuyovim Turkiyadan yuborganini yozib boryapti, men tasdiqlayman, jamg'armani ko'rib turibman. Yaxshi, lekin
> «qarz» deb yozishga majburmiz.

_"My fiancé records what he sends from Turkey, I confirm it, and I can see the savings. Good, but we're forced
to record it as a 'debt'."_

### Day-30 review · 4★

> Bir oyda olti marta yozdi, bittasi ham yo'qolmadi, jami ko'rinib turibdi — bu Telegramdagi skrinshotlardan
> ancha yaxshi. Kamchiligi: maqsad summasi yo'q, jamg'arma degan narsa yo'q, shuning uchun to'y pulini «qarz»
> qilib yozamiz, biroz g'alati. Kvitansiya rasmini ham qo'shib bo'lmaydi. Baribir 4.

_"He recorded six times in a month, not one got lost, and the total is visible — this is much better than
screenshots in Telegram. Shortcomings: there's no target amount, there's no such thing as a savings fund, so
we record wedding money as a 'debt', which is a bit odd. And you can't attach a photo of the receipt. Still
4."_

### What she did instead

Nothing — the Telegram screenshot thread was retired on D12.

**Frictions:** FIT-02, PAY-9, NO-PHOTO, LOC-N8, PUSH-LANG

---

## 08-migrant-currency-18 — Vitaliy Pak

**47, male · Tashkent city (Chilonzor) · Korean-Uzbekistani · owns a 6-person logistics/customs-brokerage firm**
≈28 mln UZS/month · his brother runs the Busan end; they settle in KRW and USD
**iPhone 13 Pro, iOS 26.0** · **Beeline** · **Русский** · **MyID: verified**

### Days 1–30

- **D1** Installed to evaluate it as a replacement for the shared Excel he and his brother keep.
- **D2** Verified. Clean.
- **D2–D6** His brother in Busan could not download it. His Apple ID is Korean; Qarz-Qurs is published to
  Uzbekistan only. Four days lost while he created a second Apple ID with an Uzbek address, then another day
  because the +998-only phone field meant he had to activate a dormant Uzmobile SIM (**ONB-10**).
- **D12** **First value.** Recorded a $4 200 settlement between them; brother accepted; paid $1 500;
  confirmed.
- **D13** Tried KRW. 503 (**PAY-9**). Their actual books are in KRW. He now records USD equivalents, which
  means the app disagrees with his accounting by whatever the day's rate did.
- **D15** Business requirements, hit one after another:
  - No invoice, no CMR, no photo of anything can be attached (**NO-PHOTO**).
  - A finalized amount cannot be edited, cancelled or voided — only "Copy amount" is offered (**EDIT-1**).
  - No payment history, no receipt list; `GET /{scope}/expenses/{expense}/payments` exists on the server and
    is never called (**PAY-18**).
  - The CSV export has no dates — everything under "Nomaʼlum sana" (**ACT-1**).
  - No note field on either debt form, and the signed acceptance document has a "Note" line that is always
    blank (**DEBT-9**).
- **D18** He read "Recorded with legal evidence" on a group item and asked his lawyer about it. His lawyer
  asked to see the artefact. There is nothing to show: the acceptance snapshot exists server-side with a
  SHA-256 hash, IP, device and locale, and **none of it is displayable, downloadable or shareable** from the
  app; the only thing a user can produce is a plain-text share-sheet receipt (**LEGAL-CLAIM**). He found the
  badge worse than useless — it invites reliance it cannot support.
- **D24** **Churned.** Back to the shared Excel plus Telegram.

### Day-7 review · 2★

> Брат в Корее четыре дня не мог скачать — нужен узбекский Apple ID, и номер только +998. Вон не
> поддерживается вообще.

_"My brother in Korea couldn't download it for four days — you need an Uzbek Apple ID, and the number has to
be +998. Won isn't supported at all."_

### Day-30 review · 2★

> Для бизнеса не годится: нельзя прикрепить накладную, нельзя исправить сумму после финализации, нет истории
> платежей, экспорт вообще без дат — все строки «Nomaʼlum sana». Значок «записано с юридическим
> доказательством» есть, а показать по нему нечего — юрист попросил документ, его нет. Вернулся в Excel и
> Телеграм. Для семьи из двух человек, наверное, сойдёт.

_"Not suitable for business: you can't attach an invoice, you can't correct an amount after finalizing,
there's no payment history, and the export has no dates at all — every row says 'Unknown date'. There's a
'recorded with legal evidence' badge but nothing to show for it — my lawyer asked for the document and there
isn't one. I went back to Excel and Telegram. For a two-person family it's probably fine."_

### What he did instead

The shared Excel and Telegram, restored on D24.

**Frictions:** ONB-10, PAY-9, NO-PHOTO, EDIT-1, ACT-1, LEGAL-CLAIM, PAY-18, DEBT-9

---

## 08-migrant-currency-19 — Larisa Iskandarova

**49, female · Chirchiq, Tashkent viloyat · chief accountant at a mid-size trading company · 13 mln UZS/month**
Sends **$400–600/month** to her daughter, a master's student working part-time in Istanbul. Reverse remittance:
money flows *out* of Uzbekistan.
**iPhone 14, iOS 26.0** · **Ucell** · **Русский** · **MyID: not attempted**

### Days 1–30

- **D1** Installed after a colleague recommended it. She is an accountant; a shared, dated, two-sided ledger
  is precisely her instinct.
- **D1** Got through the phone step easily. Reached step 3/6, saw that it needed her passport series, number
  and a face scan, and pressed **"Skip for now"** — the full-width outlined button the screen itself offers
  (**ONB-4**: the Welcome copy told her MyID was optional).
- **D2** Landed on Home: a 0 balance hero, an inert receive/pay bento, a shield glyph and a Verify card where
  Direct chats belong, "Nothing outstanding", and a "Record a debt" button that does not open a form — it
  opens the MyID sheet (**ONB-7**, **FIT-GATE-1**). Chats is one full-screen Verify card. Activity is empty.
- **D3** Before doing the face scan she checked whether her daughter could even join. Her daughter gave up
  her Uzbek number two years ago and has a Turkish +90. The phone field is a fixed grey "+998" with no
  chevron, no tap target and no VoiceOver presence (**ONB-10**). There is no country selector because there
  is no country concept.
- **D4** Tried "Invite a Friend" with the +90 number. It only accepts 9 digits after +998. Then she tried
  "Enter Invite Code" out of curiosity and got "Invite codes aren't available yet — ask your friend to add
  you from their contacts." (**FIT-04**, **DEBT-2**).
- **D5–D7** Considered whether the app was worth a face scan for a counterparty who cannot exist. Concluded
  no.
- **D8** **Churned.** First value: never. She never completed MyID, which means her one-star is about the
  shape of the product rather than about MyID.

### Day-7 review · 1★

> Дочь в Стамбуле, у неё турецкий номер. Приложение принимает только +998, поменять страну нельзя вообще.
> На этом всё закончилось.

_"My daughter is in Istanbul with a Turkish number. The app only accepts +998 and there's no way to change
the country at all. That's where it ended."_

### Day-30 review · 1★

> Пропустила проверку MyID — само приложение предлагает «пропустить» — и попала в приложение, где вообще
> ничего нельзя нажать: баланс ноль, чаты закрыты, кнопка «записать долг» открывает ту же проверку. То есть
> «пропустить» ведёт в никуда. А главное — второй стороны у меня всё равно быть не может, номер не +998.
> Удалила.

_"I skipped the MyID check — the app itself offers 'skip' — and landed in an app where nothing at all can be
tapped: zero balance, chats locked, and the 'record a debt' button opens the same check. So 'skip' leads
nowhere. And the main thing is that I can't have a second party anyway, her number isn't +998. I deleted it."_

### What she did instead

A Google Sheet with a USD column and a Telegram thread with her daughter, unchanged.

**Frictions:** ONB-10, ONB-4, ONB-7, FIT-GATE-1, FIT-04, ONBOARD-6

---

# Cross-cohort analysis

## The three configurations

**Configuration A — works (3/19: Jasurbek, Dilshod, Ozoda).**
Both parties verified · debt denominated in UZS or USD · payer disciplined · one relationship, not many.
These three account for the cohort's only 4s and 5. Their satisfaction is real and it survived 30 days. Note
what they have in common: they abandoned the foreign currency and did the FX by hand *before* touching the
app. The app was never the multi-currency tool; it was a two-person running total, and at that it is good.

**Configuration B — works partially (6/19).**
One counterparty out of two, three or nine. Sardorbek's brother but not his mother. Rustam's nephew but not
his 34 shop debtors. Muhammadali's cousin but not his uncle or neighbour. Every one of these personas said a
version of the same sentence: *half a notebook is not a notebook.* Partial coverage is not partial value in a
ledger — an incomplete ledger you consult is more dangerous than no ledger, because it displays a confident
wrong total.

**Configuration C — never starts (10/19).**
Counterparty on a +7/+90/+82 number (ONB-10) · counterparty on Android or a button phone · counterparty on a
foreign App Store · MyID failed, refused or skipped. Five personas never recorded a single line.

## The four cohort-defining defects, ranked by damage done here

**1. ONB-10 — +998-only, with no country control.** Hit 6 of 19 directly and killed 3 of them outright
(Bekzod, Larisa, Feruza's second son). This is the *defining* migrant defect: the population is defined by
holding a foreign SIM, and the field that accepts a phone number is `"998\(phone)"` with a label that has no
tap target. The three personas who did get in from abroad all did so on a dormant Uzbek SIM kept alive for
banking, over roaming SMS, and two of them lost a day to ONB-11 while doing it.

**2. PAY-9 + PAY-8 + PAY-3 — the currency layer.** Hit 10 of 19. RUB, KRW, KZT, AED and TRY — that is, every
currency this cohort actually earns in — fail with "Ayirboshlash kursi hozir mavjud emas" whenever the CBU
fetch is cold. USD is the only currency with a fallback, and that fallback is a static 12 700 displayed with
no timestamp. The net effect is that a "multi-currency" app taught ten people to do the conversion themselves
and type a som number, which is exactly what they were doing in Telegram. Sherzod's summary is the accurate
one: *for a remittance ledger the currency layer is the product.*

**3. FLOW-01 — only the payer can settle.** Hit 5 of 19 and was the single cause of one churn (Feruza).
In a remittance the **receiver** is the informed party: she sees the Uzcard SMS, she counts the notes at the
Korona window. The app puts the entire settlement initiative on the person 3 000 km away who has already
finished the transaction and moved on. Aziza — a bank operations specialist — described herself as a
passenger in her own family's ledger, which is the correct description of the code.

**4. PAY-20 — cash is the only payment method.** Structural, hit all 14 who got past onboarding. Not one
transaction in this entire cohort was a physical cash handover; every single one was Korona, Sadopay,
Uzcard, Kaspi or Western Union. The 11 personas who made the app work did so by **recording a fiction** —
a "cash payment" between two people on different continents — and then confirming it. It works, but it means
the product's core object misdescribes every transaction in it, and the confirm dialog's own wording
("Only confirm after receiving 500 000 soʻm in cash") is false on every single one.

## What the cohort did instead, counted

| Fallback | Personas |
|---|---:|
| Telegram (receipt photos, Saved Messages, pinned message) | 11 |
| Phone call / voice message | 8 |
| Paper notebook or exercise book | 4 |
| Google Sheet / Excel | 3 |
| Uzcard/Kaspi SMS as the record of truth | 2 |
| Nothing changed at all | 6 |

Telegram is not a competitor the app is losing to on features. It is winning on one thing: **it accepts
anybody**. No registration in a second app, no MyID, no +998 requirement, no verified counterparty, no
currency enum. Eleven of nineteen personas ended the month with their real ledger in Telegram.

## Cohort-specific recommendations

1. **A country code selector on step 1/6, and a phone-number identity that is not the login.** Until a
   migrant can sign in on the SIM they actually carry, this cohort cannot be served. (ONB-10)
2. **A receiver-initiated "I received this" action.** One route, one button on a receive row. It closes
   FLOW-01, it removes the highest-frequency complaint in the cohort, and the confirm/dispute machinery to
   back it already exists — it just points the wrong way.
3. **Ship a rate with a timestamp and a source, or ship no rate at all.** A static 12 700 rendered
   identically to a live CBU rate is worse than an honest "we don't convert — enter the som amount
   yourself". (PAY-9, PAY-8)
4. **A non-cash payment method, even a purely descriptive one** ("Bank/remittance transfer"), so the
   confirm dialog stops asserting that cash was handed over when it was not. (PAY-20, PAY-3)
5. **A local-only counterparty.** A name typed by the user, no account, no MyID, no acceptance — a private
   IOU that becomes a real two-sided obligation if and when the other person ever joins. This single change
   moves nine of this cohort's ten Configuration-C personas into Configuration B. (DEBT-1, FIT-01)
6. **Recurring / repeat-last on the debt form.** This cohort's defining behaviour is *the same amount to the
   same person on the same day every month.* (EFF-01)

## Ledger findings this cohort did NOT exercise

For the record, so the parent report does not over-read the absence: ONB-1, ONB-2, ONB-3 (bypassed by the
harness assumption); every group-expense and bundle finding except the two Nodira and Otabek touched
(SPLIT-*, BUNDLE-*, ACCEPT-*, PAY-B1, PAY-G1) — this cohort is overwhelmingly 1:1, not group; iPad findings
(moot, device family 1); realtime findings beyond REALTIME-OFF; and all A11Y-N* findings, as no persona in
this cohort uses VoiceOver.
