# Cohort 09 — Students and campus money

**18 synthetic personas · 30 simulated days · build 45 @ b3f9bfc**
Tashkent and Samarqand universities, yotoqxona life, stipendiya, kontrakt, roommate groceries, classmate micro-loans, money from parents in the viloyats.

> **THIS IS A SYNTHETIC PRE-MORTEM.** Every person below is a fictional composite. No real user was observed. Every reaction is traced to a verified finding in the build-45 ledger; where a persona reacts to something the ledger does not cover, it is flagged as a **surprise** rather than presented as a known defect.

---

## Method note — the two blockers this simulation had to hotfix, and why

The ledger is unambiguous that at HEAD, against `wepay @7d7e9f7`, **nobody reaches screen three**:

- **ONB-1** — `POST /auth/verify-otp` returns `{phone, phone_confirmed, phone_confirmation_token, expires_at}`; the client decodes `OTPVerificationPayload {token, user}`; the decode fails; the six OTP boxes blank and print *"Nimadir xato ketdi."* forever. 100% of new users stop here.
- **ONB-3** — even past that, `POST /auth/myid/session` requires `phone_number` and `phone_confirmation_token`, which the client has no code to send, so MyID 422s on Continue with an error that names no field.
- **ONB-4** — the only `createToken` in the whole backend is behind a SUCCEEDED MyID completion, so there is no such thing as an unverified signed-in account.

Run literally, this cohort is 18 identical rows: install, type 9 digits, wait for an SMS that **ONB-2** confirms is never sent, and delete. That answers one question we already know the answer to and leaves the other 116 findings unobservable.

So the simulation is run against the beta configuration the study was designed for:

1. **Auth handshake hotfixed** — the `verify-otp` payload and the two missing MyID session fields are assumed patched. This is the *only* code change assumed. Nothing else in the ledger is treated as fixed.
2. **Debug config → `dev.qarz-qurs.uz`**, and testers are handed the fixed OTP `111111`. This is not a fiction: `RequestPhoneOtpAction.php:106-113` really does return the constant `111111` outside production. It is exactly how a TestFlight seed of this build behaves today.
3. **ONB-20 stays live as a risk, not as a modelled event.** Release points at `qarz-qurs.uz/api`, where `/auth/verify-otp` was previously recorded 404. If that is still true, every number in this file is a ceiling, not a forecast.

Where a persona is blocked by MyID it is for a **real-world** reason the ledger already covers — no document to hand (**ONB-9**, **FIT-GATE-1**), a refusal to give biometrics (**ONB-4**), a face scan that fails on a worn front camera in a dark room, or the wrong kind of identity document (**ONB-10**). Those are not the patched defects; they are the product working as designed.

---

## Cohort snapshot

| # | Persona | Home → study | Age | Device / iOS | Lang | MyID | CP inst/need | 1st value | wk | mo | Churn |
|---|---------|--------------|-----|--------------|------|------|--------------|-----------|----|----|-------|
| 01 | Sarvarbek Toshmatov | Qashqadaryo → Toshkent | 18 | iPhone 8 / 16.7.10 | uz | verified d12 | 1/4 | d14 | 1 | 3 | — |
| 02 | Doston Ergashev | Fargʻona → Toshkent | 19 | iPhone XR / 18.5 | uz | verified d1 | 2/5 | d3 | 4 | 3 | — |
| 03 | Nodira Qodirova | Toshkent shahri | 20 | iPhone 12 / 26.0 | ru | verified d1 | 2/9 | d4 | 3 | 2 | — |
| 04 | Jasurbek Abdullayev | Andijon → Toshkent | 21 | iPhone 11 / 18.6 | uz | verified d1 | 3/9 | d5 | 3 | 3 | — |
| 05 | Gulnora Yoʻldosheva | Samarqand | 19 | iPhone SE2 / 18.5 | uz | verified d2 | 1/3 | d2 | 5 | 4 | — |
| 06 | Malika Rasulova | Jizzax → Samarqand | 20 | iPhone 13 / 26.1 | uz | verified d1 | 1/3 | d2 | 5 | 5 | — |
| 07 | Shahzod Yusupov | Namangan → Toshkent | 22 | iPhone 13 Pro / 26.1 | en | **refused** | 0/3 | never | 1 | 1 | d2 |
| 08 | Aziza Karimova | Surxondaryo → Toshkent | 18 | iPhone XS / 18.5 | uz | **failed** | 0/4 | never | 1 | 1 | d6 |
| 09 | Bekzod Rahmatov | Xorazm → Toshkent | 20 | iPhone 11 / 17.7 | uz | verified d2 | 1/5 | d9 | 2 | 2 | — |
| 10 | Kamola Tursunova | Toshkent vil. (Chirchiq) | 21 | iPhone 12 mini / 26.0 | uz | **not attempted** | 0/6 | never | 2 | 1 | d8 |
| 11 | Otabek Nurmatov | Sirdaryo → Toshkent | 19 | iPhone X / 16.7.11 | uz | **failed** | 0/5 | never | 1 | 1 | d9 |
| 12 | Ruslan Kim | Toshkent shahri | 22 | iPhone 15 / 26.1 | en | verified d1 | 2/5 | d3 | 3 | 2 | — |
| 13 | Dilshoda Nazarova | Samarqand | 20 | iPhone 11 / 18.6 | ru | verified d2 | 3/24 | d11 | 2 | 2 | d19 |
| 14 | Azamat Seytnazarov | Qoraqalpogʻiston → Toshkent | 23 | iPhone 8 Plus / 16.7.10 | uz | verified d3 | 1/4 | d10 | 2 | 2 | — |
| 15 | Nigora Sobirova | Buxoro → Toshkent | 19 | iPhone SE2 / 18.5 | uz | verified d4 | 2/3 | d7 | 3 | 2 | — |
| 16 | Sardor Xolmatov | Toshkent vil. (Yangiyoʻl) | 21 | iPhone 12 / 26.1 | uz | verified d1 | 3/8 | d4 | 4 | 2 | — |
| 17 | Zilola Mamatqulova | Navoiy → Toshkent | 20 | iPhone 13 / 26.1 | ru | verified d1 | 1/1 | d1 | 5 | 4 | — |
| 18 | Ulugʻbek Ismoilov | Jizzax → Toshkent | 22 | iPhone 12 / 26.0 | uz | verified d2 | 1/3 | d13 | 2 | 2 | d24 |

**Week mean 2.72 · Month mean 2.33 · Churn 6/18 (33%) · First value 14/18 (78%), 9/18 by day 7 · Counterparty coverage 24/104 (23%) · Recommend: yes 3 / maybe 3 / no 12**

Nine of the eighteen are on hardware that cannot run iOS 26 (iPhone 8, 8 Plus, X, XR, XS) or chose not to update. **They never see the glass UI at all** — every liquid-glass decision in this build is invisible to half this cohort.

---

# The personas

---

## 09-students-01 — Sarvarbek Toshmatov

**Profile.** 18, m. Gʻuzor tumani, Qashqadaryo → 1st year, Muhammad al-Xorazmiy nomidagi TATU, yotoqxona in Sergeli, room 412, four beds.
**Money.** Stipendiya 851,000 soʻm. Father Toshmat aka trades household goods at Qarshi bozor and sends **300,000–400,000 soʻm every Friday by Click**, sometimes 200,000 mid-week when things are thin. Total ≈ 1,500,000/month. Dorm fee 210,000/month.
**Device.** iPhone 8, 64 GB, bought used at Malika for 1,150,000 by his older brother two years ago and handed down. **iOS 16.7.10 — the last version this phone will ever take.** Battery health 68%. 61.4 GB of 64 used. Ucell, 4 GB tariff.
**Language.** Reads and writes Latin Uzbek fine. The phone was set up by the shop assistant in Tashkent and its system language is **Russian**.
**Replacing.** A 48-som school exercise book with a column for "kimdan" and a column for "kimga", and a Telegram Saved Messages thread where he forwards his father's Click receipts.

### Why he installed
The TATU 1-kurs Telegram group. Doston from room 412 posted the TestFlight link on day 1 with "buni sinab koʻringlar, qarzlarni yozib turadi".

### Days 1–30

**Day 1.** Installs. First screen opens **in Russian** — his phone reports `ru-UZ`, so `deviceDefaultLanguage()` picks Russian (**LOC-N16**). He reads Russian slowly. He does not notice the small grey globe pill in the top-right corner of the Welcome screen (**ONB-18**) and does the whole phone step in Russian.
Types 9 digits, taps Send Code. Doston tells him the code is 111111. Six digits, and the notification permission alert fires **the instant the sixth digit lands**, over an unfinished signup, with the screen behind it blurred (**ONB-8**, **ONB-14**). He taps "Разрешить" because he doesn't know what it is.

**Day 1, step 3/6.** Birth date, passport series and number. **His passport is with the dekanat** — TATU collected first-years' documents for dorm registration and vaqtinchalik roʻyxat, and it will be there for eleven days. He backgrounds the app to check whether he photographed the page in Telegram. He did not. Coming back, he gets a full-screen **"App Locked"** over his half-finished signup (**ONB-9**) — app lock is on by default and nobody asked him. iPhone 8 has Touch ID, so it lets him back in, but he does not understand what happened.

He taps the back chevron on the MyID step to check his number and lands on a screen reading **"1 / 6"** with a "Send Code" button (**ONB-13**). He believes he has been thrown back to the start and closes the app.

**Days 2–11.** Opens it four times. Each time: the MyID card. Every money surface is a shield glyph and a Verify button (**ONB-7**, **FIT-GATE-1**). On day 4 he taps "Record a debt" on Home to see what it looks like; it opens the MyID sheet instead of a form (**ONB-7**). On day 6 his father sends 350,000; he writes it in the exercise book as always.

**Day 12.** Passport back from the dekanat. He does MyID at 21:40 in room 412 under one fluorescent tube; the liveness check fails twice. He goes into the corridor by the stairwell window — still dark. Third try, sitting on the windowsill next morning at 09:15 in daylight: **verified**. He also finally notices the language pill is gone from every screen after step 1 (**ONB-18**), so he goes to Profile afterwards and switches to Oʻzbekcha (3 taps).

**Day 12.** Home is empty. He taps "+" and gets **"Hech qanday shaxsiy chat yoʻq / Qarzning ikki tomoni bor. Avval kontakt bilan suhbat boshlang."** (**ONB-16**). He goes to Contacts → Sync. Of 214 phonebook entries, **two** come back as Friends: Doston and a cousin in Qarshi. His three roommates are Otabek (Redmi Note 12), Jamshid (Infinix Hot 30) and Sanjar (Samsung A24). **The app does not exist for their phones** — no ledger friction covers this, and it caps him at one counterparty before MyID is even discussed.

He tries to add his father. Father's number is in his phonebook; it returns nothing, because Toshmat aka has an Android and no account. Contacts → Invite a Friend → 9 digits → "Prepare Invitation" → a share sheet with an **install message and no link**, under a footer admitting invite codes cannot be redeemed (**DEBT-2**, **FIT-04**, **DEBT-20**). He forwards it to his father on Telegram. Nothing comes of it.

**Day 14 — first value.** He and Doston buy non, tuxum, yogʻ and makaron at the Sergeli dehqon bozori: 60,000 soʻm, Doston paid. Doston records it in the pair chat as a debt: **60,000 ÷ 2 = 30,000**, direction "Menga qaytaradi". Sarvarbek gets a push — in English: *"Doston Ergashev created a debt."* (**PUSH-LANG**, **ACCEPT-2**) — taps it, accepts. It works. He is quietly impressed that his phone now says he owes 30,000 without him writing anything.

**Days 15–22.** Six more grocery rounds. Four of them are three-way (Sarvarbek + Doston + Jamshid paying cash into the pot), and those cannot go in the app at all. The two-way ones go in and net out automatically: on day 19 he opens the pair chat expecting to owe 47,000 and it says 12,000, because **pair auto-netting is on by default** (**NET-1**, the good half). Nothing in the UI told him this would happen. He shows Doston.

**Day 23.** His father sends 400,000. He tries again to record it as "I owe them" against his father so the running total is somewhere — no counterparty exists, so no. He continues the exercise book in parallel for everything except Doston.

**Day 26.** Metro to Chorsu, no signal underground, opens the app to check what he owes Doston before the bozor: redacted grey blocks, then **"Internet aloqasi yoʻq"** (**NET-01**, **NET-N2**). Nothing is cached. He turns his mobile data back on — he keeps it off between classes to protect a 4 GB tariff — and it costs him a chunk of the day's data to load two rows.

**Day 30.** Still installed. Used for exactly one relationship out of four.

### Day 7 review — ★☆☆☆☆ (uz)
> pasportim dekanatda edi, kira olmadim. nega oddiy daftar uchun pasport kerak

*"my passport was at the dean's office, I couldn't get in. why do you need a passport for an ordinary notebook"*

### Day 30 review — ★★★☆☆ (uz)
> Xonadoshim bilan yaxshi ishlaydi, oʻzi ayirib hisoblaydi. Lekin xonada 4 kishimiz, uchtasida android — ular umuman oʻrnata olmaydi. Otamni ham qoʻsha olmadim, u Qarshida, telefoni android. Yotoqxonada internet boʻlmasa hech narsa koʻrsatmaydi. 3 ta yulduz, ikkitasi Dostonga.

*"It works well with my roommate, it subtracts and calculates by itself. But there are four of us in the room, three have Android — they can't install it at all. I couldn't add my father either, he's in Qarshi, his phone is Android. If there's no internet in the dorm it shows nothing. 3 stars, two of them for Doston."*

### What he did instead
The exercise book stayed. Father's Click receipts stayed in Telegram Saved Messages. Only the Sarvarbek↔Doston line moved into the app.

**Frictions:** ONB-9, ONB-13, ONB-14, ONB-18, LOC-N16, FIT-GATE-1, ONB-7, ONB-16, DEBT-1, FIT-04, NET-01, PUSH-LANG

---

## 09-students-02 — Doston Ergashev

**Profile.** 19, m. Qoʻqon, Fargʻona → 2nd year TATU, same room 412, the one who found the app.
**Money.** Stipendiya 1,100,000 + parents 800,000 = 1,900,000. Fixes phones for classmates on the side, 30,000–80,000 a job.
**Device.** iPhone XR, 128 GB, iOS 18.5 — **the last version an XR takes**. Beeline, 8 GB. Battery 81%.
**Language.** Oʻzbekcha.
**Replacing.** A pinned message in the room's four-person Telegram group titled "**KASSA**" that he edits every few days.

### Why he installed
Saw it in an IT-oriented Telegram channel, installed it the same evening, and evangelised it in the 1-kurs group because he is that person.

### Days 1–30

**Day 1.** Onboarding in 6 minutes. Passport in his drawer, good front camera, decent light in the corridor. **Verified.** He notices the app never asks his permission before demanding notifications and shrugs.

He does read the consent card on step 3 and stops: the whole screen is Uzbek and the legal card in the middle of it — the heading, three bullets and **the toggle sentence he is agreeing to** — is **English** (**ONB-5**). He is a second-year IT student and reads it anyway. He notes that a room-mate would not.

**Day 2.** Contacts sync: 340 phonebook entries, **6** matches. He is surprised how few, until he works out why — **he knows most classmates only by Telegram @username**. He has phone numbers for family and for people he has actually called. The one mechanism the app has for creating a relationship is the iOS phonebook (**DEBT-3**), and for a 19-year-old that phonebook is a fossil. He tries to find a classmate by name inside Contacts; the search field only filters the rows already loaded, and there is no directory lookup anywhere except the group member picker (**DEBT-3**).

**Day 3 — first value.** He records a 30,000 debt with Sarvarbek. Create → **"Qoralama sifatida saqlandi… Tasdiqlashga yuborilsinmi?"** → Send for approval → Sarvarbek accepts. Clean.

**Day 4.** Creates a group "412-xona" and adds the two classmates he found. Records their first shared grocery run: **47,000 soʻm, three ways**. The preview says *"Teng boʻlinadi — 3 kishidan har biri ≈ 15 666 soʻm"* with a friendly "≈" and nothing under it (**SPLIT-2**). Create Debt is fully enabled. He taps it, feels an error buzz, and a red banner appears: *"Teng boʻlishish uchun umumiy summa ishtirokchilar oʻrtasida teng taqsimlanishi kerak."* (**SPLIT-1**). Nothing tells him the fix. He tries 47,100. Refused. 48,000 — accepted, but that is not what they spent.

He works it out empirically over the next week: **splitting by 2, 4 or 5 always works; splitting by 3 or 6 almost never does.** He is right, and the reason is arithmetic — UZS `minorStep` is 100, so the rule reduces to `major_amount % participants == 0`, and every round-thousand som amount is divisible by 2, 4 and 5 but only one time in three by 3. **His room has three people who can install the app.** A four-person room would never have seen this bug.

**Day 6.** Switches to Custom Split and types the shares himself: 15,667 + 15,667 + 15,666 (**SPLIT-3**). It works. It takes him ninety seconds per grocery run. The Telegram pinned message takes eight.

**Day 9.** Tries a group cash settlement. He records paying Jamshid 32,000 in cash. The receipt says **"Naqd pul tasdigʻi kutilmoqda"**. Jamshid's phone gets a push reading *"There is a new update in your account."* (**PUSH-GENERIC**, **PAY-6**) which deep-links to the group chat, where **nothing about the handover renders** (**PAY-B1**). Jamshid cannot confirm it. There is no surface anywhere that will let him. The debt stays fully owed on both sides.

**Day 10.** Doston reopens the debt to pay it "again", reaches "Review Payment", and gets a green seal card: **"Allaqachon toʻlangan — Bu element uchun toʻlanadigan summa qolmadi."** with the CTA greyed to "Hammasi hisoblashildi" (**PAY-B2**). One screen says he owes 32,000; the screen one tap away says nothing is left. He shows Sarvarbek and they both laugh.

**Day 11.** The 24-hour local memory of the pending handover expires and the "Cash confirmation pending" block on Home vanishes (**PAY-1**). The server still holds the request PENDING. That debt is now unpayable inside the app, permanently.

**Days 12–24.** He keeps the pair debts and abandons the group. Pair debts genuinely work: create, send, accept, cash handover, **Confirm in the pair chat** — the one end-to-end money loop in the product that completes.

**Day 20.** Group thread now has ~30 items and takes eleven seconds of skeleton before anything renders (**PERF-1**). He is technical enough to guess it is fetching each expense one at a time. It is.

**Day 27.** Opens Activity to show someone the history. Every single row sits under one bold heading: **"Nomaʼlum sana"** (**ACT-1**). He screenshots it and sends it to the Telegram channel he found the app in.

**Day 30.** Still installed, still evangelising, quieter about it.

### Day 7 review — ★★★★☆ (uz)
> tez ishlaydi, MyID 2 daqiqa. lekin xonadagi 3 kishidan faqat 1 tasi oʻrnata oldi, qolganlarida android. bir kishiga ilova kerakmi?

*"works fast, MyID took 2 minutes. but out of the 3 people in the room only 1 could install it, the rest have Android. does one person need an app?"*

### Day 30 review — ★★★☆☆ (uz)
> Ikki kishi orasida zoʻr — oʻzi hisoblab, ayirib beradi, buni juda yoqtirdim. Guruhda esa ishlamaydi: 47 ming soʻmni 3 ga boʻlolmaydi (4 kishi boʻlsak boʻlarkan :)), naqd pulni bergandan keyin hech kim tasdiqlay olmaydi, qarz turaveradi. "Faoliyat" boʻlimida hammasi "Nomaʼlum sana" ostida. Guruhni tashladim, faqat xonadoshim bilan ishlatyapman.

*"Between two people it's great — it calculates and subtracts by itself, I really liked that. But it doesn't work in a group: it can't split 47,000 som by 3 (apparently it would work if there were 4 of us :)), after you hand over the cash nobody can confirm it and the debt just stays. In 'Activity' everything is under 'Unknown date'. I dropped the group, I only use it with my roommate."*

### What he did instead
The pinned Telegram "KASSA" message is still the room's real ledger. The app holds one of his six money relationships.

**Frictions:** SPLIT-1, SPLIT-2, SPLIT-3, PAY-B1, PAY-B2, PAY-1, DEBT-3, PUSH-GENERIC, ACT-1, PERF-1, ONB-5

---

## 09-students-03 — Nodira Qodirova

**Profile.** 20, f. Yunusobod, Toshkent shahri — lives at home, commutes to TDIU (Toshkent davlat iqtisodiyot universiteti), 3rd year. Russian-schooled (maktab №110), speaks Uzbek at home with grandparents.
**Money.** Stipendiya 1,100,000 + SMM work for a coffee chain 2,500,000 = 3,600,000.
**Device.** iPhone 12, iOS 26.0, Uzmobile. Sees the glass UI, likes it.
**Language.** **Русский.**
**Replacing.** An Excel sheet on Google Drive with 24 rows, which she rebuilds every event, plus a Telegram poll.

### Why she installed
She is the course treasurer. Their guruh collects money four or five times a semester: teacher's day gift, Navroʻz table, a wreath when a classmate's grandfather died, the end-of-year photo shoot. Someone in the faculty chat forwarded the beta link with "Нодира, тебе надо".

### Days 1–30

**Day 1.** Onboarding in Russian, clean, well-translated — the ledger is right that the Russian register is native (*"Подтверждаю, что ознакомился(ась)…"* handles gender agreement correctly, which she notices and appreciates). MyID verified on the first try on an iPhone 12 in a lit kitchen.

**Day 2.** She looks for the thing she actually needs: **a fund**. A pot with a target, a list of who has paid, a progress bar. It does not exist. There is no fund object, no target amount, no contribution tracking — a collection can only be modelled as **N separate one-directional debts each owed personally to whoever typed them in** (**FIT-02**). The enum for the missing feature is literally in the binary with Russian and Uzbek titles ("Общая цель" / "Umumiy maqsad") and nothing behind it.

**Day 4 — first value, of a sort.** She creates a group "3-курс ИМ-21" and adds the classmates she can find. Directory search by name prefix works (3+ characters) and she adds nine people. Then she opens the debt form: **"Кто будет должен"**, tick nine names, 15,000 each. And the caption underneath: *"Долги, записанные здесь, всегда причитаются вам."* (**DEBT-5**, **FIT-03**) — fine, she is the collector, that is correct this time.

But of the nine she added, **only two ever accept**, because **the only in-app route to the Accept card is the push notification** (**ACCEPT-1**) and seven of them either swiped it away, have notifications off, or never opened the app again. Tapping the bubble in the group opens a summary sheet with one "Done" button. Home and Activity cannot help, because an obligation does not exist until acceptance.

She messages them in Telegram: "примите в приложении". Three reply "где принять?".

**Day 8.** She discovers she cannot remove the two people she added by mistake (a same-surname search hit) — no swipe, no long-press, no menu item, nothing (**GRP-1**, **GRP-REMOVE**). She cannot rename the group either; the name she typed in a hurry is permanent. Her only exit is archiving the whole group.

**Day 11.** Second collection: 20,000 × 24 for the end-of-year photos. She does not attempt it in the app.

**Day 16.** She tries the app for personal use instead — she lends 200,000 to a classmate for a taxi to Chimgan and back. That works: 1:1, both verified, accepted, netted. This is the only part she keeps.

**Day 22.** The classmate hands her 200,000 in cash outside the university. She goes to record it and there is **no way for a creditor to record money received** (**FLOW-01**) — the Pay affordance only exists where she is the debtor. The row's long-press menu offers "Скопировать сумму" and "Поделиться". She has to text him: "запиши в приложении что отдал". He does, three days later.

**Day 30.** Installed, used for two people, not used for the job she installed it for.

### Day 7 review — ★★★☆☆ (ru)
> Для группы бесполезно. Собираю деньги с 24 однокурсников — приложение хочет, чтобы каждый из них поставил его и прошёл MyID с паспортом. Серьёзно?

*"Useless for a group. I collect money from 24 classmates — the app wants every one of them to install it and pass MyID with a passport. Seriously?"*

### Day 30 review — ★★☆☆☆ (ru)
> Нет самого главного — общей кассы. Только долги по одному человеку. Из девяти добавленных приняли двое, остальные не нашли где нажать. Удалить лишнего из группы нельзя вообще. Оставила для двоих друзей, всё остальное — Excel и телеграм, как и было.

*"The main thing is missing — a common fund. Only debts to one person at a time. Of the nine I added, two accepted, the rest couldn't find where to tap. You can't remove an extra person from a group at all. I kept it for two friends, everything else is Excel and Telegram, same as before."*

### What she did instead
Google Sheets + a Telegram poll + collecting cash in an envelope, exactly as before.

**Frictions:** FIT-02, ACCEPT-1, ACCEPT-2, GRP-1, GRP-REMOVE, FLOW-01, DEBT-1, DEBT-14, EFF-01

---

## 09-students-04 — Jasurbek Abdullayev

**Profile.** 21, m. Andijon shahri → 4th year, huquqshunoslik (law), NUUz, Olmazor yotoqxona.
**Money.** Stipendiya 1,100,000 + night shifts at a call centre 3,000,000 = 4,100,000. Comfortable by dorm standards, which is why he is the corridor's lender.
**Device.** iPhone 11, iOS 18.6 (has not updated to 26; 256 GB so it is not storage, he just does not). Ucell.
**Language.** Oʻzbekcha.
**Replacing.** A Notes app list, and before that a paper tilxat for anything over 500,000.

### Why he installed
A law-faculty classmate mentioned it. He is interested specifically because he has twice lost money to "men bergan edim / yoʻq, qaytardim" arguments, and a timestamped record with the other person's acceptance is legally interesting to him.

### Days 1–30

**Day 1.** Verified without incident. He reads the whole consent flow — **in English on an Uzbek screen** (**ONB-5**) — and, being a law student, actually reads the ~10 paragraphs behind "Full terms". He notes the biometric and liveness processing clauses are only available in English and that this is, in his words, "juridik jihatdan kulgili" for a product whose only market is Uzbekistan.

**Day 5 — first value.** Records 150,000 lent to Ulugʻbek from room 308, COLLECT_ONLY, due date 15 August. Ulugʻbek accepts. Jasurbek reads the acceptance document carefully: *"Men ushbu majburiyatni koʻrib chiqdim — summa, muddat, tomonlar va tafsilotlar — va uni shu shartlarda qaytarish masʼuliyatini olaman."* He is impressed. This is more than a Notes line.

**Day 6.** He then notices the thing that bothers him for the rest of the month. A group debt's document says the obligation was *"created with legal evidence mode enabled"*; **his 1:1 debt's document says the opposite** — *"not marked for legal evidence package export"* (**DEBT-10**). The casual group split gets the stronger evidentiary framing and the serious two-party loan does not, there is no control anywhere, and the create form never mentions it. For him this is exactly backwards.

**Day 7.** He looks for the "Recorded with legal evidence" badge and finds it is a caption, not a control — no way to turn it on, no way to see what the evidence actually is, nothing downloadable or shareable beyond a plain-text share-sheet receipt (**LEGAL-CLAIM**). In Uzbek, *"huquqiy dalil"* reads as court-usable proof. He treats it as marketing.

**Day 9.** Records 40,000 lent to a first-year and mistypes it as 400,000. Finalized. There is no Edit, no Cancel, no Void — the overflow menu offers "Summani nusxalash" and nothing else (**EDIT-1**). His only route is asking the boy to reject it, which means explaining the app to him first.

**Days 10–20.** He records nine loans. **Three counterparties are on the app.** The other six are Android or unwilling to face-scan; one of them, hearing "pasportingni skaner qilishing kerak", assumed it was some kind of scam (**FIT-GATE-1**, **DEBT-1**).

**Day 18.** He wants a due-date reminder. There is none — no push, no badge, no in-app nudge, no Remind button anywhere (**DUE-1**, **EFF-03**). The due date paints an "overdue" pill on his own screen and that is the entire mechanism. He cannot even improvise: the "chat" has no text field (**CHAT-1**), so he leaves the app and writes to the person on Telegram, exactly as before.

**Day 24.** Two debtors repay him in cash in the corridor. Neither opens the app. He cannot record receipt himself (**FLOW-01**). Both loans sit open on day 30.

**Day 30.** Keeps it. It has genuinely improved three of his nine relationships and done nothing for the other six.

### Day 7 review — ★★★☆☆ (uz)
> Qabul qilish hujjati yaxshi ishlangan, buni qadrlayman. Lekin nega guruhdagi qarz "huquqiy dalil" boʻladi-yu, ikki kishi orasidagi katta qarz boʻlmaydi? Teskari boʻlishi kerak edi.

*"The acceptance document is well made, I appreciate that. But why is a debt in a group 'legal evidence' while a big debt between two people is not? It should be the other way round."*

### Day 30 review — ★★★☆☆ (uz)
> Yozib qoʻyish uchun yaxshi, lekin undirish uchun emas. Muddat oʻtdi — hech kim hech narsa demaydi, "eslatish" tugmasi yoʻq, ichida yozishning ham iloji yoʻq. Pulni qoʻlga berishsa, men "oldim" deb belgilay olmayman — faqat qarzdor bosishi kerak, u esa ilovani ochmaydi. Bir marta 40 mingni 400 ming deb yozib yubordim, tuzatib ham boʻlmadi. 9 tadan 3 tasi ishlatadi, xolos.

*"Good for writing it down, but not for collecting it. The due date passes — nobody says anything, there's no 'remind' button, and there's no way to write inside it either. If they hand me the money I can't mark 'received' — only the debtor can tap it, and he doesn't open the app. Once I typed 40,000 as 400,000 and there was no way to correct it. Only 3 out of 9 use it."*

### What he did instead
Notes app for the six who are not on it. Telegram for chasing. Paper tilxat still for anything over a million.

**Frictions:** DEBT-10, LEGAL-CLAIM, EDIT-1, DUE-1, EFF-03, FLOW-01, CHAT-1, DEBT-1, FIT-GATE-1, ONB-5

---

## 09-students-05 — Gulnora Yoʻldosheva

**Profile.** 19, f. Samarqand shahri, Bogʻishamol → 2nd year SamDU, yotoqxona on Universitet xiyoboni, four-bed room.
**Money.** Stipendiya 851,000 + 500,000 from home = 1,351,000. Genuinely tight; she counts in 5,000s.
**Device.** iPhone SE (2nd gen), 64 GB, hand-me-down from an aunt in Tashkent. **iOS 18.5 — the phone could take 26 but there is not enough free space for the update.** Mobiuz.
**Language.** Oʻzbekcha.
**Replacing.** Chalk marks on the inside of the wardrobe door, honestly.

### Why she installed
Her roommate Malika showed her. Malika is 06 below.

### Days 1–30

**Day 2 — first value on the second day.** Verified fast; her passport is in her bag because she travels home to Samarqand's outskirts at weekends. She and Malika create a pair. The first entry is Malika's: **12,000 soʻm for non and qatiq**. Gulnora accepts on the push.

**Days 3–14.** This is the app's best case and it performs. Two people, both iPhone, both verified, both in each other's phonebook (they are from the same maktab in the same viloyat, so they actually have each other's numbers, unlike the Tashkent students). They record small amounts constantly: 12,000, 8,000, 25,000, 6,500, 40,000. Direction "Menga qaytaradi" / "Men qaytaraman" with the plain sentence underneath naming the other one. Default mode COLLECT_ONLY, which is correct for what they mean.

**Day 9.** The netting moment. Gulnora opens the chat braced to owe 71,000 and it says **19,000**. She did not know it did that. She takes a photo of the screen and sends it to her mother.

**Day 12.** She hands Malika 19,000 in cash in the oshxona. Malika's phone shows the handover card in the pair chat with **Tasdiqlash / Bahslashish** buttons, dialog: *"Naqd pul olinganini tasdiqlaysizmi? — 19 000 soʻm naqd pulni olganingizdan keyingina tasdiqlang."* Malika taps Confirm. Balance zero. This is the complete loop, and it is the only one in the product that closes.

**Day 15.** She tries to bring the other two roommates in. Zamira has a Redmi 12C. Shahnoza has an Infinix. **The app does not exist for either of them.** The four-person kassa continues on paper; the app covers the half of it that is her and Malika.

**Day 18.** She and Malika try a group of two, out of curiosity, and immediately find the group version is worse than the pair version: the cash confirmation card never appears for the receiver (**PAY-B1**), and the netting they love is **switched off in groups by default** (**NET-1**). They delete the idea and stay on the pair chat.

**Day 21.** Bad week for signal — the dorm's wifi is out and she has 340 MB left on Mobiuz until stipendiya. The app is a blank screen with an error card every time (**NET-01**, **NET-N2**). She goes back to the wardrobe door for four days, then re-enters everything on day 25 from memory.

**Day 26.** Small annoyance she mentions unprompted: the "Faoliyat" tab calls each row an **"element"** (*"Nomsiz element"*, *"Toʻlov uchun elementlar yoʻq"*) — she says it sounds like chemistry class (**LOC-N4**), and Profile says **"Push habarnomalar"**, which is misspelt (**LOC-N1**). She is 19, Latin-schooled, and notices immediately.

**Day 30.** Daily user. Covers one of her three roommate relationships, and it is the one with the most money moving through it.

### Day 7 review — ★★★★★ (uz)
> Dugonam bilan juda qulay. Kichkina summalarni ham yozib qoʻyaman, unutmayman endi.

*"Very convenient with my friend. I write down even the small amounts, I don't forget now."*

### Day 30 review — ★★★★☆ (uz)
> Ikkovimizga zoʻr — 12 ming, 8 ming deb yozib boramiz, oʻzi ayiradi, keyin naqd berganimda u tasdiqlaydi va nolga tushadi. Lekin qolgan ikki xonadoshimda android, ular umuman oʻrnata olmaydi, shuning uchun daftar baribir qoldi. Internet boʻlmasa hech narsa koʻrinmaydi — bu yomon, oshxonada aloqa yoʻq. "Element" degan soʻz gʻalati, kimyodagidek.

*"For the two of us it's great — we write down 12,000, 8,000, it subtracts by itself, then when I hand over cash she confirms it and it goes to zero. But my other two roommates have Android, they can't install it at all, so the notebook stayed anyway. If there's no internet nothing is visible — that's bad, there's no signal in the kitchen. The word 'element' is strange, like in chemistry."*

### What she did instead
Wardrobe door for the two Android roommates. App for Malika.

**Frictions:** NET-01, NET-N2, PAY-B1, NET-1, DEBT-1, LOC-N4, LOC-N1

---

## 09-students-06 — Malika Rasulova

**Profile.** 20, f. Jizzax (Zomin tumani) → 2nd year SamDU, Gulnora's roommate.
**Money.** Stipendiya 1,100,000 + 700,000 from home = 1,800,000.
**Device.** iPhone 13, iOS 26.1 — one of the few in this cohort who sees the glass UI. Beeline.
**Language.** Oʻzbekcha.
**Replacing.** Nothing formal. She and Gulnora used to just remember, and occasionally argue.

### Days 1–30

**Day 1.** Verified in four minutes. She is the mirror of 05 and gets the same clean pair experience.

**Day 2 — first value.** Records the 12,000 non/qatiq debt.

**Days 3–30.** Thirty-one entries over the month, average 14,000 soʻm. Netting works. Cash confirmation works. Three full settle-to-zero cycles (day 12, day 20, day 28). Push notifications arrive as *"Gulnora Yoʻldosheva created a debt."* in English on an Uzbek phone (**PUSH-LANG**, **PUSH-N1**) — she does not mind much because she recognises the name and the shape, but she says out loud that it is odd.

**Day 14.** She wants to write "bu taksi puli edi" on one entry and cannot; the thread looks exactly like a messenger but the bottom bar holds only "Qoʻshish" and "Toʻlash" (**CHAT-1**). She works around it by putting the explanation in the debt title, which is the only free text the app has.

**Day 17.** Photographs the Korzinka chek out of habit and finds there is nowhere to attach it (**NO-PHOTO**). Sends it in Telegram instead.

**Day 23.** Opens Activity to look at the month. **"Nomaʼlum sana"** over everything (**ACT-1**). She assumes it is because they are new entries and does not think about it again.

**Day 30.** The single most satisfied person in this cohort. Her use case — two people, same room, same phone platform, both verified, dozens of tiny amounts — is precisely and only what this build does well.

### Day 7 review — ★★★★★ (uz)
> Bir haftada 9 marta yozdim, bironta ham xato boʻlmadi. Udobno.

*"I recorded it 9 times in a week, not a single error. Convenient."*

### Day 30 review — ★★★★★ (uz)
> Dugonam bilan pul olib berishlarni yozib boramiz, oʻzi ayirib hisoblab beradi — kim kimga qancha qarz, doim aniq. Naqd berganda tasdiqlaymiz, nolga tushadi. Daftardan ancha yaxshi, endi "men bergandim" degan janjal yoʻq. Faqat bildirishnomalar inglizcha keladi va ichiga oddiy xabar yozib boʻlmaydi — buni qoʻshsalar boʻlardi.

*"My friend and I write down the money we lend each other and it subtracts and works it out by itself — who owes whom how much is always exact. When we hand over cash we confirm it and it goes to zero. Much better than a notebook, no more 'but I gave it to you' arguments. Only the notifications come in English and you can't write an ordinary message inside it — they should add that."*

### What she did instead
Nothing. This is the one persona who fully replaced her old method.

**Frictions:** PUSH-LANG, PUSH-N1, CHAT-1, NO-PHOTO, ACT-1

---

## 09-students-07 — Shahzod Yusupov

**Profile.** 22, m. Namangan shahri → master's at Turin Polytechnic University in Tashkent (TTPU), dorm, but rarely there.
**Money.** Paid internship at an IT Park company, 6,000,000/month. The best-paid person in this cohort.
**Device.** iPhone 13 Pro, iOS 26.1, bought new with his own money. Humans (he chose it deliberately for the eSIM and the tariff).
**Language.** **English** — his degree is English-medium and he keeps his phone in English.
**Replacing.** Splitwise, which he has used since first year with four friends.

### Days 1–30

**Day 1.** Installs at 22:00. Reads the Welcome screen. Reads the footnote stating the MyID rule. Opens the Privacy policy link, which leaves the app to `qarz-qurs.uz/privacy`, reads it.

Enters the phone number. Enters 111111. Lands on step 3/6: **birth date, passport series and number, a consent toggle, and a face scan.**

He stops. He is a graduate engineering student who has thought about this: MyID is a real government e-ID and he uses it for tax and bank things where it is proportionate. **A bill-splitter is not proportionate.** He also notices, correctly, that the consent card he is being asked to toggle — the sentence that is legally load-bearing — is in English while he is in the only market this app ships to, and that "Full terms" is ten paragraphs about biometric and liveness processing (**ONB-5**).

He backs out. The back chevron drops him on a screen reading **"1 / 6"** with a "Send Code" button, which he reads as the app losing state (**ONB-13**).

**Day 2.** Opens it once more to see whether MyID can be skipped. Steps 3/6 and 4/6 both offer a full-width **"Skip for now"**, and the Welcome screen told him MyID was optional. He skips. He lands on a Home with a zero balance, an inert receive/pay bento, a shield glyph where direct chats belong, and a Chats tab that is **one full-screen "Verify with MyID" card** (**ONB-7**, **FIT-GATE-1**, **ONB-4**). "Skip" led nowhere; the copy that said it was optional was false.

He deletes the app. **Churn day 2.**

**Days 3–30.** Splitwise, as before. He tells three friends not to bother.

### Day 7 review — ★☆☆☆☆ (en)
> Face scan + passport number to write down 30k soum. No. Splitwise asks for an email address. Also "Skip for now" doesn't skip anything — you land on a screen that just says verify with MyID.

*(written in English)*

### Day 30 review — ★☆☆☆☆ (en)
> Asking for government biometric ID to split a taxi is a category error. And the consent text you have to tick is in English on an app whose only market is Uzbekistan — the people who most need to read it can't. The onboarding is 6 screens and screens 3 and 4 lie to you about being skippable. Deleted on day 2, no reason to come back.

*(written in English)*

### What he did instead
Splitwise. He also notes that Splitwise works on his friends' Androids, which this does not.

**Frictions:** FIT-GATE-1, ONB-4, ONB-5, ONB-7, ONB-13, ONBOARD-6, DEBT-1

---

## 09-students-08 — Aziza Karimova

**Profile.** 18, f. Denov tumani, Surxondaryo → 1st year, Toshkent Pediatriya Tibbiyot Instituti (TashPMI), yotoqxona in Yunusobod. First time away from home.
**Money.** Stipendiya 851,000 + 600,000 from parents = 1,451,000. Father is a maktab teacher in Denov (3,100,000/month), so the 600,000 is a real sacrifice.
**Device.** iPhone XS, 64 GB, handed down from a cousin who works in Moscow. **iOS 18.5, the last it will take.** 63.1 GB of 64 used — she cannot install anything without deleting photos first, and did. Screen protector cracked across the top-left, over the front camera cluster. Ucert— Ucell, 4 GB.
**Language.** Oʻzbekcha.
**Replacing.** A shared paper list for the room's printing and xerox costs (medical students print constantly) and the lab-coat fund.

### Days 1–30

**Day 1.** Deletes 900 photos to make room for the app. Onboarding reaches step 3/6.

**Days 1–5 — five MyID attempts, all at night.** Medical first-years are in the institute from 08:00 to 18:00 and the dorm's overhead light is one fluorescent tube. Her front camera is behind a cracked protector. The liveness check fails on day 1 (twice), day 2, day 4 and day 5.

She does not know the light is the problem — nothing on screen says so. On the fourth failure the card tells her, in Uzbek, to **"qoʻllab-quvvatlash xizmatiga murojaat qiling"** (**ONB-15**, **FIT-SUPPORT**). She looks for a phone number, an email, a Telegram handle, a help row. There is none anywhere in the app — Profile's Legal & Privacy section has exactly two rows, Terms and Privacy Policy (**FIT-SUPPORT**). Four of the five errors that say "contact support" fire before Profile is even reachable.

**Day 3.** Separately: she leaves the app to look for a photo of her passport page and comes back to a full-screen **"App Locked"** over her unfinished signup (**ONB-9**). Her XS has Face ID so it lets her back in, but the app also blurred everything behind the permission alerts on the way through (**ONB-14**).

**Day 6.** Deletes it. Needs the storage back. **Churn day 6.**

**Days 7–30.** The paper list on the wall by the door.

### Day 7 review — ★☆☆☆☆ (uz)
> yotoqxonada 5 marta yuzimni skaner qildim, boʻlmadi. qorongʻi ekan shekilli, lekin ilova buni aytmaydi. keyin "qoʻllab-quvvatlash xizmatiga murojaat qiling" deydi — qayerga? hech qanday raqam ham, pochta ham yoʻq

*"I scanned my face 5 times in the dorm, it didn't work. apparently it's dark, but the app doesn't say that. then it says 'contact support' — where? there's no number and no email anywhere"*

### Day 30 review — ★☆☆☆☆ (uz)
> oʻchirdim. joy ham yoʻq edi telefonda. 3 ming soʻmlik xeroksni yozish uchun pasport va yuz skaneri soʻraydi, keyin skaner ishlamaydi va yordam soʻraydigan joy yoʻq. devordagi qogʻoz yaxshiroq.

*"deleted it. there was no space on the phone either. it asks for a passport and a face scan to write down a 3,000 som photocopy, then the scan doesn't work and there's nowhere to ask for help. the paper on the wall is better."*

### What she did instead
The paper list. On day 22 the room started a Telegram group with a pinned message instead.

**Frictions:** FIT-GATE-1, ONB-4, ONB-9, ONB-14, ONB-15, FIT-SUPPORT, ONBOARD-6

---

## 09-students-09 — Bekzod Rahmatov

**Profile.** 20, m. Urganch, Xorazm → 2nd year TIIAME (irrigatsiya va agrotexnologiyalar), yotoqxona, **six beds in the room**.
**Money.** Stipendiya 1,100,000 + 500,000 from home = 1,600,000.
**Device.** iPhone 11, iOS 17.7 — he has not updated in two years because "yangilanish telefonni sekinlashtiradi", which is folk wisdom in every dorm in the country. Uzmobile.
**Language.** Oʻzbekcha.
**Replacing.** A Telegram group named "6-xona kassa" with a pinned message.

### Days 1–30

**Day 2.** Verified without trouble.

**Day 3.** Creates the group. Only **one** of his five roommates can install it (Sanjar, iPhone SE). The other four are on Android. He adds Sanjar and proceeds anyway, planning to enter the other four's shares on their behalf.

**Day 3 — the wall.** First shared expense: **93,000 soʻm of groceries, six ways**. Preview: *"Teng boʻlinadi — 6 kishidan har biri ≈ 15 500 soʻm"* (**SPLIT-2**). Create is enabled. Tap. Error buzz. *"Teng boʻlishish uchun umumiy summa ishtirokchilar oʻrtasida teng taqsimlanishi kerak."* (**SPLIT-1**).

93,000 is not divisible by 6. Neither is 47,000, 85,000, 112,000, 74,000 or 130,000. Over eleven attempts across the first week, **three succeed** — 90,000, 120,000 and 60,000. Everything else is refused after the tap, with no hint that Custom Split is the escape.

He finds Custom Split on day 6 and does the long division himself for six people, every time (**SPLIT-3**). Six amount fields on a decimalPad, and the total must match exactly. On day 7 he types "15 500,50" into one row — the pad offers a comma on an Uzbek keyboard — and gets a red banner from the server: *"Bu valyutada kasr qism ishlatilmaydi."* (**DEBT-7**), because unlike the Total hero one card above, the per-person field never runs the currency's fraction rule.

**Day 8.** The disabled Create button is captioned *"Davom etish uchun summa kiriting"* while the only amount field on screen is the read-only hero he cannot type into (**DEBT-8**). It never names the row that is actually blank.

**Day 9 — first value.** Gives up on the group entirely and records a straight 1:1 debt with Sanjar: 40,000. It works in twenty seconds. He wishes he had started there.

**Day 12.** Borrows 25,000 from Sanjar and tries to record it himself with **"Men qaytaraman"**. The footnote changes to *"Bu qarz faollashishidan oldin uni siz qabul qilishingiz kerak."* — so he creates the debt, sends it for approval, opens it, scrolls to the terms card, and **signs his own IOU** (**DEBT-13**). Sanjar, the person he says he owes, is never asked and decides nothing. Five steps for what he experienced as one act.

**Day 16.** Notices the Mode picker and, reading "Aniq toʻlash" as "pay the exact amount, no rounding", selects it for a plain 30,000 loan (**DEBT-6**). The caption underneath does say what it really means; he did not read it, because nobody reads captions under a two-option segmented control. He notices a week later when the settled debt spawned a reverse claim and has to ask Sanjar to sort it out.

**Day 22.** Group thread abandoned. Telegram pinned message back in service.

**Day 30.** Uses the app for one person out of five.

### Day 7 review — ★★☆☆☆ (uz)
> 6 kishimiz. 93 mingni 6 ga boʻlolmaydi, 47 mingni ham. Yoziq chiqadi "teng taqsimlanishi kerak". Oʻzim qoʻlda boʻlib chiqdim, har safar 6 ta raqam yozaman. Nima uchun bu ilova?

*"There are six of us. It can't divide 93,000 by 6, nor 47,000. It writes 'must be distributed equally'. I divided it by hand myself, I type 6 numbers every time. What is this app for?"*

### Day 30 review — ★★☆☆☆ (uz)
> Bir kishi bilan ishlaydi, guruh bilan yoʻq. Summani boʻlolmasa nima qilamiz? Tugma yonib turadi, bosasan, keyin qizil yozuv. Oldindan aytsa boʻlmaydimi. "Aniq toʻlash" degan tugmani bosgandim — qarz qaytgandan keyin teskari qarz paydo boʻldi, nomidan tushunib boʻlmaydi. Telegramga qaytdik.

*"It works with one person, not with a group. What do we do if it can't split the amount? The button is lit up, you press it, then a red message. Couldn't it say beforehand. I pressed the 'Repay Exact' button — after the debt came back a reverse debt appeared, you can't tell from the name. We went back to Telegram."*

### What he did instead
"6-xona kassa" Telegram group. One 1:1 line in the app for Sanjar.

**Frictions:** SPLIT-1, SPLIT-2, SPLIT-3, DEBT-7, DEBT-8, DEBT-13, DEBT-6, DEBT-1, NET-1

---

## 09-students-10 — Kamola Tursunova

**Profile.** 21, f. Chirchiq, Toshkent viloyati → 3rd year, Nizomiy nomidagi TDPU (pedagogika). Commutes daily: marshrutka + metro, 70 minutes each way.
**Money.** Stipendiya 1,100,000 + **repetitorlik** (private English tutoring) for six schoolchildren at 300,000–400,000 each per month = ~2,000,000. Total ≈ 3,100,000.
**Device.** iPhone 12 mini, iOS 26.0. Beeline.
**Language.** Oʻzbekcha.
**Replacing.** A notebook with six names and a tick per paid month, plus reminders she sends the parents on Telegram around the 5th.

### Days 1–30

**Day 1.** Installs after seeing it in a pedagogika faculty group. Reads the Welcome screen, which states the MyID rule in Uzbek. Taps Get Started, phone, 111111, and lands on step 3/6 asking for her passport series and number and a face scan.

She does **not** proceed — not out of principle, but because of arithmetic. Her six counterparties are the **parents** of 12–16-year-olds. Half of them she has only ever met once. She tries the thought experiment: *"Assalomu alaykum, toʻlovni yozib borish uchun bitta ilova oʻrnatib, pasportingizni skanerlab, yuzingizni skanerlab bera olasizmi?"* She does not send it.

She skips MyID (steps 3, 4 and 5 all offer "Skip for now") to see what the app is like without it. She gets a Home with a zero balance, an inert bento, and every money surface replaced by a gate card; "Record a debt" opens the MyID sheet (**ONB-7**, **FIT-GATE-1**). Chats is one card. Activity is empty.

**Days 2–7.** Opens it three more times, hoping there is a lighter mode. There is not. She does look for the one thing that would make it worth the fight — **a monthly recurring entry**, since every one of her six lines is the same amount on the same day every month. There is no recurring debt, no repeat-last, no template, no duplicate anywhere (**EFF-01**). The one field that looks like it might do something, **"Davr"** with placeholder "2026-yil aprel", is decorative free text nothing ever reads (**EFF-01**, **EXP-3**).

She also finds there is no way to import her existing six lines — export exists, import does not (**EFF-02**).

**Day 8.** Deletes. **Churn day 8.** `myid_status: not_attempted` — she never started the scan.

**Days 9–30.** Notebook, Telegram reminders on the 5th, Payme transfers from three of the six parents.

### Day 7 review — ★★☆☆☆ (uz)
> repetitorman, 6 ta oʻquvchim bor. har oyi bir xil summa. ilova takrorlanuvchi toʻlovni bilmaydi, har safar qoʻlda yozish kerak ekan. va ota-onalar pasport skanerlaydigan ilova oʻrnatmaydi

*"I'm a tutor, I have 6 students. the same amount every month. the app doesn't know recurring payments, apparently you have to type it manually every time. and the parents are not going to install an app that scans a passport"*

### Day 30 review — ★☆☆☆☆ (uz)
> oʻchirdim. ikkinchi tomon ham oʻrnatib, pasportini skanerlab, yuzini skanerlab, keyin "qabul qilaman" bosishi kerak ekan — bu bola oʻqitadigan ustoz uchun emas. daftar va telegram yetadi.

*"deleted it. apparently the other side also has to install it, scan their passport, scan their face, and then press 'accept' — that's not for a teacher who tutors kids. a notebook and Telegram are enough."*

### What she did instead
Exactly what she did before. She never got far enough to change anything.

**Frictions:** FIT-GATE-1, ONB-7, ONB-4, DEBT-1, FIT-01, EFF-01, EFF-02, EFF-03

---

## 09-students-11 — Otabek Nurmatov

**Profile.** 19, m. Guliston, Sirdaryo → 1st year TDIU, yotoqxona. Born 2007.
**Money.** Stipendiya 851,000 + 400,000 from home = 1,251,000. Dorm fee 190,000, food ~700,000. He is the persona who borrows, not lends: 10,000 here, 25,000 there, five different classmates.
**Device.** iPhone X, 64 GB, refurbished at Malika for 1,400,000 with his stipendiya savings. **iOS 16.7.11 — end of the line.** Battery health 71%; it dies by 16:00. Mobiuz, 4 GB, and he keeps mobile data **off** between classes to make it last.
**Language.** Oʻzbekcha.

### Days 1–30

**Day 1.** Phone step and OTP fine. Step 3/6 asks for **"Pasport seriyasi va raqami"**, placeholder **"AD1234567"**, and a birth date.

He does not have a foreign-travel biometric passport. He has never been abroad. What he has is an **ID-karta**, issued when he turned 16 — which is the document a large share of people his age actually carry, because the booklet passport is now the travel document, not the internal one. He types the number from his ID-karta.

Refused: *"Pasport maʼlumotlari formatini tekshiring."* He tries it without the space. Refused. He tries his birth certificate number out of desperation. Refused.

**Nothing on the screen tells him which document is wanted.** There is a placeholder and no help text, no example image, no "qaysi hujjat?" link, and the field is a hardcoded two-capital-letters-plus-seven-digits regex with `is_resident: true` asserted on the wire and no alternative anywhere (**ONB-10**). There is no support route to ask (**FIT-SUPPORT**).

**Days 2–8.** He asks in the group chat. Two people say "biometrik pasport kerak". Getting one means a trip to the Davlat xizmatlari markazi in Guliston during a week he has lectures, plus the fee. For an app that writes down 15,000 soʻm.

He keeps the app installed and opens it four times, looking at a Home with a zero balance and a shield card (**ONB-7**).

**Day 6.** He also gets bitten by app lock: his iPhone X has Face ID but he has **no passcode set** (he removed it because the battery-dead-restart loop annoyed him), so when he backgrounds the app it comes back to a lock screen where the only control is **"Ilova qulfini oʻchirish"** (**ONB-9**). At least there is an exit; on an earlier build there would not have been.

**Day 9.** Deletes. **Churn day 9.**

### Day 7 review — ★☆☆☆☆ (uz)
> ID-kartam bor, xorijga chiqadigan pasportim yoʻq. qaysi raqamni yozishni tushunmadim, 3 marta xato berdi, tushuntirish ham yoʻq. 19 yoshdaman, hamma tengdoshlarimda shunday.

*"I have an ID card, I don't have a foreign travel passport. I didn't understand which number to type, it gave an error 3 times, and there's no explanation. I'm 19, all my peers are the same."*

### Day 30 review — ★☆☆☆☆ (uz)
> 15 ming soʻm qarzni yozish uchun biometrik pasport olib kelishim kerak ekan. Xizmatlar markaziga borib, pul toʻlab, keyin ilovaga yuzimni koʻrsatib. Yoʻq, rahmat. Talabalar uchun qilinmagan bu.

*"Apparently I have to go and get a biometric passport to write down a 15,000 som debt. Go to the services centre, pay money, then show my face to the app. No, thanks. This wasn't made for students."*

### What he did instead
Remembers. Which is the actual pre-existing behaviour for 10,000-soʻm debts between 19-year-olds, and is exactly the behaviour this product exists to replace.

**Frictions:** ONB-10, FIT-GATE-1, ONB-7, ONB-9, FIT-SUPPORT, ONB-4, DEBT-1

---

## 09-students-12 — Ruslan Kim

**Profile.** 22, m. Chilonzor, Toshkent shahri. Korean-Uzbek family (his grandmother's family was deported to the Toshkent viloyati in 1937; the family has been in Chilonzor since the sixties). 4th year Computer Science at INHA University Tashkent. Lives at home.
**Money.** Freelance React work for a Tashkent agency and one Polish client, ~8,000,000/month.
**Device.** iPhone 15, iOS 26.1. Ucell + an eSIM he never uses.
**Language.** **English** (INHA is English-medium; he texts in Russian and English, speaks Russian at home).
**Replacing.** Splitwise, which four of his five friends already have.

### Days 1–30

**Day 1.** Verified in three minutes. He is unbothered by MyID for himself — he has a biometric passport and has used MyID for a bank app.

**Day 3 — first value.** Records a 420,000 debt with Sanjar (a friend who owes him for a shared JetBrains and Figma subscription year). It works.

**Day 4.** He tries to get the other four in. Two have Androids. One has an iPhone and refuses MyID outright the moment Ruslan describes it: **"I'm not giving a face scan to some new app to split Netflix."** One installs, verifies, and uses it twice.

That is **2 of 5**, and Splitwise has all five.

**Day 6.** He notices what the "chat" is not. The thread has grouped bubbles, avatars, sender names, timestamps and a floating bar at the bottom — and the bar has two pills and no text field (**CHAT-1**). His first instinct was to write "this is the Figma seat for June". He can only put it in the title. He describes this, accurately, as "a chat UI with the chat removed".

**Day 8.** Notices nothing ever updates on its own. He and Sanjar are in the same room; Sanjar records a debt and Ruslan's open screen does not move until he pulls to refresh (**REALTIME-OFF**, **PUSH-N4**). For a product shaped like a messenger this reads as broken rather than as a decision.

**Day 12.** Exports the CSV to check the data model. It is well made — UTF-8 BOM, CRLF, RFC 4180 quoting, a leading apostrophe on cells starting with `=` so a counterparty's name cannot execute as a formula. He is genuinely impressed by that last one. Then he opens it and finds the date column is empty for every row and the app's own Activity tab groups everything under **"Unknown date"** (**ACT-1**), which for a ledger export is the one column that mattered.

**Day 14.** Looks for CSV import to bring his Splitwise history over. There is none (**EFF-02**).

**Day 19.** Pays Sanjar 420,000 by **Click** — which is how every transfer between two people in Tashkent under 5 million actually happens — and then has to record it in the app as a **cash** payment, because cash is the only payment method that exists (`PaymentMethodEnum` has one case) (**PAY-20**). The receipt even says "No bank transfer was initiated by Qarz-Qurs", which is honest and also the whole problem.

**Day 30.** Still installed, used for one person, Splitwise still primary.

### Day 7 review — ★★★☆☆ (en)
> Solid for 1-on-1. But it's a chat UI with no chat — there is no text field, you can only name the debt. And two of my five friends are on Android so they simply cannot be counterparties.

### Day 30 review — ★★☆☆☆ (en)
> Government eID to split a Figma subscription is a hard no for my friends, and it's the first thing they see. iOS-only kills the rest. Small things: the CSV export is genuinely well built (it even escapes formula injection) but every row has no date and the Activity tab literally says "Unknown date" for everything. No import, so I can't move my history in. And we pay each other by Click, which the app doesn't know exists — everything is recorded as cash. Back to Splitwise.

### What he did instead
Splitwise for the group, the app for one friend, Click for the actual money.

**Frictions:** FIT-GATE-1, CHAT-1, REALTIME-OFF, PUSH-N4, ACT-1, EFF-02, PAY-20, DEBT-1

---

## 09-students-13 — Dilshoda Nazarova

**Profile.** 20, f. Samarqand shahri, near Registon; Tajik-Uzbek family, trilingual (tojikcha at home, oʻzbekcha with friends, ruscha at school). 2nd year at SamDCHTI (chet tillar), lives at home, **guruh sardori** (starosta) of a 24-student group.
**Money.** Stipendiya 1,100,000 + English tutoring 1,500,000 = 2,600,000.
**Device.** iPhone 11, iOS 18.6. Ucell.
**Language.** **Русский** in the app.
**Replacing.** A Telegram message she rewrites and re-pins after every collection, plus a photo of a paper list.

### Days 1–30

**Day 2.** Verified. Her use case is the **guruh kassasi**: 15,000 × 24 for the group's share of the teacher's day table, then 20,000 × 24 for a wreath, then 10,000 × 24 for printing the group photo. This is the highest-frequency, highest-participant money flow in student life and it has **no model in the product at all** (**FIT-02**).

**Days 3–10.** She tries to force it into the shapes that exist.

*Attempt 1 — a group with 24 members.* Directory search by name prefix. Twelve of the 24 have accounts; the other twelve are on Android or have not installed. She adds the twelve. **Three of them ever complete MyID.** She also accidentally adds a wrong "Nazarova" who shares her surname prefix and discovers there is no way to remove her, ever (**GRP-1**, **GRP-REMOVE**). That stranger is now a permanent active member of her group who can be selected as a debt participant (**DEBT-14**).

*Attempt 2 — group debt with "Kim qarzdor boʻladi".* Works mechanically. Nine of the twelve never accept, because the only in-app route to Accept is the push (**ACCEPT-1**) and the push, in English, reads *"Dilshoda Nazarova finalized a debt."* (**ACCEPT-2**).

*Attempt 3 — invites.* Contacts → Invite a Friend → number → "Prepare Invitation" → a share sheet containing an install message and **no link**, under a footer stating invite codes cannot be redeemed (**DEBT-2**, **FIT-04**, **DEBT-20**). The member picker in the group has no invite path at all; if the person is not registered the flow just dead-ends on "No users found" (**GRP-2**).

**Day 11 — first value, marginal.** Three classmates are recorded, accept, and pay. Three out of twenty-four.

**Day 14.** She also runs into **EXP-1**: trying to log a bill she did not eat at (she collected for a table she skipped because of a lesson), and the first row of the participant list is **"Вы" / "Всегда включены"** with a locked checkmark. She cannot take herself out of a bill she was not part of.

**Day 19.** Deletes. **Churn day 19.** She has spent seventeen days maintaining two ledgers — the app's, covering 3 people, and Telegram's, covering 24.

### Day 7 review — ★★☆☆☆ (ru)
> Староста группы, 24 человека. Приложение может только "долг лично мне" по одному. Нет общей кассы, нет цели, нет списка кто сдал. Из 12 добавленных приняли трое.

*"Group starosta, 24 people. The app can only do 'a debt personally to me' one at a time. No common fund, no target, no list of who has paid. Of the 12 I added, three accepted."*

### Day 30 review — ★★☆☆☆ (ru)
> Удалила на 19-й день. Две недели вела два списка сразу — в приложении трое, в телеграме двадцать четыре. Случайно добавила однофамилицу в группу и её нельзя убрать вообще, никак, навсегда. Приглашение отправляет текст без ссылки. Для старосты это не работает, а старост в каждом вузе сотни.

*"Deleted on day 19. For two weeks I kept two lists at once — three people in the app, twenty-four in Telegram. I accidentally added a woman with the same surname to the group and she can't be removed at all, in any way, ever. The invite sends a text with no link. For a starosta this doesn't work, and there are hundreds of starostas in every university."*

### What she did instead
Telegram pinned message with a numbered list and ✅ next to paid names. It has worked since first year.

**Frictions:** FIT-02, ACCEPT-1, ACCEPT-2, GRP-1, GRP-REMOVE, GRP-2, DEBT-2, FIT-04, DEBT-14, EXP-1, DEBT-1

---

## 09-students-14 — Azamat Seytnazarov

**Profile.** 23, m. Nukus, Qoraqalpogʻiston → master's in geology at NUUz, Toshkent, yotoqxona. Native Karakalpak speaker; Uzbek is his second language, Russian his third.
**Money.** Master's stipendiya 1,400,000 + 500,000 from parents in Nukus = 1,900,000. His older brother paid 8,000,000 toward his first-year kontrakt and Azamat is repaying it 500,000 at a time.
**Device.** iPhone 8 Plus, 64 GB, bought used in Nukus. **iOS 16.7.10.** Uzmobile.
**Language.** **Oʻzbekcha** — because there is no Karakalpak. The app has en/ru/uz and nothing else, in a republic of ~2 million where Karakalpak is an official language. He reads Uzbek fine; he notices the absence.

### Days 1–30

**Day 3.** Verified on the third attempt (the iPhone 8 Plus front camera is 7 MP and the dorm light is bad; he did it by a window at midday).

**Days 4–9.** His whole reason for installing is the 8,000,000 to his brother. His brother is in Nukus, has a Samsung A34, and is not going to install an iOS-only app to be told about money he already knows he is owed (**DEBT-1**, **FIT-01**). Azamat records nothing.

**Day 10 — first value.** Records 120,000 with a dormmate, works fine.

**Days 15–22 — he goes home to Nukus** for a family event. Nukus city has 4G; the village where the toʻy is has 3G at best, and inside the house nothing. He opens the app four times over the week:

- Twice it shows redacted grey blocks and then **"Internet aloqasi yoʻq"** (**NET-01**, **NET-N2**). Nothing is cached. He cannot see a single figure he entered.
- Once on a stalled-but-alive 3G radio it spins for **the full 60 seconds** — no timeout is configured anywhere in the app — with the primary button disabled and no cancel (**NET-N1**). He force-quits.
- Once it loads, slowly, and costs him data he was rationing.

He points out the obvious: a paper daftar works in a village. This does not work in his brother's house.

**Day 24.** Back in Toshkent. He also finds there is no way to attach the screenshot of the Uzcard transfer he sent his brother (**NO-PHOTO**), and no reminder for the monthly 500,000 (**EFF-01**, **EFF-03**).

**Day 30.** Installed, one relationship, low engagement.

### Day 7 review — ★★☆☆☆ (uz)
> Akam Nukusda, telefoni android — ilovaga qoʻsholmayman, mening qarzim esa faqat unga. Qoraqalpoq tili ham yoʻq.

*"My brother is in Nukus, his phone is Android — I can't add him to the app, and my debt is only to him. There's no Karakalpak language either."*

### Day 30 review — ★★☆☆☆ (uz)
> Uyga borganimda umuman ishlamadi. Internet boʻlmasa bitta ham raqam koʻrinmaydi — hech narsa saqlanmagan ekan. Bir marta tugmani bosdim, bir daqiqa aylanib turdi, bekor qilish ham yoʻq. Daftar podvalda ham ishlaydi. Bitta xonadoshim bilan ishlatyapman, xolos.

*"When I went home it didn't work at all. If there's no internet not a single number is visible — apparently nothing is saved. Once I pressed the button and it spun for a minute, and there's no cancel either. A notebook works in a basement too. I only use it with one roommate."*

### What he did instead
Telegram with his brother, and the Uzcard transfer receipts as the record.

**Frictions:** NET-01, NET-N2, NET-N1, DEBT-1, FIT-01, NO-PHOTO, EFF-01, EFF-03

---

## 09-students-15 — Nigora Sobirova

**Profile.** 19, f. Gʻijduvon tumani, Buxoro → 1st year TashPMI, yotoqxona, four-bed room.
**Money.** Stipendiya 851,000 + 700,000 from home = 1,551,000.
**Device.** iPhone SE (2nd gen), 64 GB, hand-me-down. **iOS 18.5** — could take 26, has 1.8 GB free and will not risk it. Ucell.
**Language.** Oʻzbekcha.
**Replacing.** A shared room "kassa" — everyone puts 200,000 in at the start of the month, one person shops, and the receipts go on a nail by the door.

### Days 1–30

**Day 4.** Verified — she had to wait four days for the komendant to return her passport after dorm registration (**FIT-GATE-1** in its most banal form).

**Day 5.** Two of her three roommates are on iPhones (a hand-me-down 11 and an XR) and both install and verify. **This is the best counterparty ratio in the cohort after the two pair-only personas.** She creates a group of four (three registered + herself).

**Day 5.** Her group is **four people**, so she never once hits SPLIT-1 — every round-thousand som amount is divisible by 4. She logs 96,000, 148,000, 72,000, 240,000 with the Equal picker and it works every time. She has no idea this is luck.

**Day 7 — first value.** The 96,000 grocery run splits cleanly, 24,000 each.

**Day 8 — the acceptance wall.** Two of the three participants never accept. The push arrived at 07:40 while they were asleep and both swiped it away. There is **no in-app route to the Accept card** for a standalone group expense: tapping the bubble opens a summary sheet with one "Done" button; long-press offers Pay / Details / Copy / Share and "Details" opens the same sheet; Home and Activity cannot list it because no obligation exists until acceptance (**ACCEPT-1**). She spends twenty minutes in the room trying to find the button on someone else's phone and cannot.

Eventually she deletes and recreates the expense so a fresh push fires while everyone is awake. That works, which teaches her the wrong lesson.

**Day 13.** Settlement. Zilola-style cash goes round the room. She records paying 24,000 to the girl who shopped. The receiver's phone shows a push reading *"There is a new update in your account."* (**PUSH-GENERIC**) which opens the group chat, where **the handover does not render at all** (**PAY-B1**). Nobody can confirm. All three settlements from that week stay pending forever.

**Day 15.** She goes to pay the same 24,000 again and gets **"Allaqachon toʻlangan"** on one screen while the debt row on the previous screen still says 24,000 (**PAY-B2**). Day 14 after the handover, the "Naqd pul tasdigʻi kutilmoqda" note on her Home vanishes (**PAY-1**) and there is now no surface anywhere naming the handover.

**Day 19.** Mistypes 148,000 as 14,800 and finalizes. No Edit, no Void (**EDIT-1**). She persuades everyone to reject their share and starts again.

**Day 27.** They agree that the group is more work than the nail by the door and stop using it. She keeps a 1:1 with one roommate.

### Day 7 review — ★★★☆☆ (uz)
> Boʻlinishi yaxshi ishladi (4 kishimiz). Lekin xonadoshlarim "qabul qilish" tugmasini topolmadi — bildirishnomani oʻchirib yuborishgan ekan, ilovaning ichida hech qayerda yoʻq.

*"The splitting worked well (there are four of us). But my roommates couldn't find the 'accept' button — apparently they dismissed the notification, and it's nowhere inside the app."*

### Day 30 review — ★★☆☆☆ (uz)
> Boʻlish qismi yaxshi, lekin pul berganingdan keyin hech kim tasdiqlay olmaydi — guruhda naqd toʻlov umuman koʻrinmaydi, qarz turaveradi. Keyin bir joyda "allaqachon toʻlangan" deydi, boshqa joyda summa turibdi. Bir marta 148 mingni 14 800 deb yozdim, tuzatish yoʻq, hammadan "rad et" deb soʻrashga toʻgʻri keldi. Eshik yonidagi mixdagi cheklar hali ham ishonchliroq.

*"The splitting part is good, but after you hand over the money nobody can confirm it — in a group the cash payment isn't visible at all and the debt just stays. Then in one place it says 'already paid' and in another the amount is still there. Once I typed 148,000 as 14,800, there's no correction, I had to ask everyone to 'reject'. The receipts on the nail by the door are still more reliable."*

### What she did instead
Back to the nail. One 1:1 line survives.

**Frictions:** ACCEPT-1, ACCEPT-2, PAY-B1, PAY-B2, PAY-1, PUSH-GENERIC, EDIT-1, NET-1, FIT-GATE-1

---

## 09-students-16 — Sardor Xolmatov

**Profile.** 21, m. Yangiyoʻl, Toshkent viloyati → 3rd year TATU, Sergeli yotoqxona.
**Money.** Stipendiya 1,100,000 + Yandex Eats bike courier evenings and weekends, 2,200,000 = 3,300,000. He is liquid when others are not, which makes him the corridor's short-term lender: 20,000–50,000, repaid "stipendiya kelganda".
**Device.** iPhone 12, iOS 26.1. Beeline.
**Language.** Oʻzbekcha.
**Replacing.** The Notes app. Eight names, amounts, and dates he stopped updating in March.

### Days 1–30

**Day 1.** Verified immediately. Home screen, glass UI, he likes it — he is one of the nine in this cohort whose phone can even show it.

**Day 4 — first value.** Records three loans in one evening to the three dormmates who are on the app: 30,000, 50,000, 20,000. All accepted within the hour. He is genuinely delighted; this is the first week and he rates it four stars.

**Days 5–12.** He records everything he can. Five more counterparties are Android or unverified (**DEBT-1**). He tries the invite path and gets a share message with no link (**FIT-04**).

**Day 14 — the wall he actually cares about.** Two loans come due. Nothing happens. No push, no badge, no SMS, no email. The due date paints an "overdue" pill **on his own screen** and that is the entire mechanism (**DUE-1**, **EFF-03**, **SCHED-NONE**). He looks for a Remind, Nudge or Chase button on every screen. There is none, in the app or on the server. He cannot improvise one either, because the money thread has no text field (**CHAT-1**).

So he does what he did before: opens Telegram and writes "brat, stipendiya keldimi?".

**Day 17 — the wall that ends it.** Two of the three repay him **in cash, in the corridor, on the way to class**. Neither opens the app afterwards. Sardor goes to mark the loans as repaid and finds **there is no such action** — the Pay affordance only exists on rows where he is the debtor; a receive row's long-press menu offers "Summani nusxalash" and "Ulashish" and nothing else (**FLOW-01**). Only the payer can start a settlement, and only the receiver can confirm one the payer started.

He asks both of them to open the app and record it. One does, four days later. The other never does. **That loan is open on day 30 in an app that says he is owed money he has already been paid.**

**Day 21.** He checks the Activity tab expecting a badge for something waiting on him and finds the count is structurally always zero for a receiver (**PAY-12**, **CASH-INBOX**).

**Day 25.** Realises the app's version of his ledger is now *less* accurate than his Notes list, because Notes was at least honest about being out of date.

**Day 30.** Still installed, no longer trusted.

### Day 7 review — ★★★★☆ (uz)
> Yaxshi ishlangan, chiroyli. 3 kishiga qarz yozdim, hammasi qabul qildi. Boshqalarida android, afsus.

*"Well made, nice looking. I recorded debts for 3 people, all of them accepted. The others have Android, unfortunately."*

### Day 30 review — ★★☆☆☆ (uz)
> Qarz berish uchun yaxshi, qaytarib olish uchun umuman emas. Muddat oʻtdi — hech kim hech narsa demaydi, "eslatish" tugmasi yoʻq. Eng yomoni: menga pulni qoʻlga berishdi, men esa "oldim" deb yozolmayman — faqat qarzdor bosishi kerak, u esa ilovani ochmaydi. Endi ilovada men olgan pulim hali ham qarz boʻlib turibdi. Bu daftardan ham yomonroq, chunki daftarga oʻzim yozardim.

*"Good for lending money, not at all for getting it back. The due date passes — nobody says anything, there's no 'remind' button. Worst of all: they handed me the money in person and I can't write 'received' — only the debtor can press it, and he doesn't open the app. So now money I've already been paid is still sitting there as a debt in the app. This is worse than a notebook, because at least I wrote in the notebook myself."*

### What he did instead
Telegram for chasing. Notes app back in service on day 25, in parallel.

**Frictions:** FLOW-01, DUE-1, EFF-03, SCHED-NONE, CHAT-1, PAY-12, CASH-INBOX, DEBT-1, FIT-04

---

## 09-students-17 — Zilola Mamatqulova

**Profile.** 20, f. Zarafshon, Navoiy viloyati → 2nd year TDIU, yotoqxona but home most weekends. Father works at NGMK (the Navoiy mining combine) and is comfortably paid.
**Money.** Stipendiya 1,100,000 + 2,000,000 from home = 3,100,000. The best-off student in the dorm cohort.
**Device.** iPhone 13, iOS 26.1. Humans.
**Language.** **Русский** (Russian-school in Zarafshon, which is a heavily Russian-speaking company town).
**Replacing.** Nothing. She and her boyfriend Jamshid (same university, 3rd year) argue mildly about who paid for the last taxi roughly once a week.

### Days 1–30

**Day 1 — first value on day one.** Both of them install in the same evening, both verified inside ten minutes, both have each other's numbers in their phonebooks (obviously), both on iPhones. They are, without knowing it, **the exact user this build was built for**: one counterparty, needed one, got one.

**Days 1–30.** Forty-one entries. Cafes (Bon, Chorsu Pyshka, the Evos by the metro), taxis (Yandex Go, split), cinema, a birthday present for his sister they went halves on, groceries. Amounts 8,000–180,000. Direction picker, plain-language sentence naming the other person, COLLECT_ONLY default. **Pair netting on by default** means the running number is always a single net figure, which is exactly the mental model they already had.

**Day 6.** Settles by Click, then records it in the app as a cash payment because **cash is the only payment method the product has** (**PAY-20**). Mildly annoying; they get used to it. She notes the receipt says "Qarz-Qurs did not initiate a bank transfer", which she finds oddly formal but honest.

**Day 11.** He confirms a handover from the pair chat: card with amount, "Ожидает подтверждения получателем" pill, Подтвердить / Оспорить, and the dialog restating the money before it commits. It works. Three more cycles across the month.

**Day 14.** She wants to write "это было такси из аэропорта" on an entry and can't (**CHAT-1**). She puts it in the title.

**Day 20.** Small thing that makes her laugh: the CSV export and some filters label a 1:1 conversation **"Juftlik"** in the Uzbek build — she saw it on Jamshid's phone, which is set to Uzbek. For an actual couple it is accidentally accurate and slightly embarrassing (**LOC-N8**). In Russian it is fine.

**Day 26.** Notices Activity is all under "Неизвестная дата" (**ACT-1**). Does not care much; her ledger is one thread and it is chronological.

**Day 30.** Daily user, would recommend, has recommended (to two friends, one of whom has an Android).

### Day 7 review — ★★★★★ (ru)
> Нам вдвоём очень удобно. Записал — он принял — всё сходится. Никаких споров про такси.

*"For the two of us it's very convenient. I record it — he accepts — everything adds up. No more arguments about taxis."*

### Day 30 review — ★★★★☆ (ru)
> Месяц вдвоём с парнем — 41 запись, ни одной ошибки, само вычитает и показывает одну цифру. Наличные он подтверждает в чате, обнуляется. Минусы: платим друг другу через Click, а приложение знает только наличные, приходится отмечать вручную. И написать сообщение внутри нельзя вообще — только название долга. Подругам советовала, но у половины андроид.

*"A month with my boyfriend — 41 entries, not one error, it subtracts by itself and shows one figure. He confirms cash in the chat and it goes to zero. Minuses: we pay each other by Click and the app only knows cash, so you have to mark it manually. And you can't write a message inside at all — only the debt title. I recommended it to friends, but half of them have Android."*

### What she did instead
Nothing — fully replaced. The only leakage is that the actual money moves through Click and the app records it as cash.

**Frictions:** PAY-20, CHAT-1, LOC-N8, ACT-1, DEBT-1

---

## 09-students-18 — Ulugʻbek Ismoilov

**Profile.** 22, m. Zomin tumani, Jizzax → 4th year TIIAME, yotoqxona. Spent last summer in **Kazan** as a courier.
**Money.** Stipendiya 1,100,000 + his brother Alisher in Kazan (courier, ~90,000 RUB/month) sends ~1,500,000 UZS/month. Ulugʻbek owes Alisher **8,000,000** for half of last year's kontrakt and repays it in irregular chunks.
**Device.** iPhone 12, 128 GB, bought in Kazan at a Svyaznoy last August. iOS 26.0. Beeline.
**Language.** Oʻzbekcha.
**Replacing.** A Telegram thread with his brother where every transfer screenshot lives, and a note on his phone with a running total that he distrusts.

### Days 1–30

**Day 2.** Verified without trouble.

**Day 3 — the reason he installed dies.** He tries to add his brother. Alisher's number is **+7 (Russian)**. Step 1's country code is a fixed grey **"+998"** with no chevron, no tap target and no VoiceOver presence, beside a 9-digit numeric field; the wire value is always `998` + 9 digits (**ONB-10**). His brother — a labour migrant, which is the single largest remittance-tracking segment in this country — **cannot create an account at all.** The one debt Ulugʻbek most wanted a shared, timestamped record of is the one the app structurally cannot hold.

He tries inviting the +7 number anyway. The invite field is also 9 digits behind a fixed +998.

**Days 4–12.** He keeps the app because he likes it and looks for something else to do with it.

**Day 13 — first value, small.** Records 200,000 with a dormmate. Fine.

**Day 16.** Sends Alisher 1,200,000 by Uzcard→Sberbank and wants the screenshot on the record. There is no attach button anywhere in the product — no camera, no gallery, no file field, and no endpoint that would take one; the only camera use in the whole app is MyID liveness (**NO-PHOTO**).

**Day 18.** Wants a monthly repeating entry for the repayment. No recurring, no repeat-last, no template, no duplicate (**EFF-01**). The "Davr" field with its "2026-yil aprel" placeholder looks like it should help and is decorative free text (**EFF-01**).

**Day 24.** Deletes. **Churn day 24.** Not angrily — he simply concluded it does not cover the only account that matters to him.

### Day 7 review — ★★☆☆☆ (uz)
> Akam Rossiyada, raqami +7 — ilova faqat +998 qabul qiladi, boshqa davlat raqamini yozib ham boʻlmaydi. Menga aynan shu qarz uchun kerak edi.

*"My brother is in Russia, his number is +7 — the app only accepts +998, you can't even type another country's number. I needed it for exactly that debt."*

### Day 30 review — ★★☆☆☆ (uz)
> 24-kuni oʻchirdim. Muhojirlar uchun umuman qilinmagan: aka-uka bir-biriga pul yuboradi, biri Rossiyada — uni ilovaga qoʻshib boʻlmaydi, chunki raqami +7. Pul oʻtkazganingizni tasdiqlaydigan skrinshotni ham qoʻyib boʻlmaydi, rasm qoʻyish yoʻq. Har oy bir xil toʻlovni ham takrorlab boʻlmaydi. Telegramda qolgani maʼqul ekan.

*"Deleted it on day 24. It wasn't made for migrants at all: brothers send each other money, one is in Russia — you can't add him to the app because his number is +7. You also can't attach the screenshot that proves you transferred, there's no adding pictures. And you can't repeat the same payment every month. It turns out it's better left in Telegram."*

### What he did instead
The Telegram thread with Alisher, which already has fourteen months of transfer screenshots in it and works on both their phones.

**Frictions:** ONB-10, DEBT-1, FIT-01, NO-PHOTO, EFF-01, EFF-03, FIT-04

---

# Cross-cutting findings for this cohort

## 1. The counterparty wall has two layers, and the ledger only models one

The ledger models **DEBT-1 / FIT-01** ("the counterparty must be a registered Qarz-Qurs user"). For students there is a harder layer underneath it that no finding covers: **the app is iOS-only, and the student dorm is majority Android.** Redmi Note, Infinix Hot, Samsung A-series. Across 18 personas, 104 counterparties were needed and **24 were reachable — 23%**. Roughly half the unreachable ones failed on platform before MyID was ever mentioned.

**Every persona whose ratio was 0 churned, without exception** (07, 08, 10, 11). But coverage is necessary, not sufficient, and the data says so plainly: personas **15 (2 of 3)** and **16 (3 of 8)** had two of the best ratios in the cohort and still finished on two stars, because the relationships existed and then **PAY-B1** (no group cash confirmation) and **FLOW-01** (the creditor cannot record receiving cash) destroyed the value on the other side of them. Coverage decides whether you get to try; the settlement defects decide whether trying was worth it.

## 2. The one loop that closes is the pair loop, and nobody found it deliberately

Two people + both iOS + both verified + both in each other's phonebook = create → send for approval → accept → **automatic netting (NET-1's pair half)** → cash handover → **Confirm in the pair chat** → zero. That is the only money loop in the product that completes end to end, and it is genuinely better than a daftar. The cohort's only 5-star month rating (06) and both of its 4-star month ratings (05, 17) live entirely inside it, and all three of them needed **one** counterparty and got that one.

**Nobody was told netting existed.** Three personas independently described the same moment: opening the chat expecting one number and finding a smaller one, and being pleased. It is the product's best feature and it is undocumented, unlabelled and switched **off** in the scope (groups) where more people would meet it.

## 3. SPLIT-1's blast radius is a function of dorm room size

Because UZS `minorStep` is 100, the equal-split refusal reduces to `major_amount % participant_count == 0`. Every round-thousand soʻm amount is divisible by 2, 4 and 5 — and only one time in three by 3, or by 6.

- **4-person rooms (persona 15) never see the bug at all** and think the splitter works.
- **3-person rooms (persona 02) and 6-person rooms (persona 09)** are refused roughly two attempts in three, after the tap, with an enabled button and a preview that promised the figure with a friendly "≈" (**SPLIT-2**).

Uzbek yotoqxona rooms are typically 3–6 beds. This defect is a coin flip decided by dorm architecture, and it lands hardest on the largest, poorest rooms.

## 4. Frequency, not amount, is what kills it

This cohort transacts in 8,000–50,000 soʻm, many times a week. The per-entry cost is title + amount + direction + Create + "Send for approval" + the other person accepting — and for a custom split, one typed figure per head. A Telegram message costs one line. **At this transaction size the app's input cost exceeds the value of the record**, which is why several personas kept a parallel Telegram ledger rather than switching. There are no quick-amount chips, no repeat-last, no duplicate and no template anywhere (**EFF-01**).

## 5. MyID is survivable for students, but the document assumption is not

Students are the *best* case for MyID in Uzbekistan — most have biometric passports and none of them find a government e-ID inherently sinister. 14 of 18 verified. But three concrete failures recurred:

- **The passport is not in the student's possession.** Dekanats and dorm komendants hold first-years' documents for registration for one to three weeks (personas 01, 15). The app's own copy tells them to have it to hand and offers no way to continue later.
- **Face scan on a worn front camera in a dark dorm room at 23:00** (personas 08, 14, 01). iPhone 8 / XS / 8 Plus, cracked protectors, one fluorescent tube. Nothing on screen suggests light is the variable.
- **Wrong document class** (persona 11). A 19-year-old who has never left the country may hold only an **ID-karta**. The field is a hardcoded `^[A-Z]{2}[0-9]{9}`-shaped regex with a bare "AD1234567" placeholder, **no help text, no "which document?" link, and no support route to ask** (**ONB-10** + **FIT-SUPPORT**).

## 6. The social graph is Telegram usernames, and the app can only read the iOS phonebook

**DEBT-3** is filed as "a registered friend who is not saved in your iOS phonebook is unreachable". For students this is not an edge case, it is the **default**. Persona 02 synced 340 phonebook entries and got 6 matches, while being in daily contact with ~40 classmates — all by @username. Students save phone numbers for family and for people they have actually phoned. The only relationship-creation mechanism in the product reads a data structure this generation barely maintains, and the one directory search that exists (`/users`, name prefix ≥3 chars) is wired **solely to the group member picker** and not to Contacts.

## 7. The creditor has no verbs

Four personas (03, 04, 16, and Nodira again at day 22) hit **FLOW-01** independently and it was the single most bitter complaint in the cohort. Cash comes back across a corridor; the lender cannot record receiving it; only the debtor can start a settlement and only the lender can confirm one the debtor started. Combined with **DUE-1 / EFF-03** (no reminder of any kind, anywhere, ever) and **CHAT-1** (no way to write a message), the lender's entire toolkit is: look at a passive overdue pill, then leave the app and open Telegram.

Persona 16's summary is the finding: *"this is worse than a notebook, because at least I wrote in the notebook myself."*

## 8. Group settlement is 100% broken and every group persona found it within two weeks

**PAY-B1** landed on personas 02, 05, 09, 15 and 13. The payer records cash, the receiver gets *"There is a new update in your account."* in English (**PUSH-GENERIC**, **PAY-6**), taps it, lands in the group chat, and **nothing about the handover renders** because the group timeline is built only from expenses, debts and bundles. There is no surface on which to confirm. Then **PAY-B2** shows the full amount on one screen and "Allaqachon toʻlangan" one tap away, and **PAY-1** deletes the payer's only local record of it after 24 hours.

Every group in this cohort was abandoned by day 27. Every one of them went back to Telegram.

---

# What this cohort actually used instead

| Method | Personas still using it on day 30 |
|---|---|
| **Telegram** (pinned message, group chat, Saved Messages) | 16 of 18 |
| Paper (daftar, exercise book, list on a nail, wardrobe door) | 7 |
| Notes app / Excel / Google Sheets | 4 |
| Splitwise | 2 |
| **Qarz-Qurs as the sole ledger for a relationship** | 2 (personas 06, 17) |
| **Qarz-Qurs in parallel with something else** | 10 |
| Deleted; back to memory or the old method entirely | 6 |

Telegram is not a competitor the product beat or lost to on features. It is **where the counterparties already are, on both platforms, with no identity check, with a text field, with photos, and offline-readable**. Every single friction above is measured against that baseline, and this cohort said so out loud in eleven of the eighteen reviews.
