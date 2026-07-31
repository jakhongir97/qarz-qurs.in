# Cohort 06 — Workplace loans, avans and collections

_2026-07-31 · HEAD `b3f9bfc` · build 1.0.0 (45) · 19 synthetic personas_

> **SYNTHETIC PRE-MORTEM — NOT REAL USER RESEARCH.** Every person below is a fictional composite. No
> testimonial, retention forecast, or evidence of real sentiment is contained here. The value of this
> document is that every reaction is anchored to a verified friction in the build-45 ledger.

## Simulation ground rules (read this before believing any number)

**The auth wall is held constant, not wished away.** The ledger records `ONB-1` (verify-otp returns no
session, the client's decode fails) and `ONB-2` (no SMS integration exists anywhere in wepay) as blockers
that stop **100% of new users at step 2/6**. Simulated literally, all 19 personas would be 1★ on day 1,
every downstream friction would be unobservable, and this cohort would carry zero product-fit signal.

So this cohort is simulated on the **counterfactual build where sign-in works** — a staging-pointed
TestFlight where the OTP round trip completes — and everything downstream of step 2/6 is simulated
exactly as the ledger describes it. Two consequences, stated plainly:

1. **The ratings below are a ceiling, not a forecast.** On today's HEAD every one of these 19 people is
   a 1★ who never reached a screen. The 2.11 month mean is what the product scores *after* its
   single largest defect is fixed.
2. **The `ONB-*` frictions are still simulated for the people who genuinely hit them** — the MyID gate
   (`FIT-GATE-1`, `ONB-4`), the face-scan failure, the missing document, the English consent card
   (`ONB-5`), the mid-onboarding permission prompt (`ONB-8`), the app lock (`ONB-9`). Three of the 19
   never get past identity, and that is modelled, not assumed away.

**One non-ledger fact dominates this cohort and must be said out loud: Qarz-Qurs is iOS-only.**
The ledger's counterparty blockers (`FIT-01`, `DEBT-1`) assume the counterparty *could* install. In a
workplace cohort — mardikor day-labourers, seamstresses, waiters, drivers, factory shop floor — most
counterparties are on cheap Android or keypad phones and **cannot install at any price**. Across the 19
personas, 63 of 286 needed counterparties (22%) were reachable in-app, and roughly two thirds of the
gap is device platform, not `FIT-01`. This is the cohort's real ceiling and it is invisible in the
ledger because the ledger only reads code.

**Hierarchy is the second structural finding.** `DEBT-13` and `FIT-01` require the counterparty to tap
Accept. In an Uzbek workplace you do not send your director a request to confirm he owes you money.
Four personas in this cohort are owed money by someone above them; none of them could record it.

---

## Cohort at a glance

| # | Name | Age | Region | Role | MyID | Installed / needed | 1st value | D7 | D30 | Churn |
|---|---|---:|---|---|---|---:|---:|---:|---:|---:|
| 01 | Dilnoza Raximova | 43 | Namangan | School bosh hisobchi, teachers' aid fund | verified | 6/28 | d9 | 2 | 2 | — |
| 02 | Sarvarbek Toshmatov | 29 | Tashkent city | Office kassa keeper, IT firm | verified | 14/22 | d2 | 4 | 4 | — |
| 03 | Oybek Nurmatov | 38 | Qashqadaryo | Construction brigadir, 11 mardikor | verified | 0/11 | — | 1 | 1 | d5 |
| 04 | Gulnora Yoʻldosheva | 51 | Samarqand | Katta hamshira, ward mutual fund | failed | 0/14 | — | 1 | 1 | d4 |
| 05 | Jasurbek Abdullayev | 26 | Andijon | Junior accountant, textile plant | verified | 4/60 | d6 | 3 | 2 | — |
| 06 | Nodira Ismoilova | 34 | Tashkent city | Bank branch HR, team lunches | verified | 6/9 | d3 | 3 | 3 | — |
| 07 | Rustam Qodirov | 47 | Fargʻona | School zavuch, owed by his director | verified | 1/5 | d11 | 2 | 2 | — |
| 08 | Kamola Rasulova | 31 | Tashkent viloyat | Bogʻcha methodist, staff kassa | refused | 0/9 | — | 1 | 1 | d2 |
| 09 | Aziz Yusupov | 36 | Buxoro | Restaurant manager, staff advances | verified | 3/14 | d8 | 2 | 3 | — |
| 10 | Elena Tsoy | 41 | Tashkent city | Chief accountant, logistics podotchyot | verified | 0/8 | — | 1 | 1 | d6 |
| 11 | Shahzod Mirzayev | 24 | Tashkent city | Startup dev, payday IOUs | verified | 5/5 | d1 | 5 | 5 | — |
| 12 | Bekzod Ergashev | 33 | Surxondaryo | Depot warehouse supervisor | verified | 2/6 | d12 | 2 | 2 | d21 |
| 13 | Mavluda Sattorova | 45 | Xorazm | Polyclinic bookkeeper, staff fund | verified | 5/22 | d10 | 2 | 2 | — |
| 14 | Otabek Xolmatov | 28 | Namangan | Distributor sales rep | verified | 2/3 | d4 | 4 | 3 | — |
| 15 | Zamira Abdurahmonova | 39 | Fargʻona (Margʻilon) | Tailoring workshop head, 16 staff | verified | 1/16 | — | 1 | 1 | d8 |
| 16 | Ravshan Tursunov | 55 | Navoiy | Mining plant shift supervisor | verified | 4/12 | d14 | 2 | 2 | — |
| 17 | Aygul Qalandarova | 30 | Qoraqalpogʻiston | School psychologist, aid box secretary | not_attempted | 0/19 | — | 1 | 1 | d3 |
| 18 | Timur Ramazanov | 37 | Tashkent city | Restaurant chain area manager | verified | 7/12 | d3 | 4 | 3 | — |
| 19 | Feruza Norqulova | 44 | Samarqand | Kollej accountant, salary advances | verified | 3/11 | d5 | 2 | 1 | d19 |

**Week mean 2.26 · Month mean 2.11 · 8/19 churned · 13/19 reached any first value · 7/19 by day 7 ·
recommend: 2 yes / 6 maybe / 11 no**

---

## 01 — Dilnoza Raximova

**43, F, Namangan city. Bosh hisobchi (chief accountant), school #17. 4.2 mln UZS/month.**
iPhone 11 bought used at Malika in 2023, iOS 18.6 — she has never updated it because the phone reports
1.1 GB free and the update refuses; she never sees the iOS 26 glass UI. Ucell, 4G. Runs the app in
Oʻzbekcha, but she was schooled in Cyrillic and reads the Latin strings slowly, sounding out
`Hisob-kitob qilingan`. MyID **verified** on the second attempt — she trusts it precisely because it is
a davlat xizmati and she already uses it on my.gov.uz.

**What she is replacing.** A 96-page ledger book and a Telegram group called "17-maktab kassa". Twenty-eight
teachers pay 200,000 soʻm a month into a mutual aid box; when someone has a to'y or a hospital bill they
take 2–3 mln out and repay over four months. She keeps the whole thing in the book and posts a photo of
the page to the group every payday.

**Days 1–3.** Heard about it from her nephew. Onboarding took eleven minutes: she left the app at step
3/6 to find her passport in the safe, came back to a full-screen **App Locked** wall (`ONB-9`) over an
unfinished signup and thought she had broken it. The English consent card in the middle of an otherwise
Uzbek screen (`ONB-5`) stopped her for a minute; she read the Uzbek label above it, decided the English
part was "the same thing", and ticked it. She got in.

**Days 3–8.** She looked for the fund. There is no fund. `FIT-02` is her whole product in one line: no
target amount, no pot, no contribution progress — a to'yona or a kassa can only be modelled as N separate
one-directional debts each owed personally to her. She created a group "17-maktab kassa", added the six
teachers who could be found in directory search, and started recording. Twenty-two teachers could not be
added at all: eighteen are on Android, two have keypad phones, two refused MyID. She posted the install
link in the Telegram group twice.

**Days 9–20.** First real value on day 9: six teachers' September contributions recorded and visible,
and one 1.5 mln loan to a colleague tracked correctly (she is the creditor, which is exactly the shape
the group debt form hardcodes — `DEBT-5`/`FIT-03` never bites her because she genuinely is always the
creditor). She keeps the book for the other twenty-two. Half-ledger.

**Days 21–30.** The Activity tab defeats her. Every row in her ledger sits under one heading,
**Nomaʼlum sana** (`ACT-1`), and there is no second section, ever. For a chief accountant a ledger with
no dates is not a ledger. She also retypes the same 28 contribution lines from an empty form every month
(`EFF-01`) — the "Davr" field looked like it would help and does nothing. She still opens the app twice
a week for the six, and still photographs her book page for the group.

> **Day 7 (uz, 2★)** — "Kassa uchun oldim. 28 ta oʻqituvchidan 6 tasi oʻrnata oldi, qolganlari androidda.
> Umumiy kassa degan narsa yoʻq ekan, faqat bittama-bitta qarz yozasan."
>
> _"I got it for the fund. Only 6 of 28 teachers could install it, the rest are on Android. There's no
> such thing as a shared fund here, you can only write debts one by one."_

> **Day 30 (uz, 2★)** — "Bir oy ishlatdim. Daftarim hali ham stolimda, chunki hamma odam ilovada yoʻq.
> Sanani ham koʻrsatmaydi — «Nomaʼlum sana» deb turadi, hisobchi uchun bu kulgili."
>
> _"I used it for a month. My notebook is still on my desk because not everyone is in the app. It doesn't
> even show dates — it says 'Unknown date', which is laughable for an accountant."_

**What she did instead:** kept the paper book as the master record and used Qarz-Qurs as a partial
mirror for six colleagues. Telegram photo of the page remains the thing everyone actually reads.

---

## 02 — Sarvarbek Toshmatov

**29, M, Tashkent city (Yunusobod). Office manager / kassa keeper, 40-person IT outsourcing firm.
12 mln UZS/month.** iPhone 13, iOS 26.0 — one of the few in the cohort who actually sees the glass UI.
Beeline, 4G everywhere. Runs the app in **Русский**; Russian-schooled, thinks in Russian for money.
MyID verified in under two minutes.

**What he is replacing.** A pinned message in a Telegram group and a Google Sheet nobody opens. He runs
the office kassa: 22 people pay 50,000 a month for coffee, water and the cleaner, and separately he
fronts 200,000–800,000 payday micro-loans to whoever asks, recovered on the 10th.

**Days 1–2.** Fastest onboarding in the cohort. Fourteen of 22 colleagues installed it the same week —
this is an IT company, everyone has an iPhone, and half of them installed it out of professional
curiosity before he even asked. First value on day 2: eight October kassa contributions recorded as a
group debt, all owed to him, all accepted within a day.

**Days 3–10.** The product works for him. Direction is explicit, the mode picker is inline, and the
"Saved as a draft → Send for approval" step (which annoyed other personas) reads to him as a sensible
two-man rule. He hit `SPLIT-1` once on a 250,000 taxi split across 3 and switched to Custom without
complaint. Cash settlements happen at his desk, in person, and the pair-chat Confirm/Dispute card works
exactly as designed.

**Days 11–30.** Three sustained irritations. He retypes the identical 22-line kassa every month
(`EFF-01`) — no recurring, no duplicate, no template, and the "Davr" free-text field taunts him. Nobody
is ever reminded of anything (`EFF-03`/`DUE-1`): the due date paints a pill on his own screen and that
is the entire mechanism, so he still writes "kassa!!" in Telegram on the 10th. And he cannot type a
sentence anywhere in the app (`CHAT-1`) — "why is this 80k?" has to be asked in Telegram, which means
Telegram is still open next to Qarz-Qurs all day. He also noticed `NET-1`: two colleagues who owe each
other net out automatically in a 1:1 thread and do not net inside his group.

He is the cohort's clearest case of genuine, sustained value, and still only 4★.

> **Day 7 (ru, 4★)** — "Для офисной кассы норм. 14 человек из 22 поставили, остальные на андроиде.
> Каждый месяц одно и то же вбиваю заново, повтора нет."
>
> _"Normal for the office kassa. 14 of 22 installed it, the rest are on Android. Every month I retype the
> same thing, there's no repeat."_

> **Day 30 (ru, 4★)** — "Пользуемся четвёртую неделю, споров стало меньше — все видят кто сколько должен.
> Минусы: нельзя написать сообщение внутри, нет напоминаний и нельзя повторить прошлый месяц одной
> кнопкой. Но телеграм-простыню это заменило."
>
> _"Fourth week of using it, fewer arguments — everyone sees who owes what. Downsides: you can't write a
> message inside, no reminders, and you can't repeat last month with one button. But it replaced the
> Telegram wall of text."_

**What he did instead:** kept Telegram for chasing and questions, moved the ledger itself into the app
for 14 of 22 people, kept the Google Sheet for the eight Android holdouts.

---

## 03 — Oybek Nurmatov

**38, M, Qarshi, Qashqadaryo. Construction brigadir, brigade of 11 mardikor day-labourers.
~8 mln UZS/month, highly variable.** iPhone XR bought used in 2022, iOS 18.7 — the XR cannot run iOS 26
at all. Ucell, 3G at the site, frequently nothing inside the structure. Oʻzbekcha. MyID verified on the
third attempt (dust on the front camera).

**What he is replacing.** A folded A4 sheet in his jacket pocket. Every morning he pays 80,000–150,000
avans to men who need money that day; every Saturday he settles the week and deducts the advances. Eleven
men, six days a week, roughly 40 lines a week. Amounts 100,000 to 1.2 mln.

**Day 1.** Signed in. Went straight to record his first advance and found there is no field for a name.
`DEBT-1` in one sentence: the counterparty picker only ever lists registered Qarz-Qurs accounts, there is
no free-text name, no placeholder person, no unsent IOU. He read that as a bug and looked for the button
for ten minutes.

**Days 2–4.** He asked the brigade. Of eleven men: seven have Android phones (mostly Xiaomi Redmi), three
have keypad phones, one has an iPhone 6s that cannot run the app. Zero installable counterparties. He
tried the invite flow (`FIT-04`/`DEBT-2`) and got a share message containing his own phone number and no
link, under a footer admitting invite codes cannot be redeemed. He also noticed that inside the site,
with no signal, the app shows nothing at all — not even yesterday's entries (`NET-01`/`NET-N2`).

**Day 5 — churn.** He deleted it. His exact summary to his cousin: "bu ishchisi bor odam uchun emas".

> **Day 7 (uz, 1★)** — "11 ta ishchimning birortasida iphone yoʻq. Ismini ham yozib boʻlmaydi. Nima uchun
> kerak bu?"
>
> _"Not one of my 11 workers has an iPhone. You can't even type in a name. What is this for?"_

> **Day 30 (uz, 1★)** — "Oʻchirdim. Daftar yaxshi."
>
> _"Deleted it. The notebook is better."_

**What he did instead:** the A4 sheet, unchanged. He is exactly the user the product describes itself as
replacing and the one it can serve least.

---

## 04 — Gulnora Yoʻldosheva

**51, F, Samarqand city. Katta hamshira (senior nurse), regional hospital. 3.2 mln UZS/month.**
iPhone 8 bought second-hand from a relative, iOS 16.7 — cannot run iOS 26, cannot run iOS 18. Uzmobile,
4G outside, nothing in the ward corridors. Oʻzbekcha, but she was schooled entirely in Cyrillic and finds
Latin Uzbek slower to read than Russian. **MyID failed.**

**What she is replacing.** A school exercise book. Fourteen nurses on her ward run a mutual box: 100,000
each per month, and she lends 300,000–900,000 to whoever needs it before payday.

**Days 1–4.** Onboarding reached step 3/6. She typed her birth date and passport series correctly — both
rows went green — and started the face scan. It failed four times: the corridor is lit by one fluorescent
tube, the iPhone 8's front camera is 7 MP and eight years old, and she was wearing a mask she did not
think to remove on the first two attempts. On the fourth failure she handed the phone to a younger nurse,
who also could not get it through.

She looked for a way to skip. The screen offered "Skip for now" and she took it — and landed on a Chats
tab that is a single **"MyID orqali tasdiqlang"** card with one button (`FIT-GATE-1`), a Home screen with
the same card where the chats strip should be, and nothing she could record. The Welcome screen had told
her MyID was optional (`ONB-4`). She then looked for a phone number to call and there is none anywhere in
the app (`FIT-SUPPORT`).

**Day 4 — churn.** She stopped opening it. She left it installed for another two weeks in case "they fix
the camera thing" and never opened it again.

> **Day 7 (uz, 1★)** — "Yuzimni skanerlay olmadi. 4 marta urindim, koridorda yorugʻlik kam. Ichkariga
> kira olmadim."
>
> _"It couldn't scan my face. I tried 4 times, there's not enough light in the corridor. I never got
> inside."_

> **Day 30 (uz, 1★)** — "Bir oy davomida bitta ham qarz yoza olmadim. Yordam telefoni ham yoʻq."
>
> _"In a whole month I couldn't record a single debt. There isn't even a support phone number."_

**What she did instead:** the exercise book. Her nurses now joke about "the app that wanted your face".

---

## 05 — Jasurbek Abdullayev

**26, M, Andijon. Junior accountant, textile plant. 4.5 mln UZS/month.** iPhone 12, iOS 26.0. Mobiuz,
4G. Oʻzbekcha. MyID verified quickly.

**What he is replacing.** A 1C export plus a personal Excel sheet. He processes avans requests from a
60-person shop floor: 300,000–800,000 against the next salary, deducted at source. Separately he and four
office colleagues lend each other 200,000–500,000 constantly.

**Days 1–6.** Signed in fine. Immediately understood the counterparty rule and immediately understood it
disqualified the shop floor: 60 workers, a handful of iPhones, none of them going to complete a
government face scan for the accountant's convenience (`FIT-01`, `DEBT-1`). He also went looking for an
import — there is an Export button in Activity and no counterpart anywhere (`EFF-02`), so his existing
book of 60 lines could only be re-keyed by hand, six taps at a time, and each line would need that person
to install and accept. He wrote the shop floor off on day 2.

First value on day 6 with the four office colleagues: four pair threads, running balances, correct
directions, cash settled at the desk with Confirm working.

**Days 7–20.** He liked it for those four. Then the accountant in him started reading the app critically.
`ACT-1`: the entire Activity tab renders under one heading, "Nomaʼlum sana". `ACT-2`: a settled debt does
not move to a history — it disappears from Activity, Home and both balance lists entirely, and in a group
there is no payment record at all. He tested this deliberately on day 14 by settling a 300,000 with a
colleague and then trying to prove, from the app, that it had been paid. He could not.

**Days 21–30.** He kept using it for the four colleagues at a reduced rate and moved his own record of
those four back into Excel alongside. He knocked a star off between week and month specifically because
of the vanishing-history test.

> **Day 7 (uz, 3★)** — "4 ta ofis xodimi bilan ishladi, 60 ta sexdagi ishchi bilan yoʻq. Avans registrini
> bu yerga koʻchira olmadim."
>
> _"It worked with 4 office staff, not with the 60 workers in the shop. I couldn't move the advance
> register here."_

> **Day 30 (uz, 2★)** — "Hisobchiman, menga sana kerak. Faoliyat boʻlimida hammasi «Nomaʼlum sana» ostida
> turibdi. Toʻlangan qarz esa umuman yoʻqoladi, arxiv yoʻq. Excel qoldi."
>
> _"I'm an accountant, I need dates. In the Activity tab everything sits under 'Unknown date'. And a paid
> debt disappears completely, there's no archive. Excel stayed."_

**What he did instead:** 1C and Excel for the plant, Qarz-Qurs plus a mirror in Excel for the four
colleagues.

---

## 06 — Nodira Ismoilova

**34, F, Tashkent city (Mirobod). HR manager, commercial bank branch. 9 mln UZS/month.** iPhone 15,
iOS 26.1. Beeline. **Русский.** MyID verified.

**What she is replacing.** A recurring argument. She books the branch's team lunches — nine people, one
card, 300,000–500,000 a time — and then spends two days collecting shares in Click transfers while people
say "I sent it" and "that was last week's".

**Days 1–3.** Onboarding clean. Six of nine colleagues installed within 48 hours (a bank branch skews
iPhone). First value on day 3: one lunch split, six shares accepted, three collected in cash the same
afternoon.

**Days 3–12.** `SPLIT-1` and `SPLIT-2` are her signature frictions and she hit them on the very first
bill. 340,000 across 7 people. The form showed her **"Teng boʻlinadi — 7 kishidan har biri ≈ 48 571 soʻm"**
with a reassuring `≈`, the Create button fully enabled and nothing written under it. She tapped it, felt
the error buzz, and got a red banner telling her the total must divide equally. Nothing told her the fix
was Custom. She worked out the division herself on the calculator app and typed seven separate figures.
This happened again on days 6, 9 and 11 — with 7 or 9 people, soʻm amounts almost never divide.

The second problem is `ACCEPT-1`. Her colleagues do not find the accept card. There is no in-app tap route
to it for a standalone group expense: the group bubble opens a summary sheet with a "Done" button and
nothing else, and the only route to Accept is the push notification — which arrives in English
(`ACCEPT-2`) reading "Nodira Ismoilova finalized an expense." on phones running in Uzbek and Russian. Two
people swiped it away, one had notifications off. Their shares stayed unaccepted for days and she had to
walk to their desks.

**Days 13–30.** Steady but unremarkable use. Roughly half her lunches go through the app, half through
Telegram and Click. She does not chase the branch manager for his share and never will, which quietly
removes the largest single line from every bill.

> **Day 7 (ru, 3★)** — "Обед на 340 000 на 7 человек не делится — приложение просто отказывается.
> Пришлось вручную по каждому вписывать."
>
> _"A 340,000 lunch for 7 people doesn't divide — the app just refuses. I had to type it in for each
> person by hand."_

> **Day 30 (ru, 3★)** — "Идея хорошая, но половина команды не поставила, а те кто поставил не жмут
> «принять» пока не напомнишь в телеграме. Так что телеграм всё равно нужен."
>
> _"Good idea, but half the team didn't install it, and those who did don't tap 'accept' until you remind
> them in Telegram. So you still need Telegram anyway."_

**What she did instead:** kept Telegram as the chase channel and Click as the rail; used the app as the
arithmetic and the record for roughly half the lunches.

---

## 07 — Rustam Qodirov

**47, M, Qoʻqon, Fargʻona viloyati. Zavuch (deputy head teacher), secondary school. 3.8 mln UZS/month.**
iPhone X bought used in 2021, iOS 16.7 — no iOS 26. Ucell, 4G. Oʻzbekcha; comfortable in Latin but slow.
MyID verified.

**What he is replacing.** Nothing, formally. He wants one specific thing recorded: in June he fronted
1,200,000 soʻm for the school director's daughter's to'y contribution on the understanding it would come
back after the summer. It has not. He has told nobody.

**Days 1–10.** He signed in and went looking for how to write "the director owes me 1,200,000". The form
was clear — direction picker, "Menga qaytaradi", a plain sentence naming the partner. Then the footnote:
**"Qarz kuchga kirishi uchun suhbatdoshingiz uni qabul qilishi kerak"** — the counterparty must accept
before it is real (`FIT-01`, and `DEBT-13` in mirror image).

That single line ends the product for him. He is not going to walk into the director's office and ask him
to install a debt app and press Accept on a claim against himself. He is also not going to leave a
half-recorded draft that the director might someday see. He never sends it.

**Days 11–30.** He got a small amount of unrelated value on day 11: one peer, a fellow zavuch, installed,
and they tracked a 400,000 mutual loan cleanly for three weeks. That is one counterparty out of five he
would have wanted. He opens the app maybe twice a week now.

He also observed that even if the director had installed it, there is no way to nudge anyone (`EFF-03`)
and nowhere to write a sentence explaining what the 1.2 mln was for (`CHAT-1`), and that if the director
one day handed him the cash in the corridor, **he** could not record having received it — only the payer
can start a settlement (`FLOW-01`).

> **Day 7 (uz, 2★)** — "Direktor menga 1 200 000 qarz. Yozdim — u qabul qilishi kerak ekan. Direktordan
> telefonini ochib tugma bosishini soʻray olmayman."
>
> _"The director owes me 1,200,000. I recorded it — and he has to accept it. I can't ask the director to
> open his phone and press a button."_

> **Day 30 (uz, 2★)** — "Rahbarga qarz yozadigan ilova emas ekan bu. Faqat teng odamlar bilan ishlaydi."
>
> _"This isn't an app for recording a debt against your boss. It only works between equals."_

**What he did instead:** nothing. The 1.2 mln remains unrecorded anywhere, which is exactly the state the
app was supposed to fix.

---

## 08 — Kamola Rasulova

**31, F, Chirchiq, Tashkent viloyati. Methodist, kindergarten #4. 3.0 mln UZS/month.** iPhone 11,
iOS 17.6, storage 94% full. Humans, 4G. Oʻzbekcha. **MyID refused.**

**What she is replacing.** A shared notebook in the staff room. Nine staff, 50,000 a month into a box for
birthdays and hospital visits, plus small payday loans.

**Days 1–2.** She read the Welcome screen, which told her MyID was needed and also that it was optional,
entered her number, got in, and reached step 3/6. Passport series, passport number, birth date, a live
camera face scan, and an English consent card in the middle of an Uzbek screen (`ONB-5`) she could not
read.

She stopped. Her reasoning, verbatim to her sister: MyID itself is fine, she uses it on the government
site — but that is the government's own site. Handing a passport number and a face scan to a private
application she found two days ago, to keep track of 50,000 soʻm contributions, is not a trade she will
make. She also flinched at the notification permission alert that appeared, unexplained, the instant her
code was accepted (`ONB-8`), and at the "App Locked" screen when she switched apps mid-signup (`ONB-9`).

She tapped "Skip for now" to see what happened and got the MyID gate card on Chats and Home
(`FIT-GATE-1`). Nothing was recordable. She looked for a contact address to ask whether the face scan was
mandatory and found only Terms and a privacy link (`FIT-SUPPORT`).

**Day 2 — churn.** Deleted.

> **Day 7 (uz, 1★)** — "Pasport va yuz skaneri soʻradi. Oddiy qarz daftariga nega bu kerak? Bermadim."
>
> _"It asked for a passport and a face scan. Why does a simple debt notebook need that? I didn't give it."_

> **Day 30 (uz, 1★)** — "oʻchirdim"
>
> _"deleted it"_

**What she did instead:** the staff-room notebook. She actively warned two colleagues off installing it.

---

## 09 — Aziz Yusupov

**36, M, Buxoro city. Restaurant manager, 14 staff. 7 mln UZS/month.** iPhone 13 Pro bought used at Mega
Planet, iOS 26.0. Ucell, 4G. Oʻzbekcha. MyID verified.

**What he is replacing.** His own memory, badly. Waiters and kitchen staff take 200,000–600,000 advances
against the month; turnover is high enough that he has twice paid an advance to someone who had already
taken one that week.

**Days 1–7.** Onboarding fine. He tried to onboard the staff and got three: the head chef, the bar
manager and one senior waiter — the three people who have been there longest and have iPhones. The other
eleven are on Android or are seasonal. He accepted this faster than most personas because he already
thinks of those three as "the people who matter".

**Days 8–20.** First value day 8. For those three the app is genuinely good: pair threads, direction
explicit, advances recorded in seconds, running balance visible. He stopped double-paying. This is the
first thing in a year that reduced an actual recurring loss.

**Days 21–30.** Two frustrations kept him at 3★ rather than 4. First, `FLOW-01`: when the head chef hands
him 400,000 back at the end of a shift, Aziz — the creditor — has no way to record it. There is no
"received" action on a row you are owed on; only the payer can start a settlement, and the head chef does
not open the app on his own. Aziz ends up standing next to him saying "open it, press pay, press record".
Second, `CHAT-1` — no way to write "this is for the fridge repair, not an advance" against a line.

He also tried a group for the whole kitchen once and hit `PAY-B1` before abandoning it: a cash handover
recorded in a group can never be confirmed by the receiver, because the receiver's app is never told it
exists.

His rating went **up** week→month, which is unusual in this cohort: week 2 reflected the failed staff
rollout, month 3 reflects that the three-person core stuck.

> **Day 7 (uz, 2★)** — "14 ta xodimdan 3 tasi qoʻshildi, ofitsiantlar tez almashadi. Shu 3 tasi bilan
> ishlayapti."
>
> _"3 of 14 staff joined, the waiters change quickly. It works with those 3."_

> **Day 30 (uz, 3★)** — "Uch kishi bilan yaxshi ishladi, avans yozib boraman, kim qancha olganini eslab
> qolish shart emas. Lekin pulni oldim deb men yoza olmayman — faqat toʻlagan odam yozadi, keyin kutib
> oʻtiraman."
>
> _"It worked well with three people, I record the advances and don't have to remember who took how much.
> But I can't record that I received the money — only the person who paid can, and then I sit and wait."_

**What he did instead:** kept a whiteboard in the office for the other eleven; the app is the record for
the three.

---

## 10 — Elena Tsoy

**41, F, Tashkent city (Chilonzor). Korean-Uzbek. Chief accountant, logistics company. 14 mln UZS/month.**
iPhone 14, iOS 26.0. Beeline. **Русский.** MyID verified in ninety seconds — she has no objection to it,
she deals with tax authority e-signatures daily.

**What she is replacing.** A "podotchyot" (accountable advances) tab in Excel. Eight drivers take
500,000–3 mln for fuel, road fees and repairs and settle with receipts weekly. She wanted a phone-side
mirror so she could answer "how much is Sherzod carrying?" without opening the laptop.

**Days 1–5.** She got in, opened Create Debt, and looked for the name field. There is not one. She read
the picker's empty state ("A debt has two sides. Start a chat with a contact first"), went to Contacts,
synced her phonebook, and got back a list containing three people — none of them drivers. `DEBT-1` and
`FIT-01`: the server discards every unmatched number on sync, so Contacts only ever shows people who
already have accounts.

She then did the thing an accountant does: she tested the boundary properly. Could she record a debt
against a name that is not a user? No. Could she import her eight lines? No — export exists, import does
not (`EFF-02`). Could she attach the driver's fuel receipt photo? No — there is no camera, attach or
gallery control anywhere in the product, and no endpoint that would accept a file (`NO-PHOTO`). Could the
ledger hold her full book if it ever did work? She read the "first 200" notice and filed `CAP-200`.

Her eight drivers: six Android, two iPhones on iOS 15 that cannot run the app.

**Day 6 — churn.** She uninstalled and wrote a two-line review. Her verdict internally: "это приложение
для друзей, не для учёта".

> **Day 7 (ru, 1★)** — "Нельзя просто вписать фамилию должника. Человек обязан скачать приложение и
> пройти биометрию. У меня 8 водителей на андроиде. Всё."
>
> _"You can't just type in a debtor's surname. The person is required to download the app and pass
> biometrics. I have 8 drivers on Android. That's it."_

> **Day 30 (ru, 1★)** — "Месяц простояло на телефоне пустое. Подотчёт веду в экселе как и вёл."
>
> _"It sat empty on my phone for a month. I keep the accountable advances in Excel just like before."_

**What she did instead:** Excel, unchanged, plus photos of receipts in a Telegram saved-messages folder.

---

## 11 — Shahzod Mirzayev

**24, M, Tashkent city (Sergeli). Backend developer, 12-person startup. 18 mln UZS/month.** iPhone 16,
iOS 26.1. Humans, 4G. Runs the app in **English**. MyID verified instantly; he had already used it for a
bank account.

**What he is replacing.** A Telegram thread titled "kim kimga qarz" that nobody scrolls back through.
Five people on his team lend each other 100,000–500,000 constantly: lunch, taxi, a charger, "cover me
till the 5th".

**Days 1–7.** He installed it, liked it, and got all five teammates on it inside one standup — young,
Tashkent, all-iPhone, all already MyID-verified for banking, and mildly entertained by trying a local
app. This is the only persona in the cohort with **5/5 counterparty coverage**, and it is why he is the
only 5★.

First value on day 1. The whole loop works for him end to end: pair debt with explicit direction, the
draft → "Send for approval" step, the other side accepts, cash settles at the desk, the receiver taps
Confirm, the balance moves. He specifically praised the receipt card for not over-claiming — "Recorded"
vs "Cash confirmation pending" vs "Not recorded" — which he recognised as a deliberate engineering
decision.

**Days 8–30.** Sustained daily use. His complaints are the complaints of someone who is actually using
the thing: no note field on a debt (`DEBT-9` — the signed acceptance document even has a blank "Note"
line), no reminders of any kind (`EFF-03`), nothing cached offline so the metro is dead time
(`NET-N2`), no message field (`CHAT-1`), and no live update — a debt his colleague records two metres
away does not appear until he pulls to refresh (`PUSH-N4`).

He stayed at 5★ anyway, on the grounds that it solved the problem it claimed to solve for his group and
nothing else on the App Store does.

> **Day 7 (en, 5★)** — "our whole team installed it in one standup. lunch loans and payday IOUs finally
> in one place instead of a telegram thread nobody scrolls back."

> **Day 30 (en, 5★)** — "Still using it daily after a month. Direction picker is clear, cash confirm
> works, and the receipt actually tells you what did and didn't get recorded. Two asks: let me type a
> note on a debt, and remind me when something is due. Otherwise the best money app I have used here."

**What he did instead:** nothing — this is the one persona for whom Qarz-Qurs replaced the Telegram
thread outright.

---

## 12 — Bekzod Ergashev

**33, M, Termiz, Surxondaryo. Warehouse supervisor, border logistics depot, 6 loaders.
5 mln UZS/month.** iPhone XR, iOS 18.4 — no iOS 26. Uzmobile; 3G at the depot, and inside the steel
warehouse the radio holds a bar but passes nothing. Oʻzbekcha. MyID verified on the third attempt.

**What he is replacing.** A wall calendar with numbers written on it. Six loaders take 100,000–250,000
advances mid-week.

**Days 1–12.** He got two of six loaders installed — the two youngest. First value day 12, and only
just. The story of this persona is the network, not the product.

`NET-N1`: no request timeout is configured anywhere in the client, so on the depot's live-but-stalled
radio every tap on a primary button greys it out and spins for the full 60-second URLSession default
before an error appears. There is no cancel during that minute — the CTA is disabled while loading and
the sheet's Cancel button is disabled too. He learned to force-quit. He timed it once out of disbelief.

`NET-N2` and `NET-01`: nothing is cached. Opening the app inside the warehouse gives redacted grey
placeholder blocks and then an error card. Not yesterday's balances, not a cached chat list — nothing.
He has to walk to the gate to read a number he wrote himself.

`NET-N3`: the app never knows it is offline until a request fails, so instead of one honest "you have no
connection" state he gets four separate failure banners across Home, Chats, Activity and the thread, each
wanting its own Retry tap.

**Days 13–21.** He tried recording advances at the gate and settling inside, which is where he hit
`PAY-B1` — a cash handover recorded in the group could not be confirmed by the loader, because the
loader's app is never told it exists.

**Day 21 — churn.** He went back to the calendar.

> **Day 7 (uz, 2★)** — "Omborda aloqa yoʻq. Tugmani bosasan, bir daqiqa aylanadi, keyin xato chiqadi.
> Bekor qilish tugmasi ham yoʻq."
>
> _"There's no signal in the warehouse. You press the button, it spins for a minute, then an error comes
> out. There isn't even a cancel button."_

> **Day 30 (uz, 2★)** — "Internetsiz umuman ochilmaydi, hatto kechagi yozganingni ham koʻrsatmaydi.
> Bizning ishimizga toʻgʻri kelmadi."
>
> _"Without internet it doesn't open at all, it won't even show what you wrote yesterday. It didn't suit
> our work."_

**What he did instead:** the wall calendar, plus photographing it into a Telegram saved message.

---

## 13 — Mavluda Sattorova

**45, F, Urganch, Xorazm. Bookkeeper, city polyclinic. 3.4 mln UZS/month.** iPhone 11, iOS 18.1. Ucell,
4G. Oʻzbekcha. MyID verified.

**What she is replacing.** A hardback ledger and a Telegram group of 22 medical staff who each pay
150,000 a month into a mutual box.

**Days 1–10.** Same shape as persona 01 and worth recording twice because it is the cohort's most common
shape. She came looking for a fund and there is no fund: `FIT-02`. No target amount, no pot owned by the
group, no contribution progress. Twenty-two people can only be modelled as twenty-two separate debts each
owed personally to her. The enum for the missing feature is in the binary and translated into her
language; the feature is not.

Five of 22 installed. First value day 10 — five contributions and one 900,000 loan tracked correctly.

**Days 11–30.** She kept both books, and this is what made it a 2★ rather than a 3★: a partial ledger is
worse than either a full paper one or a full digital one, because now she has to remember which five
people are in which system. On day 19 she recorded a contribution twice — once in each — and spent
twenty minutes reconciling. She also hit `ACT-1` (everything under "Nomaʼlum sana") and `EFF-01` (retype
the same lines monthly).

She has not churned; she opens it weekly for the five, out of a sense that she should give it a chance.

> **Day 7 (uz, 2★)** — "Kassa uchun izladim, kassa yoʻq ekan. Har bir hamshira bilan alohida qarz yozish
> kerak."
>
> _"I was looking for a fund, and there is no fund. You have to record a separate debt with each nurse."_

> **Day 30 (uz, 2★)** — "22 kishidan 5 tasi kirdi. Qolganlarini telefonlaridan yozib boʻlmaydi. Yarim
> daftar, yarim ilova — bu yomonroq."
>
> _"5 out of 22 got in. The rest can't be written down from their phones. Half notebook, half app —
> that's worse."_

**What she did instead:** the hardback ledger stayed the master. The app is a five-person annex.

---

## 14 — Otabek Xolmatov

**28, M, Namangan city. Sales representative, FMCG distributor. 6 mln UZS/month plus commission.**
iPhone 12 mini, iOS 26.0. Mobiuz, 4G. Oʻzbekcha. MyID verified.

**What he is replacing.** Notes app entries with no dates. He and two colleagues on the same route lend
each other 200,000–700,000 between commission payouts, several times a month.

**Days 1–4.** Both colleagues installed within three days — three young men on iPhones, the easiest
counterparty situation in the cohort after persona 11. First value day 4. For two weeks it was genuinely
good: he stopped keeping a mental tally and the direction sentence removed the usual "no, you owe me"
exchange.

**Days 15–30.** Two things pulled him from 4 to 3.

`FLOW-01`: he is usually the lender. When Sardor hands him 500,000 in the car, Otabek cannot record it.
There is no receive-side settlement action anywhere — the Pay affordance is computed only for rows where
you are the debtor, and the three cash routes all act on a request the payer created. So the debt sits
open until Sardor remembers to open the app, which is often days.

`EFF-03`/`DUE-1`: he set due dates on two loans, both passed, and nothing happened. No push, no badge, no
SMS, and no Remind or Nudge button anywhere. The due date paints a pill on his own screen and that is the
entire mechanism.

He also hit `PAY-B2` once: after Sardor did record a handover, the debt detail screen still showed the
full amount with a live "Record Repayment" button, and tapping Pay landed on a green "Already Paid /
Nothing left to pay" card one tap later. Two screens, one tap apart, asserting opposite facts.

> **Day 7 (uz, 4★)** — "Ikki hamkasbim bilan ishlayapti, udobno. Kim qancha olganini endi eslamayman,
> ilova eslab turadi."
>
> _"It works with my two colleagues, convenient. I don't have to remember who took how much any more, the
> app remembers."_

> **Day 30 (uz, 3★)** — "Yaxshi, lekin pulni qaytarib olganimni oʻzim yoza olmayman. Hamkasbim ilovani
> ochmasa, qarz ochiq turaveradi. Muddat oʻtsa ham hech kim eslatmaydi."
>
> _"Good, but I can't record myself that I got the money back. If my colleague doesn't open the app, the
> debt just stays open. And when the due date passes nobody reminds anyone."_

**What he did instead:** still uses it, still messages in Telegram to say "men yozdim, qabul qil".

---

## 15 — Zamira Abdurahmonova

**39, F, Margʻilon, Fargʻona viloyati. Head of a tailoring workshop (tikuvchilik sexi), 16 seamstresses
on piece rate. 6.5 mln UZS/month.** iPhone 13, iOS 26.0. Ucell, 4G. Oʻzbekcha. MyID verified.

**What she is replacing.** A ruled exercise book with a column per week. Her seamstresses take
150,000–600,000 advances against piece-rate earnings, constantly, and the deduction happens at the
fortnightly payout.

**Days 1–8.** She got in easily and could not use it at all. Sixteen seamstresses: fourteen on Android
(Redmi and Samsung A-series), one on a keypad phone, one — her own niece — on an iPhone. One installable
counterparty out of sixteen.

She spent days 2–5 looking for a way to record a debt against a plain name, because that is what a
workshop ledger is. There is none (`DEBT-1`). She tried the invite flow and got a share message with no
link and a footer admitting invite codes cannot be redeemed (`FIT-04`). She tried adding her niece to a
group and then recording the other fifteen "through" her, which of course does not work. She also wanted
to photograph the signed advance slips her workers sign and found there is no attachment of any kind in
the product (`NO-PHOTO`).

**Day 8 — churn.** Deleted.

> **Day 7 (uz, 1★)** — "16 ta tikuvchi ayolim bor, hech qaysisida iphone yoʻq. Ismini yozib qoʻyadigan
> joy ham yoʻq."
>
> _"I have 16 seamstresses, none of them has an iPhone. There isn't even a place to write down a name."_

> **Day 30 (uz, 1★)** — "Menga kerak boʻlgan narsa: ism, summa, sana. Shu ham yoʻq."
>
> _"What I need is: a name, an amount, a date. Even that isn't there."_

**What she did instead:** the exercise book, unchanged.

---

## 16 — Ravshan Tursunov

**55, M, Navoiy. Shift supervisor, mining and metallurgical plant. 8 mln UZS/month.** iPhone 8 Plus
handed down from his son in 2023, iOS 16.7 — no iOS 26, and the battery reports 79% health. Beeline, 4G.
Schooled entirely in Cyrillic Uzbek; started in Oʻzbekcha, switched to **Русский** on day 3 because the
Latin script slowed him down more than reading Russian does. MyID verified on the fourth attempt.

**What he is replacing.** A "chorak kassa" — twelve men on his shift who each put in 250,000 a quarter
and draw out up to 3 mln for family events. It has run on trust and a shared notebook in the shift office
for eleven years.

**Days 1–13.** Language is the whole first week. In Oʻzbekcha he met `LOC-N4` immediately — the Receive
and Pay screens call every entry an **"element"** ("Toʻlov uchun elementlar yoʻq", "Nomsiz element"),
which in Uzbek reads as a chemical element or a machine component. He asked his son whether the app was
about money or chemistry. He then met `LOC-N3`: the settled state has five different Uzbek names across
the app — "Toʻlangan", "Hisob-kitob qilingan", "Hammasi hisoblashgan", "Hisoblashtirilgan" — and he could
not tell whether they meant the same thing. On day 3 he switched to Russian and the app became legible.

Four of twelve men installed. First value on day 14, and it is thin: four quarterly contributions
recorded.

**Days 14–30.** He kept the shift-office notebook as the real record and treated the app as a curiosity.
His summary is a pure network-effect verdict: an app that holds four of twelve is not a kassa, it is a
fifth place to look.

> **Day 7 (uz, 2★)** — "Lotinda oʻqishim qiyin, rus tiliga oʻtkazdim. «Element» degani nima? Pul haqida
> gapiryapmizmi yoki kimyo darsimi?"
>
> _"It's hard for me to read Latin script, I switched it to Russian. What does 'element' mean? Are we
> talking about money or is this a chemistry lesson?"_

> **Day 30 (ru, 2★)** — "12 человек в смене, четверо поставили. Для четверых держать приложение смысла
> нет, у нас общая тетрадь в цеху."
>
> _"12 men on the shift, four installed it. There's no point keeping an app for four, we have a shared
> notebook in the workshop."_

**What he did instead:** the shift-office notebook.

---

## 17 — Aygul Qalandarova

**30, F, Nukus, Qoraqalpogʻiston. School psychologist; secretary of a 19-teacher mutual aid box.
2.9 mln UZS/month.** iPhone XR, iOS 17.5 — no iOS 26. Uzmobile, weak 4G. Karakalpak first language; runs
the app in Oʻzbekcha because there is no Karakalpak option. **MyID not attempted.**

**What she is replacing.** A tin box and a school exercise book. Nineteen teachers, 100,000 a month.

**Days 1–3.** She reached step 3/6 and stopped at the first field. Her passport is at the OVIR being
exchanged for the new ID card and she will not have it back for six weeks. Step 3 accepts exactly two
capital Latin letters and seven digits and asserts `is_resident: true` (`ONB-10`); there is no alternative
document, no defer, no "I'll do this later and keep my session usable".

She took "Skip for now", which the Welcome screen had implied was a real option (`ONB-4`), and landed on
the MyID gate card filling the entire Chats tab (`FIT-GATE-1`). Nothing was recordable. She looked for
somewhere to ask whether the new ID card would work and found no email, phone, Telegram handle or help row
anywhere in the app (`FIT-SUPPORT`).

She also read the language pill on the welcome screen and noted, correctly, that her phone reports
"ru-UZ" so the app had opened in Russian on first launch until she found the small grey globe in the
corner (`LOC-N16`).

**Day 3 — churn.** She left it installed and stopped opening it.

> **Day 7 (uz, 1★)** — "Pasportim OVIRda, ID-kartaga almashtiryapman. Pasportsiz kirib boʻlmas ekan.
> Kutaman."
>
> _"My passport is at the OVIR, I'm exchanging it for an ID card. Turns out you can't get in without a
> passport. I'll wait."_

> **Day 30 (uz, 1★)** — "Bir oy kutdim, hech narsa oʻzgarmadi. Yordam xizmati ham koʻrsatilmagan."
>
> _"I waited a month, nothing changed. There's no support service listed either."_

**What she did instead:** the tin box and the exercise book.

---

## 18 — Timur Ramazanov

**37, M, Tashkent city (Yakkasaroy). Tatar-Uzbek. Area manager, three-branch restaurant chain.
11 mln UZS/month.** iPhone 14 Pro, iOS 26.1. Beeline. **Русский.** MyID verified.

**What he is replacing.** Three Telegram groups and a lot of forwarded screenshots. He fronts team
lunches for branch managers and shift leads and hands out staff advances across three sites; amounts
400,000 to 2.5 mln.

**Days 1–3.** Strong start. He built three groups, one per branch, and got seven of twelve managers and
shift leads in — a good rate, because managers skew iPhone. First value day 3.

**Days 4–14.** Real, sustained value on the expense-splitting side. He is the persona who used the
product most heavily and therefore found the most structural problems.

`GRP-1`: he mistyped one branch's group name at creation and there is no rename anywhere — no Edit, no
group settings screen, and the backend exposes no update route. He also added the wrong Bobur (directory
search on a three-letter prefix) and cannot remove him: there is no swipe, no long-press, no tap target
on a member row, and the only DELETE-shaped exit is that person leaving voluntarily or the owner
archiving the whole group.

`NET-1`: on day 9 he noticed that two of his managers who owe each other from different lunches net out
automatically in a 1:1 thread and do not net inside the group. He read the app as inconsistent with
itself, which is exactly what it is.

`PERF-1`: by week three the busiest branch group held about 70 expenses and opening it showed a skeleton
for eight to ten seconds every time, because the client fetches every expense individually six at a time
and paints nothing until the last batch returns.

**Days 15–30.** He tried a bundle to net a week of lunches and backed out at the confirm dialog because
it would not tell him how many people were still pending (`BUNDLE-2`), which is the only thing standing
between him and `BUNDLE-1` silently dropping an unaccepted share onto whoever paid. He was right to back
out. He now uses one group per branch for expenses only, and keeps advances in Telegram.

> **Day 7 (ru, 4★)** — "Сделал три группы по филиалам, семь менеджеров зашли. Обеды и авансы наконец в
> одном месте."
>
> _"I made three groups by branch, seven managers got in. Lunches and advances are finally in one place."_

> **Day 30 (ru, 3★)** — "За месяц: группу нельзя переименовать, человека нельзя удалить, а группа с
> большой историей открывается секунд десять. И взаимные долги внутри группы не схлопываются — в личке
> схлопываются, в группе нет. Странно."
>
> _"After a month: you can't rename a group, you can't remove a person, and a group with a lot of history
> takes about ten seconds to open. And mutual debts inside a group don't cancel out — in a one-to-one they
> do, in a group they don't. Strange."_

**What he did instead:** app for branch lunches, Telegram for staff advances and for chasing.

---

## 19 — Feruza Norqulova

**44, F, Samarqand city. Tajik-Uzbek (Tajik at home, Uzbek at work). Accountant, technical kollej.
4.0 mln UZS/month.** iPhone 11, iOS 18.3. Ucell, 4G. Oʻzbekcha. MyID verified.

**What she is replacing.** A salary-advance register: eleven teachers take 500,000–1.5 mln against the
month, deducted at payroll.

**Days 1–5.** Three of eleven teachers installed. First value day 5 — three advances recorded correctly
in a group where she is the creditor.

**Day 12 — the incident.** On a decimalPad, in soʻm, she typed **5 000 000** instead of **500 000** on a
group debt for a teacher, and finalized it. Then she went looking for Edit.

`EDIT-1`: there is no edit, on anything, ever. The overflow menu offers "Copy amount" and — only while
the item is still an untouched draft she created — "Delete draft". After finalize there is no Edit, no
Cancel, no Void; the backend has no update route for an expense in any scope, and the only "Close" action
unlocks after the whole thing has been paid off. The wrong figure sat in the group thread with the teacher
being asked to swear to it against a hashed acceptance document. Her only escape was to phone the teacher
and ask her to reject it, which she did, embarrassed.

**Days 13–19.** She lost confidence completely. She re-examined the app as an accountant and found
`ACT-1` (everything under "Nomaʼlum sana"), `ACT-2` (a settled item vanishes with no receipt list in a
group, although the server has a payments endpoint the client never calls), `DEBT-19` (no length cap on
the title, so a long description is refused only by the server), and `NO-PHOTO` (she cannot attach the
signed advance slip).

**Day 19 — churn.** She removed it and told the two other kollej accountants not to bother.

> **Day 7 (uz, 2★)** — "500 000 oʻrniga 5 000 000 yozib yuboribman. Tuzatib ham, oʻchirib ham boʻlmadi.
> Guruhda shundoq turibdi."
>
> _"Instead of 500,000 I typed 5,000,000. I couldn't correct it or delete it. It's just sitting there in
> the group."_

> **Day 30 (uz, 1★)** — "Xato yozsangiz tuzatolmaysiz, chek rasmini ham qoʻyib boʻlmaydi. Hisobchi uchun
> bunday ilova xavfli."
>
> _"If you make a mistake you can't fix it, and you can't attach a photo of a receipt either. For an
> accountant an app like this is dangerous."_

**What she did instead:** back to the paper register and a 1C entry at payroll.

---

## Cross-cutting findings for this cohort

### 1. Counterparty coverage is 22%, and platform is a bigger cause than `FIT-01`

63 of 286 needed counterparties were reachable. Breaking down the 223 unreachable:

| Cause | Count | Ledger id |
|---|---:|---|
| Android or keypad phone — cannot install at any price | ~148 | *(not in ledger — iOS-only product)* |
| iPhone too old for the deployment target | ~14 | *(not in ledger)* |
| Refused MyID for a private app | ~26 | `ONB-4`, `FIT-GATE-1` |
| Installed but never completed MyID / never accepted | ~21 | `FIT-01`, `ACCEPT-1` |
| Hierarchy — cannot be asked to tap Accept | ~14 | `FIT-01`, `DEBT-13` |

The ledger's `FIT-01` and `DEBT-1` are correctly rated blockers, but fixing them (a free-text placeholder
counterparty) would recover roughly **162 of the 223 gaps** in this cohort — because a placeholder does
not need a phone at all. That single change is worth more here than every other open finding combined.

### 2. Hierarchy is an unmodelled product constraint

Four personas (07 Rustam, 01 Dilnoza, 06 Nodira, 19 Feruza) are owed money by someone senior to them.
The product requires that person to receive a request and tap Accept. None of the four sent one. This is
not a bug in `DEBT-13`; it is a missing mode. A one-sided private record — "I claim X owes me, unconfirmed"
— has no representation in the product, and it is the single most common workplace debt shape.

### 3. The accountants all failed on the same two screens

Three of the 19 are professional accountants (01, 05, 19) and one is a bookkeeper (13). All four
independently named `ACT-1` (the whole Activity tab under "Nomaʼlum sana") and `ACT-2` (settled items
vanish with no history). For this occupation an undated, un-archivable ledger is disqualifying regardless
of everything else the app does well. `ACT-1` is rated **high** in the ledger; for this cohort it behaves
like a blocker.

### 4. `FIT-02` is a two-persona blocker with a much larger real footprint

Personas 01 and 13 came specifically for the fund/pool model and there is none. Personas 08, 16 and 17
were also fund-shaped and never got far enough to discover it. Five of 19 in a *workplace* cohort wanted
a kassa; the enum for it (`DebtFundingMode.totalTarget`) is in the binary, translated into all three
languages, and referenced by nothing.

### 5. The creditor cannot close the loop (`FLOW-01`)

Three personas (07, 09, 14) hit this directly and it is the reason two of them capped at 3★. In this
cohort the creditor is systematically the more engaged party — the manager, the accountant, the brigadir —
and the debtor is systematically the less engaged one. The product puts the settlement action exclusively
in the hands of the person with the least reason to open the app.

### 6. Two people rated it 4★ or 5★, and both had the same three properties

Personas 02 and 11: small group, everyone already on iPhone, everyone already MyID-verified for banking,
amounts small, settlement happens face to face in an office with good 4G. That is a real segment — young
Tashkent white-collar teams — and it is the only segment in this cohort the product fits today.

### 7. Language and script

Two personas (01, 16) are Cyrillic-schooled Uzbek readers who found Latin Uzbek slower than Russian; one
switched to Russian permanently. Both independently flagged the `element` translation (`LOC-N4`) and the
five renderings of "settled" (`LOC-N3`). One persona (17) had the app open in Russian on first launch
because iOS reports `ru-UZ` (`LOC-N16`). Every push notification any of them received was in English
(`PUSH-LANG`, `ACCEPT-2`, `PUSH-GENERIC`) — and for persona 06 that English push was the *only* route to
the Accept card (`ACCEPT-1`), which is why two of her colleagues' shares sat unaccepted for days.
