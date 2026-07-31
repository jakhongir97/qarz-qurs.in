# Cohort 10 — Bozor traders and wholesale credit

_2026-07-31 · HEAD `b3f9bfc` · build 1.0.0 (45) · 19 personas · 30 simulated days_

> **SYNTHETIC PRE-MORTEM — NOT REAL USER RESEARCH.** Every person below is a fictional composite. No one in this file exists, no one was interviewed, and nothing here is a testimonial, a retention forecast, or evidence that anybody likes or dislikes Qarz-Qurs. It is a structured way of asking "what breaks when a Kuyluk wholesaler with 25 retailer accounts tries to replace his daftar with this build."

---

## Simulation premise (read this before any number below)

Three ledger blockers make build 45 literally unusable by anybody, and if simulated at face value all 19 personas produce the same one-line finding ("could not sign in") and this document is worthless:

- **ONB-1** — `POST /auth/verify-otp` returns `{phone, phone_confirmed, phone_confirmation_token, expires_at}`; the client decodes `{token, user}`. 100% of users die at step 2/6 with "Something went wrong."
- **ONB-2** — no SMS integration exists in wepay at all. In production the code is hashed and discarded; nothing is ever sent.
- **ONB-3** — `POST /auth/myid/session` requires `phone_number` and `phone_confirmation_token`; the client has no code to send either. MyID 422s for everyone.

**This simulation assumes those three transport defects are fixed** (OTP delivers, verify returns a session, MyID session posts its required fields). Everything else in the ledger is honoured verbatim — including every *design* decision in onboarding, which is where the real cohort damage happens:

- **ONB-4 / FIT-GATE-1** — MyID is genuinely mandatory. The only `createToken` in wepay sits behind a SUCCEEDED face scan. "Skip for now" is a lie the Welcome screen tells. Personas who refuse biometrics or lack a biometric passport **never get in**, and that is simulated as a hard stop.
- **ONB-5** — the consent card is English-only on an Uzbek phone.
- **ONB-8 / ONB-9 / ONB-14** — unprompted notification alert mid-signup; app lock ON by default and firing the moment you leave the app to look up your passport; permission alerts rendered over a privacy blur.
- **ONB-10** — `+998` hardcoded, `^[A-Z]{2}[0-9]{7}$` passport, `is_resident: true` always.
- **DEBT-1 / FIT-01** — a debt can only ever be recorded against an already-registered, MyID-verified user who then accepts. This is the axis the entire cohort turns on.

Where a persona's outcome depends on the premise, it is flagged. **A real build-45 TestFlight of this cohort would score 19 × 1 star and 0 first values.** Everything below describes the *next* build.

---

## Cohort brief

Chorsu, Kuyluk, Abu Sahiy, Urgut and Qumtepa traders; ulgurji (wholesale) suppliers giving goods on consignment; a container owner with a dozen retailer debtors. High volume, cash, **USD for wholesale and UZS for retail**, weekly settlement cycles, disputes about "how much was that lot". Loud, one-handed phone use while carrying boxes. Amounts 1–500 mln UZS.

## Cohort outcome

| Metric | Result |
|---|---:|
| Personas | 19 |
| Week-7 mean stars | **2.53** |
| Day-30 mean stars | **2.16** |
| Reached first value at all | 11 / 19 (58%) |
| Churned before day 30 | 8 / 19 (42%) |
| Counterparties reachable in-app | **48 / 251 (19%)** |
| Would recommend: yes / maybe / no | 4 / 4 / 11 |
| MyID: verified / refused / failed / not attempted | 16 / 1 / 2 / 0 |

| Stars | Day 7 | Day 30 |
|---:|---:|---:|
| 5 ★★★★★ | 0 | 1 |
| 4 ★★★★☆ | 3 | 3 |
| 3 ★★★☆☆ | 7 | 2 |
| 2 ★★☆☆☆ | 6 | 5 |
| 1 ★☆☆☆☆ | 3 | 8 |

**The shape of the month is a collapse, not a plateau.** Day-7 sentiment is inflated by novelty and by the acceptance-document feature, which every trader in this cohort immediately understood as a digital *tilxat*. By day 30 the arithmetic has caught up: a ledger that holds 19% of your counterparties is not a ledger, it is a second daftar you also have to maintain. Sarvarbek (persona 01) names it exactly: *"yarim daftar"* — half a notebook.

### What the cohort actually wanted, ranked

1. **One place where both sides see the same number.** This is the entire product thesis and the five personas who got it rated 4–5.
2. **A signed record with a date, for the argument that happens in six weeks.** DEBT-1 + ACT-1 + ACT-2 destroy this: the record has no date on the Activity tab, and it disappears entirely once paid.
3. **Weekly cycle automation.** EFF-01: no recurring, no repeat-last, no duplicate. The same 25 consignment lines are retyped from an empty form every Monday.
4. **A photo of the накладная / the lot.** NO-PHOTO. There is no camera button anywhere except the MyID liveness scan.
5. **Collect, not pay.** FLOW-01 is the single most underrated defect for this cohort. Every persona here is structurally a *creditor*, and a creditor cannot record that they received cash. Only the payer can start a settlement. Twelve of nineteen personas hit this and eleven of them described it in almost the same words.

### The five findings that decided this cohort

| Rank | Ledger id | Why it is fatal *here* specifically |
|---|---|---|
| 1 | **DEBT-1 / FIT-01** | 251 counterparties needed, 48 reachable. A wholesaler's debtors are village resellers, mahalla women and kiosk operators — the least likely population in Uzbekistan to complete a government face scan for someone else's notebook. |
| 2 | **FLOW-01** | The creditor cannot record received cash. Weekly settlement is a creditor-initiated act in every one of these businesses. Retailer hands over 12 mln in the container doorway and walks off; the ledger stays open forever. |
| 3 | **NET-01 / NET-N2** | Metal containers at Kuyluk and Abu Sahiy have no signal. Zero caching, zero offline write queue, and a 60-second URLSession default with no cancel (NET-N1). The daftar works in a container; this does not. |
| 4 | **PAY-3 / PAY-9 / DEBT-16** | The cohort brief is *USD for wholesale, UZS for retail* and that is exactly the axis the pay flow is weakest on: the receiver confirms a som figure after dollars changed hands, the 76-code picker on the pair form has no search, and RUB 503s. |
| 5 | **ACT-1 + ACT-2 + NO-PHOTO + CHAT-1** | Together: an undated ledger, with no history after settlement, no photo of the goods, and no way to write "this was the 40-box lot from the 12th". The dispute the product exists to prevent is the one thing it cannot evidence. |

---

# Personas

---

## 10-bozor-traders-01 — Sarvarbek Toshmatov

**41, male · Toshkent shahri (Kuyluk ulgurji bozor) · wholesale grocery supplier, 25 retailer accounts · ~28 000 000 soʻm/oy net**
iPhone 13 (bought used at Malika, 128 GB, 4 GB free) · **iOS 18.6** — never updates, "joy yoʻq" · Ucell, 4G at the gate / nothing inside the container · **Oʻzbekcha**

> *The required Kuyluk wholesaler. If this persona does not succeed, the cohort does not succeed.*

Sarvarbek runs a two-container operation at Kuyluk moving sugar, oil, flour and tea to 25 small doʻkon owners across Tashkent and Toshkent viloyati. Every Monday and Thursday he loads a Damas, the retailer signs nothing, and the amount goes into a 96-page notebook with a rubber band around it. Weekly settlement, Friday. Outstanding at any time: 180–300 mln soʻm across the 25. He has lost roughly 40 mln to disputes and disappearances in three years and thinks about it constantly.

**How he heard:** his nephew, who sells accessories at Abu Sahiy, sent him the App Store link in Telegram with "amaki buni koʻring".
**What he wanted to replace:** the notebook, and specifically the Friday argument that starts "men 8 million bergandim" / "yoʻq, 6".

### Days 1–7

- **D1** — installs at 21:40 at home. Phone reports `ru-UZ`, so the Welcome screen is Russian (**LOC-N16**). He does not notice the grey globe pill top-right for two full screens; he finds it on the phone step by accident while trying to tap the `+998` (**ONB-18**, **ONB-10** — the `+998` has no tap target and no VoiceOver presence). Switches to Oʻzbekcha; the tree re-renders instantly, which he likes.
- **D1** — OTP arrives, six digits, auto-submits on the sixth. Immediately, before step 3 finishes sliding in, iOS asks about notifications over a blurred screen (**ONB-8**, **ONB-14**). He taps "Ruxsat bermang" reflexively, as he does with every app. This will cost him the whole of days 9–30: he never receives a single push and therefore never learns when a retailer accepts a debt or confirms cash.
- **D1** — MyID. Passport is in the container safe. He leaves the app to look for a photo of it in his gallery, comes back, and gets a full-screen **"App Locked"** over an unfinished signup (**ONB-9**). Face ID rescues him but he says "nima bu?" out loud. Ticks an English consent card on an Uzbek screen (**ONB-5**) without reading it. Face scan succeeds first try — good light, new-ish phone.
- **D2** — Contacts sync. 340 numbers uploaded; **4 matches**. Four of 25 retailers already have accounts, all of them the younger ones. He assumed the app would show him all 340 with an "invite" button. It shows four.
- **D2** — Records his first debt with Abror (Sergeli doʻkon), 8 400 000 soʻm. Two taps from the chat to the form. The direction control ("Menga qaytaradi") is clear and he reads the live sentence aloud approvingly. He opens "Koʻproq sozlamalar", sees **Davr** and **Muddat** side by side with no explanation of the difference (**DEBT-17**), types "avgust" into Davr and picks a Friday for Muddat. Taps Create → *"Qoralama sifatida saqlandi"* → *"Tasdiqlashga yuborish"*. Abror accepts within the hour. **This moment is the entire positive case for the product** and Sarvarbek is genuinely delighted.
- **D3** — Tries to record the same lot structure for the other three. There is no duplicate, no repeat, no template (**EFF-01**). Four fields per debt, from empty, every time. He also finds no note field (**DEBT-9**) — the title is the only place "40 quti yogʻ + 12 qop shakar" can live, and it has no length cap so his 190-character attempt is refused by the server on submit (**DEBT-19**).
- **D4** — Tries to invite the other 21. Contacts → "Invite a Friend" → types a number → "Prepare Invitation" → shares an install message with **no link in it** (**FIT-04**, **DEBT-20**). Two of the 21 numbers return 409 because they already have accounts he cannot reach — they are not in his phonebook under the right number (**DEBT-3**: "This person already has an account. Add them from your contacts." with no add-by-number anywhere).
- **D5** — In the container. No signal. Opens the app to check what Abror owes and gets grey redacted blocks then *"Internet aloqasi yoʻq"* (**NET-N2**, **NET-01**). Nothing is cached. He reaches for the notebook, which is 40 cm away and works.
- **D6** — Friday settlement. Abror hands him 8 400 000 in a plastic bag at the container door. Sarvarbek opens the app to mark it paid and **there is no way to do it** (**FLOW-01**). The row he is owed money on offers only "Copy amount" and "Share" on long-press. He has to stand there and ask Abror to open the app and record the payment himself, which Abror does, badly, on a phone with 3% battery. Then Sarvarbek has to confirm it. Four taps and two minutes with a queue of Damas drivers behind him.
- **D7** — Six retailers on the app now (two more installed after he pushed). 19 still on paper.

**Day-7 review — 3★ (uz)**

> "ishlaydi, lekin faqat 6 ta mijozim bor bunda. qolgani daftarda. ikki joyda yozyapman hozir"

> *"It works, but only 6 of my customers are on it. The rest are in the notebook. Right now I'm writing in two places."*

### Days 8–30

- **D9** — Discovers **ACT-1**. The whole Activity tab sits under one bold heading: **"Nomaʼlum sana"** — Unknown date. Every row he has. For a man whose entire dispute-resolution method is "qaysi kuni edi?", a ledger that has no dates is not a ledger. He pulls to refresh four times thinking it will load.
- **D11** — Mistypes 5 400 000 as 54 000 000 on a group expense while carrying a box one-handed. **EDIT-1**: no edit, no cancel, no void, and delete only while it is still an untouched draft he created. He finalized it. The wrong figure sits in the thread permanently and the retailer is asked to swear to it. He has to phone the man and ask him to reject.
- **D13** — Tries to build a group for his four Sergeli retailers so he can see them together. Creates it, then finds he cannot rename it, cannot remove the wrong person he added, and cannot use it for what he wants anyway: **DEBT-5 / FIT-03** hardcodes every group debt as owed *to the creator*, which is fine, but **GRP-1** means the person he added by mistyped phone search is in there forever.
- **D14** — Group chat is slow to open. Fourteen sequential round trips before anything renders (**PERF-1**). On container 3G it is 40 seconds of skeleton.
- **D17** — Abror pays 6 000 000 against a 12 000 000 lot. The partial works and allocates oldest-first, which Sarvarbek likes. But **ACT-2**: when a lot fully settles it disappears from Activity, from Home and from both balance lists entirely. There is no history and no receipt list. His notebook keeps the closed lines; the app deletes them from his view.
- **D19** — Two retailers stop opening the app. Their debts sit open. He has no way to nudge them: **DUE-1 / EFF-03** — no reminder, no nudge, no chase, no scheduled job, no local notification, and no Remind button. The due date paints a pill on *his* screen and that is the entire mechanism. **CHAT-1** means he cannot even type "birodar, juma kuni" into the thread. He goes to Telegram.
- **D22** — Wants to give his brother, who works the second container, a view of the ledger. There is no second-user, no read-only, no staff role. Not in the ledger, not in the app.
- **D26** — Exports the CSV from Activity. Opens it on his laptop. Every row's date column is derived from a due date or blank, the amounts are in wire form, and it is his 6 app-retailers only. He closes it.
- **D30** — Still installed. Still logging the 6. Still keeping the notebook for all 25, because a notebook with 25 in it beats a notebook with 19 in it plus an app with 6.

**Day-30 review — 2★ (uz)**

> "gʻoya yaxshi. lekin mijozim ilovaga kirmasa men uni yoza olmayman. 25 tadan 6 tasi kirdi, endi men yarim daftar va yarim ilova bilan ishlayapman — bu daftardan yomonroq. yana: pul olganimni oʻzim belgilay olmayman, mijoz kiritishi kerak. bozorda hech kim buni qilmaydi. va faoliyat boʻlimida hamma narsa «nomaʼlum sana» deb turadi, qaysi kuni ekanini koʻrsatmaydi. daftarimda sana bor."

> *"The idea is good. But if my customer isn't in the app I can't record him. 6 of 25 joined, so now I'm working with half a notebook and half an app — that is worse than the notebook. Also: I can't mark that I received money myself, the customer has to enter it. Nobody at the bozor will do that. And in the activity section everything says 'unknown date', it doesn't show which day. My notebook has dates."*

**What he did instead:** kept the 96-page notebook as the master record for all 25; used a Telegram group with photos of the loading list for the four biggest accounts; used Qarz-Qurs for the six young retailers as a secondary confirmation because the acceptance step genuinely stopped two arguments.

---

## 10-bozor-traders-02 — Gulnora Yoʻldosheva

**53, female · Toshkent shahri (Chorsu, ziravor va quruq meva qatori) · spice and dried-fruit row trader, ~30 mahalla customers on credit · ~6 500 000 soʻm/oy**
iPhone 8 (used, from Mega Planet, 64 GB, 900 MB free) · **iOS 16.7.10 — cannot run iOS 26, never sees the glass UI at all** · Ucell 4G · **Oʻzbekcha (reads Cyrillic much faster than Latin)**

Gulnora sells saffron, zira, turmeric and dried apricots from a fixed counter at Chorsu. Her credit book is small-ticket and high-frequency: 40 000 to 900 000 soʻm, to women from her mahalla and to two restaurant cooks, settled "oyning oxirida". Total outstanding rarely above 9 mln. She has kept the same kind of notebook for 22 years and she is fast with it.

**How she heard:** her daughter-in-law, a nurse, installed it and showed her.
**What she wanted to replace:** nothing, really. She wanted to stop losing the notebook, which she has done twice.

### Days 1–9

- **D1** — Her daughter-in-law does the install and the phone step. Language pill found immediately (the daughter-in-law knows to look). Uzbek Latin on screen; Gulnora reads it slowly and with visible effort. She would have preferred Cyrillic, which the app does not offer in any language.
- **D1** — MyID. She has a biometric passport (obtained for a 2023 umra trip). The face scan runs in her flat under a single warm bulb on an iPhone 8 front camera. **Fails twice.** The third attempt at the window in daylight succeeds on D2. She is frightened by it and asks her daughter-in-law three times whether "davlat" will now see her sales.
- **D2** — Verified. Lands on Home. Zero balance hero, and the Chats tab is a single card. She taps "Qarz yozib qoʻyish" and it opens a person picker containing **nobody**.
- **D3** — Contacts sync. 210 numbers, **0 matches**. Not one of her thirty customers has a Qarz-Qurs account. **DEBT-1** is total: there is no free-text name, no placeholder person, no unsent IOU. She literally cannot type "Mavluda opa — 180 000".
- **D4** — Asks two regular customers at the counter to install it. Both say yes to be polite. Neither does. One asks whether she will need her passport, and when Gulnora says yes, the woman laughs.
- **D5** — Tries "Invite a Friend" for four numbers. Gets an install message with no link, containing her own phone number, which she then has to forward manually one by one (**FIT-04**).
- **D6** — Her daughter-in-law installs on her own phone so Gulnora has at least one counterparty. They record a fake 50 000 debt to see how it works. It works. Gulnora is unimpressed by a ledger with one imaginary line in it.
- **D7** — Storage warning. The app is 180 MB and her phone has 900 MB free; she deletes photos of her grandchildren to keep it. She notices this and resents it.

**Day-7 review — 2★ (uz)**

> "mijozlarimning hech biri bunda yoʻq. pasport bilan yuzni skanerlash kerak ekan — bozordagi ayollar buni qilmaydi. men shunchaki qarz yozmoqchi edim"

> *"None of my customers are on it. It turns out you need a passport and a face scan — the women at the bozor won't do that. I just wanted to write down a debt."*

- **D9** — Uninstalls, to get the storage back. Tells three neighbouring counters not to bother.

**Day-30 review — 1★ (uz)**

> "oʻchirib tashladim. odam yozolmaysan, faqat ilovaga kirgan odamni yozasan. men 30 ta mijozimni yoza olmadim. daftarim tekin va u har doim ishlaydi"

> *"I deleted it. You can't write down a person, only a person who's in the app. I couldn't write down my 30 customers. My notebook is free and it always works."*

**What she did instead:** bought a second notebook and started keeping a duplicate at home so that losing one costs less. **This is what "solving" her actual problem looked like and it cost 12 000 soʻm.**

---

## 10-bozor-traders-03 — Jasurbek Abdullayev

**29, male · Toshkent shahri (Abu Sahiy) · phone-accessory wholesale to 9 kiosk operators · ~14 000 000 soʻm/oy**
iPhone 15 · **iOS 26.0 — one of the few personas who sees the glass UI** · Beeline 4G · **Oʻzbekcha**

Jasurbek buys cases, cables, glass and power banks by the box from a Chinese importer and pushes them out to nine kiosk operators around Sergeli and Chilonzor, all aged 22–34, all of whom he already coordinates with in a Telegram group called "ABU SAHIY 🔌". Consignment: they take stock, sell, settle every Saturday. Lots 2–18 mln soʻm. His counterparty population is the single most app-friendly group in this entire cohort and he is the best-case test.

**How he heard:** saw it on a Telegram channel about Uzbek startups.
**What he wanted to replace:** the Telegram group, which works but scrolls away and has no totals.

### Days 1–7

- **D1** — Straight through onboarding in under four minutes. Notification permission granted (he grants everything). MyID face scan first try. He notices the glass pills and likes them.
- **D1** — Posts the App Store link in "ABU SAHIY 🔌" with "hammamiz oʻrnatamiz, shanba kuni sinab koʻramiz". Six of nine install within 48 hours. Two more by D9. **Eight of nine — the highest counterparty conversion in the cohort, and it took a pre-existing group chat, a young population, and personal authority to get there.**
- **D2** — Records four consignment lots. The form is fast for him. He immediately understands "Menga qaytaradi" and leaves the mode on "Faqat yigʻish". He does open "Aniq toʻlash" once out of curiosity, reads the caption, and closes it — **DEBT-6** did not catch him only because he reads captions, which most of this cohort does not.
- **D4** — **First real value.** Sardor disputes a lot: "men 3.2 olganman, 4.1 emas". Jasurbek opens the thread and shows him the accepted record with Sardor's own acceptance on it. Argument over in 20 seconds. He describes this to two other traders the same day.
- **D5** — Saturday settlement. Three of six pay in cash at his container. Because his counterparties are young and engaged, **FLOW-01 does not bite him**: they each open the app and record the handover themselves while standing in front of him, and he confirms. This is the designed choreography and it is the only cohort persona for whom it happens naturally.
- **D6** — Notices there is no way to attach a photo of the box list (**NO-PHOTO**). He keeps posting those in Telegram.

**Day-7 review — 4★ (uz)**

> "juda udobno. mijozlar oʻzi tasdiqlaydi, keyin bahslashib boʻlmaydi. rasm qoʻshish yoʻqligi yomon, nakladnoyni telegramga tashlashda davom etyapman"

> *"Very convenient. The customers confirm it themselves, then there's nothing to argue about. Not being able to add a photo is bad, I'm still throwing the delivery note into Telegram."*

### Days 8–30

- **D10** — Hits **ACT-1**. "Nomaʼlum sana" over everything. He is young enough to assume it is a bug and reports it in the Telegram channel he found the app in.
- **D12** — A lot settles fully and vanishes (**ACT-2**). He searches for it, cannot find it, and concludes he must have deleted something.
- **D15** — Wants to bundle four small expenses from a shared van rental. Gets 9 taps into the bundle flow and hits **BUNDLE-3**: two of the four already have a payment against them and are permanently ineligible. The bundle sits empty.
- **D18** — Adds a new kiosk operator, Ozoda, by directory phone search into a group. She is ACTIVE immediately with no consent step (**DEBT-14**). She messages him annoyed that a group appeared on her phone.
- **D21** — Lock-screen push: *"Sardor Yusupov created a debt."* in English on his Uzbek phone (**PUSH-LANG**, **ACT-2 / PUSH-N1**). He does not care personally — he reads English — but he mentions it.
- **D24** — Cash confirmation from Ozoda in a *group* rather than a pair. He records the handover, she gets a push reading **"There is a new update in your account."** (**PUSH-GENERIC**), opens the group, and **there is nothing there to confirm** (**PAY-B1**). The group timeline is built from expenses, debts and bundles only. They give up and redo it as a 1:1.
- **D30** — Still using it, for the eight. Weekly cycle now runs half in the app and half in Telegram.

**Day-30 review — 4★ (uz)**

> "bir oy ishlatdim, mijozlarim bilan bahs kamaydi — bu asosiysi. lekin: rasm qoʻshib boʻlmaydi, toʻlangan qarz butunlay yoʻqoladi (tarix yoʻq!), va faoliyatda sana koʻrsatilmaydi, hammasi «nomaʼlum sana». guruhda naqd pulni tasdiqlash umuman ishlamadi, 1 na 1 chatda qildik. shu uchtasini tuzatsangiz 5 yulduz"

> *"Used it for a month, arguments with my customers went down — that's the main thing. But: you can't add a photo, a paid debt disappears completely (no history!), and activity doesn't show the date, everything is 'unknown date'. Confirming cash in a group didn't work at all, we did it in a 1-on-1 chat. Fix those three and it's 5 stars."*

**What he did instead:** kept "ABU SAHIY 🔌" on Telegram for photos, box lists and chatter; used Qarz-Qurs as the numbers-of-record layer on top of it. **This split — Telegram for evidence, Qarz-Qurs for the number — is the realistic best case for this cohort and it still leaves the app half a product.**

---

## 10-bozor-traders-04 — Dilnoza Raximova

**36, female · Samarqand viloyati (Urgut bozori) · atlas/adras and household textile; buys wholesale from Margʻilon, consigns to 12 village resellers · ~9 000 000 soʻm/oy**
iPhone XR (used, 64 GB) · **iOS 18.6 (device maximum — A12, no iOS 26)** · Uzmobile, 4G at the bozor / 3G in the villages · **Oʻzbekcha**

Dilnoza's model is the classic Urgut one: she takes bolts of fabric on credit from a Margʻilon supplier, sells retail at her Urgut stall, and puts 300 000–4 000 000 soʻm of stock at a time into the hands of twelve women who resell in Ishtixon, Payariq and the surrounding qishloqs. They settle when they sell. She is a creditor twelve times over and a debtor once.

### Days 1–11

- **D1** — Russian on first launch (**LOC-N16**), finds the globe on the second screen. MyID verified on D2 after one retry.
- **D3** — Contacts sync: **1 match**, her own sister. Her twelve resellers are 40–60-year-old village women, roughly half on Android and half on button phones. **DEBT-1** removes eleven of the twelve immediately, permanently, and with no workaround the app offers.
- **D4** — Tries to record what she *owes* the Margʻilon supplier — the one debt where she is the debtor and the one she most wants tracked. The supplier is not on the app either. She cannot open a pair, so she cannot record it. (**DEBT-1**, and **DEBT-13** would have made it a self-signed IOU even if she could.)
- **D6** — Asks two resellers in person. One has an iPhone 7 that will not run the app; the other has no biometric passport and does not intend to get one.
- **D9** — Her sister-in-law and one younger reseller (Nigina, 27) install. She now has 2 of 12.
- **D11** — **First value, narrow:** she records a 3 800 000 soʻm consignment to Nigina, Nigina accepts, and three weeks later there is no argument about it. That is one clean line out of twelve.

**Day-7 review — 2★ (uz)**

> "qishloqdagi ayollar bunga kirmaydi. pasport, yuz skaneri... yoʻq. faqat singlim bilan ishlatyapman"

> *"The village women won't join this. Passport, face scanner... no. I'm only using it with my sister."*

### Days 12–30

- **D14** — Tries the Urgut→Margʻilon side in USD out of habit; the fabric supplier quotes in dollars. The pair currency picker turns into a **76-row unsearchable pull-down** (**DEBT-16**) once `/enums` lands. She scrolls past AED, AFN, ALL, AMD... and gives up, leaving it in soʻm at a rate she guesses.
- **D17** — Nigina sells the lot and hands over 3 800 000 in cash at the stall. Dilnoza tries to mark it received. **FLOW-01**: nothing on a receive row does that. Nigina has to do it on her own phone, in the middle of a market aisle, and then Dilnoza confirms. It works but it takes both of them.
- **D20** — Realises there is no reminder of any kind (**DUE-1 / EFF-03**). Her whole business is "when will she sell it?" and the app has nothing to say about it.
- **D23** — Tries to add a note describing which bolt went out. No note field (**DEBT-9**); the title is all there is, and no photo (**NO-PHOTO**).
- **D30** — Still installed, still 2 of 12, still a notebook for the rest.

**Day-30 review — 2★ (uz)**

> "12 ta ayolim bor, ikkitasi ilovada. qolgani daftarda qoladi. ilova yomon emas, lekin bozor uchun emas — hamma odamning pasporti va yangi telefoni boʻlishi kerak deb oʻylaydi. matoni dollarda olaman, valyutani tanlash uchun 70 ta pul roʻyxatini aylantirish kerak, qidiruv yoʻq"

> *"I have 12 women, two are in the app. The rest stay in the notebook. The app isn't bad, but it's not for the bozor — it assumes everyone has a passport and a new phone. I buy fabric in dollars, and to pick the currency you have to scroll a list of 70 currencies, there's no search."*

**What she did instead:** notebook for eleven, Qarz-Qurs for Nigina, and a Telegram voice message to the Margʻilon supplier every time a payment goes out.

---

## 10-bozor-traders-05 — Oybek Nurmatov

**47, male · Fargʻona viloyati (Qumtepa bozori, Margʻilon) · textile wholesale, USD-denominated lots to 9 regional buyers · ~22 000 000 soʻm/oy equivalent**
iPhone 12 (used, 128 GB) · **iOS 17.6.1 — refuses updates, "yangilanish telefonni sekinlashtiradi"** · Mobiuz 4G · **Oʻzbekcha**

Qumtepa is the biggest textile bazaar in the Fargʻona valley and Oybek's lots go out at $2 000–$14 000 apiece to buyers in Andijon, Namangan, Qoʻqon and two in Tashkent. He prices in dollars, collects in dollars, and converts to soʻm only when he needs to. **He is the cohort's purest cross-currency test and he fails it comprehensively.**

### Days 1–16

- **D1–2** — Onboards cleanly. MyID verified. Notification permission granted.
- **D3** — Contacts sync: **1 match** (a Tashkent buyer's son). He personally calls four buyers and asks them to install; one does, on D6.
- **D5** — Records his first USD lot: $6 200 to Shuhrat. To pick USD he expands "Koʻproq sozlamalar" and gets the 76-row unsearchable menu (**DEBT-16**). He finds USD after four scrolls and notes that the group form his cousin showed him had a *searchable* sheet for the same list.
- **D8** — Shuhrat pays $4 000 in cash in a Qoʻqon car park. Shuhrat records the handover. The confirm dialog on Oybek's phone reads **"Only confirm after receiving 50 800 000 soʻm in cash."** — a som figure, for dollars that changed hands, with **no tender amount, no tender currency and no rate anywhere on the wire or the screen** (**PAY-3**). Oybek is holding forty $100 bills and being asked to swear to a soʻm number he did not agree to and cannot check. He phones Shuhrat and they argue about which rate the app used.
- **D9** — Tries to work out the rate. The review card would have shown "1 USD = 12 700 UZS" but he is on the *receiving* side and never saw a review card. He also finds "FX kursi" on a later screen and does not know what FX means (**PAY-19 / LOC-N9**).
- **D11** — A Russian buyer wants to settle in roubles. He selects RUB in the pay currency. **503: "Ayirboshlash kursi hozir mavjud emas"** with no hint that a different currency would work (**PAY-9** — the picker offers 76 codes and the FX fallback covers exactly one).
- **D13** — Home shows him one converted soʻm figure for a mixed USD/UZS position with no per-currency breakdown and no "≈" (**BAL-1**). He does not trust it and stops looking at it.
- **D14** — Sorts his balance list by amount. A 900 000 soʻm retail line sits above a $9 000 lot because the comparator uses raw minor units (**ACT-3**). He notices, because he knows his own numbers, and it is the moment he decides the app cannot count.
- **D16** — Uninstalls.

**Day-7 review — 2★ (uz)**

> "dollarda ishlayman. valyuta roʻyxatida 70 ta pul bor, qidiruv yoʻq. rubl tanlasam xato beradi"

> *"I work in dollars. The currency list has 70 currencies and no search. If I pick roubles it gives an error."*

**Day-30 review — 1★ (uz)**

> "dollarda savdo qiladiganlar uchun emas. mijoz menga 4000 dollar berdi, ilova mendan «50 800 000 soʻm oldingizmi» deb soʻradi — qaysi kurs bilan, qachon, koʻrsatmaydi. summa boʻyicha saralasa 900 minglik qarz 9000 dollarlik qarzdan yuqorida turadi. ishonib boʻlmaydi. oʻchirdim"

> *"Not for people who trade in dollars. My customer gave me $4 000 and the app asked me 'did you receive 50 800 000 soʻm' — at which rate, when, it doesn't show. If you sort by amount, a 900-thousand debt sits above a $9 000 debt. You can't trust it. Deleted."*

**What he did instead:** went back to a dollar column and a soʻm column in a squared exercise book, and a Telegram message with the rate written in it for each settlement.

---

## 10-bozor-traders-06 — Rustam Qodirov

**38, male · Toshkent viloyati (lives Yangiyoʻl, container at Kuyluk) · container owner, 12 retailer debtors · ~35 000 000 soʻm/oy**
iPhone 12 Pro · **iOS 26.0** · Beeline 4G · **Русский** (Russian-schooled, speaks Uzbek at home)

> *The required container owner with a dozen retailer debtors.*

Rustam owns the container rather than working it — a hired man runs the counter and Rustam handles the money, the supply and the debts. Twelve retailers, mixed Tashkent city and viloyat, outstanding 90–160 mln soʻm. He is the most "businesslike" persona in the cohort: he already uses Excel at home and he is the one most attracted by the acceptance document.

### Days 1–7

- **D1** — Phone is `ru-RU`; app opens in Russian and stays there, which suits him. Onboarding clean. MyID verified.
- **D2** — Contacts sync: **3 matches**. He calls the other nine personally and gets one more on D5 by telling him it is "как расписка" — like a receipt.
- **D3** — Reads the acceptance document properly, which almost nobody in this cohort does. He is impressed: versioned text, a hash, a timestamp, the accepting user. **This is the single strongest product feature for this cohort and it is real** — the server does store an acceptance snapshot with content hash, IP, device and locale.
- **D4** — Then finds **LEGAL-CLAIM's** actual shape. The "Recorded with legal evidence" caption appears on his *group* items and not on his *1:1* debts, and the difference is never disclosed on either form (**DEBT-10**: the group path hardcodes legalization on; the pair path defaults off). His serious two-party 40 mln loan has the weaker record and his casual group split has the stronger one. He cannot change either, and none of the stored evidence is displayable, downloadable or shareable.
- **D5** — **First value:** a 22 mln consignment to Behruz recorded, accepted, and later paid without dispute.
- **D6** — Tries to record a debt in **REPAY_EXACT** because "Вернуть точно" sounded like what a normal loan does. Reads the caption underneath, realises it means the *collector* has to hand the same sum back, and switches away (**DEBT-6** — he escaped because he reads; two other personas in this cohort did not).

**Day-7 review — 3★ (ru)**

> "идея хорошая, расписка с подписью — это то что нужно на базаре. но из 12 моих клиентов только 4 установили. остальные и не будут, там паспорт и скан лица"

> *"Good idea, a signed receipt is exactly what's needed at the bozor. But only 4 of my 12 customers installed it. The rest won't — there's a passport and a face scan involved."*

### Days 8–30

- **D10** — Weekly collection day. His hired man collects cash at the container; Rustam is not there. **FLOW-01**: neither of them can record a receipt. Only the payer can start it, and there is no staff account, no second user and no delegate role anywhere in the product.
- **D13** — Behruz pays 22 mln, it confirms, and the line vanishes from every list (**ACT-2**). Rustam, who thinks in Excel, expects a paid row with a date. There is none, and the server's own `/{scope}/expenses/{expense}/payments` route is never called by the client (**PAY-18**).
- **D16** — Tries the CSV export to reconcile against Excel. Gets 12 columns, amounts in wire form, and — because of **ACT-1** — no meaningful creation date on any row. He builds the reconciliation by hand and stops exporting.
- **D19** — Sets due dates on all four app-debts. Two pass. Nothing happens (**DUE-1 / EFF-03**). No push, no badge, no SMS, no email, no Remind button, and no way to write a message in the thread (**CHAT-1**).
- **D22** — One retailer stops responding entirely. Rustam discovers he cannot block or report anyone (**FIT-BLOCK**) and — more relevantly — that if this debt is never settled he will not be able to delete his account either (**FIT-DEL**). He finds this funny and then does not find it funny.
- **D25** — Tries to add his brother as a witness to a large loan. There is no witness role; a group has exactly two roles and both are participants (**NO-WITNESS**). Adding him would put him in the split maths.
- **D30** — Still installed, four of twelve, used mainly for the acceptance record on the two largest accounts.

**Day-30 review — 2★ (ru)**

> "месяц пользовался. что реально работает — подписанное согласие на долг, это сильная вещь. что не работает — почти всё остальное для торговли: я как кредитор не могу отметить что получил наличные, это может сделать только должник со своего телефона. напоминаний нет вообще. закрытый долг исчезает без следа, истории нет. и 8 из 12 клиентов просто никогда сюда не зайдут. пока это записная книжка на четверых"

> *"Used it for a month. What really works — the signed consent to a debt, that's a strong thing. What doesn't work is almost everything else for trading: as a creditor I can't mark that I received cash, only the debtor can do it from his phone. There are no reminders at all. A closed debt disappears without a trace, there's no history. And 8 of my 12 customers will simply never come in here. For now it's a notebook for four people."*

**What he did instead:** Excel at home stayed the master ledger; Qarz-Qurs became the "signature layer" for the two accounts big enough to justify it.

---

## 10-bozor-traders-07 — Shahnoza Ismoilova

**31, female · Andijon (Eski shahar bozori) · cosmetics and household goods; takes stock on consignment from one Tashkent wholesaler · ~7 000 000 soʻm/oy**
iPhone 11 (used) · **iOS 18.5** · Ucell 4G · **Oʻzbekcha**

Shahnoza is on the *debtor* side of wholesale credit — the mirror of most of this cohort. She takes 6–14 mln soʻm of stock at a time from a Tashkent supplier she has never met in person (they deal entirely by phone and Telegram), plus small credit from two local suppliers. She wants to track **what she owes**, because she has twice paid the same invoice twice.

### Days 1–11

- **D1** — Clean onboarding. MyID verified on the second face-scan attempt.
- **D2** — She goes looking for the thing she came for: a place to write "Toshkent aka — 11 400 000". There is no such place. Home's "+" opens a person picker with nothing in it, and "Someone else" leads to Contacts, which contains only phonebook numbers that matched a registered account (**DEBT-1**, **ONB-16**).
- **D3** — Contacts sync: **0 matches**. Her supplier is a 55-year-old man in Tashkent who deals in cash and Telegram voice notes and will not be face-scanning anything.
- **D4** — Calls him and asks. He says "nima kerak menga?" and that is the end of it.
- **D5** — Tries the invite path. Gets a message with no link (**FIT-04**). Sends it anyway. Nothing.
- **D7** — Tries "Enter Invite Code" in case he sends one back. Two live, chevroned rows into a server stub that always returns no inviter (**DEBT-2**). The footer already says codes cannot be redeemed; the row is still tappable.
- **D9** — Installs it on her husband's phone so she has one counterparty and records her supplier debt against *him* as a placeholder. Then realises this puts a real 11 400 000 soʻm obligation on her husband's ledger, with an acceptance document he has to sign, for a debt he does not owe. She deletes the draft. **The app has no concept of a private, one-sided note and offers no way to fake one safely.**
- **D11** — Stops opening it.

**Day-7 review — 2★ (uz)**

> "men kimga qarzdorligimni yozmoqchi edim. yozib boʻlmaydi — u odam ham ilovada boʻlishi kerak ekan. mening yetkazib beruvchim 55 yoshda, u hech qachon yuzini skanerlamaydi"

> *"I wanted to write down who I owe. You can't — it turns out that person also has to be in the app. My supplier is 55, he will never scan his face."*

**Day-30 review — 1★ (uz)**

> "oddiy narsa: «men falonchiga 11 mln qarzdorman» deb yozish. ilova buni qila olmaydi. ikkinchi tomon roʻyxatdan oʻtib, pasport bilan tasdiqlanib, keyin qabul qilishi kerak. bozorda bunday boʻlmaydi"

> *"A simple thing: writing 'I owe so-and-so 11 million'. The app cannot do it. The other side has to register, verify with a passport, and then accept. That's not how it works at the bozor."*

**What she did instead:** started a Telegram "Saved Messages" thread where she posts a photo of every invoice and a running total. **This is a strictly better product for her need than Qarz-Qurs and it costs nothing.**

---

## 10-bozor-traders-08 — Alisher Xolmatov

**58, male · Buxoro (Kolxoz bozori, goʻsht qatori) · qassob giving credit to ~22 regulars · ~8 000 000 soʻm/oy**
iPhone X (used, from his son) · **iOS 16.7.10 — no iOS 26** · Uzmobile 4G · **Oʻzbekcha (reads Cyrillic; Latin is slow and unpleasant)**

Alisher has sold meat at the same spot for 26 years. Credit is small and constant: 80 000–600 000 soʻm to 22 regulars, settled on payday. His notebook has a page per family, going back years, and it is genuinely a social document.

### Days 1–3

- **D1** — His son installs it and hands the phone back. Russian first launch; the son switches it to Uzbek. Alisher reads the Latin slowly.
- **D1** — Phone step fine. OTP fine. **MyID.** He has an old-style (non-biometric) passport. He has never travelled and never needed one. He types his passport series and number, which matches the two-letters-seven-digits format the app demands (**ONB-10**), and the field goes green. He ticks the English consent card he cannot read (**ONB-5**). He taps Continue.
- **D2** — MyID cannot find a biometric record for him. He retries three times, each time being told to check his details, which are correct. The terminal card eventually tells him **"Trying again won't change this. Use a different number or contact support."** — and the app contains **no support email, no phone, no Telegram handle and no help row anywhere** (**ONB-15**, **FIT-SUPPORT**). The one button is "Close". This fires during onboarding, so Profile does not even exist yet to look in.
- **D3** — His son tries once on his behalf, confirms it will not work without a new biometric passport (a state service appointment, a fee, and a trip), and deletes the app.

**Day-7 review — 1★ (uz)**

> "biometrik pasportim yoʻq. ilova ichkariga qoʻymadi. «qoʻllab-quvvatlash xizmatiga murojaat qiling» deydi, lekin qayerga murojaat qilishni yozmagan"

> *"I don't have a biometric passport. The app wouldn't let me in. It says 'contact support' but it doesn't say where to contact."*

**Day-30 review — 1★ (uz)**

> "26 yildan beri daftar yuritaman. ilova meni tanimadi va ichkariga qoʻymadi. tamom"

> *"I've kept a notebook for 26 years. The app didn't recognise me and didn't let me in. That's it."*

**What he did instead:** the notebook, unchanged. His son now photographs the pages once a month, which was his son's idea and not the app's.

---

## 10-bozor-traders-09 — Bekzod Ergashev

**26, male · Namangan (Chorsu bozori, avtoehtiyot qismlar qatori) · auto-parts trader, credit to ~15 mechanics and small shops · ~11 000 000 soʻm/oy**
iPhone 13 (used) · **iOS 26.0** · Humans (cheapest data plan, watches every megabyte) · **Oʻzbekcha**

Bekzod sells filters, pads, belts and bulbs to fifteen garages and roadside shops around Namangan. Amounts 300 000–6 000 000, settled fortnightly. His counterparties are mechanics aged 25–50 — more app-capable than Gulnora's mahalla women, much less than Jasurbek's Abu Sahiy kiosk operators.

### Days 1–8

- **D1–2** — Onboarding clean; MyID verified. Grants notifications.
- **D3** — Contacts sync: **2 matches**. He pushes it in his own Telegram group and gets to **5 of 15** by D8, all of them the younger mechanics.
- **D5** — His shop is in the basement level of the parts row. **No signal.** He opens the app there four times over three days and gets redacted grey blocks then an error card every time (**NET-N2**). Worse: on the marginal 3G at the stairwell the request neither succeeds nor fails — the button greys, spins for the **full 60 seconds** with no cancel and no way out (**NET-N1**). He force-quits twice.
- **D6** — Data usage. He notices the app hitting the network on every Activity appearance and on every pull-to-refresh; **PAY-13** means one of those calls is a guaranteed 404 against a route wepay does not serve, on every single visit, forever. He cannot see this, but he can see his data counter, and on a Humans plan he cares.
- **D8** — **First value:** a 4.2 mln parts debt to a garage owner, accepted, settled two weeks later cleanly.

**Day-7 review — 3★ (uz)**

> "normalniy ilova, lekin podvalda internet yoʻq va hech narsa ochilmaydi. offline ishlamaydi umuman. daftar podvalda ham ishlaydi 😄"

> *"Normal app, but there's no internet in the basement and nothing opens. It doesn't work offline at all. A notebook works in the basement too 😄"*

### Days 9–30

- **D12** — Types a fortnightly repeat by hand for the fifth time. **EFF-01**: no recurring, no repeat-last, no duplicate, no template. He asks in a Telegram group whether he is missing a button. He is not.
- **D14** — Uses **Davr** for "avgust 1-yarim", then discovers nothing reads it, groups by it, filters on it or sorts on it (**EXP-3 / EFF-01**). It is a decorative string.
- **D17** — A mechanic disputes a filter lot. Bekzod wants to send the invoice photo in-thread. **NO-PHOTO**, **CHAT-1**. Back to Telegram.
- **D20** — Discovers that with realtime off in both build configurations (**REALTIME-OFF / PUSH-N4**), a debt he records while sitting next to a mechanic does not appear on the mechanic's open screen at all until one of them pulls to refresh. Both of them stare at two phones.
- **D26** — Notices the mixed Uzbek: "Toʻlov uchun elementlar yoʻq" (**LOC-N4** — "element" reads as a chemical element), "Juftlik" for a 1-on-1 chat (**LOC-N8** — reads as "couple"), and "Siz Anvar ga qarzdorsiz" with the case suffix detached (**LOC-N5**). He is young and forgiving about it but he mentions it.
- **D30** — Still installed, 5 of 15, uses it above ground only.

**Day-30 review — 3★ (uz)**

> "5 ta mijozim bilan ishlatyapman, yaxshi. lekin oflayn umuman yoʻq — podvalda ochilmaydi, internet sekin boʻlsa tugma 1 daqiqa aylanadi va bekor qilib boʻlmaydi. har ikki haftada bir xil qarzni qoʻldan yozaman, «takrorlash» tugmasi yoʻq. tarjimasi ham gʻalati joylari bor — 1 na 1 chatni «juftlik» deb yozgan 😅"

> *"I'm using it with 5 customers, that's fine. But there's no offline at all — it won't open in the basement, and if the internet is slow the button spins for a minute and you can't cancel. Every two weeks I type the same debt by hand, there's no 'repeat' button. The translation has odd spots too — it calls a 1-on-1 chat a 'couple' 😅"*

**What he did instead:** Telegram for photos and chasing; the app for the five who use it; a notebook in the basement for everything recorded while offline, transcribed later — **which is exactly the double-entry the product was meant to eliminate.**

---

## 10-bozor-traders-10 — Nodira Sattorova

**44, female · Qashqadaryo (Qarshi, Kitob bozori) · clothing consignment to ~20 village resellers · ~6 000 000 soʻm/oy**
iPhone XR (used, 64 GB, **storage full — 300 MB free, cannot update**) · **iOS 18.1** · Uzmobile, 3G outside Qarshi · **Oʻzbekcha**

Nodira buys clothing in bulk on buying trips to Turkey twice a year (which is why she has a biometric passport) and puts it out with twenty women across the Qashqadaryo qishloqs. Consignment, settled whenever it sells, 400 000–3 000 000 per woman.

### Days 1–14

- **D2** — MyID verified — she is one of the few in this cohort with a genuine reason to have a biometric passport.
- **D3** — Contacts sync: **1 match**. Her twenty resellers are village women; four have smartphones and one has a biometric passport.
- **D5** — On rural 3G every screen is a 20–40 second wait, and twice the primary button spins the full 60 seconds and then says the request took too long (**NET-N1**). There is no offline anything (**NET-01**).
- **D7** — She uses the app roughly four times in the first week and the fourth time it will not load at all in Kitob.
- **D9** — Records the one debt she can — to her niece — and finds it works fine, which she notes is not the app's problem, it is that nobody else is there (**DEBT-1**).
- **D11** — Tries the group flow to at least list all twenty women as a group and track the total. **GRP-2**: the member picker is an empty search box requiring ≥3 characters or ≥7 digits against the registered-user directory. Nineteen of her twenty resellers do not exist in it, so they cannot even be listed. There is no contact list and no invite button on that screen at all.
- **D14** — Stops opening it. Does not uninstall (storage is not the issue; she just forgets).

**Day-7 review — 2★ (uz)**

> "qishloqda internet sekin, tugmani bosaman bir daqiqa aylanadi keyin xato. va ayollarim bunda yoʻq"

> *"The internet is slow in the village, I press the button, it spins for a minute and then an error. And my women aren't on it."*

**Day-30 review — 1★ (uz)**

> "20 ta ayolga mol beraman, ilovada bittasi ham yoʻq va roʻyxatga ham qoʻshib boʻlmaydi — faqat roʻyxatdan oʻtganlarni qidiradi. internet boʻlmasa umuman ochilmaydi. men uchun foydasi boʻlmadi"

> *"I give goods to 20 women, not one of them is in the app and I can't even add them to a list — it only searches people who are registered. Without internet it doesn't open at all. It was no use to me."*

**What she did instead:** an A4 exercise book with a ruled column per woman, and voice messages on Telegram for chasing.

---

## 10-bozor-traders-11 — Vyacheslav Kim

**49, male · Toshkent shahri (Kuyluk) · Korean-Uzbek; wholesale of Korean and Chinese household goods, 18 accounts · ~30 000 000 soʻm/oy**
iPhone 14 Pro · **iOS 26.0** · Beeline 4G · **Русский**

Kim is the most systematic operator in this cohort. He already runs 1C at his warehouse office, has a bookkeeper two days a week, and holds a written debtor list in Excel with an ageing column. He is exactly the user who *should* love a digital ledger, and his month is a study in why he does not.

### Days 1–9

- **D1** — Onboards in Russian without friction. MyID verified. Reads the privacy policy, which opens externally.
- **D2** — Contacts sync: **4 matches** out of 18. He personally works the phones and gets **5 by D9**, which is a high conversion driven purely by the size of the amounts involved.
- **D3** — Looks immediately for an import. There is an Export button in Activity and **no counterpart anywhere** (**EFF-02**). His 18-line Excel with three years of history has to be re-keyed through a 6-tap flow, and 13 of the 18 lines cannot be entered at all because the person is not registered (**DEBT-1**).
- **D5** — Re-keys the five he can. Notes that neither form names the counterparty or the group in its header (**DEBT-18**) — both sheets are just "Новый долг", and while typing an amount there is nothing on screen saying who it is for. With 18 accounts in his head this is a real error risk and he catches himself once.
- **D9** — **First value:** three of the five accepted; the ageing on those three is now visible without opening Excel.

**Day-7 review — 3★ (ru)**

> "нормально сделано, но импорта нет — у меня 18 должников в excel, всё вручную. и 13 из них в приложение просто не зайдут"

> *"Decently made, but there's no import — I have 18 debtors in Excel, all by hand. And 13 of them simply won't come into the app."*

### Days 10–30

- **D12** — Exports the CSV to reconcile. It has a UTF-8 BOM, CRLF and proper RFC 4180 quoting — he notices and approves. Then he opens it and every row is undated because `/me/balances` sends no creation date (**ACT-1**), and the export is assembled on-device from pages already loaded, so it is his five accounts only.
- **D15** — Asks his bookkeeper to look at it. She asks where the paid items are. There are none (**ACT-2** — `/me/balances` is restricted to `status = OPEN` with `remaining > 0`, and it is the only source for Activity, Home and both balance lists). A ledger with no closed rows is not something a bookkeeper can use.
- **D18** — Wants his bookkeeper to have access. No second user, no read-only, no export scheduling, no API. Not in the product.
- **D21** — Tries a group for a joint container purchase with two partners. **DEBT-5 / FIT-03**: every group debt is hardcoded as owed to whoever opened the form, so "Kim fronted 40 mln for all three of us" can only be entered by Kim, and the money one of his partners fronted cannot be entered by anyone. The form's own instruction is to "open a direct chat with them" — and **DEBT-4**: there is no route from a group member to a 1:1 chat anywhere in the app.
- **D24** — Notes that a paid-off 30 mln line left no receipt he can produce, and that the server's expense-payments endpoint is declared in the client and never called (**PAY-18**).
- **D30** — Still installed. Excel is still the system of record and always will be.

**Day-30 review — 2★ (ru)**

> "месяц тестировал серьёзно. плюс: подписанное принятие долга, экспорт в csv сделан аккуратно. минус: импорта нет вообще, история отсутствует — как только долг закрыт, он исчезает из всех списков, бухгалтеру показать нечего. дат в экспорте нет, всё «неизвестная дата». второго пользователя (бухгалтера) добавить нельзя. и 13 из 18 моих должников сюда не зайдут никогда. для склада это не система учёта, это блокнот"

> *"Tested it seriously for a month. Plus: signed acceptance of a debt, the CSV export is done carefully. Minus: no import at all, no history — as soon as a debt is closed it disappears from every list, there's nothing to show the bookkeeper. No dates in the export, everything is 'unknown date'. You can't add a second user (the bookkeeper). And 13 of my 18 debtors will never come in here. For a warehouse this isn't an accounting system, it's a notepad."*

**What he did instead:** Excel + 1C stayed; Qarz-Qurs became a five-account satellite he checks on Fridays.

---

## 10-bozor-traders-12 — Feruza Norqulova

**34, female · Surxondaryo (Termiz, Sharq Darvoza bozori) · border trade — imports household goods, USD, ~6 counterparties including two across the border · ~13 000 000 soʻm/oy**
iPhone 11 (used) · **iOS 17.7.2** · Ucell 4G · **Oʻzbekcha**

Feruza buys from two suppliers whose numbers are not Uzbek — one Afghan (+93), one Tajik (+992) — and sells wholesale onward to four Termiz and Denov retailers. Everything upstream is in dollars.

### Days 1–12

- **D1–2** — Onboards fine, MyID verified.
- **D3** — Tries to add her main supplier. His number is +93. **ONB-10**: the phone field is a fixed, non-tappable grey "+998" with no country control, no chevron and no VoiceOver presence, beside a 9-digit numeric field. There is no way to express a non-Uzbek number **anywhere in the product** — not at sign-up, not in invite, not in contacts, not in directory search. Her two most important counterparties are structurally unrepresentable.
- **D5** — Contacts sync: **0 matches** among the four domestic retailers either.
- **D7** — Invites the four. One says he will "keyinroq". None do.
- **D9** — Records nothing, because there is nobody to record it against (**DEBT-1**). Home is a zero hero and an empty list for the ninth day running.
- **D12** — Uninstalls.

**Day-7 review — 2★ (uz)**

> "yetkazib beruvchim afgʻonistonlik, raqami +93. ilovaga faqat +998 kiritish mumkin. u odamni umuman qoʻshib boʻlmaydi"

> *"My supplier is Afghan, his number is +93. The app only takes +998. There's no way to add that person at all."*

**Day-30 review — 1★ (uz)**

> "chegara savdosi qiladiganlar uchun toʻgʻri kelmaydi. chet el raqamini kiritib boʻlmaydi, dollar bilan ishlash qiyin, va mahalliy mijozlarim ham roʻyxatdan oʻtmadi. bir oy davomida bitta ham qarz yoza olmadim"

> *"It doesn't suit people doing border trade. You can't enter a foreign number, working in dollars is difficult, and my local customers didn't register either. In a whole month I couldn't record a single debt."*

**What she did instead:** a Telegram chat per supplier with the dollar figure typed as a message, which doubles as a timestamped record — **and which, unlike Qarz-Qurs, works with a +93 number.**

---

## 10-bozor-traders-13 — Aziz Tursunov

**33, male · Toshkent shahri (Chorsu) · meat and dairy wholesale to 9 cafés and osh markazi · ~18 000 000 soʻm/oy**
iPhone 13 mini · **iOS 18.6** · Ucell 4G · **Oʻzbekcha**

Aziz delivers daily to nine food businesses and invoices weekly, 2–14 mln per account. **His counterparties are businesses, not individuals** — each has an owner or an administrator who already handles paperwork, has a biometric passport, and understands why a signed record matters. This is the second-best counterparty population in the cohort after Jasurbek's and it shows.

### Days 1–7

- **D1** — Clean onboarding, MyID first try.
- **D2** — Contacts sync: **3 matches**. He asks the other six owners during delivery rounds; **6 of 9 by D6** — a very high rate, driven entirely by the fact that they are businesses.
- **D3** — **First value on day 3.** Records the week's deliveries to three cafés; all three accept the same day. The weekly invoice argument, which used to run on WhatsApp voice notes, does not happen.
- **D5** — A café administrator pays by Click, not cash, and Aziz goes looking for how to record a transfer. **PAY-20**: `PaymentMethodEnum` has exactly one case, CASH. There is no Payme, Click, Uzum, Humo or Uzcard rail, and the sheet is titled "Record payment" with a Cash badge. He records it as cash and writes "click" into the title, which is the only free text anywhere.
- **D6** — Mistypes 5 400 000 as 54 000 000 in a hurry with one hand and a crate of tvorog in the other. Finalizes. **EDIT-1**: there is no Edit, no Cancel, no Void; the backend has no update route for an expense in any scope, and delete requires DRAFT status. The wrong figure sits in the café's thread and the administrator is asked to swear to it. He phones her and asks her to reject; she does; he re-enters it. Twelve minutes.

**Day-7 review — 4★ (uz)**

> "kafelar bilan yaxshi ishlayapti, haftalik hisob-kitob endi bahssiz. bitta yomon narsa: notoʻgʻri summa yozsang tuzatib boʻlmaydi, oʻchirib ham boʻlmaydi. mijozdan rad etishni soʻrashga toʻgʻri keldi"

> *"Works well with the cafés, the weekly settlement is now argument-free. One bad thing: if you type the wrong amount you can't correct it and you can't delete it either. I had to ask the customer to reject it."*

### Days 8–30

- **D11** — Uses "Everything" mode with a café that owes both a soʻm invoice and a small dollar one. 409: *"The selected items use different currencies. Choose one currency to pay in."* He reaches for the prominent "Pay in" picker, which changes nothing, because the control that actually filters is "Debt currency (optional)" one row below (**PAY-7**). Takes him three attempts.
- **D14** — A café pays in cash while he is unloading. **FLOW-01** again: he cannot record it. The administrator does it from behind the counter, which works because she is an administrator. **For Aziz, FLOW-01 is an inconvenience rather than a wall purely because his counterparties are staffed businesses.**
- **D17** — Activity is entirely under "Nomaʼlum sana" (**ACT-1**). For a man invoicing weekly, this is the thing he complains about most.
- **D20** — Sets due dates on everything. Nothing ever fires (**DUE-1 / EFF-03**).
- **D23** — Retypes the same nine delivery lines for the fourth consecutive week (**EFF-01**).
- **D30** — Genuinely still using it, daily, for six accounts.

**Day-30 review — 4★ (uz)**

> "bir oydan beri har kuni ishlatyapman, 9 ta mijozdan 6 tasi bilan. bahslar tugadi — bu katta narsa. tuzatilishi kerak: 1) sana koʻrsatilmaydi, faoliyatda hammasi «nomaʼlum sana» — men haftalik hisob yuritaman, sanasiz bu qanday hisob? 2) notoʻgʻri yozilgan summani tahrirlab boʻlmaydi 3) har hafta bir xil narsani qaytadan yozaman, «takrorlash» yoʻq 4) click orqali toʻlovni belgilash yoʻq, faqat naqd. shularni tuzatsangiz bozordagi hammaga aytaman"

> *"I've been using it every day for a month, with 6 of my 9 customers. The arguments have ended — that's a big thing. Needs fixing: 1) the date isn't shown, in activity everything is 'unknown date' — I invoice weekly, what kind of accounting is that without a date? 2) you can't edit an amount you typed wrong 3) every week I retype the same thing, there's no 'repeat' 4) there's no way to mark a Click payment, only cash. Fix those and I'll tell everyone at the bozor."*

**What he did instead:** kept a paper delivery book in the van for the three cafés not on the app, and kept using WhatsApp for photos of the delivery notes.

---

## 10-bozor-traders-14 — Zulfiya Yusupova

**39, female · Xorazm (Urganch, Dehqon bozori) · dried fish, spices and pickles; small credit to ~16 regulars · ~5 500 000 soʻm/oy**
iPhone XR (used) · **iOS 18.4** · Uzmobile 4G · **Oʻzbekcha**

Zulfiya's outstanding book is small — 30 000 to 700 000 soʻm across sixteen people, mostly neighbours and two restaurant buyers. She is careful with her phone, does not install much, and has strong views about data.

### Days 1–2

- **D1** — Installs after a cousin recommends it. Reads the Welcome screen carefully, including the footnote about MyID and the privacy policy, which she actually opens.
- **D1** — Gets to step 3/6. It asks for **birth date, passport series and number, and a live camera face scan**, under an **English-only consent card** she cannot read on an otherwise Uzbek screen (**ONB-5**). She asks her cousin what the English text says; the cousin does not know either. The toggle she must switch on is the sentence being legally agreed to.
- **D2** — She refuses. Her reasoning, which is entirely rational: MyID is a real government service and she uses it at the bank, but she is not willing to hand a face scan and a passport to a private app **in order to write down that a neighbour owes her 90 000 soʻm**. She takes "Skip for now" — which the app offers twice, in full width, under Continue — and lands on a Chats tab that is a single "MyID orqali tasdiqlash" card, a Home with the same card where the direct chats belong, and a "Record a debt" button that opens the MyID sheet instead of a form (**ONB-4**, **ONB-7**, **FIT-GATE-1**). **The Welcome screen told her MyID was optional. It is not.**
- **D2** — Uninstalls the same evening.

**Day-7 review — 1★ (uz)**

> "qoʻshni 90 ming soʻm qarzini yozish uchun pasport va yuz skaneri soʻrayapti. men bankka boraman deb oʻylabman. yoʻq rahmat"

> *"To write down that a neighbour owes 90 thousand soʻm it asks for a passport and a face scan. I thought I'd walked into a bank. No thank you."*

**Day-30 review — 1★ (uz)**

> "boshida «MyID ixtiyoriy» deb yozadi va «hozircha oʻtkazib yuborish» tugmasi bor. bosdim — keyin ilovada hech narsa ishlamaydi, hamma joyda yana «MyID bilan tasdiqlang» deb turadi. bu aldash. daftar hech kimdan pasport soʻramaydi"

> *"At the start it says 'MyID is optional' and there's a 'skip for now' button. I pressed it — and then nothing in the app works, everywhere it says 'verify with MyID' again. That's deceptive. A notebook doesn't ask anyone for a passport."*

> **This is the single most damaging review in the cohort and it is entirely caused by copy, not capability. The Welcome screen and two full-width "Skip for now" buttons promise something the backend cannot deliver (ONB-4). A user who refuses biometrics is not a lost cause — a user who feels lied to is.**

**What she did instead:** notebook, unchanged.

---

## 10-bozor-traders-15 — Otabek Rahmonov

**45, male · Samarqand (Siyob bozori) · Tajik-Uzbek household; non-food wholesale (crockery, plastics) to 14 accounts · ~16 000 000 soʻm/oy**
iPhone 12 (used) · **iOS 18.5** · Mobiuz 4G · **Oʻzbekcha (Tajik at home; comfortable in both, plus Russian)**

Otabek supplies fourteen small shops around Samarqand and Urgut with crockery and plastic goods, 1.5–9 mln per account, settled every ten days. He is patient, methodical, and gave the app a genuinely fair trial.

### Days 1–7

- **D1–2** — Onboarding fine; MyID verified. Notification permission granted.
- **D3** — Contacts sync: **2 matches**; he works it up to **4 of 14** by D7 by asking in person on delivery rounds.
- **D5** — Records four debts. Understands the direction control. Uses "Koʻproq sozlamalar" for a due date.
- **D7** — **First value:** the ten-day cycle with two of the four runs cleanly.

**Day-7 review — 3★ (uz)**

> "ishlatsa boʻladi. 14 ta mijozdan 4 tasi kirdi. yozuvda odamning ismidan keyin qoʻshimcha ajralib turadi — «Anvar ga qarzdorsiz» deb yozadi, gʻalati"

> *"It's usable. 4 of my 14 customers joined. In the text the suffix comes off the person's name — it writes 'you owe to Anvar' with a gap, it looks odd."*

### Days 8–30

- **D10** — The language quality starts to grate. **LOC-N5**: sixteen strings write the Uzbek case suffix with a space after an interpolated name — "Siz Anvar ga qarzdorsiz", "Naqd pulni Dilshod ga shaxsan topshirasiz" — while four strings get it right, so the app is visibly inconsistent with itself. **LOC-N3**: "settled" is rendered five different ways, one of which ("Hisoblashtirilgan") is not a word any Uzbek speaker would produce. **LOC-N1**: Profile says "Push habarnomalar", misspelt, and two screens away the chat menu says "bildirishnoma". He is the kind of person who notices, and he concludes nobody who speaks the language checked it.
- **D13** — Wants to write "5 ta katta laganli quti, 12-avgustdagi partiya" against a debt. No note field (**DEBT-9**), no photo (**NO-PHOTO**), no message in the thread (**CHAT-1**). The title is a single line and the server caps it at 255 with no client-side counter (**DEBT-19**).
- **D16** — A shop owner queries a lot. The whole dispute is about *which* lot, and the app's record says only "Idish-tovoq" and an amount. He resolves it with a photo — on Telegram.
- **D19** — Sets up a group for three Urgut shops. **PERF-1**: it takes 20 seconds of skeleton to open because every expense is hydrated by an individual request, six at a time, with nothing rendering until the last batch returns.
- **D22** — A payment confirms and the line disappears (**ACT-2**).
- **D30** — Still installed, four accounts, notebook for ten.

**Day-30 review — 2★ (uz)**

> "bir oy sinab koʻrdim. asosiy muammo — mijozlarning aksariyati bunda yoʻq va ularni qoʻsha olmayman. ikkinchisi — qarzga izoh yozib boʻlmaydi, rasm ham qoʻyib boʻlmaydi, faqat bitta sarlavha. bizda bahs har doim «qaysi partiya edi» degani, ilova buni yoza olmaydi. oʻzbekchasi ham xom: «hisoblashtirilgan» degan soʻz yoʻq, «Anvar ga» deb ajratib yozgan. yaxshi tarjimon oling"

> *"Tried it for a month. The main problem — most of my customers aren't on it and I can't add them. Second — you can't write a comment on a debt, you can't add a photo, just one title line. Our arguments are always about 'which lot was it', and the app can't record that. The Uzbek is also raw: there's no such word as 'hisoblashtirilgan', and it writes 'Anvar ga' with a space. Get a good translator."*

**What he did instead:** notebook plus a Telegram album per shop with photos of each loaded lot, which is what he had before and which answers "which lot" in one tap.

---

## 10-bozor-traders-16 — Malika Ergasheva

**28, female · Jizzax (Jizzax markaziy bozori) · children's clothing; takes consignment from one Tashkent container owner · ~7 500 000 soʻm/oy**
iPhone 12 · **iOS 26.0** · Beeline 4G · **Oʻzbekcha**

Malika has exactly **one** wholesale relationship that matters: a Tashkent container owner who fronts her 5–12 mln soʻm of children's clothing every three weeks. She also owes two small local suppliers. Her use case is the narrowest in the cohort — one counterparty, one recurring relationship, both sides motivated — and **it is the only configuration in which this build is a genuinely good product.**

### Days 1–7

- **D1** — Her supplier asks *her* to install it; he is trialling it with three of his retailers. Motivated counterparty, top-down. Onboards cleanly, MyID first try.
- **D2** — Supplier records an 8 600 000 consignment. She gets a push (English: *"…created a debt."* — **PUSH-LANG**) but she opens the app anyway. Reads the terms card, reads the amount, accepts. The whole thing takes 40 seconds.
- **D4** — Waits. Sells stock.
- **D6** — **First value:** she sells through and pays 8 600 000 in cash on a Tashkent trip. **She is the payer, which means every single thing works.** She opens Pay, the amount is prefilled from the remaining, the field caps at the remaining with "Adjusted to the amount still owed" (**a capability, not a friction**), she reviews, she records the cash payment, and the receipt card says "Cash confirmation pending" honestly rather than claiming success. He confirms from his phone twenty minutes later in the pair chat. **The pair-scope cash handover lifecycle is complete and correct, and Malika is one of only two personas in this cohort who experienced it end to end.**
- **D7** — Slightly frustrated that a settled debt vanishes from her lists (**ACT-2**) — but the pair chat keeps a dated "Confirmed" cash card, which is a real receipt, and that is enough for her.

**Day-7 review — 3★ (uz)**

> "yetkazib beruvchim aytgani uchun oʻrnatdim. hozircha bitta odam bilan ishlatyapman, normalniy. pasport skaneri biroz ortiqcha tuyuldi"

> *"I installed it because my supplier asked. So far I'm using it with one person, it's normal. The passport scan felt a bit excessive."*

### Days 8–30

- **D12** — Second cycle. Same flow, no friction. She has stopped screenshotting his Telegram messages.
- **D15** — Tries to use it with a local supplier. He is not registered (**DEBT-1**). She stops trying and keeps the app for the one relationship.
- **D18** — Notices there is no photo (**NO-PHOTO**) and no reminders (**DUE-1**), but neither matters much at her volume.
- **D21** — **The moment that makes her a 5.** A disagreement about the second lot: he says 9 200 000, she remembers 8 900 000. She opens the pair chat, finds the accepted debt with her own acceptance on it and the confirmed cash card from the previous cycle, and sends him a screenshot. He accepts it immediately. This is the exact scenario the product was designed for and it worked.
- **D27** — Third cycle. Clean.
- **D30** — Active, weekly, one counterparty, entirely satisfied.

**Day-30 review — 5★ (uz)**

> "bitta yetkazib beruvchim bilan ishlatyapman va juda yaxshi. mol olganimda u yozadi, men qabul qilaman, pul berganimda men yozaman, u tasdiqlaydi — ikkalamizda bir xil raqam turadi. oʻtgan hafta partiya haqida bahslashdik, ilovadagi yozuvni koʻrsatdim va tugadi. faqat: toʻlangan qarz roʻyxatdan yoʻqoladi, tarixni koʻrish uchun chatni aylantirish kerak. va bildirishnomalar inglizcha keladi 🙂"

> *"I use it with one supplier and it's very good. When I take goods he records it, I accept, when I pay he confirms what I record — both of us have the same number. Last week we argued about a lot, I showed him the record in the app and it was over. Only: a paid debt disappears from the list, you have to scroll the chat to see history. And the notifications come in English 🙂"*

> **Read persona 16 against persona 01. The identical build produces a 5 and a 2. The variable is not the UI — it is that Malika needs one counterparty and Sarvarbek needs twenty-five.**

**What she did instead:** nothing. She stopped screenshotting Telegram, which is a real win.

---

## 10-bozor-traders-17 — Ruslan Nigmatullin

**22, male · Toshkent shahri (Abu Sahiy) · Tatar-Uzbek; phone reseller, buys and flips used iPhones, credit to 7 small resellers · ~9 500 000 soʻm/oy**
iPhone 16 · **iOS 26.1** · Beeline 4G · **English** (runs everything in English; studied at an English-medium school)

Ruslan flips 15–25 used phones a month and gives short credit — 3–20 mln soʻm for a week or two — to seven smaller resellers in the same row. He is technical, reads changelogs, and writes the longest review in this cohort.

### Days 1–7

- **D1** — Onboards in English, MyID first try, notifications granted. Notices the iOS 26 glass treatment and comments that the tap targets feel fine (they do — the hit-region defect is closed at HEAD).
- **D2** — Contacts sync: **2 matches**; gets to **4 of 7** by D5. Young population, high conversion.
- **D5** — **First value:** two 12 mln phone-credit lines recorded and accepted.
- **D6** — Immediately starts finding things. Sorts the balance list by amount and sees soʻm rows outranking dollar rows (**ACT-3** — the comparator reads raw minor units with no currency normalisation). Notices the Activity tab is one section titled "Unknown date" (**ACT-1**). Notices the 200-row cap notice (**CAP-200**) and correctly deduces that search only filters what is loaded.

**Day-7 review — 3★ (en)**

> "solid v1. signed debt acceptance is genuinely good. but sorting by amount is broken across currencies and the whole activity tab is one section called 'Unknown date'. also no offline cache at all"

### Days 8–30

- **D11** — Records a debt, then wants to correct the title. No edit anywhere (**EDIT-1**).
- **D14** — Tests the app in airplane mode out of curiosity. Nothing. No cached balance, no cached chat list, no cached debt (**NET-N2** — the URLSession is `.ephemeral` with `urlCache = nil` and there is no CoreData/SwiftData/file store anywhere in the project). He is genuinely surprised a finance app ships this way.
- **D17** — Notices there is no analytics, no crash reporter and no telemetry (**OBS-01**) — he spots it by watching network traffic on his laptop out of curiosity — and remarks that the developers cannot possibly know what is breaking for anyone.
- **D19** — Kills the app mid-payment to see what happens. The idempotent retry works exactly as designed: replaying the execute resolves to the same uuid and the server returns the original request rather than opening a duplicate handover (**a genuine capability, correctly implemented**). He is impressed and says so.
- **D22** — Tries the invite flow properly. Types a number, gets "Prepare Invitation", gets a share sheet with an install message and **no link**, and the section footer admits invite codes cannot be redeemed (**FIT-04**, **DEBT-2**). He writes "why ship the button then".
- **D26** — Finds the debug-catalogue strings in the IPA (**LOC-N17 / DEBUG-STRINGS**) — 208 `ui_state_*` keys shipping in Release in en and uz. Harmless, but he mentions it because he is that kind of user.
- **D30** — Still installed, four counterparties, uses it as a secondary to Telegram.

**Day-30 review — 3★ (en)**

> "month two thoughts. what's good: the debt acceptance flow is real — hashed document, both sides sign, that actually settles arguments. idempotent retry survives an app kill, which most local apps get wrong. what's not: zero offline (airplane mode = empty app, and there's no cache layer at all — a ledger app should open without a network). activity has no dates, every row is under 'Unknown date'. sorting by amount compares raw minor units so UZS always beats USD. no edit on anything. no photo attachments so 'which lot was it' arguments still happen in telegram. and the invite button produces a message with no link in it — either wire it up or remove it. 3 stars because the core record is trustworthy and everything around it isn't finished"

**What he did instead:** kept Telegram as the coordination and photo layer; used Qarz-Qurs for the four resellers who installed it.

---

## 10-bozor-traders-18 — Gulbahar Seytnazarova

**51, female · Qoraqalpogʻiston (Nukus, Dehqon bozori) · household goods on credit to ~19 regulars · ~5 000 000 soʻm/oy**
iPhone 8 (used, from her son in Kazakhstan) · **iOS 16.7.10 — no iOS 26** · Uzmobile, 3G · **Oʻzbekcha (Karakalpak first language; Uzbek Latin is a second effort on top of a second language)**

Gulbahar sells buckets, basins, thermoses and bedding from a stall at the Nukus Dehqon bozori, on credit to nineteen regulars in 100 000–1 200 000 soʻm amounts. She reads Karakalpak Cyrillic comfortably, Uzbek Cyrillic slowly, and Uzbek Latin with real difficulty.

> *The face-scan failure case. She never gets past step 3/6, and every friction below onboarding is untested on her.*

### Days 1–8

- **D1** — Her son sets it up remotely over a phone call. First launch is in Russian (**LOC-N16**) which she reads better than Uzbek Latin, so she leaves it — **the app's only Karakalpak accommodation is accidental and it is Russian.** There is no Karakalpak option and there will not be.
- **D1** — Phone and OTP steps pass. The notification alert fires the instant the sixth digit lands, over a blurred screen, with no explanation (**ONB-8**, **ONB-14**); she declines it because she does not know what it is.
- **D2** — MyID. She has a biometric passport (renewed 2024), so the details go green. She ticks the English consent card without being able to read a word of it (**ONB-5**) — the sentence she is legally agreeing to is the toggle label. Then the camera opens. **Two liveness failures** on the iPhone 8's 7 MP front camera under the stall's fluorescent tube.
- **D2** — She backgrounds the app to phone her son for help and comes back to a full-screen **"App Locked"** over an unfinished signup (**ONB-9**). Her iPhone 8 has Touch ID enrolled, so she gets back in, but she does not understand what happened and thinks she has been thrown out.
- **D3** — Her son coaches her through three more attempts. Two fail on liveness. The third stalls on upload on Nukus 3G: the button greys out and spins for the **full 60 seconds** with no cancel (**NET-N1**), then reports the request took too long.
- **D4** — She force-quits during an attempt. Relaunching drops her back on step **1 / 6** with an empty phone field and the CTA reading "Send Code", which looks exactly like being thrown back to the start of signup; sending again spends another SMS against the hourly cap and she is told to wait (**ONB-11**, **ONB-13**).
- **D5** — Two more attempts outside in daylight. Both fail. She is now at seven attempts across four days.
- **D6** — The card turns terminal: **"This account can't be verified / Trying again won't change this. Use a different number or contact support."** Back is disabled, the only button is "Close", and **there is no support email, phone, Telegram handle or help row anywhere in the app** (**ONB-15**, **FIT-SUPPORT**). This fires during onboarding, so Profile — which would not have helped anyway — does not yet exist.
- **D8** — Stops opening it. Leaves it installed because she does not know how to delete apps and does not want to ask her son a third time.

**Day-7 review — 1★ (uz)**

> "yuzimni skanerlay olmadi. yetti marta urindim. keyin «qoʻllab-quvvatlashga murojaat qiling» dedi, lekin qayerga murojaat qilishni yozmagan"

> *"It couldn't scan my face. I tried seven times. Then it said 'contact support' but it didn't write where to contact."*

**Day-30 review — 1★ (uz)**

> "ilovaga umuman kira olmadim. telefonim eski, doʻkonda yorugʻlik yomon, yuzni tanimadi. bir oy telefonimda turdi va men uni bir marta ham ochmadim. qoraqalpoq tili ham yoʻq"

> *"I couldn't get into the app at all. My phone is old, the light in the shop is bad, it didn't recognise my face. It sat on my phone for a month and I never opened it once. There's no Karakalpak language either."*

**What she did instead:** the notebook, and her daughter enters the big ones into a phone Notes app once a week.

---

## 10-bozor-traders-19 — Ilhom Xudoyberdiyev

**36, male · Sirdaryo (Guliston bozori / elevator) · grain and flour wholesale; 4 large clients (two bakeries, a mill, a poultry farm) · ~45 000 000 soʻm/oy**
iPhone 13 Pro · **iOS 26.0** · Beeline 4G · **Oʻzbekcha**

Ilhom's book is the inverse of the rest of the cohort: **very few counterparties, very large amounts**. Four clients, lots of 80–500 mln soʻm, settled monthly against delivery. Each relationship is worth enough to justify real friction, and each client is a registered business with an accountant.

### Days 1–7

- **D1–2** — Onboards cleanly. MyID verified. Reads the privacy policy and the acceptance document properly.
- **D3** — Calls all four clients. Three agree to install within the week — **because a 300 mln soʻm consignment justifies a face scan in a way that a 90 000 soʻm bag of spices does not.** The fourth is a state-adjacent mill with a procurement process and declines.
- **D4** — **First value:** records a 310 000 000 soʻm flour consignment to a bakery. It accepts. He reads the acceptance document, sees the hashed content, the timestamp and the accepting user, and says out loud that this is worth more than the tilxat he currently gets.
- **D6** — Discovers **DEBT-10 / LEGAL-CLAIM**: his 1:1 debts — the serious ones, the 300 mln ones — are silently **not** marked for legal evidence, while a casual group split would be. Neither form mentions it, there is no toggle, and he only found out by reading both documents side by side. This is the finding he is angriest about, because it inverts exactly the wrong way.

**Day-7 review — 4★ (uz)**

> "katta summalar bilan ishlayman, imzolangan qabul qilish hujjati kuchli narsa. 4 ta mijozdan 3 tasi kirdi — summa katta boʻlgani uchun rozi boʻlishdi. lekin 1 na 1 qarzda «huquqiy dalil» belgisi yoʻq, guruhdagi kichik xarajatda bor. teskari boʻlishi kerak edi"

> *"I work with big sums, the signed acceptance document is a strong thing. 3 of 4 customers joined — they agreed because the amounts are big. But a 1-on-1 debt has no 'legal evidence' marker, while a small group expense does. It should be the other way round."*

### Days 8–30

- **D12** — A bakery pays 180 mln by bank transfer. **PAY-20**: cash is the only payment method that exists. He records it as cash with "bank oʻtkazma" in the title. The server's own message says "No bank transfer was initiated by Qarz-Qurs", which is honest but does not help him.
- **D15** — The remaining 130 mln settles and **ACT-2** removes the whole 310 mln line from every list. For a man reconciling monthly against delivery notes, this is the moment he starts keeping a parallel record again.
- **D18** — Wants to attach the delivery note. **NO-PHOTO**.
- **D21** — Wants his accountant to see it. No second user.
- **D24** — Sets a due date on a 220 mln consignment. It passes. Nothing happens (**DUE-1 / EFF-03** — no scheduler in wepay at all, no reminder push type, no local notification, no Remind button, and no way to write a message in the thread because there is no composer). He phones the client, as always.
- **D28** — Records the month's fourth consignment. Retypes everything from an empty form for the fourth time (**EFF-01**).
- **D30** — Active and intends to stay. His verdict is the most commercially useful one in the cohort: **the product is worth it at 300 mln and worthless at 300 000, because the friction is fixed and the value scales with the amount.**

**Day-30 review — 4★ (uz)**

> "men uchun ishladi, lekin sabab boshqacha: mening 4 ta mijozim bor, har biri 100-500 mln. shuncha pul uchun odam pasport skaner qilishga rozi boʻladi. bozordagi kichik savdogarga bu ilova toʻgʻri kelmaydi — u 20 ta odamni koʻndirolmaydi. tuzatish kerak: toʻlangan qarz butunlay yoʻqoladi, tarix yoʻq, hisobchiga koʻrsatadigan narsa qolmaydi. bank oʻtkazmasini belgilash yoʻq, faqat naqd. eslatma yubormaydi — muddat oʻtsa ham hech kim hech narsa demaydi. va nakladnoyning rasmini biriktirib boʻlmaydi"

> *"It worked for me, but for a different reason: I have 4 customers, each 100–500 mln. For that kind of money a person will agree to scan a passport. For a small trader at the bozor this app is not suitable — he can't persuade 20 people. Needs fixing: a paid debt disappears completely, there's no history, nothing left to show the accountant. There's no way to mark a bank transfer, only cash. It sends no reminders — the deadline passes and nobody says anything. And you can't attach a photo of the delivery note."*

**What he did instead:** kept the paper delivery-note file (which he needs for tax anyway) and used Qarz-Qurs as the agreement-of-record with the three clients on it.

---

# Cohort-level conclusions

## 1. Counterparty conversion is a function of counterparty *type*, not of persuasion

| Counterparty population | Personas | Installed / needed |
|---|---|---:|
| Registered businesses with staff (cafés, bakeries, mills) | 13, 19 | 9 / 13 — **69%** |
| Young urban traders already in a group chat | 03, 17 | 10 / 16 — **63%** |
| A single motivated wholesale partner | 16 | 1 / 1 — **100%** |
| Small-shop owners, mechanics, kiosk operators, regional buyers | 01, 05, 06, 09, 11, 15 | 25 / 93 — **27%** |
| Village resellers, mahalla customers, older regulars, cross-border | 02, 04, 07, 08, 10, 12, 14, 18 | 3 / 128 — **2%** |
| **Cohort** | **all 19** | **48 / 251 — 19%** |

**The app converts businesses and fails people.** Every persona whose debtors were institutions got value; every persona whose debtors were individuals did not. No amount of onboarding polish moves the 2% row, because the barrier is a government face scan for someone else's notebook.

## 2. The creditor-side hole (FLOW-01) is the most underweighted defect in the ledger for this cohort

Twelve of nineteen personas are structurally creditors collecting cash in person, and **not one of them can record that they received it.** The three who worked around it did so by having the debtor operate their own phone while standing in front of them — which requires an engaged, literate, charged, connected counterparty at the exact moment of a cash handover in a market aisle. For Sarvarbek this happened with a queue of Damas drivers waiting. For Rustam's hired man it is impossible in principle, because there is no staff account.

`routes/api.php:334-339` exposes confirm / cancel / dispute — all of which act on a request the *payer* already created. A creditor-initiated "record received, awaiting their confirmation" is the single highest-leverage addition for this cohort.

## 3. Offline is not a nice-to-have at a bozor, it is the venue

Containers at Kuyluk and Abu Sahiy, the basement parts row in Namangan, the Kitob and Nukus bazaars on 3G. **NET-01 / NET-N2 / NET-N1** together mean the app is unusable in the physical place where the debt is created. The `.ephemeral` URLSession with `urlCache = nil` and no persistence layer of any kind, plus a 60-second default timeout with no cancel and no reachability monitor (**NET-N3**), produce a ledger that cannot be opened at the counter. Five personas cited this unprompted.

## 4. The USD/UZS axis named in the cohort brief is where the pay flow is weakest

**PAY-3** (receiver swears to a som figure after dollars changed hands, with no tender amount, currency or rate on the wire), **PAY-9** (76 currencies offered, one non-som FX fallback), **DEBT-16** (unsearchable 76-row picker on the pair form only), **BAL-1** (mixed-currency group header with one converted figure and no "≈"), **ACT-3** (sort by amount compares raw minor units), **PAY-19 / LOC-N9** ("FX kursi"). Oybek (05) is the persona built to exercise all six and he churned on day 16.

## 5. Two copy defects cost more than any capability gap

- **The "Skip for now" lie (ONB-4).** Zulfiya (14) did not churn because MyID exists — she churned because the Welcome screen said it was optional and two full-width buttons offered to skip it, and then the product was empty. A user who is told the truth up front and declines is a non-user; a user who is told a lie is a 1-star review that says "aldash" (deceptive).
- **"Nomaʼlum sana" (ACT-1).** Five personas raised this independently and two of them led their month review with it. For a trader, a ledger entry without a date is not a weak record — it is not a record. It is caused by `/me/balances` selecting no `created_at`, and it is cheap to fix relative to its sentiment cost.

## 6. What the cohort would pay for, in their own order

1. A counterparty who does not have to install anything (a name, a phone number, an unsent IOU) — **DEBT-1**
2. "I received the cash" on a receive row — **FLOW-01**
3. A date, and a paid-items history — **ACT-1**, **ACT-2**, **PAY-18**
4. A photo of the lot — **NO-PHOTO**
5. Repeat last week's lines — **EFF-01**
6. Offline read at the counter — **NET-01**
7. A reminder that fires — **DUE-1 / EFF-03**
8. Click / Payme / Uzcard as a payment method — **PAY-20**

## 7. Surprises the ledger did not predict

- **The acceptance document is the product's strongest asset with this audience and nobody markets it.** Rustam, Ilhom and Malika all independently described it as "raspiska" / "tilxat". It is buried, it is inconsistently applied (DEBT-10 gives the weaker record to the serious 1:1 loan), and none of the stored evidence — hash, timestamp, IP, device, locale — is ever displayable, downloadable or shareable to the person who would use it.
- **Value scales with transaction size, and the product is priced (in friction) for the wrong end.** Ilhom's 4-client / 300-mln book absorbs MyID and manual entry effortlessly. Sarvarbek's 25-client / 8-mln-average book cannot absorb any of it. The current friction budget only makes sense for the top 5% of this cohort by ticket size.
- **A staff / second-user role is a hard requirement in this segment and appears nowhere in the ledger.** Rustam has a hired man at the counter; Kim has a bookkeeper; Ilhom has an accountant. Three of the four highest-volume personas need someone other than the account holder to touch the ledger, and the product has no concept of it.
- **Telegram is not a competitor to be displaced, it is the substrate.** Every single persona who succeeded ran a split stack: Telegram for photos, coordination and chasing; Qarz-Qurs for the number. **CHAT-1** and **NO-PHOTO** guarantee this split permanently. The realistic product question is not "how do we replace Telegram" but "why is there no share-to-Telegram of a signed debt record".
- **First launch in Russian is an accidental accessibility feature for Karakalpak speakers** (persona 18) and an obstacle for everyone else (**LOC-N16**). Nobody planned either outcome.
