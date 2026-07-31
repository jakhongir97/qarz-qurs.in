# Cohort 04 — Friends, cafes, osh and trips

**Synthetic longitudinal usability study · 18 personas · 30 simulated days · build 45 @ `b3f9bfc`**

> **THIS IS A SYNTHETIC PRE-MORTEM.** Every person below is a fictional composite. Nothing here is
> real user research. The value is in the realism of the composites and in the fact that every
> reaction is traceable to a verified finding in the build-45 ledger.

---

## Simulation harness — read this before reading any persona

The ledger records three findings that, taken literally, end every possible session at screen two:

- **ONB-2** — the backend has no SMS integration at all. In production the OTP is hashed and
  discarded; in dev/staging it is the constant `111111` for every number in the country.
- **ONB-1** — `POST /auth/verify-otp` returns `{phone, phone_confirmed, phone_confirmation_token,
  expires_at}`, which the client's `OTPVerificationPayload {token, user}` cannot decode. The correct
  code produces "Something went wrong. Please try again." forever.
- **ONB-3** — `POST /auth/myid/session` requires `phone_number` and `phone_confirmation_token`,
  neither of which the client has any code to send. MyID 422s on Continue, always.
- **ONB-4** — the only `createToken` call in the whole backend sits behind a SUCCEEDED MyID
  completion, so "MyID is optional" is false and there is no such thing as an unverified session.

A beta cannot exist under those four facts. So the simulation models what a beta would actually have
to do: **testers were onboarded on a staging build (`dev.qarz-qurs.uz`, OTP `111111`) with sessions
hand-provisioned by the team over Telegram.** Six of the eighteen never completed that provisioning —
they are simulated against the real wall and their experience is the honest one. The remaining twelve
were pushed past it so the rest of the product could be exercised.

**This means every rating in this file is optimistic.** Against the shipped Release build, all
eighteen personas score 1 and churn on day 1 or 2. Read the twelve provisioned arcs as "what happens
*after* the auth contract is fixed", not as "what happens today".

**Cohort profile.** Splitting choyxona and cafe bills, Friday osh, a Chimyon/Charvoq weekend, fuel
money, concert tickets, a shared taxi to Samarqand. Amounts 20,000–300,000 UZS. High frequency,
resolved in days, and extremely sensitive to the social cost of asking. Every persona compares the
app to a daftar or, far more often, to a pinned Telegram message.

**Cluster.** Personas 01–06 are one real social graph: six TATU/TDIU/INHA/UzSWLU friends with a
standing Friday osh in Yunusobod. They are the only group in this cohort where every counterparty is
reachable in-app, and they were provisioned together deliberately, to see what the product looks like
under its *best possible* conditions.

**Result at a glance:** week mean 2.11, month mean 1.94, 12 of 18 churned, 5 of 18 recommend
"maybe" or "yes", 1 genuine five-star fan.

---
---

## 01 — Sarvarbek Toshmatov

**The one who always pays and never gets reimbursed.**

| | |
|---|---|
| Age / gender | 21 / m |
| Region | Tashkent city (Yunusobod, 12-kvartal) |
| Occupation | TATU software engineering, 3rd year; evenings at a phone-accessory kiosk in Malika |
| Income | ~1,800,000 UZS/month (700k stipend + ~1.1 mln kiosk) |
| Device | iPhone 11, iOS 18.6 — 128 GB with 3 GB free, refuses the iOS 26 update because it wants 8 GB |
| Carrier | Ucell, 4G |
| Language | Oʻzbekcha |
| MyID | verified (provisioned) |
| Counterparties | 5 of 7 installed |

### Who he is

Sarvarbek is the one who stands up at the end of the meal and says "men to'layman, keyin hisoblashamiz."
Every Friday, six of them eat osh at a mahalla choyxona off Amir Temur — 240,000 for the table,
40,000 a head. He fronts it every single week and, by his own estimate, gets back about 60% of it.
Over a semester that is roughly 900,000 soʻm he has quietly eaten. He does not chase it, because
chasing it is the thing he cannot bring himself to do, which is precisely why he installed a debt app.

He heard about Qarz-Qurs from a repost in a Tashkent dev Telegram channel and asked for beta slots
for all six of them.

### 30 days

- **D1** Provisioned. Lands on Home. Home is honest and empty. Creates the group "Juma osh".
- **D1** Adds members. Directory search: three characters of a name. Four of the five come up
  immediately; Kamila's account had not been provisioned yet, so he has to come back on D3. Notes
  with some unease that **anyone** could have found him this way (`DEBT-14`).
- **D2–D6** Nags. This is the real work of adopting the app and it is entirely out-of-band, in the
  same Telegram group he was trying to replace.
- **D7** First Friday. Bill 240,000, six people, equal. `240000 / 6 = 40000` — divisible, the form
  accepts it, the preview says "Teng boʻlinadi — 6 kishidan har biri 40 000 soʻm". Creates, auto-lands
  on the detail screen, taps Finalize. This is the high point of the month for him.
- **D8** Four of six have accepted. Dilnoza and Otabek have not. He learns from Aleksandr that there
  is no in-app route to accept a group expense — only the push (`ACCEPT-1`) — and Dilnoza declined
  notifications during signup (`ONB-8`). Her 40,000 will never become an obligation.
- **D9** Otabek hands him 40,000 in cash at the table. Sarvarbek opens the app to write it down and
  **there is no control to do so.** The row he is owed on offers Copy amount and Share. Only the payer
  can start a settlement (`FLOW-01`). He makes Otabek do it, on Otabek's phone, in the group.
- **D9, later** Otabek's phone says "Cash confirmation pending — the receiver must confirm". Sarvarbek's
  phone shows nothing. No card, no button, no badge. The group timeline is built from expenses, debts
  and bundles only, and the group's pending-cash card lists only the reader's own outgoing handovers
  (`PAY-B1`). The Activity badge is structurally always zero for a receiver (`PAY-12`). Otabek's
  40,000 is now unconfirmable, permanently, and after 24 hours Otabek's own record of it disappears too
  (`PAY-1`). The debt reads as fully open on both phones.
- **D12** Wants to nudge the two who have not paid. There is no Remind. There is no Nudge. There is
  no message field in the "chat" at all (`CHAT-1`, `EFF-03`, `DUE-1`). He opens Telegram and types
  "bolalar, juma osh 40 mingdan" — the exact sentence the app was supposed to make unnecessary.
- **D16** Three of them get kebabs, 100,000. `100000 / 3` — the form previews "≈ 33 333 soʻm" with no
  warning and the Create button fully enabled; he taps it, gets an error buzz and a red banner
  (`SPLIT-1`, `SPLIT-2`). Switches to Custom and types 33,334 / 33,333 / 33,333 by hand (`SPLIT-3`).
  He does the long division on the calculator app, next to the debt app.
- **D21** Opens Activity to see the month. Every row in his ledger sits under one heading:
  **"Nomaʼlum sana"** (`ACT-1`). He screenshots it and posts it in the group with a laughing emoji.
  It is the moment he stops taking the app seriously.
- **D23–D26** Quietly stops using the group. Keeps two 1:1 chats — with Aleksandr and Kamila — where
  the cash-confirm loop demonstrably works.
- **D30** Still installed. Used for two people out of seven. The pinned Telegram message is back.

### Day 7 review — 2★ (uz)

> har juma osh pulini men to'layman. ilova buni yozib qo'yadi, yaxshi. lekin do'stim naqd berdi, men
> uni o'zim yoza olmadim. faqat to'lovchi yozarkan. bu qanaqasi

*"Every Friday I pay for the osh. The app writes it down, fine. But my friend gave me cash and I
couldn't record it myself. Only the payer can record it. What kind of thing is that?"*

### Day 30 review — 2★ (uz)

> 1 oy ishlatdim. bo'lishish hisobi to'g'ri chiqadi, shunisi yaxshi. lekin guruhda hech kim to'lay
> olmadi — do'stim naqd berdi, telefonimda tasdiqlash tugmasi umuman chiqmadi. eslatma yo'q, xabar
> yozib bo'lmaydi, "sana noma'lum" deb turadi hammasi. yana Telegramga qaytdim. 2

*"Used it for a month. The split maths comes out right, that part is good. But nobody in the group
could pay — my friend gave me cash and the confirm button never appeared on my phone at all. No
reminders, you can't write a message, everything says 'unknown date'. I went back to Telegram. 2"*

### What he did instead

A pinned Telegram message he edits every Friday, and a Notes list of who is behind. He is still out
of pocket. **The persona with the strongest possible motive to install this app is the persona it
serves worst** — the product has no creditor-side action at all.

---

## 02 — Dilnoza Raximova

| | |
|---|---|
| Age / gender | 20 / f |
| Region | Tashkent city (Chilonzor, TDIU hostel); family in Zomin, Jizzax |
| Occupation | TDIU economics, 2nd year |
| Income | ~1,400,000 UZS/month (600k stipend + 800k from parents) |
| Device | iPhone XR (refurbished, Mega Planet, 2023), iOS 18.5 — cannot run iOS 26, never sees the glass UI |
| Carrier | Beeline, 4G |
| Language | Oʻzbekcha |
| MyID | verified (provisioned) |
| Counterparties | 5 of 6 installed |

### Who she is

Budgets to the 5,000 soʻm. Keeps a running note of what she owes because being the one who forgot is
socially unbearable to her. Sends money home is not her problem — money comes *to* her, and it is
finite, and she can tell you what she spent on Tuesday.

### 30 days

- **D1** Provisioned. During signup the iOS notification alert fires the instant the OTP is accepted,
  over an unfinished form, with no explainer (`ONB-8`). She taps "Don't Allow" reflexively, the way
  she does with every app. This single tap decides her entire month.
- **D7** Sarvarbek finalizes the osh expense. She receives nothing. The group thread shows a bubble
  reading "Siz qarzdorsiz" with 40,000 on it. She taps it: a Review sheet with the amount, her share,
  the split meta, and one button — **Done** (`ACCEPT-1`). She long-presses: Pay / Details / Copy /
  Share. "Details" opens the same sheet. There is no Accept anywhere she can reach.
- **D8** Her Home is empty. Her Activity is empty. No obligation exists until she accepts, and both
  screens are built from open obligations only. From inside the app it looks as though she owes
  nothing at all, while the group bubble says she owes 40,000.
- **D9** Asks Sarvarbek. He does not know either. Aleksandr works it out on D10 and tells her to turn
  notifications on in iOS Settings — which she does, and which changes nothing, because the push for
  that expense has already been sent and there is no way to re-send it. Her 40,000 share is stranded
  permanently.
- **D11** **The good day.** She lends Kamila 30,000 for a taxi. They are sitting next to each other,
  so Kamila opens a direct chat: + → Record a Debt → "I owe them" → 30,000 → Create → "Saved as a
  draft" → Send for approval. Dilnoza gets it in the pair chat and accepts. Two days later Kamila
  hands over the cash, records it as a payment, and Dilnoza's pair chat shows a real card headed
  "Cash from Kamila" with 44pt Confirm / Dispute buttons. She confirms. The debt closes. **This is the
  product working exactly as designed, and she likes it.**
- **D14–D22** Repeats the 1:1 pattern twice more. Both work. Meanwhile the group stays broken and the
  stranded 40,000 nags at her every time she opens the thread.
- **D22** Stops opening the app. The 1:1 flow works but there are only two people she uses it with,
  and both of them are in the same room as her when it matters.

### Day 7 review — 2★ (uz)

> 40 ming so'm ulushimni qabul qilishim kerak ekan, lekin ilovada hech qayerda tugma yo'q. bildirishnomani
> o'chirgan ekanman. endi nima qilay

*"Apparently I have to accept my 40,000 soʻm share, but there's no button anywhere in the app. Turns
out I'd switched notifications off. So now what?"*

### Day 30 review — 3★ (uz)

> kamila bilan ikkovimiz orasida juda yaxshi ishladi — 30 mingni qaytardim, u tasdiqladi, ro'yxatdan
> o'chdi, hech kimdan so'rashga hojat qolmadi. guruhda esa hali ham 40 ming osilib turibdi va uni
> qabul qilishning yo'li yo'q. ikki kishilik chat uchun 4, guruh uchun 1. 3 qo'ydim

*"Between me and Kamila it worked really well — I paid back the 30,000, she confirmed, it came off the
list, and I didn't have to ask anyone anything. But in the group 40,000 is still hanging there and
there's no way to accept it. 4 for two-person chats, 1 for groups. I gave 3."*

### What she did instead

Kept the Notes list for the group, used the app for the two people she settles with face-to-face.
Her month is the cleanest evidence in the cohort that **the pair product works and the group product
does not**, and that a single reflexive "Don't Allow" during signup permanently strands money.

---

## 03 — Jasurbek Abdullayev

| | |
|---|---|
| Age / gender | 22 / m |
| Region | Tashkent city (Sergeli) |
| Occupation | TATU 4th year; freelance Telegram-bot developer |
| Income | 4,500,000 UZS/month (variable) |
| Device | iPhone 13, iOS 26.0 |
| Carrier | Ucell, 4G |
| Language | Oʻzbekcha |
| MyID | verified (provisioned) |
| Counterparties | 5 of 8 installed |

### Who he is

The one who reads the whole menu of features and tries all of them. He organised the Charvoq weekend:
guesthouse 900,000, meat and groceries 420,000, two taxis 260,000, boat hire 180,000. Four expenses,
six people, several different people fronting different bills.

### 30 days

- **D3** Provisioned late, catches up fast.
- **D4** Records the four Charvoq expenses in the group. Notes the payer picker (`paid_by_user_id`) and
  is impressed — he can say Aleksandr paid for the boat even though he is the one typing it in. Real
  value, day 4.
- **D5** Notices he cannot do the same on the **debt** form: a group debt is always owed to whoever
  opened the form, and the caption tells him to "open a direct chat with them" — for which there is no
  route from a group member (`DEBT-5`, `DEBT-4`, `FIT-03`). Shrugs; expenses cover his case.
- **D6** Finds the bundle feature. This is exactly what he wants: four expenses, four different payers,
  net it all down so nobody hands money in a circle. Creates "Charvoq dam olish", adds the four
  expenses, taps **Finalize Bundle**. The dialog says "All accepted items become final obligations for
  every participant. This can't be undone." He reads it as being about *expenses*.
- **D6** Dilnoza has not accepted any of the four (see persona 02 — she never could). The netting skips
  her entirely. Nobody is told. No row names her. The dialog gave no pending count (`BUNDLE-2`). The
  people who fronted the cash — mostly him — silently absorb her 65,000 (`BUNDLE-1`).
- **D13** Doing the sums on paper for an unrelated reason, he finds he is 65,000 short and cannot
  work out why. Re-finalizing does nothing (idempotent early return). When Dilnoza eventually could
  accept, no obligation would be created anyway, because the expense carries a `bundle_id`. It is
  unrecoverable.
- **D15** Finds the bug properly by comparing screenshots. Posts a long message in the group. This is
  the day the group loses confidence in the app.
- **D18** Separately mistypes a 240,000 expense as 2,400,000 and taps Finalize. The overflow menu
  offers "Copy amount" and nothing else — no edit, no void, no cancel (`EDIT-1`). The only escape is
  persuading five people to individually reject their share. He asks them to. Three do; two never see
  the push.
- **D21** Activity: "Nomaʼlum sana" over everything (`ACT-1`). Settled items vanish entirely with no
  history and no receipt list (`ACT-2`, `PAY-18`).
- **D27** Deletes the app.

### Day 7 review — 3★ (uz)

> chorvoqqa 4 ta xarajatni kiritdim, kim to'laganini ham tanlash mumkin ekan — bu zo'r. tez ishlaydi.
> hozircha yaxshi

*"I entered the 4 Charvoq expenses, and you can even choose who paid — that's great. Works fast. Good
so far."*

### Day 30 review — 1★ (uz)

> to'plam (bundle) yasadim va tugatdim. bir do'stim hali qabul qilmagan ekan — uning 65 mingi shundoq
> yo'qolib ketdi va menga tushdi. hech qanday ogohlantirish yo'q, orqaga qaytarib ham bo'lmaydi. keyin
> summani noto'g'ri yozib yubordim, tahrirlash yo'q, o'chirish yo'q. pul bilan ishlaydigan ilovada
> bunday bo'lmaydi. o'chirdim

*"I made a bundle and finalized it. One friend hadn't accepted yet — his 65,000 just vanished and
landed on me. No warning at all, and you can't undo it. Then I typed an amount wrong: no edit, no
delete. In an app that handles money this cannot happen. Deleted."*

### What he did instead

Wrote a 40-line Telegram bot for the group in one evening. It does splitting, it does netting, and it
does not require anyone's passport.

---

## 04 — Kamila Yigitaliyeva

**The genuine five-star fan.**

| | |
|---|---|
| Age / gender | 21 / f |
| Region | Tashkent city (Sergeli) |
| Occupation | UzSWLU, 3rd year; part-time English tutor, two pupils |
| Income | ~1,100,000 UZS/month (stipend + tutoring); mother is a nurse, no father |
| Device | iPhone 8, iOS 16.7.10 — 64 GB, permanently full, cannot run iOS 26 |
| Carrier | Uzmobile, 4G |
| Language | Oʻzbekcha |
| MyID | verified (provisioned) |
| Counterparties | 5 of 5 installed |

### Who she is

The poorest of the six and the most anxious about it. She is almost never the one who pays; she is
almost always the one who is covered, and the shame of not being sure whether she has paid Sarvarbek
back is a small, constant weight. She does not need a ledger to chase people. She needs a ledger to
prove to herself that she is not a freeloader.

**This is the debtor-side user, and the app is built almost entirely for her.**

### 30 days

- **D1** Provisioned on D3 actually — the delay is why Sarvarbek could not find her in the directory.
- **D3** Opens the app and it is already useful: the Home hero is a single figure of what she owes.
  She had it at 85,000 in her head. The app says 40,000, because two of the older ones were already
  settled. **Relief, on day 3.** First value.
- **D7** Osh expense arrives as a push. She has notifications on — of course she does — taps it, lands
  on the expense detail, reads the terms card, taps Accept. Two taps from the lock screen.
- **D8** Hands Sarvarbek 40,000 at the choyxona and records it on the spot as a 1:1 pair payment, not
  in the group, because Aleksandr had already warned the group about the group bug. Sarvarbek confirms
  from his own phone while she watches. It closes. She says out loud that this is the first time
  she has ever *known* she was square.
- **D10–D28** Runs the same loop five more times. It works five more times.
- **D14** Complains, mildly, that the Receive and Pay lists call each entry an "element"
  (`LOC-N4`) — "Toʻlov uchun elementlar yoʻq", "Nomsiz element". She reads it as a chemical element and
  finds it funny rather than confusing.
- **D17** The iPhone 8 is slow. Scrolling the balance list stutters, the money figures re-render
  constantly (`PERF-N1`), and long lists never release memory (`PERF-N2`). The app once relaunched
  itself while she was scrolling. She does not blame the app; she blames her phone, as she does for
  everything.
- **D19** Storage hits zero. She deletes 400 photos rather than the app — a meaningful signal.
- **D23** Activity's "Nomaʼlum sana" heading bothers her, because she wanted to show her mother the
  month. She cannot sort or date anything (`ACT-1`).
- **D25** Discovers the CSV export by accident, sends it to herself on Telegram, opens it in Excel on
  a university computer. It has real dates in it. She is delighted and slightly confused about why the
  export knows the dates and the screen does not.
- **D30** Daily user.

### Day 7 review — 4★ (uz)

> men doim qarzdor bo'lib yuraman, endi qancha ekani telefonimda turibdi. juda qulay. eski telefonimda
> sekinroq, lekin ishlaydi

*"I'm always the one who owes, and now the amount just sits there on my phone. Very convenient. It's
slower on my old phone, but it works."*

### Day 30 review — 5★ (uz)

> birinchi marta jumadan keyin "kimga qancha qarzdorman" deb boshim og'rimadi. sarvarbekka to'ladim, u
> tasdiqladi, ro'yxatdan o'chdi. so'rashning ham hojati yo'q, hammasi o'zi ko'rinib turadi. faqat
> "Faoliyat" bo'limida hammasi "Noma'lum sana" deb turadi, buni tuzatinglar. va "element" degan
> so'zni almashtiringlar 🙂 5

*"For the first time my head didn't hurt after Friday wondering who I owe and how much. I paid
Sarvarbek, he confirmed, it came off the list. You don't even need to ask, it's all just visible.
Only, in the Activity tab everything says 'Unknown date' — please fix that. And change the word
'element' 🙂 5"*

### What she did instead

Nothing — she replaced her Notes list with the app and kept it. The lesson: **the app's real user is
the debtor, not the creditor**, and the debtor never asked for a ledger. Every blocker in this cohort
sits on the creditor side or the group side.

---

## 05 — Aleksandr Tsoy

| | |
|---|---|
| Age / gender | 22 / m |
| Region | Tashkent city (Mirzo Ulugʻbek); Korean-Uzbek family, Russian-schooled |
| Occupation | INHA University CS; junior iOS intern at a Tashkent product company |
| Income | 6,500,000 UZS/month (intern salary) |
| Device | iPhone 15 Pro, iOS 26.1 — sees the full glass UI |
| Carrier | Beeline, 4G |
| Language | English (app set to en; speaks ru at home, uz with the group) |
| MyID | verified (provisioned) |
| Counterparties | 5 of 6 installed |

### Who he is

The person in every friend group who ends up doing tech support. He is also an iOS developer, so his
review is the most technically precise one in the cohort and the most useful to the team. He is not
hostile; he wants it to work.

### 30 days

- **D1** Provisioned. Immediately notices the app lock is on by default and nobody asked (`ONB-9`).
- **D3** First 1:1 debt with Sarvarbek. The full loop — record, send for approval, accept, pay,
  confirm — works end to end. First value, day 3.
- **D5** Runs the group experiment deliberately: records a cash payment in "Juma osh", then walks
  across the room and looks at Sarvarbek's phone. Nothing. Checks the Activity badge: zero
  (`PAY-12`). Pulls to refresh: nothing. Concludes correctly that the receiver is never told the
  request exists in a group scope (`PAY-B1`), and that the payer's own record of it is device-local
  for 24 hours (`PAY-1`).
- **D6** Posts the finding in the group: **"guruhda pul to'lamang, faqat shaxsiy chatda"** — don't pay
  in the group, only in direct chats. Every subsequent settlement in this cohort's cluster follows his
  rule. The group product is dead by day 6, by user consensus.
- **D8** Notices the netting asymmetry: he and Sarvarbek owe each other 50,000 and 30,000 from two
  different Fridays. In their 1:1 chat these net to 20,000 automatically. The identical pair of
  amounts inside the group does not net at all (`NET-1`). Same money, two answers, depending on which
  screen it was entered from.
- **D11** Times the group thread cold-open on the osh group: about 15 seconds of skeleton before
  anything renders, and it gets worse each week. Correctly infers one detail request per expense,
  batched six at a time, with nothing shown until the last batch lands (`PERF-1`).
- **D13** Notes the "chat" has no composer (`CHAT-1`) and that nothing updates live — the thread only
  moves on pull-to-refresh, on re-entry, or on a push (`REALTIME-OFF`, `PUSH-N4`). Two people sitting
  at the same table cannot see each other's actions.
- **D16** Appreciates, sincerely, the payment receipt card: "Cash confirmation pending" / "Recorded" /
  "Not recorded" / "Receivers disagree", and the quote-vs-executed reconciliation line. Says it is the
  most honest piece of UI in the app and that most Uzbek fintech would have lied there.
- **D19** Appreciates the idempotency: kills the app mid-payment on purpose, reopens, taps again, gets
  the same request back instead of a duplicate.
- **D30** Still using it, 1:1 only, with three people. Would install the next build.

### Day 7 review — 3★ (en)

> Works. Direct chats are solid — record, send for approval, they accept, you pay, they confirm.
> Group flows are another story, still testing.

### Day 30 review — 4★ (en)

> One month with 5 friends. Verdict: use 1-on-1 chats only, never groups. In a group, when you record
> a cash payment the other person's phone is never told it exists — no card, no button, no badge — so
> the debt stays open forever, and after 24h even you lose the record of it. Also: two debts that
> cancel out net automatically in a direct chat but not in a group, which is the same maths giving two
> answers. Opening our osh group takes ~15s because it fetches every expense one at a time. No text
> messages in a "chat". Nothing updates live. That said — the pair flow genuinely works, the payment
> receipt is the most honest screen I've seen in a local app (it tells you when it did NOT record
> something), and killing the app mid-payment doesn't create a duplicate. 4 stars for the 1-on-1 half.
> Fix groups and it's a 5.

### What he did instead

Kept the app for pairs and told the group to stop using the group. **A user reverse-engineered the
product's own blocker list in six days and routed around it** — which is a strength of his and an
indictment of the group scope.

---

## 06 — Otabek Rasulov

| | |
|---|---|
| Age / gender | 23 / m |
| Region | Tashkent viloyat (Chirchiq); commutes to TATU |
| Occupation | Part-time student; drives a 2007 Nexia, Yandex Go in the evenings |
| Income | 3,200,000 UZS/month |
| Device | iPhone X, iOS 16.7.10 — cannot run iOS 26 |
| Carrier | Mobiuz, 4G in Tashkent / 3G on the Chirchiq road |
| Language | Oʻzbekcha |
| MyID | verified (provisioned) |
| Counterparties | 5 of 9 installed |

### Who he is

Drives the group everywhere and collects benzin money. Also drives four Chirchiq neighbours into the
city most mornings — 15,000 a head — and those four are not, and will never be, app users.

### 30 days

- **D2** Provisioned. Immediately hits the thing that defines his month: his amounts do not divide.
  35,000 for three. 50,000 for three. 45,000 for four in a car that fits four. `SPLIT-1` refuses the
  equal split *after* he taps Create, having previewed "≈ 11 667 soʻm" with an approximation sign that
  told him rounding was fine (`SPLIT-2`).
- **D3** Learns the workaround: Custom, and type every person's share by hand until the allocated
  total matches exactly (`SPLIT-3`). For a three-way fuel split this is three decimalPad entries and a
  subtraction he does in his head at a petrol station.
- **D6** Records the Charvoq fuel run and it works — 240,000 over 6 divides. First value, day 6.
- **D8** Finds that "Record a Debt" is buried one level deeper in a group than in a 1:1 chat — the
  group's top level offers only "New expense", and a straight loan is under "More ways to record…"
  (`DEBT-15`). He mostly records loans, not shared bills.
- **D9** The 40,000 cash handover to Sarvarbek that neither of them could ever confirm (see persona 01).
- **D12** Uses the app in the car on the Chirchiq road. On stalled 3G every tap greys the button and
  spins for the full 60-second URLSession default with no cancel (`NET-N1`). Once, at the Qibray
  underpass, it simply would not open — nothing is cached, so with no signal there is no ledger at all
  (`NET-N2`, `NET-01`). His paper daftar in the glovebox works in the underpass.
- **D14** No offline state exists: each screen fails separately with its own banner and its own Retry
  (`NET-N3`). He taps Retry four times across four tabs.
- **D19** Stops opening it. Reverts to a voice message in the group: "bolalar benzin 12 mingdan".

### Day 7 review — 2★ (uz)

> benzin puli 35 ming, 3 kishi. teng bo'lishga qo'ymadi. o'zim 11 667 deb qo'lda yozib chiqdim. shuncha
> ish nimaga kerak

*"Fuel money 35,000, 3 people. It wouldn't let me split it equally. I typed 11,667 in by hand myself.
Why all that work?"*

### Day 30 review — 2★ (uz)

> mashinada 3G da har bosganda bir daqiqa kutasan va bekor qilib ham bo'lmaydi. yo'l ostidan o'tganda
> umuman ochilmaydi — internet yo'q bo'lsa hech narsa ko'rinmaydi, hatto avval yozganlarim ham.
> daftarim bardachokda turibdi va u har doim ishlaydi. ovozli xabar tezroq. o'chirmadim, lekin
> ochmayapman

*"In the car on 3G you wait a minute after every tap and you can't even cancel. Going under the
overpass it doesn't open at all — with no internet nothing shows, not even what I already wrote. My
notebook is in the glovebox and it always works. A voice message is faster. I haven't deleted it, but
I don't open it."*

### What he did instead

Voice messages and the glovebox daftar. His four Chirchiq passengers were never candidates —
`DEBT-1` means they would each have to install, pass MyID and accept, for 15,000 soʻm.

---

## 07 — Nodirbek Xolmatov

**The bachelor party organiser.**

| | |
|---|---|
| Age / gender | 27 / m |
| Region | Fargʻona city |
| Occupation | Events / tandir catering agency, coordinator |
| Income | 7,000,000 UZS/month (seasonal, weddings) |
| Device | iPhone 12, iOS 26.0 |
| Carrier | Ucell, 4G |
| Language | Oʻzbekcha |
| MyID | verified (provisioned) |
| Counterparties | 5 of 14 installed |

### Who he is

Organising Bekzod's *yigit oshi* — fourteen men, a Chimyon guesthouse for one night (1,400,000), meat
and drink (600,000), two Damas vans (400,000). Total 2,400,000, about 171,000 a head. He has done this
five times for five different friends and the collection is always the ugly part. He installed the app
specifically to stop being the one who chases fourteen people.

### 30 days

- **D2** Provisioned. Creates the group "Bekzod bo'ydoqlik".
- **D2** **The counterparty wall.** He needs fourteen. Directory search finds two (both got beta slots
  through him). Contact sync finds three more. Nine are simply not reachable: the picker only ever
  lists registered accounts, there is no free-text name and no placeholder person (`DEBT-1`, `FIT-01`).
- **D3** Tries Invite a Friend on five numbers. Each produces an "Invite message" with a Share button
  — which shares an install text containing **his own phone number** and no link, because the server
  mints a URL it deliberately never shows (`DEBT-20`, `FIT-04`). One friend replies asking why he sent
  his own number. Two of the five numbers are already registered and return 409 with "This person
  already has an account. Add them from your contacts" — but Contacts has no add-by-number and no
  directory lookup, so he must save the number in iOS Contacts and re-sync (`DEBT-3`).
- **D4** **The stranger.** Searching "Nodir" in Add Members he taps the wrong row and adds an unknown
  registered user to the group. There is no remove. No swipe, no long-press, no menu item — the
  backend exposes POST and GET on members and nothing else (`GRP-1`, `GRP-REMOVE`). A stranger is now
  an active member of a bachelor party group and can see every expense in it. Nobody asked the
  stranger either (`DEBT-14`).
- **D5** Cannot rename the group either. The name he typed in a hurry is permanent (`GRP-1`).
- **D6–D9** Runs two ledgers in parallel: five people in the app, nine in a Telegram list. This is
  strictly worse than one ledger, and he knows it by D7.
- **D9** Records the guesthouse expense. 1,400,000 over 14 — but only five participants exist in the
  group, so the split is over five and wrong. He re-does it as five custom shares of 171,000 with the
  remainder unallocated. Three of the five accept. Partial value, day 9.
- **D12** Every group expense is silently stamped as a binding legal instrument and the acceptance is
  bound to a hashed document (`GRP-4`). One friend messages him privately asking why a bachelor party
  needs him to legally accept anything.
- **D15** Realises he cannot block or report the stranger either. There is no block and no report
  anywhere in the app (`FIT-BLOCK`).
- **D18** Archives the group — the only exit an owner has, irreversible from the app — and stops using
  Qarz-Qurs.

### Day 7 review — 2★ (uz)

> 14 kishilik bo'ydoqlik kechasi. 5 tasi ilovaga kirdi, 9 tasi yo'q. ro'yxatdan o'tmaganini qo'shib
> bo'lmas ekan, ismini ham yozib bo'lmaydi. demak baribir ro'yxatni Telegramda yuritaman. ikkita
> ro'yxat bir ro'yxatdan yomonroq

*"A bachelor party for 14. 5 of them got into the app, 9 didn't. You can't add someone who isn't
registered, you can't even type their name. So I'm keeping the list in Telegram anyway. Two lists are
worse than one."*

### Day 30 review — 1★ (uz)

> qidiruvda "Nodir" deb yozib guruhga notanish odamni qo'shib yuboribman. chiqarib bo'lmaydi! guruh
> nomini ham o'zgartirib bo'lmaydi. bloklash degan narsa umuman yo'q. bo'ydoqlik kechasi xarajatlarini
> begona odam ko'rib turibdi. guruhni arxivladim va boshqa ochmadim

*"I searched 'Nodir' and added a stranger to the group. You can't remove them! You can't rename the
group either. There's no block at all. A stranger is looking at the expenses for a bachelor party. I
archived the group and never opened it again."*

### What he did instead

Went back to what he has always done: a Telegram list, a voice note the night before, and standing at
the door of the van collecting cash.

---

## 08 — Gulnora Yoʻldosheva

| | |
|---|---|
| Age / gender | 34 / f |
| Region | Tashkent city (Yakkasaroy) |
| Occupation | Primary school teacher, 22 years' service in the family |
| Income | 3,400,000 UZS/month |
| Device | iPhone SE (2020), iOS 18.4 |
| Carrier | Uzmobile, 4G |
| Language | Русский (app resolved to ru) — reads Cyrillic comfortably, Latin Uzbek slowly |
| MyID | not attempted |
| Counterparties | 1 of 6 installed |

### Who she is

Organises the staffroom lunch run — six teachers, a cafe near the school, 45,000–60,000 a head, twice
a month. Was schooled in Russian, reads Uzbek Cyrillic fluently and Latin Uzbek with visible effort,
which is the single most under-modelled literacy fact in the Uzbek market.

### 30 days

- **D1** Installs from the App Store after a colleague mentions it. **The app opens in Russian.** Her
  phone reports `ru-UZ`, iOS offers no Uzbek display language, and `LocalizationManager` matches the
  first of en/ru/uz in `Locale.preferredLanguages` (`LOC-N16`). She would have preferred Uzbek — in
  Cyrillic, which the app does not have in any case.
- **D1** Does not find the language switcher. It is a footnote-sized glass pill in the top-right corner
  of the welcome screen (`ONB-18`). She reads the Russian, which is fine for her, and moves on.
- **D1** Enters her number. "Введите код, отправленный на +998 …" and a live countdown. **No SMS
  arrives.** There is no SMS integration in the backend at all (`ONB-2`).
- **D1** Taps Resend. 60-second lock. Taps again. Again. On the fifth attempt within the hour the
  button relabels itself to roughly an hour's wait (`ONB-11`).
- **D2** Force-quits and relaunches, hoping to find an "enter code" screen. Instead she gets step 1/6
  again with an **empty** phone field and an info line explaining that verification starts over. She
  retypes all nine digits and spends another SMS she will never receive (`ONB-11`).
- **D2** Asks a colleague, who has the same problem.
- **D3** Deletes the app.

### Day 7 review — 1★ (ru)

> смс не приходит. открылось на русском, узбекский нашла не сразу. код так и не пришёл, пробовала пять
> раз

*"The SMS doesn't arrive. It opened in Russian, I didn't find Uzbek straight away. The code never came,
I tried five times."*

### Day 30 review — 1★ (ru)

> так и не смогла войти ни разу. коллеги пишут в тетрадке, и я тоже. жаль, идея хорошая

*"I never managed to log in even once. My colleagues write it in a notebook, and so do I. A shame, the
idea is good."*

### What she did instead

The staffroom notebook, which has worked for eleven years.

---

## 09 — Shahzod Berdiyev

| | |
|---|---|
| Age / gender | 26 / m |
| Region | Samarqand (near Registon) |
| Occupation | Hotel front desk; freelance guide in season |
| Income | 4,200,000 UZS/month |
| Device | iPhone 11, iOS 26.0 |
| Carrier | Beeline, 4G |
| Language | Oʻzbekcha (Tajik at home) |
| MyID | verified (provisioned) |
| Counterparties | 3 of 5 installed |

### Who he is

Runs the Samarqand ↔ Tashkent shared taxi for three colleagues who commute to a training course every
other week. 250,000 for the car, 62,500 a head. He books it, he pays the driver, they pay him back
somewhere between the Registon and the toll road.

### 30 days

- **D2** Provisioned. Two colleagues installed; the third has a Samsung and is out of the question.
- **D5** Records the first run. 250,000 over 4 = 62,500 exactly — divisible, accepted, previewed
  honestly. Both colleagues accept from the push. First value, day 5. He is pleased; this is a real
  improvement over the group chat.
- **D7** First settlement. One colleague hands him 62,500 in cash at the roadside. **He cannot record
  it.** The row he is owed on offers Copy amount and Share only; only the payer can start a settlement
  (`FLOW-01`). He talks the colleague through doing it on his own phone, standing on the hard shoulder
  with the boot open, on a 4G signal that keeps dropping. It works, eventually, in the 1:1 chat.
- **D11** The second colleague simply never records it. Shahzod has the cash in his pocket and the app
  says he is still owed 62,500. There is no reminder, no nudge, no chase, no due-date notification —
  nothing leaves the app at all (`EFF-03`, `DUE-1`). He cannot even message him inside the app
  (`CHAT-1`).
- **D14** Every second week is the same trip with the same three people and the same amount. There is
  no recurring debt, no repeat-last, no template and no duplicate anywhere (`EFF-01`). He retypes the
  whole form each time. The "Period" field looks like it might automate something and does nothing —
  free text nobody reads (`EXP-3`).
- **D18** Notices the Uzbek grammar. Every sentence naming a person prints the case suffix detached:
  "Siz Alisher ga qarzdorsiz" instead of "Alisherga" (`LOC-N5`). As a guide who corrects tourists'
  Uzbek for a living, this irritates him disproportionately.
- **D22** Notices "Juftlik" as the label for a one-to-one money chat — the word for a couple or a
  mating pair (`LOC-N8`). Shows it to a colleague. They laugh.
- **D30** Still using it, for two people, for one repeated trip.

### Day 7 review — 3★ (uz)

> samarqand–toshkent taksi 250 ming, 4 kishi — 62 500 dan chiqdi, hammasi joyida. ikki hamkasbim
> qabul qildi. hozircha yaxshi

*"Samarqand–Tashkent taxi 250,000, 4 people — it came out at 62,500 each, all correct. Two colleagues
accepted. Good so far."*

### Day 30 review — 3★ (uz)

> yo'lda pulni menga berishadi, lekin olganimni o'zim yoza olmayman — faqat bergan odam yozarkan.
> bittasi hech qachon yozmadi, qarz osilib qoldi va eslatib qo'yadigan narsa ham yo'q. har safar bir xil
> safarni qaytadan yozaman, nusxa olish yo'q. "Siz Alisher ga qarzdorsiz" deb yozadi — "Alisherga"
> bo'lishi kerak, qo'shimcha ajralib turibdi. va shaxsiy chatni "Juftlik" deb atashibdi 🙂 3

*"On the road they hand me the money, but I can't record that I received it — only the person who gave
it can. One of them never recorded it, so the debt is left hanging and there's nothing to remind him.
Every time I retype the same trip, there's no copy. It writes 'Siz Alisher ga qarzdorsiz' — it should
be 'Alisherga', the suffix is detached. And they've called a private chat 'Juftlik' (a couple) 🙂 3"*

### What he did instead

Kept the app for the trip, kept the chasing in Telegram. His verdict: it is a good record and a
useless collector.

---

## 10 — Anastasiya Kim

| | |
|---|---|
| Age / gender | 29 / f |
| Region | Tashkent city (Mirobod) |
| Occupation | Marketing manager at a payments company |
| Income | 18,000,000 UZS/month |
| Device | iPhone 14, iOS 26.1 |
| Carrier | Ucell, 4G |
| Language | Русский |
| MyID | verified (provisioned) |
| Counterparties | 4 of 6 installed |

### Who she is

Korean-Uzbek, Russian-schooled, Tashkent professional. Her circle books a Charvoq dacha for a weekend
(1,800,000 for six), splits it, and **nobody in that circle has carried cash since about 2021.**
Everything is a Click or Uzum transfer, screenshotted into the group chat. She works at a payments
company, so she evaluates the app professionally as well as personally.

### 30 days

- **D2** Provisioned. Appreciates the design immediately — on iOS 26 the glass surfaces look current
  and the typography is careful. She says so.
- **D4** Records the dacha, splits it six ways, four accept. 300,000 each. First value, day 4.
- **D4** **The killer.** Taps Pay to settle her own share. The sheet is titled "Записать платёж", it
  carries a **Cash** badge, and the server's own message says no bank transfer was initiated. There is
  no Payme, no Click, no Uzum, no Humo, no Uzcard. `PaymentMethodEnum` has exactly one case
  (`PAY-20`). Every settlement in the app requires two people to physically meet with banknotes.
- **D5** Explains to the group that they will have to keep using Click and just... not tell the app.
  Which means the app's balances are permanently wrong, because a Click transfer cannot be recorded
  as a payment by the receiver either (`FLOW-01`).
- **D8** Notices the sealed badge on the expense detail and reads what it means. Every group expense
  is silently marked as a binding legal instrument — the flag defaults to true server-side, the
  client cannot opt out, and nothing discloses it before the tap (`GRP-4`). The pair scope defaults
  the opposite way, so identical money is legally framed differently depending on which screen it was
  started from (`DEBT-10`).
- **D9** This is the point where she turns against the product, and it is a social objection, not a
  technical one: **asking six friends to legally accept a hashed obligation document for a weekend
  dacha reads as an accusation.** She would rather be out 300,000 than send that.
- **D10** Also cannot attach the booking confirmation or the Click screenshot. No camera button, no
  attach button, no gallery picker anywhere, and no endpoint that would accept a file (`NO-PHOTO`).
  Her group chat is 80% screenshots.
- **D12** Objects, on principle, to a face scan and passport for splitting a dacha bill
  (`FIT-GATE-1`). She notes that her own employer's KYC is lighter than this and it moves actual
  money.
- **D15** Deletes it.

### Day 7 review — 2★ (ru)

> приложение красивое, дизайн современный. но платить можно только наличными — ни Click, ни Payme, ни
> Uzum. у нас никто наличку не носит. смысл?

*"Nice-looking app, modern design. But you can only pay in cash — no Click, no Payme, no Uzum. Nobody
in our circle carries cash. What's the point?"*

### Day 30 review — 2★ (ru)

> Разделили дачу на Чарваке. Оказалось, приложение помечает это как «юридическое доказательство» и
> просит друзей принять обязательство по документу с хешем. Это ужин с друзьями, а не договор займа —
> отправить такое неудобно перед людьми. Плюс паспорт и скан лица ради счёта за дачу, плюс нельзя
> прикрепить ни чек, ни скрин перевода. Дизайн отличный, продукт не про нас. Удалила.

*"We split a dacha at Charvoq. It turns out the app marks it as 'legal evidence' and asks friends to
accept an obligation against a hashed document. This is dinner with friends, not a loan contract —
sending that to people is awkward. Plus a passport and a face scan for a dacha bill, plus you can't
attach a receipt or a transfer screenshot. Great design, wrong product for us. Deleted."*

### What she did instead

Click transfers and screenshots in the group chat, as before. **For the Tashkent professional segment
the cash-only rail is a larger blocker than MyID**, and the legal framing is a larger blocker than
both.

---

## 11 — Bekzod Toshpoʻlatov

| | |
|---|---|
| Age / gender | 24 / m |
| Region | Andijon city |
| Occupation | Assistant in a household-goods doʻkon |
| Income | 3,800,000 UZS/month |
| Device | iPhone XR, iOS 18.3 |
| Carrier | Mobiuz, 4G |
| Language | Oʻzbekcha |
| MyID | failed |
| Counterparties | 2 of 5 installed |

### Who he is

Eats at the same choyxona with the same four friends three or four times a week — 25,000–40,000 a
head, settled in cash within days, entirely informally. He installed it because one friend did.

### 30 days

- **D1** Gets through the phone step on the staging build. Reaches step 3/6 and is asked for a birth
  date and a passport series and number.
- **D1** **App lock throws him out mid-signup.** He leaves the app to open Gallery and find the photo
  of his passport page. From step 3 onward the onboarding session already counts as logged in, and app
  lock is on by default because nobody asked (`ONB-9`). He comes back to a full-screen "App Locked"
  over an unfinished signup. His phone has no passcode enrolled, so the Unlock pill is replaced with
  "Turn off app lock", which he eventually finds and taps. He gets back in, but he has no idea what
  just happened.
- **D2** Enters the passport details. Both rows go green. Ticks the consent toggle. Taps Continue.
  **"That didn’t go through. Check the details and try again."** It names nothing, because the two
  fields the server actually rejected (`phone_number`, `phone_confirmation_token`) have no entry in
  the client's field-label map and the client has no code to send them at all (`ONB-3`).
- **D2–D4** Retypes the passport number five times. Compares it letter by letter against the physical
  booklet. Tries with and without spaces. Asks his friend to check. There is no input he can change
  that fixes it.
- **D4** Taps "Skip for now" instead. Lands on Home. **Everything is a wall.** Zero balance hero, an
  inert receive/pay bento, a shield glyph and a Verify card where Direct chats belong, "Nothing
  outstanding" with a "Record a debt" button that does not open a form — it opens the MyID sheet.
  Chats is one full-screen Verify card. Activity is empty (`ONB-7`, `FIT-GATE-1`).
- **D5** Sees a message telling him to contact support. There is no phone number, no email, no
  Telegram handle and no in-app support entry anywhere (`FIT-SUPPORT`). Deletes the app.

### Day 7 review — 1★ (uz)

> pasport raqamini besh marta kiritdim, har safar "ma'lumotlarni tekshiring" deyaveradi. qaysi joyi
> xato ekanini aytmaydi. kitobchaga qarab yozdim, baribir o'tmadi

*"I typed my passport number five times, every time it says 'check the details'. It doesn't say which
part is wrong. I copied it from the booklet and it still didn't go through."*

### Day 30 review — 1★ (uz)

> "hozircha o'tkazib yuborish" bosdim, ichkariga kirdim — hamma joy bo'sh, hech narsa yozib bo'lmaydi,
> qaysi tugmani bossam MyID chiqadi. "qo'llab-quvvatlashga murojaat qiling" deb yozadi, lekin ilovada
> na raqam bor, na pochta. choyxona hisobi uchun shuncha narsa kerakmi? o'chirdim

*"I pressed 'skip for now' and got inside — everything is empty, you can't record anything, whichever
button I press MyID comes up. It says 'contact support', but there's no number and no email in the
app. Is all this needed for a choyxona bill? Deleted."*

### What he did instead

Nothing changed. The four of them keep doing what they did: whoever has cash pays, and it evens out.

---

## 12 — Muhammadali Qodirov

| | |
|---|---|
| Age / gender | 19 / m |
| Region | Namangan city |
| Occupation | Transport college, 2nd year |
| Income | ~600,000 UZS/month (stipend; parents pay for food) |
| Device | iPhone 8, iOS 16.7.10 — 64 GB, 400 MB free, battery health 74% |
| Carrier | Uzmobile, 3G most of the day |
| Language | Oʻzbekcha |
| MyID | not attempted |
| Counterparties | 0 of 4 installed |

### Who he is

The cheapest possible version of this cohort: four college friends, a choyxona, 20,000–25,000 a head,
somebody always short. He is the person for whom 20,000 soʻm genuinely matters.

### 30 days

- **D1** Deletes two games to make room for the install. Opens it. Welcome screen, Get Started, types
  nine digits, taps "Kod yuborish".
- **D1** The button greys out and spins. On a stalled 3G radio that accepted the handshake, no timeout
  is configured anywhere in the client, so it spins for the full 60-second URLSession default with no
  way to cancel (`NET-N1`). He force-quits twice thinking the phone has frozen.
- **D1** Eventually gets "Kod yuborildi" and a countdown. **No SMS arrives** (`ONB-2`).
- **D1** Resends. 60-second lock, then another countdown, then nothing. Resends three more times.
  On the fifth request within the hour the CTA relabels to roughly an hour's wait (`ONB-11`).
- **D2** Tries once more in the morning. Nothing. Checks that his number is right. Checks the Messages
  app twice. Asks in the group whether anyone got a code; nobody has installed it.
- **D2** Deletes the app to get the storage back.

### Day 7 review — 1★ (uz)

> kod kelmadi

*"The code didn't come."*

### Day 30 review — 1★ (uz)

> besh marta so'radim, keyin "bir soatdan keyin" deb yozib qo'ydi. sms umuman kelmadi. tugmani bosgandan
> keyin bir daqiqa aylanadi, bekor qilib ham bo'lmaydi. telefonimda joy ham yo'q edi, o'chirdim

*"I asked five times, then it wrote 'in about an hour'. The SMS never came at all. After you press the
button it spins for a minute and you can't cancel it either. There was no space on my phone anyway, so
I deleted it."*

### What he did instead

The same as before: whoever has money pays, and everyone remembers. For 20,000 soʻm nobody writes
anything down.

---

## 13 — Zilola Nazarova

| | |
|---|---|
| Age / gender | 31 / f |
| Region | Buxoro city; Tajik-Uzbek family |
| Occupation | Nurse, city polyclinic |
| Income | 3,200,000 UZS/month |
| Device | iPhone 11, iOS 18.2 |
| Carrier | Beeline, 4G |
| Language | Oʻzbekcha |
| MyID | refused |
| Counterparties | 2 of 9 installed |

### Who she is

In a women's *gap* — nine women, monthly, a restaurant, and a rotating pot. Each month one of them
takes the collection. This is a rotating savings circle, one of the most important informal financial
institutions in the country, and it is the exact use case a debt app in Uzbekistan should own.

### 30 days

- **D1** Installs. Reaches step 3/6.
- **D1** **The consent document is in English.** On a phone set to Uzbek, the step renders its title,
  field labels and buttons in Uzbek and then drops an English legal card into the middle of them:
  "Qarz-Qurs Public Offer and Personal Data Consent", three English bullets, and a toggle whose label —
  the sentence being legally agreed to — is English. Continue stays disabled until that English
  sentence is switched on (`ONB-5`). She cannot read it.
- **D2** Shows it to her husband, who reads a little English and gets as far as the words about
  biometric and liveness processing. He tells her not to give passport and face data to a private app
  for a restaurant bill. She agrees with him. **MyID refused.**
- **D3** Out of curiosity she asks the two gap members who did install what the app can do for a gap.
  There is no fund, no pool, no target amount, no contribution progress, no pot owned by the group
  (`FIT-02` — the `DebtFundingMode` enum with `.totalTarget` exists in the binary, is translated into
  all three languages, and is referenced by nothing). A gap can only be modelled as nine separate
  one-directional debts owed personally to whoever typed them in.
- **D5** The other structural problem, which no ledger finding covers: **of the nine women in the gap,
  two have iPhones.** The rest carry Samsung A-series and Redmi handsets. Even a perfect version of
  this app is unreachable for seven of nine counterparties (`DEBT-1` compounded by platform).
- **D12** Stops.

### Day 7 review — 2★ (uz)

> gap uchun kerak edi, lekin ilovada gap yoki umumiy qozon degan narsa yo'q ekan, faqat qarz. va
> pasport so'raydi. kelishuv matni ingliz tilida, o'qiy olmadim

*"I needed it for our gap, but there's no gap or shared pot in the app, only debts. And it asks for a
passport. The agreement text is in English, I couldn't read it."*

### Day 30 review — 1★ (uz)

> erim "xususiy ilovaga pasport va yuz skanerini bermang" dedi, to'g'ri aytdi — ovqat hisobi uchun-a.
> gapdagi to'qqiz ayoldan faqat ikkitasida iPhone bor, qolganida Android. bizga umuman to'g'ri kelmadi

*"My husband said 'don't give a passport and a face scan to a private app', and he was right — for a
meal bill of all things. Of the nine women in our gap only two have an iPhone, the rest are Android.
It didn't suit us at all."*

### What she did instead

The gap runs the way it has always run: a notebook kept by whoever is hosting, and a Telegram group.

---

## 14 — Ozodbek Ergashev

| | |
|---|---|
| Age / gender | 28 / m |
| Region | Qashqadaryo (Qarshi; shifts at Shoʻrtan) |
| Occupation | Gas-processing plant technician, 15/15 shift |
| Income | 6,500,000 UZS/month |
| Device | iPhone 12, iOS 26.0 |
| Carrier | Mobiuz, 4G in Qarshi / nothing on site |
| Language | Oʻzbekcha |
| MyID | failed |
| Counterparties | 1 of 6 installed |

### Who he is

Five colleagues share two cars to the plant and back, fifteen days on, fifteen off. Fuel money, about
40,000 a head per rotation, settled in the car park. He has never left the country and has never
needed a passport for anything.

### 30 days

- **D1** Installs on a colleague's recommendation. Gets through the phone step on staging.
- **D2** Step 3/6 asks for a passport series and number and accepts **exactly two capital Latin letters
  and seven digits** — placeholder "AD1234567" (`ONB-10`). His internal passport is the old
  non-biometric booklet. The format does not match, and the field refuses it with "Check the format of
  the passport data."
- **D2** There is no other document type. The request always asserts `is_resident: true`, the phone
  field is hardcoded to +998 with no country control, and there is no alternative identity path
  anywhere (`ONB-10`).
- **D3** Learns from the welcome copy that MyID is supposedly optional, taps "Skip for now" twice, and
  discovers that it is not: the only bearer token the backend mints comes from a SUCCEEDED MyID
  completion, and every money surface is a gate card (`ONB-4`, `ONB-7`).
- **D3** He would need to apply for a biometric passport — a government appointment, a fee, and weeks
  of waiting — in order to write down 40,000 soʻm of petrol.
- **D4** Deletes it.

### Day 7 review — 1★ (uz)

> pasportim eski, seriyasi to'g'ri kelmadi. AA1234567 shaklida bo'lishi kerak ekan, meniki unaqa emas.
> boshqa hujjat qabul qilmaydi

*"My passport is the old type, the series doesn't fit. It has to be in the AA1234567 form, mine isn't
like that. It doesn't accept any other document."*

### Day 30 review — 1★ (uz)

> biometrik pasportim yo'q, demak ilovaga umuman kira olmayman. "keyinroq" desang ham ichkarida hech
> narsa ochilmaydi. benzin pulini yozib qo'yish uchun pasport olib kelish kerakmi? kulgili

*"I don't have a biometric passport, so I can't get into the app at all. Even if you say 'later',
nothing opens inside. Do I need to go and get a passport to write down fuel money? Ridiculous."*

### What he did instead

A shared note in the car's WhatsApp group. His colleagues never installed it.

---

## 15 — Aziza Yusupova

| | |
|---|---|
| Age / gender | 23 / f |
| Region | Xorazm (Urganch) |
| Occupation | Freelance SMM manager, two small clients |
| Income | 3,500,000 UZS/month |
| Device | iPhone 13, iOS 26.0 |
| Carrier | Ucell, 4G |
| Language | Oʻzbekcha |
| MyID | verified (provisioned) |
| Counterparties | 3 of 4 installed |

### Who she is

Organiser of a four-person Chimyon trip with university friends who are now scattered — one in
Tashkent, one in Urganch, one in Nukus. She books everything from her phone and the others transfer
via Click. Her actual job is coordination, and she is very good at it, which makes her a demanding
judge of a coordination tool.

### 30 days

- **D3** Provisioned. Three of four installed — the Nukus one refused MyID.
- **D6** Records the trip: guesthouse 480,000, transport 320,000, food 240,000. Divides by four cleanly.
  Two accept. First value, day 6.
- **D6** **Cannot attach anything.** No camera button, no attach button, no gallery picker on any
  create form or detail screen, and no endpoint that would take a file (`NO-PHOTO`). Her whole workflow
  is screenshots: the guesthouse booking, the Click receipt, the photo of the bill at the roadside
  cafe.
- **D7** Cannot write a sentence either. The thread looks exactly like a messenger — grouped bubbles,
  avatars, timestamps, a floating bar — and the bar holds two pills and nothing else. No text field, no
  keyboard, no reactions (`CHAT-1`). She cannot answer "nega men 240 ming to'lashim kerak?" inside the
  app. The only text she can ever put into the ledger is an expense title, and there is no note field
  on the debt form either (`DEBT-9`).
- **D11** Second trip, same three people, same shape. Retypes everything: no recurring, no template,
  no duplicate, no repeat-last (`EFF-01`).
- **D14** Also cannot bring in her existing list. There is an Export button and no counterpart —
  nothing imports a daftar, an Excel sheet or a Telegram note (`EFF-02`).
- **D19** Stops opening it. Does not delete it, because she is the kind of person who keeps a tool in
  case the next version is better.
- **D23** Last open.

### Day 7 review — 3★ (uz)

> chimyonga chiqdik, xarajatlarni kiritdim, chiroyli bo'lishtirib berdi. lekin kvitansiya rasmini qo'ya
> olmadim va izoh yozadigan joy ham yo'q. skrinshotsiz men ishlay olmayman

*"We went to Chimyon, I entered the expenses and it split them nicely. But I couldn't attach a photo of
the receipt and there's nowhere to write a comment. I can't work without screenshots."*

### Day 30 review — 2★ (uz)

> chat ko'rinishida, lekin yozib bo'lmaydi. rasm yo'q, izoh yo'q, hech narsa yo'q — faqat summa. har
> safar bir xil sayohatni qaytadan yozasan, nusxa olish yo'q. eski ro'yxatimni ham ko'chirib bo'lmaydi.
> Telegramda skrinshot tashlash osonroq. o'chirmadim, shunchaki ochmayapman

*"It looks like a chat, but you can't write in it. No photos, no comments, nothing — just an amount.
Every time you retype the same trip, there's no copy. And you can't bring your old list in either.
Throwing a screenshot in Telegram is easier. I haven't deleted it, I just don't open it."*

### What she did instead

Telegram, with screenshots, as she always has. Her verdict is the sharpest in the cohort: *it is shaped
like a chat and it cannot carry a sentence.*

---

## 16 — Rustam Yoʻldoshev

| | |
|---|---|
| Age / gender | 30 / m |
| Region | Surxondaryo (Termiz) |
| Occupation | Customs broker's assistant |
| Income | 6,000,000 UZS/month |
| Device | iPhone 12, iOS 18.7 |
| Carrier | Uzmobile, 4G |
| Language | Oʻzbekcha |
| MyID | verified (provisioned) |
| Counterparties | 2 of 7 installed |

### Who he is

Bought eight tickets to a concert in Termiz at 180,000 each — 1,440,000 on his own card — and needs to
collect from seven people, several of whom he knows only through work. This is the highest-stakes
single amount in the cohort and exactly the moment a ledger should earn its place.

### 30 days

- **D1** Provisioned. Buys the tickets on D1 and immediately tries to record who owes him.
- **D2** **Two of seven are reachable.** The rest are colleagues and a cousin's friend; the picker only
  lists registered accounts and there is no free-text name, no placeholder person and no unsent IOU
  (`DEBT-1`, `FIT-01`). Two of the seven are in his phonebook but not on the app; three are not even in
  his phonebook, and Contacts has no add-by-number and no directory lookup (`DEBT-3`).
- **D3** Tries the invite path. Contacts → Invite a Friend → nine digits → "Prepare Invitation" →
  an "Invite message" section with a Share button. **It shares no link.** The server mints a URL that
  the app deliberately never shows, because it resolves to nothing; what gets shared is an install text
  containing his own phone number (`DEBT-20`, `FIT-04`).
- **D4** Tries the other side. Contacts → Invites → "Enter Invite Code / Join with a code a friend
  shared" — a live, chevroned, tappable row. He types a code a friend sent him and presses Accept. It
  links nobody. The sheet stays open with an error haptic: "Invite codes aren't available yet — ask
  your friend to add you from their contacts" (`DEBT-2`). The server-side accept action always returns
  a null inviter and no invites table exists.
- **D5** Records two debts against the two reachable people. One accepts. The other never sees the push.
- **D6** Realises the app is tracking 360,000 of 1,440,000 and that he is running the other 1,080,000
  in Telegram anyway.
- **D8** Deletes it.

### Day 7 review — 1★ (uz)

> 8 ta konsert chiptasi oldim, 7 kishidan yig'ishim kerak. ilovaga faqat 2 tasini qo'sha oldim,
> qolganlari ro'yxatdan o'tmagan. ism yozadigan joy ham yo'q

*"I bought 8 concert tickets, I need to collect from 7 people. I could only add 2 of them to the app,
the rest aren't registered. There isn't even anywhere to type a name."*

### Day 30 review — 1★ (uz)

> "do'stni taklif qilish" tugmasini bosdim — havola bermaydi, o'zimning telefon raqamimni yuboradi
> xolos. do'stim yuborgan kodni kiritmoqchi bo'ldim, "hali ishlamaydi" deb yozdi. unda bu tugmalar
> nega turibdi? 1 440 000 so'mdan ilovada 360 mingi turibdi, qolgani baribir Telegramda. o'chirdim

*"I pressed the 'Invite a Friend' button — it doesn't give a link, it just sends my own phone number. I
tried entering a code my friend sent and it said 'not available yet'. Then why are those buttons there?
Out of 1,440,000 soʻm the app holds 360,000, the rest is in Telegram anyway. Deleted."*

### What he did instead

A numbered list in the concert Telegram group, ticked off as people paid. Collected everything except
one person's 180,000, which he wrote off.

---

## 17 — Aygul Seytnazarova

| | |
|---|---|
| Age / gender | 25 / f |
| Region | Qoraqalpogʻiston (Nukus); Karakalpak |
| Occupation | English teacher at a private learning centre |
| Income | 3,000,000 UZS/month |
| Device | iPhone XR, iOS 18.6 |
| Carrier | Uzmobile, 4G in Nukus, patchy outside |
| Language | Oʻzbekcha (Karakalpak at home; app has no Karakalpak) |
| MyID | refused |
| Counterparties | 1 of 5 installed |

### Who she is

Splits cafe bills with four colleagues from the centre, 30,000–50,000 a head, once or twice a week.
The most linguistically capable person in this cohort — and, because of that, the one who refuses.

### 30 days

- **D1** Installs. Notices there is no Karakalpak and runs it in Uzbek, which she reads fine.
- **D2** Reaches step 3/6 and hits the English consent card in the middle of an otherwise Uzbek screen
  (`ONB-5`). **She reads it.** She taps "Full terms" and reads the ten or so paragraphs of English
  markdown behind it, covering biometric and liveness processing, retention, and the transfer of
  identity material.
- **D2** She refuses. Not because she cannot read it, but because she can. Her objection is specific:
  a face scan and a passport, with a consent she is being asked to tick in a language most of her
  neighbours cannot read, in exchange for splitting a 35,000 soʻm cafe bill.
- **D3** Points out to a colleague that of the five of them, she is the only one who could have read
  what she was agreeing to — everyone else would have ticked it blind or asked a relative.
- **D4** Tries once out of curiosity to see what is available without verifying, and finds the shell:
  Chats is a single Verify card, every money surface is a gate (`FIT-GATE-1`, `ONB-7`).
- **D5** On a trip out of Nukus with no signal, the app has nothing cached at all — four separate
  failure banners across four tabs, each demanding its own Retry, and no honest "you are offline"
  state anywhere (`NET-N2`, `NET-N3`).
- **D6** Deletes it.

### Day 7 review — 2★ (uz)

> kelishuv matni faqat ingliz tilida. men o'qidim — yuz skaneri, biometrik ma'lumot, saqlash muddati.
> kafe hisobi uchun buni imzolamayman

*"The agreement text is in English only. I read it — face scan, biometric data, retention period. I'm
not signing that for a cafe bill."*

### Day 30 review — 1★ (uz)

> ingliz tili o'qituvchisiman, shuning uchun o'qiy oldim va rad etdim. o'qiy olmagan odam nimani
> belgilayotganini bilmaydi — o'zbekcha ekranning o'rtasida inglizcha hujjat turibdi. bu to'g'ri emas.
> qoraqalpoqcha ham yo'q

*"I'm an English teacher, so I could read it, and I refused. Someone who can't read it won't know what
they're ticking — there's an English document sitting in the middle of an Uzbek screen. That isn't
right. And there's no Karakalpak either."*

### What she did instead

The colleagues keep a tally on the whiteboard in the staff kitchen.

---

## 18 — Timur Sabirov

| | |
|---|---|
| Age / gender | 35 / m |
| Region | Navoiy; Tatar Uzbekistani family |
| Occupation | Mechanical engineer, NGMK (Navoiy Mining and Metallurgical Combine) |
| Income | 14,000,000 UZS/month |
| Device | iPhone 15, iOS 26.1 |
| Carrier | Humans, 4G |
| Language | Русский |
| MyID | verified (provisioned) |
| Counterparties | 4 of 7 installed |

### Who he is

Organises a Sarmishsoy / Nurota weekend for seven colleagues twice a year, plus the monthly Friday
plov at a Navoiy choyxona. Methodical, reads the whole form, opens every disclosure, sets due dates
because he believes in due dates. If the product has a power user in this cohort, it is him.

### 30 days

- **D2** Provisioned. Opens "More Options" on the first form he sees. Sets a currency, a Period and a
  due date on everything (`EXP-2`).
- **D4** Records the Sarmishsoy weekend: 1,750,000 across seven, 250,000 a head. Divides cleanly. Four
  accept. First value, day 4.
- **D5** Discovers that "Period" is free text nobody reads and that it sits next to "Due date" with
  nothing explaining the difference between them (`DEBT-17`, `EXP-3`). Fills both anyway, out of habit.
- **D9** The due dates pass. **Nothing happens.** No push, no badge, no SMS, no email; both sides just
  see a passive overdue pill on their own screen. There is no Remind, Nudge or Chase button anywhere,
  and the backend registers no scheduler at all (`DUE-1`, `EFF-03`). Chasing is still his job, by
  phone, exactly as before.
- **D12** Notices the netting asymmetry independently of Aleksandr: two colleagues owe each other from
  two different weekends, and in a group those do not cancel out, while the same two amounts in a 1:1
  chat do (`NET-1`). He calls this the single strangest thing in the product.
- **D14** Tries the bundle flow as the documented workaround for netting and abandons it at nine or ten
  taps, before hitting `BUNDLE-1`. Lucky.
- **D16** A colleague hands him cash in the group scope and it can never be confirmed (`PAY-B1`). He
  redoes it as a 1:1 and it works.
- **D18** **Finds the one thing he genuinely likes.** The Activity CSV export: a proper UTF-8 file with
  a BOM so Excel opens it correctly, CRLF line endings, RFC 4180 quoting, and — he checks — a leading
  apostrophe on cells that begin with `=` so a counterparty's name cannot execute as a formula. He is
  an engineer and this detail impresses him more than anything else in the app. He notes with some
  irony that the export has dates while the Activity screen it was generated from does not (`ACT-1`).
- **D30** Still using it, monthly, for the plov, in 1:1 chats only.

### Day 7 review — 3★ (ru)

> Заполнил всё аккуратно, срок оплаты поставил. Разделило корректно, четверо приняли. Пока просто
> аккуратный список — посмотрим, что будет к сроку.

*"Filled everything in carefully, set the due date. It split correctly, four accepted. So far it's just
a tidy list — let's see what happens when the date comes."*

### Day 30 review — 3★ (ru)

> Срок оплаты поставить можно, но он никого никогда не уведомляет — ни пуша, ни значка, ни письма.
> Значит напоминать всё равно мне, то есть ровно та работа, ради которой я это ставил. В группе
> встречные долги не схлопываются, а в личном чате схлопываются — одна и та же арифметика, два разных
> ответа. Наличные в группе подтвердить нельзя вообще. Отдельно отмечу экспорт в CSV: сделан по-взрослому,
> с BOM и экранированием формул — видно, что кто-то думал. Забавно, что в экспорте даты есть, а на
> экране «Активность» всё под «Неизвестная дата». 3.

*"You can set a due date, but it never notifies anyone — no push, no badge, no email. So reminding is
still my job, which is exactly the work I installed this for. In a group, offsetting debts don't cancel
out, but in a direct chat they do — same arithmetic, two different answers. Cash in a group can't be
confirmed at all. Separately I'll note the CSV export: it's done properly, with a BOM and formula
escaping — you can see someone thought about it. Funny that the export has dates while the Activity
screen shows everything under 'Unknown date'. 3."*

### What he did instead

Kept the app as a record, kept a phone call as the collection mechanism, and kept the CSV.

---
---

## Cohort synthesis

### Numbers

| Metric | Value |
|---|---|
| Personas | 18 |
| Week (day 7) mean | **2.11** (38/18) |
| Month (day 30) mean | **1.94** (35/18) |
| Week distribution | 4★ ×1, 3★ ×5, 2★ ×7, 1★ ×5 |
| Month distribution | 5★ ×1, 4★ ×1, 3★ ×3, 2★ ×4, 1★ ×9 |
| Reached first value at all | 11/18 (61%) |
| ...by day 7 | 9/18 (50%) |
| Churned before day 30 | 12/18 (67%) |
| Churned in week 1 | 5/18 (28%) |
| Recommend yes / maybe / no | 1 / 4 / 13 |
| MyID verified / refused / failed / not attempted | 12 / 2 / 2 / 2 (12 verified only because provisioned) |
| Counterparty coverage | 58 of 119 needed counterparties reachable in-app (**49%**) |

Week-to-month movement is **downward** (mean delta −0.17): 3 up, 10 flat, 5 down. This cohort's
frictions are cumulative — the group scope, the counterparty wall and the absence of any chase
mechanism all take one to three weeks to become undeniable, and the honeymoon is a working split
preview on day 4 to 7.

### The five findings that decided this cohort

1. **`PAY-B1` — a group cash handover can never be confirmed.** This is the single most damaging
   finding for "friends, cafes, osh and trips", because the group is the natural container for it. Six
   personas hit it. One (Aleksandr) diagnosed it in five days and instructed the others to abandon the
   group scope entirely. **The group product was dead by user consensus on day 6 in the one cluster
   where every counterparty was installed.**
2. **`DEBT-1` / `FIT-01` — the counterparty must already be a registered, MyID-verified user who then
   accepts.** 49% coverage across the cohort, and that number is flattered by the six-person student
   cluster being provisioned wholesale; outside it, coverage is 28 of 78 (**36%**). For Nodirbek (14
   needed) and Rustam (7 needed) this
   forced a permanent second ledger in Telegram, which is strictly worse than one ledger and is why
   both churned.
3. **`FLOW-01` — a creditor cannot record that they received cash.** The persona with the strongest
   motive to install a debt app — the one who always pays — is the persona the product cannot serve at
   all. Sarvarbek and Shahzod both hit this in week one, and neither ever recovered a good opinion.
4. **`EFF-03` / `DUE-1` — no reminder, nudge or chase exists anywhere,** combined with **`CHAT-1` — the
   chat cannot carry a message.** The app records but does not collect, and it removes the one channel
   (a sentence) through which collection actually happens. Every persona in this cohort went back to
   Telegram for the chasing, including the ones who kept the app.
5. **`SPLIT-1` / `SPLIT-2` — an equal split is refused unless the soʻm total divides exactly,** with
   the button enabled and the preview showing "≈". In this cohort's real amounts, three-way splits
   failed roughly two times in three. Otabek hit it on almost every fuel run.

### Runners-up

`BUNDLE-1` (silently drops an un-accepted share and the payer eats it — cost Jasurbek 65,000 and the
cluster's confidence), `ACCEPT-1` (no in-app route to accept — one reflexive "Don't Allow" during
signup permanently stranded Dilnoza's 40,000), `PAY-20` (cash-only, no Click/Payme/Uzum — fatal for
the Tashkent professional segment), `GRP-1`/`GRP-REMOVE` (a mis-added stranger is permanent),
`ACT-1` ("Nomaʼlum sana" over the entire ledger — the moment three separate personas stopped taking
the app seriously), `ONB-5` (English-only consent), `ONB-10` (2-letter/7-digit passport format).

### What actually worked, and for whom

- **The 1:1 pair loop is genuinely good.** Record → send for approval → accept → pay → confirm works
  end to end, nets reciprocal debts automatically, survives an app kill without duplicating, and the
  receipt card refuses to over-claim. Four personas used it happily.
- **The debtor-side experience is the product's real strength.** Kamila — the poorest persona in the
  cohort, on an iPhone 8 that cannot run iOS 26 — is the only five-star, and the reason is that she is
  never the creditor. She never needed to chase, never needed the group, and never needed to ask
  anyone for anything. The app told her what she owed and let her clear it.
- **The CSV export impressed the one engineer who looked at it.** BOM, CRLF, RFC 4180 quoting, formula
  injection escaping. It is the most professionally executed thing in the build.
- **The payment receipt's honesty** ("Not recorded", "Receivers disagree", "Nothing was created") was
  called out unprompted by the most technical persona as better than local fintech norms.

### Eight things this cohort did that the ledger does not predict

1. **iOS-only is a counterparty blocker of the same order as MyID.** Zilola's gap has nine women and
   two iPhones. Ozodbek's car pool has one. No amount of ledger remediation reaches those people. The
   ledger models "must be a registered user" but not "must own an iPhone", and in this market the
   second constraint is larger than the first.
2. **The social cost of asking suppressed usage more than any bug.** Anastasiya would rather absorb
   300,000 soʻm than send six friends a hashed obligation document to accept for a weekend dacha. The
   legal framing (`GRP-4`, `LEGAL-CLAIM`) is not merely a disclosure problem — it changes what the act
   of splitting a bill *means* between friends, and it did so silently.
3. **Literacy increased refusal.** The one persona who could read the English consent document is the
   one who refused MyID because of it. `ONB-5` is filed as a comprehension defect; in practice, fixing
   the translation may *raise* the refusal rate, not lower it.
4. **Users reverse-engineered the blocker list and self-organised around it.** Aleksandr's rule —
   "never pay in a group, only in direct chats" — propagated through the cluster in a day and became
   the standing convention. The group product degraded into fifteen bilateral ledgers, which is the
   worst of both designs.
5. **The always-pays creditor is the highest-intent installer and the worst-served user.** Every
   persona in this cohort who installed *because* they were owed money rated 2 or below. Every persona
   who installed because they *owed* money rated 3 or above. The product's motive and its capability
   point in opposite directions.
6. **Amounts this small make time the currency, not money.** At 20,000–40,000 soʻm a head, anything
   past about three taps loses to a Telegram message. Muhammadali's whole cohort would never write down
   20,000 in any tool. `SPLIT-3`'s manual long division (33,334 / 33,333 / 33,333) cost more attention
   than the money it was tracking.
7. **Three-way splits are the modal case and the one that fails.** Six-person osh at 240,000 divides
   perfectly. The far more common three-person kebab or taxi almost never does. The cohort's real
   `SPLIT-1` hit rate was about two failures in three attempts, far above what a uniform reading of the
   finding suggests.
8. **Nobody churned because of visual design.** Two personas praised it unprompted. Not one complaint
   in 36 reviews is about aesthetics, glass, motion or layout — and the three personas on devices that
   cannot run iOS 26 never saw the glass UI at all and did not notice its absence.

### If one thing were fixed for this cohort

Not MyID, and not the auth contract — those are table stakes that block *everything*, not this cohort
specifically. For "friends, cafes, osh and trips" the highest-leverage single fix is
**`FLOW-01` + `PAY-B1` together: let the creditor record that they received cash, and make a group
handover visible to its receiver.** Those two changes turn Sarvarbek, Shahzod and Nodirbek from 1–2
star churners into the app's natural evangelists, because in this cohort the person holding the phone
at the end of the meal is almost always the person who is owed.
