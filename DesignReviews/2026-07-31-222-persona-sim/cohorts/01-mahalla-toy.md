# Cohort 01 — Mahalla, toʻy and community collections

**19 synthetic personas · 30-day longitudinal simulation · build 45 @ b3f9bfc**
Date: 2026-07-31. Every person below is a fictional composite. Nothing here is real user research.

---

## Simulation premise (read this before any number)

The verified ledger records three pure-transport blockers that, taken literally, mean **no human being can
reach the second screen of this app**:

* **ONB-1** — `POST /auth/verify-otp` returns `{phone, phone_confirmed, phone_confirmation_token, expires_at}`
  while `OTPVerificationPayload` expects `{token, user}`. The decode fails, the six boxes blank, and the user
  can retype a correct code forever.
* **ONB-3** — `POST /auth/myid/session` requires `phone_number` and `phone_confirmation_token`, neither of
  which the client has any code to send, so MyID 422s on Continue.
* **ONB-4** — the only `createToken` in wepay is behind a SUCCEEDED MyID completion, so "Skip for now" leads
  to a session the server cannot issue.

A cohort simulated against that literally produces nineteen identical one-star reviews reading "kirolmadim"
and answers no product question. So this study makes **exactly one premise, stated here and nowhere hidden**:

> The TestFlight build handed to this cohort has the two contract defects (ONB-1, ONB-3) patched, and points
> at `dev.qarz-qurs.uz`. Everything else in the ledger is live and is simulated as written.

Two consequences of that premise are themselves simulated as friction, because they are what actually happens
in an Uzbek beta:

1. **ONB-2 is NOT waived.** No SMS integration exists anywhere in wepay. On dev the code is the constant
   `111111` for every number in the country and is never transmitted. So the beta coordinator posted
   `kod: 111111` into the Telegram group. Personas who were recruited by a relative, or who do not read the
   Telegram group, sit watching "Kod 9:58 dan keyin eskiradi" on a phone that never buzzes. Two personas in
   this cohort churn on that alone, and several more lost a day to it.
2. **ONB-4 / FIT-GATE-1 are NOT waived.** MyID is still mandatory in practice, "Skip for now" still leads to a
   walled shell, and refusing or failing the face scan still ends the run. Four of nineteen personas never got
   past it, for four different and entirely realistic reasons.

---

## What this cohort is, and why it is the hardest one

Mahalla committees, toʻy organisers, hashar and janoza collections, and gap/gashtak circles all share one
shape: **one person holds a notebook and N other people hand that person cash.** N is 8 for a gap, 22 for a
workplace kassa, 60 for a hashar, 240 for a mahalla, 300 for a toʻy.

The ledger says the app cannot express that shape at all:

* **FIT-02** — there is no fund, pool, target amount or contribution model. `DebtFundingMode.totalTarget`
  exists in the binary, is translated into all three languages ("Umumiy maqsad"), and is referenced by
  nothing. `funding_mode` does not exist in the backend.
* **FIT-03** — a group debt's creditor is hardcoded to whoever opened the form. In a gap the pot goes to a
  *different member every month*; the treasurer physically cannot record that month.
* **FLOW-01** — the collector, who is by definition the receiver, cannot record that cash arrived. Only the
  payer can start a settlement. A collector with forty envelopes in a plastic bag has no action available.
* **FIT-01 / DEBT-1** — every counterparty must already be a registered, MyID-verified user who then accepts.
* **CAP-200** — the ledger stops at 200 rows per direction with no pagination. A 300-guest toʻy is over the
  ceiling before it starts.
* **NO-PHOTO** — the one artefact that exists in every one of these scenarios, a photographed notebook page or
  a photographed envelope, cannot enter the app in any form.
* **EFF-01 / EFF-03 / DUE-1** — a gap is monthly and a collection has a deadline. There is no recurring entry,
  no template, no duplicate, no reminder, no nudge, and no scheduler on the backend at all.

**Counterparty coverage across the whole cohort: 68 of 1005 needed people were reachable in-app — 6.8%.**
That single number is the cohort's result.

---

## Cohort roll-up

| # | Persona | Region | Scenario | MyID | 1st value | wk | mo | Churn |
|---|---------|--------|----------|------|-----------|----|----|-------|
| 01 | Sarvarbek Toshmatov, 38 | Toshkent sh. | Gap treasurer, 14 men | verified | d9 | 3 | 2 | — |
| 02 | Rustam Qodirov, 47 | Samarqand | Toʻy organiser, 300 guests | verified | never | 1 | 1 | d4 |
| 03 | Ulugʻbek Ergashev, 52 | Namangan | Mahalla kotib, 240 households | failed | never | 1 | 1 | d6 |
| 04 | Dilnoza Raximova, 34 | Toshkent sh. | Teachers' gap, 8 women | verified | d5 | 4 | 3 | — |
| 05 | Jasurbek Abdullayev, 29 | Toshkent sh. | IT friends' gap, 6 men | verified | d2 | 5 | 4 | — |
| 06 | Gulnora Yoʻldosheva, 45 | Fargʻona | Doʻkon owner, women's gap of 12 | verified | d11 | 2 | 2 | d24 |
| 07 | Oybek Nurmatov, 41 | Andijon | Plant kassa, 20 men | verified | d8 | 3 | 2 | — |
| 08 | Nodira Sultonova, 31 | Buxoro | Toʻyona door table, 180 guests | verified | never | 1 | 1 | d3 |
| 09 | Shuhrat Xolmatov, 58 | Qashqadaryo | Hashar for a mosque roof, 60 houses | refused | never | 1 | 1 | d2 |
| 10 | Zulfiya Karimova, 39 | Xorazm | Kindergarten staff gap, 15 women | verified | d12 | 2 | 3 | — |
| 11 | Islom Yusupov, 26 | Surxondaryo | Gashtak member, 8 men | verified | d6 | 3 | 2 | — |
| 12 | Aziza Mirzayeva, 36 | Jizzax | Janoza/ehson collections, 40 houses | verified | never | 1 | 1 | d5 |
| 13 | Bekzod Rahimov, 33 | Toshkent vil. | Officers' gap, 10 men | verified | d7 | 4 | 3 | — |
| 14 | Anvar Sobirov, 49 | Samarqand | Four brothers splitting a 180 mln toʻy | verified | d3 | 5 | 5 | — |
| 15 | Malika Ergasheva, 28 | Toshkent sh. | Own toʻy + friends' gap | verified | d4 | 4 | 3 | — |
| 16 | Farrux Toʻrayev, 55 | Navoiy | Mine kassa, 22 men | refused | never | 1 | 1 | d3 |
| 17 | Aygul Qalbaeva, 43 | Qoraqalpogʻiston | Daughter's toʻy + women's collection | verified (d9) | d14 | 1 | 2 | — |
| 18 | Timur Kim, 37 | Toshkent sh. | Friends' gap, 9 people | verified | d3 | 4 | 4 | — |
| 19 | Hikmatilla Yoʻldoshev, 61 | Fargʻona | Masjid hayʼati, janoza collections | not attempted | never | 1 | 1 | d2 |

Week mean **2.47** · month mean **2.21** · 8 of 19 churned · 12 of 19 ever reached first value · 2 recommend.

---
---

# 01 — Sarvarbek Toshmatov

**38, male · Toshkent shahri, Yunusobod 19-kvartal · bank operations specialist, ~9 500 000 soʻm/oy**
iPhone 13 (bought refurbished at Malika, 128 GB, 41 GB free) · iOS 26.5 · Ucell, 4G · app in Oʻzbekcha
MyID: **verified** — he processes MyID at work, trusts it, done in four minutes
Scenario: treasurer of a men's **gap** running since 2018. 14 men, 500 000 soʻm each on the first Sunday of
the month, a 7 000 000 soʻm pot handed to one man in rotation. Fourteen months = one full cycle. His record is
a squared A5 daftar with fourteen name columns and rows of ticks.

### How he heard about it
His cousin sent the TestFlight link into the gap's Telegram group with "sinab koʻramizmi?". Sarvarbek was the
obvious person to try it because he already keeps the book.

### Days 1–30

**d1** Installs, gets to the OTP screen, waits for the SMS. Nothing. Scrolls the Telegram group, finds
`kod: 111111`, in. MyID clean. Notification alert fires the instant the sixth digit lands, before step 3 has
finished sliding in (**ONB-8**) — he allows it. Lands on an empty Home.
**d2** Taps "Qarz yozib qoʻyish". Sheet says "No direct chats yet / A debt has two sides." (**ONB-16**). He
posts the link into the group again with "hammang oʻrnat".
**d3–d6** Six of thirteen install over four days. Three cannot find the SMS code either and he has to repost
`111111` twice. Two say they will do it later and never do. One, Ravshan, 51, refuses the face scan outright.
Two more have iPhone 8s and complain the app "boshqacha koʻrinadi" — they are on iOS 16 and never see the
glass UI anyone else is describing.
**d7** He creates the group "Gap 2018". Add members is a directory search with a 3-character floor
(**GRP-2**) — no contacts, no suggestions. He finds four by phone number, two by name.
**d9 — first value.** August is *his* month: the pot comes to him. He records a group debt "Avgust gap",
7 000 000, "Kim qarzdor boʻladi" = the six installed men. It works. Each share is 500 000, divides exactly, no
remainder. Four of six accept the same evening. He is genuinely pleased and says so in the group.
**d10** He tries to record September, where the pot goes to Ulugʻbek. There is no creditor field. The form
says, in Uzbek, "Guruhda yozilgan qarzlar doim sizga qarzdor boʻladi. Oʻzingiz qarzdor boʻlgan pulni yozish
uchun u bilan shaxsiy suhbat oching." (**FIT-03**, **DEBT-5**). He cannot record the month the pot is not his.
He opens a 1:1 chat with Ulugʻbek and records "Men qaytaraman 500 000" — but that is only *his own* leg. The
other twelve legs belong to twelve other people's phones.
**d11** He asks Ulugʻbek to create the September entry himself. Ulugʻbek does not have the six others as
partners and does not want to learn the app. Sarvarbek keeps the daftar open beside the phone.
**d13** Two men hand him cash at the mosque. He is the receiver. There is no action anywhere that lets him say
"I received 500 000 from Doniyor" — the Pay affordance only exists on rows where he is the debtor
(**FLOW-01**). He has to text both of them "ilovada toʻlov qiling" and wait. Doniyor does it that night;
Sanjar never does. Sanjar's 500 000 is in Sarvarbek's pocket and open in the app.
**d16** Opens Faoliyat. Every row sits under one heading, "Nomaʼlum sana" (**ACT-1**). For a fourteen-month
rotating fund, a ledger with no dates is not a ledger. He screenshots it and sends it to his cousin with a
single question mark.
**d21** September collection. He has to type the whole thing again from an empty form — no recurring, no
template, no duplicate, no "repeat last month" (**EFF-01**). The "Davr" field looks like it might help; it is
free text that nothing reads (**EXP-3**, **EFF-01**).
**d24** Doniyor's August payment settled. The row disappears from Home, from both balance lists and from
Faoliyat (**ACT-2**). Sarvarbek's entire reason for keeping a fourteen-column book is the *history* — who has
already taken the pot, who paid late in March, who is due next. The app deletes exactly that.
**d28** He does the honest arithmetic in the group: six of fourteen men, one of two months recordable, no
dates, no history, nothing he can do as the collector. He keeps the app installed but has stopped opening it
between the Sunday collections.
**d30** Still installed. Still not the book.

### Ledger frictions hit
`FIT-03` `FIT-02` `EFF-01` `FLOW-01` `ACT-2` · also `ONB-8` `ONB-16` `GRP-2` `ACT-1` `EXP-3`

### Day-7 review — 3★ (uz)
> Gapga qoʻshdim, 6 tasi oʻrnatdi, qolgani unamadi. Yozish mumkin ekan, normalniy. Lekin daftar hali ham
> stolda turibdi.

> *Added it to the gap, six installed, the rest wouldn't. You can record things, it's normal. But the notebook
> is still sitting on my desk.*

### Day-30 review — 2★ (uz)
> Muammo shunda: gap puli har oy boshqa odamga tushadi, ilova esa faqat meni kreditor qilib yozadi. Yaʼni
> gapning oʻzini yozib boʻlmaydi, faqat men olgan oyni. Pulni qoʻlimga olganimda ham men yozolmayman — ular
> yozishi kerak. Faoliyatda hamma narsa "Nomaʼlum sana" ostida. Excelga qaytdim.

> *The problem is this: the gap money goes to a different person every month, and the app can only ever record
> me as the creditor. So you can't actually record a gap, only the month I collect. And when the cash is in my
> hand I can't record it either — they have to. In Activity everything sits under "Unknown date". I went back
> to Excel.*

### What he did instead
A shared Google Sheet, fourteen columns, linked in the Telegram group pin. Ticks by hand on collection Sunday.
The paper daftar stayed as the authoritative copy because the men trust ink.

---

# 02 — Rustam Qodirov

**47, male · Samarqand shahri, Registon dahasi · marosim tashkilotchisi (event/toʻy organiser), ~12 000 000 soʻm/oy, seasonal**
iPhone 12 (128 GB, 3 GB free) · iOS 18.7.2 — never updates, "joy yoʻq" · Beeline, 4G in the city, nothing in the hall basement
App in Oʻzbekcha · MyID: **verified** on the second try
Scenario: runs the money table at family and semi-professional toʻys. A 300-guest wedding in Samarqand:
each guest hands an envelope at the door, 200 000 – 1 000 000 soʻm, total ~90 000 000. Two men sit at a table
with a notebook and a metal box; every name and figure is written in front of the guest, because being seen to
write it is half the point.

### How he heard about it
A younger cousin who works in IT in Tashkent installed it for him and said it would replace the notebook.

### Days 1–30

**d1** Signs up. The face scan fails twice in the hall's yellow light, succeeds outside. Notification prompt
fires mid-flow (**ONB-8**), he declines it reflexively; that is unrecoverable from inside the app.
**d2** He rehearses. Opens "+" on Home → "Pick a person" → empty. Taps "Someone else" → Contacts → syncs the
phonebook. He has 1 140 numbers. The server returns **four** matches (**FIT-01**, **DEBT-1**): his cousin,
two colleagues and a caterer. Four people out of a 1 140-entry phonebook that includes essentially every guest
at the wedding.
**d3** He tries the invite path. Contacts → "Doʻstni taklif qilish" → types a guest's number → "Taklifnoma
tayyorlash" → a share sheet with an install message, not a link, under a footer admitting invite codes cannot
be redeemed (**FIT-04**, **DEBT-20**). He is being asked to persuade 296 people, most of them over fifty, to
install an app and complete a government face scan, before a wedding on Saturday.
**d4 — the toʻy.** The money table is in the banquet hall's lower level. No signal. The app shows redacted
grey placeholder blocks and then "Internet aloqasi yoʻq" (**NET-01**, **NET-N2**). Nothing is cached, nothing
can be drafted offline. There is no way to photograph an envelope or a notebook page either (**NO-PHOTO**).
He and his assistant write 300 lines in the daftar in three hours, as always. At 23:40 he deletes the app in
the car park.
**d5–d30** Uninstalled. Answers "yoʻq" when the cousin asks.

Two further things he would have hit had he got that far and are worth recording: a 300-name ledger is above
the hard 200-row-per-direction ceiling with no pagination (**CAP-200**), and there is no pooled-collection
object at all — toʻyona would have had to be 300 individual one-directional debts owed personally to Rustam
rather than to the couple (**FIT-02**).

### Ledger frictions hit
`FIT-02` `FIT-01` `NET-01` `NO-PHOTO` `CAP-200` · also `ONB-8` `FIT-04` `DEBT-20` `NET-N2`

### Day-7 review — 1★ (uz, written the night he deleted it)
> toy eshigida 300 mehmon. bitta konvertni ham yozolmadim. zalda internet yoʻq, ilova umuman ochilmadi. daftar
> tez.

> *300 guests at the wedding door. I couldn't record a single envelope. No internet in the hall, the app
> wouldn't even open. The notebook is faster.*

### Day-30 review — 1★ (uz)
> Toʻyona uchun bu ilovada hech nima yoʻq. Har bir mehmon ilova oʻrnatib, MyID dan oʻtib, keyin tasdiqlashi
> kerak ekan. 70 yoshli xolam buni qiladimi? Telefon kitobimda 1140 raqam bor, ilova toʻrttasini topdi.

> *There is nothing in this app for toʻyona. Every single guest has to install the app, pass MyID, and then
> accept. Is my 70-year-old aunt going to do that? I have 1 140 numbers in my phonebook and the app found four.*

### What he did instead
The A4 hard-backed daftar, two pens, and a second man reading figures aloud. Totals typed into the phone's
Calculator and photographed. Family accounting afterwards in a Telegram group with photos of the pages —
which is exactly what the app forbids.

---

# 03 — Ulugʻbek Ergashev

**52, male · Namangan viloyati, Chust tumani · mahalla kotibi (secretary to the oqsoqol), 3 200 000 soʻm/oy**
iPhone XR (hand-me-down from his daughter, 64 GB, 2 GB free) · iOS 18.7.3 — cannot go to iOS 26, never sees the glass UI
Uzmobile, 4G in the tuman centre, 3G at the guzar · app switched to **Русский** on day 1
MyID: **failed**
Scenario: 240 households. He collects for hashar (street repairs, canal cleaning), janoza (funeral costs,
where money must be collected within hours), and the annual mosque contribution. Everything is in a
hard-cover ledger in the mahalla office with the oqsoqol's stamp on the last page.

### How he heard about it
The tuman hokimiyat's "raqamlashtirish" push. Somebody in a WhatsApp group of mahalla secretaries forwarded it.

### Days 1–30

**d1** First launch is in **Russian** — his iPhone reports `ru-UZ` because iOS offers no Uzbek display
language (**LOC-N16**). He does not fight it; he was Soviet-schooled and reads Cyrillic far more comfortably
than Latin Uzbek anyway. (Had he wanted Uzbek, the switcher is a footnote-sized glass pill in a corner —
**ONB-18** — and vanishes entirely from step 2 onward.)
**d1** OTP: no SMS. He waits eleven minutes, resends, waits again, hits the 60-second cooldown, then the
hourly cap message "Повторить через ~60 мин" (**ONB-2**, **ONB-11**). He phones the man who forwarded the
link and is told the code is 111111.
**d2** MyID. Birth date fine. Passport: two capital Latin letters and seven digits, `^[A-Z]{2}[0-9]{7}$`
(**ONB-10**) — his is fine. The consent card in the middle of an otherwise Russian screen is in **English**
(**ONB-5**): "Qarz-Qurs Public Offer and Personal Data Consent", three English bullets, and the toggle he must
switch on is an English sentence. He calls his daughter to read it to him. He ticks it.
**d2–d5** The face scan fails. Repeatedly. The mahalla office has one small north window and a ceiling tube
light; the XR's front camera is scratched. Attempt 1: too dark. Attempt 2: liveness fails. Attempts 3–7 across
four days, including once outdoors in bright sun where it over-exposes. He leaves the app to fetch his
passport from the safe and comes back to a full-screen "Приложение заблокировано" over an unfinished signup,
because app lock is on by default and the onboarding session already counts as logged in (**ONB-9**).
**d6** A terminal refusal. The card turns into "Этот аккаунт не удаётся подтвердить … Обратитесь в поддержку."
Back is disabled, the CTA becomes "Закрыть" (**ONB-15**). He looks for support. Profile has two rows, Terms and
Privacy Policy, and nothing else — no phone, no email, no Telegram, no help entry anywhere in the app
(**FIT-SUPPORT**). He deletes it that evening.
**d7–d30** Uninstalled. Two mahalla activists he had asked to install did so and then also stopped.

He never saw a single money screen. Had he, the mahalla case has no product behind it at all: no fund, no
target, no contribution progress, only N one-directional debts owed personally to the secretary (**FIT-02**).

### Ledger frictions hit
`FIT-GATE-1` `FIT-SUPPORT` `LOC-N16` `ONB-15` `FIT-02` · also `ONB-2` `ONB-5` `ONB-9` `ONB-10` `ONB-11` `ONB-18`

### Day-7 review — 1★ (ru, written on day 6)
> Шесть дней пробовал. Лицо не распознаёт, в кабинете темно. Пишет «обратитесь в поддержку», а поддержки в
> приложении нет вообще — ни телефона, ни почты. Куда обращаться?

> *Tried for six days. It doesn't recognise my face, the office is dark. It says "contact support" and there
> is no support in the app at all — no phone, no email. Contact who?*

### Day-30 review — 1★ (ru)
> Так и не вошёл. Махалля работает по тетради и будет работать по тетради. И согласие на обработку данных
> почему-то на английском, хотя всё остальное на русском.

> *Never got in. The mahalla works from a notebook and will go on working from a notebook. And the data-consent
> agreement is in English for some reason, though everything else is in Russian.*

### What he did instead
The stamped mahalla ledger, unchanged. For janoza he uses the mahalla Telegram channel: he posts the amount
needed, people reply with a screenshot of their Click transfer, and he ticks the paper.

---

# 04 — Dilnoza Raximova

**34, female · Toshkent shahri, Chilonzor 11-kvartal · maktab oʻqituvchisi (primary school teacher), 3 600 000 soʻm/oy**
iPhone 11 (bought used at Mega Planet, 64 GB) · iOS 26.4 · Ucell, 4G · app in Oʻzbekcha
MyID: **verified**
Scenario: permanent treasurer of a women's gap of 8 teachers at her school. 200 000 soʻm each on payday, a
1 600 000 soʻm pot handed to one woman in rotation. Because she is a *permanent collector* rather than a
rotating one, the money physically comes to her and then leaves — which turns out to matter enormously.

### Days 1–30

**d1** Signup fine; the Telegram code was already in the staffroom chat. Notification alert mid-flow, allowed.
**d2–d4** Five of seven colleagues install. Two do not: one has an iPhone 8 that "keeps saying storage full",
one simply does not want to.
**d5 — first value.** She creates the group "Oʻqituvchilar gapi", adds the five, and records the September
collection as a group debt: 1 000 000, "Kim qarzdor boʻladi" = five women, 200 000 each. Divides exactly.
Crucially, **she is the creditor and that is correct**, because in her gap everyone genuinely does owe the
collector. She then records a separate 1:1 debt for the pot going out to that month's recipient. It models her
reality. She is delighted and shows it at lunch.
**d6** Three accept within the day. Two do not. There is no in-app tap route to the Accept card for a
standalone group expense or debt — tapping the bubble opens a summary sheet with a single "Done" button
(**ACCEPT-1**); the only route is the push notification. One colleague had declined notifications during
signup and is now stranded. Dilnoza has to sit with her at break and walk her through Profile → notifications
→ iOS Settings → back.
**d8** The pushes that do arrive are in English on Uzbek phones: "Dilnoza Raximova created a debt."
(**ACCEPT-2**, **PUSH-LANG**, **PUSH-N1**). Two women ask her what it means.
**d11** Payday plus one. Three women hand her cash in the staffroom. She is the receiver; there is nothing she
can press (**FLOW-01**). She stands there with 600 000 soʻm and an app that requires the three of them to each
open it and record a payment she then confirms. Two do. One forgets for nine days.
**d14** She wants a deadline. She sets a due date on the October entry. Nothing happens on the day: no push,
no badge, no SMS, no in-app nudge, no "remind them" button anywhere (**EFF-03**, **DUE-1**). The only effect
is a passive overdue pill on her own screen. She chases in Telegram, as always.
**d18** She opens Faoliyat looking for September. Everything is under "Nomaʼlum sana" (**ACT-1**). The
Receive list calls each entry an "element" — "Toʻlov uchun elementlar yoʻq", "Nomsiz element" (**LOC-N4**);
she reads *element* as a chemical element and finds it faintly absurd.
**d21** October collection: she retypes the whole thing from an empty form (**EFF-01**). Twelve fields for a
transaction that is identical every single month.
**d26** Two of the five have drifted; they pay her in cash and never touch the app. She is now maintaining two
records again.
**d30** Still using it, for the three women who are reliable. Honest about the ceiling.

### Ledger frictions hit
`EFF-01` `EFF-03` `ACT-1` `PUSH-LANG` `FLOW-01` · also `ACCEPT-1` `ACCEPT-2` `DUE-1` `LOC-N4`

### Day-7 review — 4★ (uz)
> Oʻqituvchilar gapi uchun ishladi, 5 kishi oʻrnatdi. Udobno. Faqat kim toʻlaganini men yozolmayman, ular
> oʻzi yozishi kerak ekan, bu biroz noqulay.

> *It worked for the teachers' gap, five people installed. Convenient. Only I can't record who paid — they have
> to do it themselves, which is a bit awkward.*

### Day-30 review — 3★ (uz)
> Har oy hammasini boshidan qaytadan kiritaman, shablon yoʻq. Muddat qoʻysam ham hech kimga eslatma bormaydi,
> baribir Telegramda yozaman. Faoliyatda hamma yozuv "Nomaʼlum sana" ostida turadi — sana qani? 3 ta ishonchli
> odam uchun ishlatyapman, qolganlari daftarda.

> *Every month I re-enter everything from scratch, there's no template. Even if I set a due date nobody gets a
> reminder, so I still write in Telegram anyway. In Activity every entry sits under "Unknown date" — where is
> the date? I use it for the three reliable people, the rest are in the notebook.*

### What she did instead
Kept the app for three colleagues. For the other four: the staffroom Telegram group and a note in her phone.
Reminders are voice messages.

---

# 05 — Jasurbek Abdullayev

**29, male · Toshkent shahri, Mirzo Ulugʻbek tumani · frontend developer at an outsourcing firm, ~28 000 000 soʻm/oy**
iPhone 15 Pro · iOS 26.5 · Beeline, 4G/5G · app in **English**
MyID: **verified**, thirty seconds, "it's the same flow as the bank"
Scenario: a gap of six IT friends — 500 000 soʻm each on the last Friday, 3 000 000 pot, plus they eat out
together twice a month and split it. All six are 26–33, all on modern iPhones, all technically literate.
**This is the single most favourable social graph the app can possibly get in Uzbekistan.**

### Days 1–30

**d1** All six install the same evening off one TestFlight link, in a Telegram thread that takes ten minutes.
Everyone finds the 111111 code instantly because they read the thread. All six MyID-verified within an hour.
**d2 — first value.** They create a group, record the restaurant bill from that night as a group expense,
equal split five ways (one of them paid). It works cleanly, the payer picker works, the per-head preview is
right, everyone accepts off the push. Jasurbek posts "finally not a Telegram thread" in the group.
**d4** Second bill: 250 000 soʻm across three people. The per-head preview says "≈ 83 333 soʻm" with no
warning, the Create button is fully enabled, he taps it, gets an error buzz and a red banner: an equal split is
refused unless the total divides exactly by the head count in whole soʻm (**SPLIT-1**, **SPLIT-2**). He
switches to Custom and does the long division himself: 83 334 + 83 333 + 83 333 (**SPLIT-3**). Mildly annoyed,
finds it a funny bug, writes it in his notes.
**d6** He discovers bundles and is genuinely impressed. It is the only multilateral netting in the product and
it does what it says.
**d9** Notices that inside a plain group, reciprocal debts never cancel — he owes Doniyor 180 000 from Monday,
Doniyor owes him 120 000 from Wednesday, and the app carries both forever, while the identical pair of amounts
in a 1:1 chat nets automatically (**NET-1**). He reads it as a bug, correctly.
**d13** The gap month. Same FIT-03 problem as every other treasurer in this cohort — but their gap is small
enough that whoever collects just creates it on their own phone that month. Six people who all use the app can
route around the missing creditor field by hand. Nobody with 14 or 22 members can.
**d17 — the burn.** He bundles four outstanding restaurant expenses to net everyone off before a trip. The
confirm dialog says "All accepted items become final obligations for every participant. This can't be undone."
He taps Finalize. Sanjar had not yet accepted his share of one of the four — he was on holiday with
notifications off, and per ACCEPT-1 there was no in-app route for him to accept anyway. Finalization silently
skipped Sanjar's leg, credited Jasurbek (who had fronted that bill) only the accepted total, and Jasurbek is
**375 000 soʻm short with no row naming it and no way to undo it** (**BUNDLE-1**). Re-finalizing does nothing.
When Sanjar accepts four days later, no obligation is ever created, because the expense carries a bundle id.
The dialog never said how many people were still pending, although the client holds every participant status
it would need to say so (**BUNDLE-2**).
**d18** He works it out from screenshots and Sanjar sends him the money via Click. He files it, mentally, as a
data-loss bug in a money app.
**d22** Notes that the "chat" cannot carry a message — no text field, no photo, no receipt, no reaction
(**CHAT-1**). Every actual conversation about the money still happens in Telegram, with the app open beside it.
**d25** Faoliyat is undated (**ACT-1**). He reads the header "Unknown date" in English and assumes it is a
placeholder someone forgot.
**d30** Still using it. The most valuable user in the cohort and still deducting a star for a bug that took
375 000 soʻm out of his pocket.

### Ledger frictions hit
`BUNDLE-1` `SPLIT-1` `NET-1` `CHAT-1` `ACT-1` · also `SPLIT-2` `SPLIT-3` `BUNDLE-2` `ACCEPT-1` `FIT-03`

### Day-7 review — 5★ (en)
> Finally something that isn't a 400-message Telegram thread with photos of receipts. Six of us are on it, the
> bundle netting is genuinely good. Equal split refuses amounts that don't divide by the number of people,
> which is silly, but you can work around it.

### Day-30 review — 4★ (en)
> Still the best thing we've tried for splitting. One serious bug: finalizing a bundle silently dropped a
> friend who hadn't accepted yet, and I ate 375 000 soʻm with no row anywhere naming him and no way to undo it.
> The dialog knows who hasn't accepted and doesn't tell you. Also reciprocal debts inside a group never cancel
> out even though they do in a 1-to-1 chat, and there is no way to type a message in a screen that looks
> exactly like a messenger. Fix the bundle thing and it's five stars.

### What he did instead
Nothing — he stayed. Telegram remains the conversation layer; the app is the ledger. He keeps a note of the
375 000 discrepancy in Apple Notes because the app cannot hold it.

---

# 06 — Gulnora Yoʻldosheva

**45, female · Fargʻona viloyati, Qoʻqon · doʻkon egasi (small neighbourhood grocery), ~8 000 000 soʻm/oy**
iPhone 13 mini (bought new-ish, 128 GB) · iOS 26.5 · Mobiuz, 4G · app in Oʻzbekcha
MyID: **verified**
Scenario: runs a women's gap of 12 in her street (150 000 soʻm each) and is the person the street brings
janoza money to, because she has the shop and a safe. She also gives shop credit, but that is a different
problem and she quickly learned the app has no answer for it either.

### Days 1–30

**d1** Signs up off a neighbour's recommendation. MyID clean.
**d2** Her first instinct is the shop book: 63 named debtors, mostly written as "Zebo opa", "Karim taksist",
"maktab qorovuli". There is no free-text name, no placeholder person, no unsent IOU anywhere in the app — every
path to recording a debt terminates in a list of already-registered users (**DEBT-1**, **FIT-01**). She cannot
enter one line of the shop book. This is discovered in under four minutes and colours everything after.
**d5** Turns to the gap instead. Syncs contacts: of 380 numbers, six match. Two of those are her own children.
**d7–d10** She persuades four gap women to install. Two are over fifty and give up at the face scan; one has a
Samsung and cannot participate at all.
**d11 — first value.** She records the month's gap for the four, as creditor, correctly. It works. She takes a
screenshot and sends it to the street group with pride.
**d13** Three of the four hand her cash in the shop. Again: the collector cannot record receipt (**FLOW-01**).
She stands behind the till with the money in her hand and an app that needs them to act.
**d15** A janoza. 900 000 soʻm needed in four hours, collected from eleven households in cash, in person,
at the gate. One of the eleven is on the app. She uses the paper.
**d17** She wants to attach a photo of the shop book page to at least keep a copy in the app. There is no
camera button, no attach button, no gallery picker anywhere in the product (**NO-PHOTO**).
**d19** She sets a due date on a gap entry. Nothing reminds anyone (**EFF-03**).
**d24 — churn.** She stops opening it. Her judgement, said out loud in the shop, is that the app works only
for people who are already on the app, and everybody who is already on the app is somebody she could have
called anyway.
**d25–d30** Not opened. Not deleted — it sits on the third home screen.

### Ledger frictions hit
`FIT-01` `DEBT-1` `FLOW-01` `EFF-03` `NO-PHOTO` · also `FIT-02`

### Day-7 review — 2★ (uz)
> Doʻkondagi qarz daftarim uchun olgandim — 63 ta odam bor, bittasini ham yozib boʻlmadi. Faqat ilovasi bor
> odamni yozar ekan.

> *I got it for my shop's debt notebook — there are 63 people in it and I couldn't enter a single one. It only
> records people who already have the app.*

### Day-30 review — 2★ (uz)
> Gapda 4 kishi ilovada, 8 tasi yoʻq. Pulni qoʻlimga olganimda men yozolmayman, ular yozishi kerak — bu
> notoʻgʻri, pulni men olaman-ku. Daftar rasmini ham qoʻyib boʻlmaydi. 20 kundan keyin ochmay qoʻydim.

> *Four of the gap are on the app, eight are not. When the money is in my hand I can't record it, they have to —
> which is wrong, I'm the one receiving it. You can't even attach a photo of the notebook. After 20 days I
> stopped opening it.*

### What she did instead
The shop book, in ink, behind the till, as before. Gap collection tracked on the last page of the same book.
Janoza collections announced in the street's Telegram group and ticked on paper.

---

# 07 — Oybek Nurmatov

**41, male · Andijon viloyati, Asaka · shift supervisor at the UzAuto plant, 6 500 000 soʻm/oy**
iPhone 12 (128 GB, refurbished) · iOS 26.4 · Ucell, 4G · app in Oʻzbekcha
MyID: **verified**
Scenario: keeps the shift's kassa — 20 men, 300 000 soʻm each per month, 6 000 000 pot, used both as a
rotating gap and as an emergency fund (a birth, a funeral, a hospital bill). He has kept it in a school
exercise book for six years and everyone trusts him with it.

### Days 1–30

**d1–d3** Signs up. MyID fine. Posts the link into the shift's Telegram group.
**d4–d8** Seven of nineteen install over five days. The plant's older men mostly do not: three have Androids,
two have iPhone 8s and can't spare the storage, four decline the face scan, three say they will and don't.
**d6 — the wrong Oybek.** Adding members is a directory search over *all active users* with a 3-character
prefix floor and no contact list (**GRP-2**). He searches "Nurmatov", gets several rows, and taps the wrong
one — a stranger in Toshkent with the same surname, who is added **immediately as an ACTIVE member with no
invitation, no acceptance and no consent step** (**DEBT-14**). Oybek then discovers there is no way to remove
anybody from a group: the member rows have no swipe, no long-press, no tap target; the toolbar menu has
exactly three items, Add Members / Archive / Leave (**GRP-1**, **GRP-REMOVE**). The stranger stays, and keeps
appearing pre-selected in the participant picker of every new entry.
**d7** He also cannot rename the group — he typed "Kassa 2 smena" and wanted "2-smena kassasi". No rename, no
edit, no group settings screen exists (**GRP-1**).
**d8 — first value.** He records the month's contribution against the seven installed men. 300 000 each,
divides fine, five accept.
**d12** The emergency case arrives: a man's wife gives birth and the shift pays out 2 000 000 from the kassa.
There is no pot to pay out of. There is no fund object at all (**FIT-02**). He can only record the recipient
owing him 2 000 000, personally — which is not what happened and which he will not do, because in the shift's
culture the money came from the kassa, not from Oybek.
**d16** Faoliyat, undated (**ACT-1**).
**d20** Second month. Retypes everything (**EFF-01**).
**d27** He does the arithmetic: seven of twenty, one stranger permanently embedded in the group, no pot, no
pay-out, no dates. He keeps the app for the seven and the exercise book for all twenty, meaning the exercise
book is still the real one.
**d30** Still installed, opened maybe twice a week.

### Ledger frictions hit
`GRP-1` `DEBT-14` `FIT-02` `ACT-1` `EFF-01` · also `GRP-2` `GRP-REMOVE`

### Day-7 review — 3★ (uz)
> Zavodda 7 kishi oʻrnatdi. Adashib boshqa shahardagi bir Oybek Nurmatovni guruhga qoʻshib yuboribman — endi
> uni chiqarib boʻlmaydi, hech qanday tugma yoʻq. Guruh nomini ham oʻzgartirib boʻlmaydi.

> *Seven at the plant installed it. By mistake I added some other Oybek Nurmatov from another city to the group —
> and now there's no way to remove him, there's no button at all. You can't rename the group either.*

### Day-30 review — 2★ (uz)
> Kassa uchun hech qanday imkoniyat yoʻq. Pul umumiy jamgʻarmada turadi, ilovada esa faqat "falonchi menga
> qarzdor" deb yoziladi — bu boshqa narsa. 20 kishidan 7 tasi ilovada. Daftar baribir asosiy qoldi.

> *There is no facility for a kassa. The money sits in a common fund, and the app only lets you write "so-and-so
> owes me" — that's a different thing. 7 of 20 are on the app. The notebook stayed the main record anyway.*

### What he did instead
The exercise book, and a pinned message in the shift's Telegram group with the running total, updated by hand.

---

# 08 — Nodira Sultonova

**31, female · Buxoro shahri · hamshira (nurse) at the viloyat hospital, 2 900 000 soʻm/oy**
iPhone XR (64 GB, 1.2 GB free, battery health 79%) · iOS 18.7.1 — never sees the glass UI
Uzmobile, 4G · app in Oʻzbekcha · MyID: **verified**
Scenario: her brother's toʻy. She was given the money table — 180 guests, envelopes at the door, roughly
40 000 000 soʻm in total, plus a running list of who gave what, which the family will consult for the next
fifteen years to know what to give back.

### Days 1–30

**d1** A cousin who works in Tashkent tells her the app will "do the toʻyona". Installs. The OTP wait is bad on
her phone — she leaves the app to check Messages and comes back to step 1/6 with an empty phone field and the
line "Xavfsizlik uchun tasdiqlash qaytadan boshlanadi" (**ONB-11**). She retypes nine digits, taps Send Code,
and gets "Kod 47 s dan keyin" (**ONB-2**, **ONB-11**). Third attempt, cousin tells her the code.
**d2** MyID takes two tries.
**d2** She looks for the toʻyona feature. There isn't one. She looks for a way to add a guest by name. There
isn't one (**DEBT-1**, **FIT-01**). Contact sync of 620 numbers returns two matches (**FIT-01**).
**d3 — the toʻy.** Restaurant hall, guests arriving in waves of thirty, envelopes handed over with both hands
and a greeting. There is no time and no mechanism. She writes 180 lines by hand. Between waves she tries once
more to find an offline draft mode and there is none — nothing is cached and nothing can be entered without a
connection (**NET-01**). She cannot photograph an envelope or the page (**NO-PHOTO**). She deletes the app at
about 01:00 while counting.
**d4–d30** Uninstalled.

Two structural notes: 180 rows would have fitted under CAP-200, but only just, and her mother's own list from
her own toʻy runs to 340 (**CAP-200**). And there is no pooled object for a toʻyona at all (**FIT-02**).

### Ledger frictions hit
`FIT-01` `FIT-02` `NET-01` `CAP-200` `NO-PHOTO` · also `ONB-2` `ONB-11` `DEBT-1`

### Day-7 review — 1★ (uz, written on day 3)
> toʻy zalida internet yoʻq edi, ilova ochilmadi ham. 180 mehmon, hech biri ilovada yoʻq. daftar bilan
> yozdim.

> *There was no internet in the wedding hall, the app didn't even open. 180 guests, not one of them is on the
> app. I wrote it in the notebook.*

### Day-30 review — 1★ (uz)
> Toʻyona roʻyxati bizda 15 yil saqlanadi — kim qancha berganini bilib turishimiz kerak, keyin qaytaramiz.
> Bu ilovada mehmon nomini yozadigan joy ham yoʻq. Nima uchun kerak ekanini tushunmadim.

> *We keep a toʻyona list for 15 years — we have to know who gave how much, so we can give it back later.
> In this app there isn't even a place to type a guest's name. I didn't understand what it's for.*

### What she did instead
A 96-page notebook, and afterwards two evenings typing the list into Excel on her brother's laptop, which is
what the family has done for every toʻy since 2009.

---

# 09 — Shuhrat Xolmatov

**58, male · Qashqadaryo viloyati, Gʻuzor tumani · fermer and mahalla faoli, ~4 000 000 soʻm/oy seasonal**
iPhone 8 (his son's old phone, 64 GB) · iOS 16.7.10 — cannot go past 16, never sees the glass UI
Uzmobile, 3G at the farm, 4G in the tuman centre · app in Oʻzbekcha (with difficulty — he reads Cyrillic)
MyID: **refused**
Scenario: organising a hashar to re-roof the mahalla mosque. 60 households, 100 000 soʻm each, 6 000 000
target, collected over three weeks at Friday prayers and at people's gates.

### Days 1–30

**d1** His nephew installs it on his phone for him and explains it in the car.
**d1** Welcome screen. He reads slowly; the Latin script is work for him and the language pill is a tiny
footnote-sized capsule in the corner that he does not notice (**ONB-18**, **LOC-N16** — his phone reported
`ru-UZ` and the nephew had already switched it to Uzbek).
**d1** Phone, code from the nephew, in.
**d2** Step 3/6 asks for his birth date, his passport series and number, and a face scan, behind an
English-language consent toggle he cannot read (**ONB-5**). He stops. His objection is not technical and not
about trust in the state — it is that a **mosque roof collection is mahalla business** and he is not putting
sixty neighbours' names, his passport number and a scan of his face into a private company's phone application
to do it. He also correctly notes that the Welcome screen told him MyID was optional and that "Skip for now"
does not actually skip anything: after skipping he lands on a Home with a zero balance, a shield glyph, and a
"Tasdiqlash" card where the direct chats should be (**ONB-4**, **ONB-7**, **FIT-GATE-1**).
**d2** Deletes it. Tells his nephew, in front of two other men, that the app wants his passport to collect
money for a roof.
**d3–d30** Uninstalled. Actively negative about it in the mahalla, which cost the app two other installs.

### Ledger frictions hit
`FIT-GATE-1` `ONB-4` `FIT-02` `NET-N2` `LOC-N16` · also `ONB-5` `ONB-7` `ONB-18`

### Day-7 review — 1★ (uz, dictated to his nephew on day 2)
> Masjid tomiga pul yigʻish uchun pasport raqami va yuzimni suratga olish nima uchun kerak? Boshida "keyin
> qilsangiz ham boʻladi" deb yozadi, keyin esa hech narsa ishlamaydi. Oʻchirdim.

> *Why do you need my passport number and a photograph of my face to collect money for a mosque roof? At the
> start it says "you can do it later" and then nothing works at all. I deleted it.*

### Day-30 review — 1★ (uz)
> Hashar puli uchun davlat tekshiruvi kerak emas. Mahalla oʻzi biladi kim qancha bergan. Daftar yetadi.

> *You don't need a government check to collect hashar money. The mahalla knows perfectly well who gave what.
> A notebook is enough.*

### What he did instead
A single sheet of paper on the mosque noticeboard with sixty household names and a tick column, plus his own
pocket notebook. Three men who work in Russia sent their share by Humo card and he ticked those too.

---

# 10 — Zulfiya Karimova

**39, female · Xorazm viloyati, Urganch · bogʻcha mudirasi (kindergarten director), 4 200 000 soʻm/oy**
iPhone 11 (128 GB) · iOS 26.4 · Beeline, 4G · app in Oʻzbekcha
MyID: **verified**
Scenario: staff gap of 15 women, 150 000 soʻm each, 2 250 000 pot. Also handles the parents' fund for
holiday presents, which she immediately concluded the app could not touch.

### Days 1–30

**d1–d4** Signs up. MyID clean on the second try. Recruits slowly — kindergarten staff are not early adopters.
**d5–d11** Six of fourteen install across a week. Four cannot get past the missing SMS on their own and she has
to tell each of them the code by hand (**ONB-2**). Two fail the face scan and give up.
**d9** She tries to record the full gap of fifteen anyway, using the six as a start. The amount is
2 250 000 across 15 — but only six are in the group. She types 2 250 000 and ticks the six. The preview reads
"Teng boʻlinadi — 6 kishidan har biri ≈ 375 000 soʻm", the Create button is enabled, she taps it and gets an
error buzz and a red banner (**SPLIT-1**, **SPLIT-2**). 2 250 000 ÷ 6 = 375 000 exactly, so this particular one
should pass — but she had actually typed the *remaining* 2 100 000 after two women pre-paid, and 2 100 000 ÷ 6
= 350 000, which also divides. The one that finally bit her was a 500 000 present fund across 7 women:
71 428.57, refused after the tap with no hint that the fix is Custom (**SPLIT-3**). She spends fifteen minutes
doing long division into a Custom split.
**d12 — first value.** The gap month records cleanly for the six. She is correctly the creditor. Three accept
the same evening.
**d15** Receive list vocabulary: "Toʻlov uchun elementlar yoʻq", "Nomsiz element" (**LOC-N4**). She reads it,
frowns, and says it sounds like a chemistry textbook.
**d18** Cash comes to her in the office. She cannot record receipt (**FLOW-01**). She learns to stand over
each woman while they record the payment on their own phone, then confirms it. It is slow but it works, and
after three rounds the six of them have a habit.
**d22** Second month: retype from scratch (**EFF-01**).
**d24** Faoliyat undated (**ACT-1**).
**d30** Her rating goes **up** between week and month, which is unusual in this cohort. The reason is
narrowing: she stopped trying to make it hold fifteen people and made it hold six, and for six it works.

### Ledger frictions hit
`SPLIT-1` `LOC-N4` `EFF-01` `FLOW-01` `ACT-1` · also `ONB-2` `SPLIT-2` `SPLIT-3`

### Day-7 review — 2★ (uz)
> "Teng boʻlinmaydi" deb yozadi va sababini aytmaydi. 500 000 ni 7 kishiga boʻlolmadim, tugma bosilyapti-yu,
> keyin qizil xato chiqadi. Oʻzim kalkulyatorda boʻlib chiqdim.

> *It says "doesn't divide equally" and doesn't tell you why. I couldn't split 500 000 between 7 people — the
> button presses and then a red error comes up. I ended up dividing it on a calculator myself.*

### Day-30 review — 3★ (uz)
> 15 kishiga emas, 6 kishiga ishlatsam boʻlar ekan. Shu 6 kishi bilan yaxshi ishlayapti, hisob toʻgʻri chiqadi.
> Faqat har oy hammasini qaytadan kiritish kerak va sanalar koʻrinmaydi. Yarmi ilovada, yarmi daftarda.

> *It turns out it works if you use it for 6 people instead of 15. With those 6 it works well, the totals come
> out right. Only you have to re-enter everything every month and there are no dates. Half in the app, half in
> the notebook.*

### What she did instead
Six women in the app; nine in the same wall-mounted staff notice sheet she has used for years. Parents' fund
entirely in Telegram.

---

# 11 — Islom Yusupov

**26, male · Surxondaryo viloyati, Termiz · taxi driver and part-time correspondence student, ~4 500 000 soʻm/oy**
iPhone XR (bought at the bozor, 64 GB, cracked back) · iOS 18.7.3 — no glass UI
Humans, 4G in Termiz, drops to 3G on the Denov road · app in Oʻzbekcha
MyID: **verified**
Scenario: a member, not the organiser, of a gashtak of 8 young men who meet monthly at each other's houses.
100 000 soʻm each toward the food, host rotates. He was volunteered to "test the app" because he is the
youngest.

### Days 1–30

**d1–d2** Installs, gets in, MyID fine.
**d3–d5** Three of seven install. The other four are unmoved: "Telegramda yozamiz-ku".
**d6 — first value, sort of.** They create a group. He records his 100 000 to that month's host and it appears.
**d8 — the cash problem.** At the gashtak he hands the host 100 000 in cash and records it in the app as a cash
payment. The receipt card says "Naqd pul tasdigʻi kutilmoqda — qabul qiluvchi tasdiqlashi kerak."
The host's phone gets a push. It reads, in English, on an Uzbek phone: **"There is a new update in your
account."** (**PUSH-GENERIC**, **PUSH-LANG**, **PAY-6**). It deep-links to the group chat, where **nothing
about the handover renders at all** — the group timeline is built only from expenses, debts and bundles, the
group's pending-cash card lists only the reader's own outgoing handovers, and there is no listing endpoint the
receiver's Activity tab could fetch from (**PAY-B1**, **CASH-INBOX**, **PAY-12**).
**d9–d14** The handover sits "Tasdiqlash kutilmoqda" forever. Islom's own reminder of it disappears from Home
after 24 hours (**PAY-1**). Meanwhile the debt is silently locked out of payment: the detail screen still shows
the full 100 000 and a live Pay button, but tapping Review Payment lands on a green "Hammasi hisoblashgan"
card (**PAY-B2**, **PAY-16**). Two screens one tap apart assert opposite facts and he shows both to the group,
which does not help the app's reputation.
**d16** He tries to just write "men berdim, guvoh Doniyor" somewhere. The thread looks exactly like a messenger
— grouped bubbles, avatars, timestamps, a floating bottom bar — and the bar holds two pills and nothing else.
No text field, no camera, no reaction (**CHAT-1**).
**d19** On the Denov road with 3G, he taps a button and it spins. There is no request timeout configured
anywhere, so the primary button is dead for the full 60-second URLSession default with no cancel
(**NET-N1**). He force-quits.
**d22** Two of the three others stop opening it.
**d30** He keeps it because he is the designated tester, not because he uses it.

### Ledger frictions hit
`PAY-B1` `PUSH-GENERIC` `CASH-INBOX` `CHAT-1` `NET-N2` · also `PAY-1` `PAY-6` `PAY-12` `PAY-B2` `PAY-16` `NET-N1`

### Day-7 review — 3★ (uz)
> gashtakda pulni berdim, ilovada "tasdiqlash kutilmoqda" deb turibdi va uy egasi tasdiqlay olmayapti. uning
> telefonida hech nima chiqmaydi.

> *I handed over the money at the gashtak, the app says "waiting for confirmation" and the host can't confirm
> it. Nothing shows up on his phone at all.*

### Day-30 review — 2★ (uz)
> Guruhda naqd pulni tasdiqlash umuman ishlamas ekan. Bildirishnoma inglizcha keladi va "hisobingizda yangilik
> bor" deydi, xolos — kim, qancha, nima uchun — hech nima yoʻq. Qarz sahifasi "toʻlanmagan" deydi, toʻlovni
> bossam "hammasi hisoblashgan" deydi. Telegram yaxshiroq.

> *Confirming cash in a group doesn't work at all. The notification arrives in English and just says "there is
> a new update in your account" — who, how much, what for, nothing. The debt page says unpaid, and when I press
> pay it says everything is settled. Telegram is better.*

### What he did instead
The gashtak's Telegram group, as before. The host posts "kim bermadi" and people reply with a thumbs-up.

---

# 12 — Aziza Mirzayeva

**36, female · Jizzax shahri · mahalla xotin-qizlar faoli (women's committee activist) and seamstress, ~3 000 000 soʻm/oy**
iPhone 11 (128 GB) · iOS 18.7.3 — did not update, no glass UI · Ucell, 4G · app in Oʻzbekcha
MyID: **verified**
Scenario: she is the woman the mahalla calls when there is a janoza, an ehson, or a school repair. Forty
households. Collections are 20 000 – 100 000 soʻm per house, in cash, at the gate, usually inside four hours.

### Days 1–30

**d1** Installs after seeing it mentioned in a viloyat Telegram channel. Signup, code from the channel, MyID
verified, all in one evening. She is capable and motivated; this is not a technical failure.
**d2** Syncs contacts: 410 numbers, **one** match — a schoolteacher's daughter (**FIT-01**, **DEBT-1**).
**d3** She tries the invite path properly, because she assumes that is what it is for. Contacts → Invites shows
two live chevroned rows: "Doʻstni taklif qilish" and "Taklif kodini kiritish / Doʻstingiz ulashgan kod bilan
qoʻshiling". She sends four invitations. Nothing is actually sent by the app — she has to pick a messenger
herself and what is shared is an install message, not a link, because the URL the server mints resolves to
nothing (**FIT-04**, **DEBT-20**). A neighbour sends her a code back; she types it into "Taklif kodini
kiritish" and gets an error haptic and "Taklif kodlari hali mavjud emas — doʻstingizdan sizni kontaktlaridan
qoʻshishni soʻrang." (**DEBT-2**). She had spent three taps reaching a row that the footer had already
disclosed was dead.
**d4** A janoza. 40 households, four hours, cash at the gate. She does not open the app once.
**d5 — churn.** She deletes it. Her stated reason, in the viloyat channel, is that it is "for people who
already have each other's apps", which is a precise description of FIT-01.
**d6–d30** Uninstalled.

Structural notes she never reached: no pool object for an ehson collection (**FIT-02**); no reminder mechanism
for the collection deadline (**EFF-03**); the collector cannot record receipt (**FLOW-01**).

### Ledger frictions hit
`FIT-01` `FIT-04` `DEBT-1` `FIT-02` `EFF-03` · also `DEBT-2` `DEBT-20`

### Day-7 review — 1★ (uz, written on day 5)
> Janoza uchun 40 xonadondan pul yigʻaman. Telefonimda 410 raqam bor — ilova bittasini topdi. Bitta.

> *I collect money from 40 households for funerals. I have 410 numbers in my phone — the app found one of them.
> One.*

### Day-30 review — 1★ (uz)
> Taklif havolasi ham ishlamaydi. Kod yubordim, kod kiritdim — "taklif kodlari hali mavjud emas" deb yozadi.
> Ishlamaydigan tugmani nega qoʻyasizlar? 5-kuni oʻchirdim.

> *The invite link doesn't work either. I sent a code, I entered a code — it says "invite codes aren't available
> yet". Why put a button there that doesn't work? I deleted it on day five.*

### What she did instead
A mahalla women's Telegram group of 63 people, a voice message announcing the amount, and a notebook. Payme
transfers from the four families who are abroad.

---

# 13 — Bekzod Rahimov

**33, male · Toshkent viloyati, Chirchiq · contract officer, ~7 000 000 soʻm/oy**
iPhone 14 (128 GB) · iOS 26.5 · Ucell, 4G · app in **Русский** (Russian-schooled)
MyID: **verified**
Scenario: an officers' gap of 10, 400 000 soʻm each, 4 000 000 pot, rotating. Disciplined group, everyone pays
on the same day, nobody is ever late. Currently tracked in a pinned Telegram message that one man edits.

### Days 1–30

**d1–d3** Installs, MyID clean, posts the link.
**d4–d7** Six of nine install. The three who don't are the three oldest.
**d7 — first value.** Records the month against the six. Divides exactly. Five accept within an hour, because
this is a group of people who do what they are asked.
**d9** Same structural wall as every treasurer here: the pot goes to a different officer each month and the
group debt creditor is hardcoded to whoever opened the form (**FIT-03**). Their workaround is that whoever's
month it is creates the entry — which works only because all six are compliant and it is a small group.
**d11** Cash day. Six men hand him money. He cannot record receipt (**FLOW-01**). He stands them in a queue and
makes each one record a payment on their own phone while he confirms. It takes eleven minutes for six people.
He describes this, accurately, as "очередь ради того, чтобы записать то, что я и так вижу".
**d14** Two reciprocal amounts inside the group (a shared present, a fuel debt) never cancel out, although the
same two amounts in a 1:1 chat would net automatically (**NET-1**).
**d16** Push notifications arrive in English on a Russian-language phone: "Bekzod Rahimov created a debt."
(**PUSH-LANG**, **ACCEPT-2**).
**d20** Second month. Retypes six identical entries (**EFF-01**). Sets a due date; nothing reminds anyone
(**EFF-03**, **DUE-1**).
**d24** Activity: "Неизвестная дата" over everything (**ACT-1**).
**d30** Still using it, for the six, in parallel with the pinned Telegram message, which he has not deleted
because it is still the version the other three read.

### Ledger frictions hit
`FLOW-01` `EFF-01` `NET-1` `ACT-1` `PUSH-LANG` · also `FIT-03` `EFF-03` `DUE-1` `ACCEPT-2`

### Day-7 review — 4★ (ru)
> Для нашего гапа работает, шестеро уже в приложении, суммы сходятся. Но напоминаний нет вообще — всё равно
> пишу в Телеграм, кому пора платить.

> *It works for our gap, six are already in the app, the amounts add up. But there are no reminders at all — I
> still write in Telegram to say whose turn it is to pay.*

### Day-30 review — 3★ (ru)
> Каждый месяц заново вбивать шесть одинаковых записей. Дата нигде не показывается — везде «Неизвестная дата».
> И самое странное: деньги мне отдают наличными в руки, а записать это я не могу — должны они, со своих
> телефонов. Приходится выстраивать людей в очередь. Уведомления приходят на английском.

> *Every month you re-enter six identical records. The date doesn't show anywhere — everything says "Unknown
> date". And the strangest thing: they hand me the cash and I can't record it — they have to, from their own
> phones. I end up making people queue up. The notifications come in English.*

### What he did instead
Kept both: the app for the six, the pinned Telegram message as the version of record for all ten.

---

# 14 — Anvar Sobirov

**49, male · Samarqand viloyati, Urgut · tikuvchilik sexi egasi (small sewing workshop), ~11 000 000 soʻm/oy**
Tajik-Uzbek family, speaks Tajik at home, Uzbek at work
iPhone 13 (128 GB) · iOS 26.4 · Beeline, 4G · app in Oʻzbekcha
MyID: **verified**
Scenario: **the one case in this cohort that the app is actually shaped for.** He and his three brothers are
splitting the cost of their nephew's toʻy: a 180 000 000 soʻm budget across hall, plov, musicians,
photographer, transport and the kelin's side. Four people. All four are 40–55, all have iPhones, all are
literate and motivated, and each of them fronts different bills over six weeks. Historically this ends in a
tense evening with four notebooks and a calculator.

### Days 1–30

**d1** Youngest brother finds it, installs it, walks the other three through in one sitting. All four verified
by the end of the evening. **Four of four counterparties installed — the only 100% in the cohort.**
**d3 — first value.** They create a group. Anvar records the hall deposit: 45 000 000, equal split four ways,
11 250 000 each, payer = himself. It divides exactly. Everyone accepts off the push within the hour. The
"Kim qarzdor boʻladi" picker, the per-head preview and the payer picker all do exactly what they say.
**d6** The photographer: 2 500 000 across three of them (one brother excluded himself). 833 333.33 — refused
after the tap with a red banner (**SPLIT-1**). The preview had said "≈ 833 333 soʻm" with no warning
(**SPLIT-2**). He switches to Custom and types 833 334 / 833 333 / 833 333 himself (**SPLIT-3**). Annoying,
not fatal, and he only hits it twice in the month.
**d9** The first cash settlement. His brother hands him 11 250 000 in a 1:1 chat context. The pair chat shows
the handover as a proper card — "Aziz'dan naqd pul", the amount, a "Qabul qiluvchi tasdigʻi kutilmoqda" pill
and 44pt Tasdiqlash / Eʼtiroz capsules. He confirms. The balance moves. **This is the app working exactly as
designed**, and it is the moment he decides it is worth it. (Crucially: he does this in a *pair* chat. The
same handover in the *group* would have been unconfirmable — **PAY-B1** — and he never happened to try it.)
**d12** He wants to write "bu pul zal uchun, qolgani kelin tomonga" against an entry. There is no note field
on either debt form, no description, no attachment (**DEBT-9**), and no message anywhere in the chat
(**CHAT-1**). He puts the explanation in the title and hits no cap, but the title is all he gets.
**d15** He cannot photograph the photographer's paper receipt (**NO-PHOTO**). He photographs it in the Photos
app and sends it to the brothers' Telegram group, as always.
**d19** Settled items vanish. The hall deposit, once paid off, is gone from Home, from both balance lists and
from Faoliyat (**ACT-2**). For a toʻy where the whole point is a final reckoning between four brothers, that
is a real loss — he starts screenshotting each settlement before it disappears.
**d23** Faoliyat is undated (**ACT-1**), which he notices and shrugs at.
**d27** Final reckoning. Four brothers, 180 000 000, and for the first time in the family's history nobody
argues, because the numbers were agreed as they went rather than reconstructed at the end. He says so.
**d30** Active, evangelising, and the only unambiguous fan in this cohort.

### Ledger frictions hit
`SPLIT-1` `DEBT-9` `ACT-2` `NO-PHOTO` `CHAT-1` · also `SPLIT-2` `SPLIT-3` `ACT-1`

### Day-7 review — 5★ (uz)
> Toʻrt aka-uka toʻy xarajatini boʻlishyapmiz. Kim qancha bergani birinchi marta aniq koʻrinib turibdi. Naqd
> berganda tasdiqlaydi, hisob toʻgʻri chiqadi. Zoʻr ilova.

> *Four of us brothers are splitting the wedding costs. For the first time you can see exactly who paid how
> much. When you hand over cash it gets confirmed and the balance comes out right. Great app.*

### Day-30 review — 5★ (uz)
> 180 million soʻmlik toʻy, hammasi ilovada. Oxirida hech kim janjallashmadi — bu bizda birinchi marta.
> Kamchiliklari bor: rasm qoʻshib boʻlmaydi, izoh yozadigan joy yoʻq, toʻlangan qarz esa umuman yoʻqolib
> ketadi, keyin koʻrmoqchi boʻlsang topolmaysan. Har toʻlovni skrinshot qilib yurdim. Baribir 5.

> *A 180 million soʻm wedding, all of it in the app. Nobody argued at the end — that's a first for us. It has
> gaps: you can't attach a photo, there's no place to write a note, and a debt that's been paid just disappears
> completely, so if you want to look at it later you can't find it. I screenshotted every payment. Still 5.*

### What he did instead
Nothing was replaced except the four notebooks. Telegram still carries the photos of receipts, because the app
cannot.

---

# 15 — Malika Ergasheva

**28, female · Toshkent shahri, Sergeli · SMM manager at a retail chain, ~9 000 000 soʻm/oy**
iPhone 15 (256 GB) · iOS 26.5 · Beeline, 4G · app in **Русский**
MyID: **verified**
Scenario: two things at once — organising her own toʻy with her fiancé and two bridesmaids (a 220 000 000
budget where four people front different bills), and a gap of 7 university friends at 200 000 soʻm each.

### Days 1–30

**d1** First launch is in Russian, which suits her. Signup, MyID, all clean in ten minutes.
**d2–d4** Five of nine install: the fiancé, both bridesmaids, two gap friends. The other four gap friends
don't bother.
**d4 — first value.** Records the hall deposit split four ways with the fiancé and the bridesmaids. Clean.
**d6** She wants to rename the group. They booked a different venue and "Toy Malika" is now wrong. There is no
rename, no edit, no group settings screen anywhere; the title typed in Create Group is permanent
(**GRP-1**). She also added a university classmate by directory search on day 3 who is nothing to do with the
wedding, and there is no way to remove anybody — no swipe, no long-press, no tap target on a member row
(**GRP-1**, **GRP-REMOVE**). The classmate stays, pre-selected in the participant picker of every new expense
for the rest of the month.
**d11 — the expensive one.** She records the photographer as 12 000 000 instead of 1 200 000 and finalizes it.
The overflow menu offers exactly two things: "Копировать сумму" and "Удалить черновик", and the latter only
while it is still an untouched draft. After finalize there is no Edit, no Cancel, no Void — the backend has no
update route for an expense in any scope, and the Close action only unlocks after the whole thing is paid off
(**EDIT-1**). The wrong figure sits in the group thread permanently, and all three participants are asked to
swear to it. Her only escape is persuading each of them to reject it, which she does by phone, and then
re-entering everything. She is furious in a very specific, articulate way.
**d13** She looks for a support route to ask about it. Profile has Terms and Privacy Policy and nothing else
(**FIT-SUPPORT**).
**d17** The gap side is a non-event: two of seven friends is not a gap.
**d21** Activity: "Неизвестная дата" (**ACT-1**). She takes a screenshot for a designer friend.
**d24** The chat that looks like a messenger and cannot carry a word (**CHAT-1**). All wedding coordination is
in a Telegram group with 340 messages, photos of hall contracts, and voice notes.
**d30** Still using it for the wedding four, with a permanent stranger in the group and a rename she can never
make.

### Ledger frictions hit
`EDIT-1` `GRP-1` `ACT-1` `CHAT-1` `LOC-N16` · also `GRP-REMOVE` `FIT-SUPPORT`

### Day-7 review — 4★ (ru)
> Для своих удобно, суммы считает правильно. Но переименовать группу нельзя вообще, и лишнего человека,
> которого случайно добавила, удалить невозможно. Он теперь навсегда в списке.

> *Convenient for our own circle, it counts the amounts correctly. But you can't rename a group at all, and
> there's no way to remove a person I added by accident. He's in the list forever now.*

### Day-30 review — 3★ (ru)
> Ошиблась в сумме фотографа — 12 000 000 вместо 1 200 000 — нажала «завершить», и исправить это невозможно.
> Никак. Ни редактирования, ни отмены. Пришлось обзванивать троих, чтобы они отклонили, и вбивать заново.
> В приложении для денег обязана быть кнопка «исправить». И поддержки нет никакой.

> *I got the photographer's amount wrong — 12 000 000 instead of 1 200 000 — pressed finalize, and it is
> impossible to fix. In no way. No editing, no cancelling. I had to ring all three of them to reject it and
> enter it again. A money app must have an "edit" button. And there is no support at all.*

### What she did instead
Kept the app for the wedding four. Kept Telegram for everything else, including the gap, which never moved.

---

# 16 — Farrux Toʻrayev

**55, male · Navoiy viloyati, Zarafshon · NGMK mine worker, two years from retirement, ~7 500 000 soʻm/oy**
iPhone 12 (128 GB, bought at Malika two years ago) · iOS 26.4 · Ucell, 4G in town, nothing underground
App in **Русский** · MyID: **refused**
Scenario: keeper of the brigade's "чёрная касса" — 22 men, 500 000 soʻm each per month, an 11 000 000 pot,
part rotating gap and part emergency fund. Twenty-six years of this, currently in a hardback book and an Excel
file his daughter set up.

### Days 1–30

**d1** A younger colleague shows him the app. He installs it and gets to step 3/6.
**d2** He reads it carefully — he is the sort of man who reads things. Birth date, passport series and number,
a live face scan, an English-language consent toggle in the middle of a Russian screen (**ONB-5**), and a
"Полные условия" sheet of about ten paragraphs of English markdown covering biometric and liveness processing,
which he opens and cannot read.
**d3 — refusal, and it is a considered one.** His objection is not fear of technology. It is that a brigade's
informal cash fund is, by design, *nobody's business but the brigade's*, and he is not going to attach it to a
government identity verification inside a private company's app, nor is he going to ask twenty-one other
miners to do so. He also notes that the Welcome screen said MyID was optional and that skipping produces a
walled shell (**ONB-4**, **FIT-GATE-1**). He looks for someone to ask about it; there is no support route
anywhere in the app (**FIT-SUPPORT**). He deletes it.
**d4–d30** Uninstalled. He mentions it once in the changing room and that is the end of the app in that
brigade.

Structural note: even had he verified, there is no fund or pool object at all (**FIT-02**), and the pot goes to
a different man every month while a group debt's creditor is hardcoded to its creator (**FIT-03**).

### Ledger frictions hit
`FIT-GATE-1` `ONB-4` `ONB-5` `FIT-02` `FIT-SUPPORT`

### Day-7 review — 1★ (ru, written on day 3)
> Чтобы записать кассу бригады, требует паспорт и скан лица через MyID. Нет, спасибо. И согласие, которое
> надо подтвердить, — на английском, хотя всё приложение на русском.

> *To record the brigade's kassa it demands a passport and a face scan through MyID. No, thank you. And the
> consent you have to confirm is in English, though the whole app is in Russian.*

### Day-30 review — 1★ (ru)
> Удалил на третий день. Касса — это наше внутреннее дело, двадцать шесть лет так ведём. Двадцать два мужика
> не пойдут сканировать лицо ради тетради.

> *Deleted it on the third day. The kassa is our own internal business, we've run it this way for twenty-six
> years. Twenty-two men are not going to scan their faces for the sake of a notebook.*

### What he did instead
The hardback book and his daughter's Excel file, unchanged. Contributions increasingly arrive by Uzcard
transfer, which he notes down by hand.

---

# 17 — Aygul Qalbaeva

**43, female · Qoraqalpogʻiston Respublikasi, Nukus · maktab direktori oʻrinbosari, 3 400 000 soʻm/oy**
Karakalpak first language; reads Uzbek Latin adequately, prefers **Русский** in software
iPhone 11 (64 GB, 3 GB free, battery 76%) · iOS 18.7.3 — no glass UI · Uzmobile, patchy 4G on the outskirts
MyID: **verified on day 9** after repeated failures
Scenario: her daughter's toʻy (a modest one, ~26 close relatives contributing and co-organising) plus the
women's collection at her school.

### Days 1–30

**d1** Installs. First launch in Russian, which she keeps (**LOC-N16**).
**d1–d2** No SMS. She does not know about the Telegram group; her niece eventually tells her the code
(**ONB-2**). Two days lost at the first screen.
**d3–d8 — the MyID week.** The front camera on a five-year-old iPhone 11 in a dim school office fails the
liveness check six times over four days. Twice she leaves the app to fetch her passport from a drawer and
comes back to a full-screen "Приложение заблокировано" over an unfinished signup, because app lock is on by
default and nobody was asked (**ONB-9**). Once she is interrupted by a call and the same thing happens. On the
Nukus outskirts her connection stalls mid-request and the Continue button spins for a full sixty seconds with
no cancel, because no request timeout is configured (**NET-N1**). She nearly gives up on day 6.
**d9** She tries at home in daylight by a window. It passes on the second attempt. Nine days to get in.
**d10–d13** Three of twenty-six relatives install. Everyone else is over fifty or on Android.
**d14 — first value.** Records the hall booking split between herself and her two sisters. It works. The
amounts are right. Three people is not twenty-six, but three people is not nothing.
**d19** A cash confirmation between her and one sister works cleanly in the pair chat.
**d23** She tries to record the school women's collection. Nobody at the school is on the app (**FIT-01**),
there is no pool object (**FIT-02**), and she is the collector, who cannot record receipt (**FLOW-01**).
**d30** Active, narrowly. Her month rating is higher than her week rating purely because her week was spent
locked out.

### Ledger frictions hit
`ONB-9` `FIT-GATE-1` `NET-N1` `NET-N2` `LOC-N16` · also `ONB-2` `FIT-01` `FIT-02` `FLOW-01`

### Day-7 review — 1★ (ru)
> Неделю не могу войти. Лицо не распознаёт, в кабинете темно. Выхожу за паспортом — возвращаюсь, а приложение
> уже заблокировано, и надо всё заново. Кнопка висит по минуте и не отменяется.

> *A week and I can't get in. It doesn't recognise my face, the office is dark. I step out to get my passport,
> come back, and the app is already locked and everything has to start again. The button hangs for a minute and
> can't be cancelled.*

### Day-30 review — 2★ (ru)
> На девятый день всё-таки вошла — дома, у окна, при дневном свете. Из 26 родственников установили трое.
> Для тоя бесполезно, но с двумя сёстрами расходы делим нормально, суммы сходятся. Первую неделю просто
> потеряла.

> *On the ninth day I did get in — at home, by the window, in daylight. Three of 26 relatives installed it.
> Useless for the toʻy, but with my two sisters we split the costs fine, the amounts add up. I just lost the
> first week.*

### What she did instead
Notebook for the twenty-three relatives who are not on the app; the app for her two sisters. The school
collection never touched it.

---

# 18 — Timur Kim

**37, male · Toshkent shahri, Mirobod · Korean-Uzbekistani, restaurant manager, ~14 000 000 soʻm/oy**
iPhone 16 (256 GB) · iOS 26.5 · Beeline, 4G · app in **Русский**
MyID: **verified**
Scenario: a monthly gap of 9 friends — a mixed Tashkent circle of Korean, Russian and Uzbek families —
500 000 soʻm each, 4 500 000 pot, plus they periodically collect for someone's medical bills. They meet at
restaurants, so they also split bills constantly.

### Days 1–30

**d1** Installs, MyID in two minutes, sends the link.
**d2–d3** Seven of eight install. This is a well-off, phone-literate circle, and it shows.
**d3 — first value.** A restaurant bill split eight ways lands cleanly. He is the payer, everyone accepts, the
per-head preview is right. He is impressed enough to say so.
**d7** Two cash settlements confirmed in pair chats. Works.
**d10** Gap month: they route around the missing creditor field by having whoever collects create the entry
(**FIT-03**), which works because all seven are compliant.
**d12** Reciprocal amounts inside the group never cancel — three people owe each other in a triangle after two
dinners, and the app carries all three legs forever, though it would net them automatically in a 1:1 chat
(**NET-1**). They resort to the bundle flow, which is nine or ten taps.
**d16** A medical collection for a friend: 9 people × 1 000 000. He wants a pot with a target and a progress
bar. There is no fund object at all (**FIT-02**), so it becomes nine individual debts owed personally to Timur,
which is exactly the framing the group did not want.
**d18** A cash handover in the *group* rather than a pair: the receiver never sees it, the push says "There is
a new update in your account" in English, and it can never be confirmed (**PAY-B1**, **PUSH-GENERIC**). They
stop doing group handovers and do everything in pair chats, which works.
**d22** Everything about the money is agreed in Telegram and then typed into the app, because the app's chat
cannot carry a word (**CHAT-1**).
**d26** Second gap month: retyped from an empty form (**EFF-01**).
**d29** Activity, undated (**ACT-1**).
**d30** Active and reasonably happy. His verdict is "хороший калькулятор, но не мессенджер и не касса".

### Ledger frictions hit
`NET-1` `CHAT-1` `PAY-B1` `EFF-01` `ACT-1` · also `FIT-02` `FIT-03` `PUSH-GENERIC`

### Day-7 review — 4★ (ru)
> Для гапа из восьми человек нормально. Наличку подтверждают, баланс сходится, счета в ресторане делит
> правильно. Приятно, что не надо листать переписку.

> *Fine for a gap of eight. Cash gets confirmed, the balance adds up, it splits restaurant bills correctly.
> Nice not to have to scroll back through a chat.*

### Day-30 review — 4★ (ru)
> Работает, реально пользуемся. Но: в группе взаимные долги не схлопываются, хотя один на один — схлопываются;
> наличку в группе подтвердить вообще нельзя; и в чате, который выглядит как мессенджер, нельзя написать ни
> слова, так что всё равно всё обсуждаем в Телеграме. Для сбора денег на лечение вообще ничего нет — только
> девять отдельных долгов лично мне.

> *It works, we genuinely use it. But: mutual debts inside a group don't cancel out even though they do
> one-to-one; cash in a group can't be confirmed at all; and in a chat that looks like a messenger you can't
> write a single word, so we discuss everything in Telegram anyway. For collecting money for medical treatment
> there is nothing at all — just nine separate debts owed personally to me.*

### What he did instead
Kept both. The app is the ledger, Telegram is the conversation, and the medical collection went entirely
through a Telegram thread with Click screenshots.

---

# 19 — Hikmatilla Yoʻldoshev

**61, male · Fargʻona viloyati, Margʻilon · retired schoolteacher, member of the masjid hayʼati, pension ~1 900 000 soʻm/oy**
iPhone 8 (his grandson's, 64 GB, battery 71%) · iOS 16.7.10 — no glass UI, and the app looks visibly older to
him than what his grandson describes
Uzmobile, 4G · app switched to **Русский** on day 1 because Latin Uzbek is slow for him to read
MyID: **not attempted** — he holds an old non-biometric paper passport, never travelled, never replaced it
Scenario: collects for janoza and the mosque's monthly needs from about 35 households. Deeply trusted, keeps a
list in a school exercise book with a fountain pen.

### Days 1–30

**d1** His grandson installs it and sets it up "so bobo can see the money on the phone".
**d1** First launch: the phone reports `ru-UZ` and the app opens in Russian (**LOC-N16**). His grandson tries
to switch it to Uzbek and both of them struggle to find the language control — a footnote-sized glass capsule
in the top-right corner of the Welcome screen, which disappears entirely from step 2 onward (**ONB-18**).
They leave it in Russian, which he can read comfortably anyway.
**d1** Phone number, code (the grandson knows it), in.
**d2** Step 3/6 asks for a passport in the format `^[A-Z]{2}[0-9]{7}$` — two capital Latin letters and seven
digits — and the request asserts `is_resident: true` with no alternative document type anywhere (**ONB-10**).
His 1994-series paper passport does not have that shape, and there is no biometric document to scan for the
face step. There is no path forward and nothing on the screen suggests one. The Welcome screen had told him
MyID was optional; "Keyinroq" lands him on a Home with a zero balance and a shield card where the chats should
be (**ONB-4**, **ONB-7**, **FIT-GATE-1**).
**d2** The grandson deletes it and apologises.
**d3–d30** Uninstalled. He tells two other hayʼat members that "yangi ilova pasport soʻrayapti", which is
accurate and which spreads.

### Ledger frictions hit
`ONB-10` `FIT-GATE-1` `ONB-4` `LOC-N16` `ONB-18`

### Day-7 review — 1★ (ru, dictated to his grandson on day 2)
> У меня старый паспорт, без биометрии. Дальше приложение не пускает — и обойти никак нельзя, хотя написано,
> что проверку можно пропустить.

> *I have an old passport, without biometrics. The app won't let me go any further — and there's no way around
> it, even though it says the check can be skipped.*

### Day-30 review — 1★ (ru)
> Не смог даже войти. Написано «можно пропустить», нажимаешь — и внутри пусто, ничего не работает. Для
> пожилых не подходит совсем. Пусть внуки пользуются.

> *Couldn't even get in. It says "you can skip", you press it — and inside it's empty, nothing works. Not
> suitable for older people at all. Let the grandchildren use it.*

### What he did instead
The exercise book and the fountain pen, as for thirty years. Since 2024 about a third of the households send
their share by Click to his son's card, and his son tells him the names.

---
---

## Cross-cutting findings for this cohort

### 1. The product has no object for the thing this cohort does
**FIT-02** is not a missing feature, it is the missing *product*. A gap, a kassa, a hashar, a toʻyona and a
janoza collection are all one shape — a pot with a target, N contributors, and a rotating or designated
recipient — and the app can only express "person A owes person B". `DebtFundingMode.totalTarget` is in the
binary and translated into all three languages, referenced by nothing, and `funding_mode` does not exist in
wepay. Eight of nineteen personas named this in their own words without any prompting.

### 2. FIT-03 makes a gap literally unrecordable, not merely awkward
This is the sharpest new finding from this cohort. In a rotating gap the pot goes to a **different person every
month**, and a group debt's creditor is hardcoded to whoever opened the form. The treasurer — the one person who
would install the app, the one person motivated to keep the record — can only record the single month in the
year when the pot is his own. Sarvarbek (14 men), Oybek (20), Farrux (22) and Bekzod (10) all hit exactly this.
Small circles (Jasurbek's 6, Timur's 8) route around it by having each month's collector create that month's
entry on their own phone, which only works when 100% of members are active app users. It does not scale past
about eight people, which is precisely the size at which a written record starts to matter.

### 3. FLOW-01 inverts the role of the only person who will ever use the app
Every persona in this cohort is a **collector**. The app gives collectors nothing: only the payer can start a
settlement, and there is no receiver-initiated "record received" anywhere. Five personas independently
described the same absurd scene — standing with cash in their hand, unable to write it down, texting the person
in front of them to please open the app. Bekzod literally queued six officers up to do it. This is the single
highest-leverage fix for this segment, and it is a client + one-endpoint change, not a rearchitecture.

### 4. Counterparty coverage is 6.8% and everything else is downstream of it
68 reachable people out of 1005 needed. Contact sync of a 1 140-number phonebook returned four matches; of 620,
two; of 410, one. The invite loop that is supposed to relieve this is a dead end that the app now honestly
discloses *after* you have tapped into it (**FIT-04**, **DEBT-2**). Six of the eight churned personas churned
for this reason alone or in combination with MyID.

### 5. MyID's cost in this segment is not friction, it is refusal
Two of the four MyID casualties were **considered refusals by competent adults** with a coherent reason:
a mahalla mosque collection and a mine brigade's informal cash fund are, in their own view, explicitly not
things you attach to a government identity check inside a private app. One was a **document mismatch** (an old
non-biometric passport, `^[A-Z]{2}[0-9]{7}$` with no alternative, `is_resident: true` hardcoded). One was
**hardware and light** — six liveness failures on a five-year-old iPhone 11 in a dim office, compounded by
ONB-9 locking the app every time she left to fetch her passport. Only the last of these is fixable by
engineering, and ONB-9 alone would have saved her four days.

### 6. The two people who loved it were not doing this cohort's job
Anvar (5★) and Jasurbek (4★) both had **four-to-six-person, fully-installed, fully-verified, peer-to-peer**
graphs splitting shared costs — which is a Splitwise use case, not a community-collection one. The app is
genuinely good at that. Every persona whose N was above about eight, or whose counterparties were older or
rural, got nothing. The product's real market in Uzbekistan today is small urban peer groups, and the
mahalla/toʻy segment is not addressable without FIT-02, FIT-03, FLOW-01, DEBT-1 and CAP-200.

### 7. Everybody kept Telegram
All nineteen. **CHAT-1** guarantees it: the thread looks exactly like a messenger and cannot carry a word, a
photo or a receipt. Even the two fans run Telegram beside the app for every conversation about the money.
Any strategy that assumes the app becomes the coordination surface is wrong; the realistic goal is to be the
ledger that a Telegram group points at.

### 8. Smaller things that mattered more than expected
* **ACT-1** — "Nomaʼlum sana" / "Неизвестная дата" over the entire ledger was noticed and named by seven
  personas. For a rotating fund with a fourteen-month cycle, an undated ledger is not a ledger.
* **ACT-2** — a settled contribution vanishing completely is disqualifying for toʻyona, where the record's
  whole purpose is reciprocity fifteen years later. Anvar started screenshotting settlements.
* **EFF-01** — a gap is by definition monthly; retyping twelve fields every month for an identical transaction
  was named by six personas.
* **GRP-1** — two personas permanently embedded a wrong person in a group via directory search (**DEBT-14**)
  and could not remove them, and one could not rename a group after the venue changed.
* **EDIT-1** — one finalize typo (12 000 000 for 1 200 000) that cannot be corrected in any way, requiring
  three phone calls to get it rejected.
* **PUSH-GENERIC / PUSH-LANG** — "There is a new update in your account.", in English, on Uzbek phones, as the
  only out-of-app signal that someone is waiting on a cash confirmation.
* **NET-01 / NET-N2** — two toʻys happened in banquet-hall basements with no signal and the app showed grey
  placeholders and an error card. A daftar works in a basement.
