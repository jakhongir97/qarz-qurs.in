# Cohort 02 — Neighbourhood shop (doʻkon) credit daftar

_2026-07-31 · HEAD `b3f9bfc` · build 1.0.0 (45) · 19 synthetic personas_

> **SYNTHETIC PRE-MORTEM — NOT REAL USER RESEARCH.** Every person, transaction, rating and review below is a
> fictional composite written to stress the product against the verified build-45 ledger. Nothing here is a
> testimonial, a retention forecast, or evidence about how real Uzbek shopkeepers feel about Qarz-Qurs.

---

## Simulation premise (one deliberate counterfactual, stated up front)

At HEAD, `ONB-1` (verify-otp returns no session, client decode fails), `ONB-2` (no SMS sender exists in wepay)
and `ONB-3` (MyID session 422s on two fields the client cannot send) mean **no real user reaches screen three**.
Simulating that faithfully produces 19 identical one-star personas stuck on step 2/6 and tells us nothing about
product fit.

So this cohort is run against a **beta deployment with those three blockers patched server-side** and SMS
delivery wired. That is the *only* counterfactual. Everything else — the counterparty model, the MyID gate,
`FLOW-01`, `ACT-1`, `CAP-200`, the offline behaviour, the localization defects — is simulated exactly as the
ledger describes it at `b3f9bfc`. Residual onboarding frictions that survive the patch (`ONB-5`, `ONB-8`,
`ONB-9`, `ONB-11`, `ONB-12`, `ONB-13`, `ONB-15`, `ONB-18`, `LOC-N16`) are simulated in full and do strand two
of the nineteen.

## What this cohort is

Owners and sellers of small oziq-ovqat / produkti shops who sell on credit ("nasiya") to the households around
them and settle when salaries land — the 5th and the 20th in the state sector, the 10th in most private firms,
after the harvest in the villages. Per-household balances run 15,000–800,000 soʻm. Open accounts run 30–120 per
shop. Several new lines are written per day, usually with a queue at the counter. The incumbent is a school
exercise book under the till, sometimes photographed into Telegram Saved Messages once a week.

The cohort was chosen because on paper it is Qarz-Qurs's *best* market — high-frequency, high-volume, painful,
literally a debt ledger — and because the product's counterparty model makes it structurally unserviceable.

## Headline result

| | |
|---|---:|
| Personas | 19 |
| Day-7 mean stars | **2.11** |
| Day-30 mean stars | **1.79** |
| Reached first value at all | 8 / 19 |
| Churned before day 30 | 13 / 19 |
| Would recommend (yes) | 2 / 19 |
| Counterparties needed in-app | 1,066 |
| Counterparties actually reachable in-app | **63 (5.9%)** |

Two personas got genuine, sustained value. **Neither of them used the app for nasiya.** Doniyor Xolboyev
(Guliston) uses it exclusively for the three wholesalers he buys from; Shohruh Nazirov (Zarafshon) uses it for
the twelve NGMK miners on his book who are young enough to have installed it. Both abandoned the customer-credit
use case in the first week and kept the part that happens to fit a two-registered-adults model.

The single most destructive finding for this cohort is not `DEBT-1`/`FIT-01` (counterparty must be registered) —
severe as that is, shopkeepers understood it as a chicken-and-egg problem and several tried genuinely hard to
solve it. It is **`FLOW-01`: the creditor cannot record that they received cash.** Even with a fully installed,
fully verified customer, the shop owner standing at the counter holding 200,000 soʻm cannot enter it. Only the
customer can open Pay and create the handover; the shopkeeper's only role is to confirm it afterwards. Eight
personas discovered this independently and every one of them described it in the same way: the app makes the
person who owes you money do the paperwork for the money they just handed over.

Second is **`ACT-1`**: the Activity tab renders every row under one heading, "Nomaʼlum sana" (Unknown date). A
daftar is a dated instrument. Six personas named the missing date without prompting; two treated it as evidence
the app was unfinished and stopped there.

---

## 01 — Ravshan Qurbonov

**43 · male · Toshkent sh. (Chilonzor 11-kv.) · doʻkon owner · ~11,000,000 soʻm/oy**
iPhone 12 (used, Malika savdo markazi, 2023) · iOS 26.4 · 128 GB, 6 GB free · Ucell 4G · Oʻzbekcha
**90 nasiya accounts** · "Barakali" oziq-ovqat, ground floor of a nine-storey panel block · open 07:00–23:00

**How he heard about it.** His nephew, a third-year at TATU, saw it in a Telegram channel about Uzbek startups
and installed it on Ravshan's phone for him.

**What he was trying to replace.** A 96-page exercise book, one household per page, ~90 live pages. He can find
any customer in about four seconds. What he actually wanted from an app was: a total he can trust, and no more
arguments on the 20th.

**Day 1.** Welcome came up in Russian — his iPhone reports `ru-UZ` and the app matched Russian first (`LOC-N16`).
The nephew found the small grey globe pill in the top-right and switched to Oʻzbekcha (`ONB-18`: neither of them
would have found it alone). Phone and OTP were clean. The iOS notification alert fired the instant the sixth
digit landed, over an unfinished signup with the screen behind it blurred (`ONB-8`, `ONB-14`); he tapped
"Ruxsat berish" without reading it. MyID: passport was in the till drawer, and the consent card in the middle of
an otherwise-Uzbek screen was in English (`ONB-5`) — the nephew translated the three bullets out loud. Face scan
passed on the second attempt. Verified.

**Day 1, 22:40.** Contacts sync. 340 numbers in his phone. Four matches. Four (`DEBT-1`).

**Day 2.** Recorded one real line against his nephew: "Nasiya — Karim aka, 85 000". Direction picker was clear,
he liked it. Nephew accepted from the 1:1 chat in about ten seconds. Ravshan was genuinely excited.

**Day 3.** Understood the actual rule: the customer must be registered, MyID-verified, in his phonebook, *and*
must tap Accept on every single line. He asked six regulars at the counter over the day. One 22-year-old
installed it. Two said their phone had no space. One refused outright to scan his passport for a shop. Two said
"aka, daftaringizga yozib qoʻyavering".

**Day 4.** Contacts → Invite a Friend → typed a number → "Prepare Invitation" → shared it into Telegram.
The message had no link in it, only an install request and his own number. The footer told him invite codes
cannot be redeemed yet (`DEBT-2`, `FIT-04`, `DEBT-20`). Nothing came of any of the eleven he sent.

**Day 5 — the group attempt.** Created a group "Barakali nasiya" and added his five registered contacts by phone
search; they were added instantly, as active members, with no invitation and no consent (`DEBT-14`). Recorded a
group debt naming three of them — the form's creditor was fixed to him, which for once was exactly right
(`FIT-03` cuts the other way here). Within an hour one customer's wife, looking at her husband's phone, asked
who the other four people in the group were and why she could see a member list. Ravshan tried to remove them.
There is no remove (`GRP-1`, `GRP-REMOVE`). He archived the group; the dialog told him it could not be undone,
and it could not.

**Day 6 — the two-phone ledger.** Registered his wife Munisa's number as a second account, put her through MyID,
and started recording *all* nasiya as pair debts against her, with the customer's name in the Title field:
"Karim aka 3-uy — 85 000", "Sanobar opa 12-uy — 40 000". Six lines that evening. Munisa tapped Accept six times
from the kitchen.

**Days 7–12.** The hack held, and the cost compounded. No note field, so he could not write what was bought —
the Title is the whole record (`DEBT-9`). No photo, so he could not shoot the daftar page he was migrating from
(`NO-PHOTO`). Nothing to type into the chat itself (`CHAT-1`). And the Activity tab put every line he had ever
written under one heading: **Nomaʼlum sana** (`ACT-1`). For a man whose entire craft is "you took it on the 14th",
that was the moment the app stopped being serious.

**Day 13.** Typed 1 200 000 instead of 120 000, sent it for approval, and Munisa accepted it before he could
shout. There is no edit and no reversal on a live debt — only repayment (`EDIT-1`, `FIT-DEL`). He recorded a
reverse debt to cancel it out, which then made his own Home screen say he owed his wife 1.2 million.

**Days 14–18.** 118 open lines. He noticed the caption on the balance list — "Dastlabki 200 ta yozuv
koʻrsatilmoqda" — worked out that at six lines a day he would hit the ceiling before the next salary day, and
found that searching a customer's name only searched what was already loaded (`CAP-200`, `BAL-2`).

**Day 19 — stopped.** On the 20th, 31 households came between 18:00 and 21:00 to settle. He ran the daftar. He
did not open the app once. Each of those 31 would have required *them* to open Pay on their own phone and record
the handover, with him only able to confirm afterwards (`FLOW-01`). He never opened it as a working tool again.

**Days 20–30.** Opened it three times to check the nephew's 340,000 was still there. It was, still under Unknown
date. On day 27 he tried Delete Account out of irritation and was refused because obligations are open
(`FIT-DEL`), with an OK button and no support address anywhere in the app (`FIT-SUPPORT`).

**What he did instead.** The 96-page daftar, and a Sunday photo of the open pages into Telegram Saved Messages.

**Day 7 review (uz)**
> dizayni chiroyli, tez ishlaydi. lekin mijozlarim prilojeniya o'rnatmaydi, passport skaner qilishni ham
> xohlamaydi. 90 ta nasiyamdan 4 tasini yozdim. daftarim hali ham stol tagida.

> _The design is nice, it works fast. But my customers won't install the app and don't want to scan their
> passports either. Out of my 90 nasiya accounts I recorded 4. My daftar is still under the counter._

**Day 30 review (uz)**
> 3 hafta urindim. Xotinimning telefoniga ikkinchi akkaunt ochib, hamma nasiyani unga yozdim — har bittasini u
> ham tasdiqlashi kerak ekan. Kim to'lasa, uning telefonidan to'lovni yozib, keyin o'zimnikidan tasdiqlaganman.
> Bu daftardan 5 barobar uzun. Sanani ham ko'rsatmaydi, hammasi "Noma'lum sana" bo'lib turadi. Do'kon uchun
> emas ekan bu.

> _I tried for three weeks. I opened a second account on my wife's phone and wrote every nasiya line against
> her — turns out she has to confirm each one too. When someone pays I record the payment on her phone and then
> confirm it on mine. This is five times longer than the daftar. It doesn't even show the date, everything sits
> under "Unknown date". This is not for a shop._

`MyID: verified · first value: never · churned day 19 · week 2★ · month 1★ · recommend: no`

---

## 02 — Muhabbat Ergasheva

**47 · female · Toshkent sh. (Yunusobod 4-kv.) · owner, 24-hour non-stop shop · ~16,000,000 soʻm/oy**
iPhone 13 · iOS 26.5 · Beeline 4G · Oʻzbekcha
**~60 nasiya accounts** · two sellers on 12-hour shifts (Malika 08:00–20:00, Sherzod 20:00–08:00)

**How she heard about it.** From her accountant, who had seen it advertised as "raqamli daftar".

**What she was trying to replace.** Two problems, not one. First the nasiya book. Second, and more urgently,
the **shift handover**: the day seller and the night seller keep separate loose pages, and twice a month a line
written at 23:50 by one is settled at 09:10 by the other and the money is argued over. She wanted one shared
ledger both sellers could see.

**Day 1–2.** Onboarded cleanly, MyID verified on the first try, contacts synced: 9 matches out of 410 (`DEBT-1`).
Put both sellers through onboarding herself, standing over them, in about twenty minutes each.

**Day 3.** Created a group "Non-stop smena" with herself, Malika and Sherzod. Discovered immediately that she
cannot record a third party's debt in it: the group debt form's "Who will owe" picker lists only group members,
and the creditor is hardcoded to her (`DEBT-1`, `FIT-03`, `DEBT-5`). So the customers — the entire point — cannot
appear in the shared ledger at all. Adding sixty neighbours to a group so they can see each other's balances was
never going to happen and she said so out loud.

**Day 4.** Fell back to the shift-cash-handover use. Sherzod hands the till float to Malika at 08:00. She had
them record it in the group as a debt and then a cash payment. The payer's phone showed "Naqd tasdigʻi kutilmoqda".
The receiver's phone showed **nothing at all** — the group timeline is built from expenses, debts and bundles
only, and the group's own pending-cash card lists only the reader's own outgoing handovers (`PAY-B1`). Malika got
a push saying "There is a new update in your account." in English and could find nothing to tap (`PUSH-GENERIC`,
`PUSH-LANG`). The handover could never be confirmed. The 4,180,000 soʻm sat pending forever.

**Day 5.** Sherzod worked out that the same handover *does* work in a one-to-one chat, with a real Confirm button.
She let them switch to that. It worked. She was briefly impressed.

**Days 6–13.** The pair handover kept working and kept being pointless, because the shift log needs a date and a
time and the app supplies neither on the Activity screen (`ACT-1`), and because the only thing being logged was
the float — the actual disputed object, the nasiya lines written on each shift, was still on paper. She was
running three records instead of one.

**Day 14 — stopped.** On the 15th she went back to a single A4 shift sheet with a photo into the shop's Telegram
group, which had always worked and takes eleven seconds.

**Days 15–30.** Opened it twice. On day 22 she noticed the group she had archived by mistake in week one could
not be brought back and there is no way to rename a group either (`GRP-1`).

**What she did instead.** One A4 handover sheet per shift, photographed into a three-person Telegram group. Nasiya
stayed in the book.

**Day 7 review (uz)**
> Ikkita sotuvchim bilan smenani topshirishga urindik. Guruhda naqd pulni tasdiqlab bo'lmas ekan — bittasi
> yuboradi, ikkinchisida hech narsa chiqmaydi. Shaxsiy chatda ishladi. Mijozlarni umuman kirita olmadim.

> _We tried to use it for the shift handover with my two sellers. You can't confirm cash in a group — one person
> sends it and nothing at all appears for the other. In a private chat it worked. I couldn't enter the customers
> at all._

**Day 30 review (uz)**
> Do'konga kerakli narsa yo'q ekan. Nasiyani yozish uchun mijoz o'zi ro'yxatdan o'tib, MyID qilib, keyin har bir
> yozuvni tasdiqlashi kerak. 60 ta qo'shnimni bunga ko'ndira olmayman. Guruhda pul tasdiqlash umuman ishlamaydi,
> bu xato deb o'ylayman. Telegramga qaytdik.

> _There's nothing in it that a shop needs. To write down a nasiya line the customer has to register, do MyID,
> and then confirm every single entry. I can't talk 60 of my neighbours into that. Confirming money in a group
> doesn't work at all, I think that's a bug. We went back to Telegram._

`MyID: verified · first value: never · churned day 14 · week 2★ · month 1★ · recommend: no`

---

## 03 — Sherzod Qodirov

**26 · male · Toshkent sh. (Yunusobod) · night-shift seller (sotuvchi), Muhabbat's non-stop · 3,800,000 soʻm/oy**
iPhone XR (used, 2022) · iOS 18.7.2 — **cannot run iOS 26, so he never saw the glass UI at all** · Mobiuz 4G · Oʻzbekcha
Serves ~45 nasiya households on the 20:00–08:00 shift

**How he heard about it.** His boss made him install it.

**What he was trying to replace.** The scrap of paper he leaves for Malika at 08:00, and the arguments about
whether a 60,000 line written at 01:30 was already paid.

**Day 1.** Onboarded in four minutes; he is the most phone-fluent person in this cohort. Declined the
notification permission out of reflex (`ONB-8`) and later could not work out why nothing ever buzzed; the row in
Profile is misspelt "Push habarnomalar" and he noticed (`LOC-N1`).

**Day 3–4.** Watched the group cash handover fail with his boss (see 02). Found the pair route himself.

**Day 5 — first value.** Handed the 4,180,000 float to Malika, recorded it as a pair cash payment, and she
confirmed it on her screen while standing next to him. Both phones agreed. That was a real, clean moment and
he said so: it is genuinely better than a photo of a note, because two people signed it.

**Days 6–11.** Did the handover 9 times. Twice the confirm did not appear on Malika's side until she pulled to
refresh, because there is no live update at all — realtime is compiled out in both configurations and push was
denied on his phone (`REALTIME-OFF`, `PUSH-N4`). Once, at 04:00, he recorded a handover, the shop's 4G dropped in
the back room, and the button spun for a full minute with no cancel and no way out (`NET-N1`), then said the
request took too long. He force-quit. On relaunch the app showed nothing at all until signal returned
(`NET-N2`, `NET-01`).

**Day 12.** Noticed the app says "Siz Malika ga qarzdorsiz" with a space before the suffix, which is simply not
how the language is written (`LOC-N5`), and that a one-to-one chat is labelled "Juftlik" — the word for a
couple (`LOC-N8`). He screenshotted both into a friend's Telegram chat as a joke.

**Day 14.** Tried to use it for actual nasiya on his shift. Four of his regulars are students in the same block
and two of them installed it. Recording a line took him longer than writing it, because the customer had to open
their own phone and accept while three people waited (`FIT-01`, `ACCEPT-1`), and when one of them paid the next
week Sherzod could not enter the cash himself — the student had to (`FLOW-01`).

**Day 16 — stopped.** The boss went back to paper, so he did too.

**Days 17–30.** Uninstalled on day 24 to free storage.

**What he did instead.** A5 shift sheet + Telegram photo. For the float specifically he still thinks the app's
two-sided confirmation was the right idea.

**Day 7 review (uz)**
> Smena topshirishda naqd pulni ikkalamiz tasdiqlaganimiz zo'r bo'ldi, buni yoqtirdim. Lekin guruhda ishlamaydi,
> faqat shaxsiy chatda. Do'kon nasiyasi uchun esa mijoz o'zi ilovaga kirib tasdiqlashi kerak — bu real emas.

> _Confirming the cash from both sides on the shift handover was great, I liked that. But it doesn't work in a
> group, only in a private chat. For shop nasiya the customer has to go into the app and confirm it themselves —
> that's not realistic._

**Day 30 review (uz)**
> pul topshirish qismi normalniy ishlangan. qolgani do'konga to'g'ri kelmaydi. mijoz to'lasa men yozolmayman,
> faqat o'zi yozishi kerak ekan — bu qanaqasi? o'chirdim, joy kerak edi.

> _The handover part is properly done. The rest doesn't suit a shop. If a customer pays I can't record it, only
> they can — what kind of thing is that? I deleted it, I needed the space._

`MyID: verified · first value: day 5 · churned day 16 · week 3★ · month 2★ · recommend: no`

---

## 04 — Viktor Kim

**52 · male · Toshkent sh. (Mirobod, Yakkasaroy chegarasi) · produkti shop owner · ~14,000,000 soʻm/oy**
iPhone 14 · iOS 26.5 · Beeline 4G · Русский
Korean-Uzbek, third generation, Russian-schooled · **~62 credit accounts**, unusually white-collar: the shop sits
under a 2019 novostroyka full of bank and telecom staff

**How he heard about it.** A customer who works at a payments company mentioned it at the till.

**What he was trying to replace.** A spreadsheet on a laptop in the back room that he updates twice a week from
paper slips. He is the most "digital-ready" shopkeeper in this cohort and his customer base is the most likely
to install anything.

**Day 1–2.** Onboarded in Russian without help. MyID verified first attempt. Contacts sync returned 22 matches
out of 500 — by far the highest in the cohort, because his building is full of people who install things.

**Days 3–8.** Genuinely worked at it. Approached 30 regulars; **18 installed and verified**. Set up 18 one-to-one
chats. Recorded 34 debts over six days. Fourteen were accepted the same day; the rest sat as drafts nobody looked
at, because a debt bubble in a chat only opens a summary sheet and the push notification is the practical route
to Accept (`ACCEPT-1`, `ACCEPT-2` — and the push that arrived said, in English, "Viktor Kim created a debt.").

**Day 9 — first value.** On the 10th, four of the eighteen paid through the app: they opened Pay, recorded the
cash, he confirmed. Four clean settlements with a two-sided record. He liked it a great deal and said so.

**Days 10–17.** Then the arithmetic caught up with him. Eighteen of sixty-two is 29% of accounts and about 34% of
his outstanding money. He was running the app *and* the spreadsheet *and* the paper slips. The app half was the
slowest of the three, because every line needs the customer's cooperation twice — once to accept, once to pay —
and because he cannot start a settlement himself (`FLOW-01`). Twice a customer handed him cash and did not
record it; the line stayed open for eleven days until he chased them on Telegram.

**Day 19.** Mistyped a debt title as a full item list (he wanted a note field, there isn't one — `DEBT-9`) and
the server refused it with no client-side warning or counter (`DEBT-19`). Minor, but it was the third thing that
day.

**Days 20–30.** Settled into a reduced pattern he still keeps: **three** accounts only — the three residents who
run tabs over 2,000,000 soʻm and who reliably use the app. Everything else went back to the spreadsheet. He has
not uninstalled and does not intend to.

**What he did instead.** Excel in the back room; Payme/Click transfers for anyone who will use them; the app for
three high-value, high-trust accounts.

**Day 7 review (ru)**
> Сделано аккуратно, интерфейс приятный. Уговорил 18 клиентов установить — это уже подвиг. Но каждую запись они
> должны сами подтвердить, а если человек отдал наличные, я сам это внести не могу. Странно.

> _Neatly done, the interface is pleasant. I persuaded 18 customers to install it, which is already an
> achievement. But they have to confirm every entry themselves, and if a person hands over cash I can't enter it
> myself. Strange._

**Day 30 review (ru)**
> Оставил три счёта, остальное вернул в Excel. Приложение хорошее для двух людей, которые оба им пользуются. Для
> магазина нет: 62 клиента, установили 18, из них реально пользуются пятеро. И главное — продавец не может
> отметить, что деньги получены. Это должен сделать должник. Для лавки это нерабочая логика.

> _I kept three accounts and moved the rest back to Excel. The app is good for two people who both use it. Not
> for a shop: 62 customers, 18 installed, of whom about five actually use it. And the main thing — the seller
> can't mark that the money was received. The debtor has to do it. For a shop that logic doesn't work._

`MyID: verified · first value: day 9 · still active (reduced) · week 3★ · month 2★ · recommend: maybe`

---

## 05 — Rimma Yunusova

**49 · female · Toshkent vil. (Chirchiq) · small produkti shop owner · ~8,500,000 soʻm/oy**
iPhone 11 · iOS 26.4 · Ucell 4G · Русский
Tatar-Uzbek, Russian-schooled · **~40 accounts**, mostly pensioners and chemical-plant workers

**How she heard about it.** Her daughter in Tashkent sent her the App Store link.

**Day 1.** Onboarding was fine in Russian. MyID verified. She noted, approvingly, that the app was honest about
recording cash rather than moving it.

**Day 2–5.** Contacts sync: 5 matches out of 260. Four of those five are family. Her actual customer base is
pensioners aged 60–80 who do not have smartphones at all and one who does not have a phone. She asked her
daughter whether she had misunderstood something. She had not.

**Day 6–9.** Tried the only thing left: recording her customers' debts against her daughter's account with the
name in the title. Her daughter accepted eleven of them, then asked her to stop because her own Home screen now
said she owed her mother 1,340,000 soʻm and it looked alarming.

**Day 10.** Discovered on the Activity screen that everything was filed under "Неизвестная дата" (`ACT-1`). For a
woman whose disputes are always about *when*, that ended it.

**Day 11 — stopped.**

**Days 12–30.** Not opened. On day 26 her daughter tried to delete the account for her and could not, because
open obligations block deletion and the alert has one button (`FIT-DEL`, `FIT-SUPPORT`).

**What she did instead.** A hardback ledger, one line per purchase, dated, initialled by the customer. Nothing
digital.

**Day 7 review (ru)**
> Мои покупатели — пенсионеры. У них кнопочные телефоны. Приложение требует, чтобы должник сам
> зарегистрировался через паспорт и подтвердил долг. У меня таких ноль.

> _My customers are pensioners. They have button phones. The app requires the debtor to register with a passport
> and confirm the debt themselves. I have zero of those._

**Day 30 review (ru)**
> Не смогла записать ни одного реального долга. И даты нигде нет — всё под надписью "Неизвестная дата". В
> тетради дата есть всегда. Удалить аккаунт тоже не дают, пишет что есть открытые долги.

> _I couldn't record a single real debt. And there's no date anywhere — everything is under "Unknown date". In a
> notebook there's always a date. They won't let me delete the account either, it says there are open debts._

`MyID: verified · first value: never · churned day 11 · week 2★ · month 1★ · recommend: no`

---

## 06 — Firuza Berdiyeva

**38 · female · Samarqand sh. (Bogʻishamol) · oziq-ovqat shop owner · ~6,500,000 soʻm/oy**
iPhone X (used) · iOS 16.7.10 — **too old for iOS 26** · Ucell 4G · Oʻzbekcha (Tajik at home)
**~55 accounts**, a mixed mahalla of Tajik-Uzbek families

**How she heard about it.** Her husband's cousin, who works in Tashkent.

**Days 1–2.** Onboarded with some difficulty: she left the app on the MyID step to fetch her passport from the
sandiq and came back to a full-screen "Ilova qulflangan" over an unfinished signup (`ONB-9`). Her iPhone X has
Face ID and a passcode, so she got back in, but she did not understand why it had happened and it frightened her
a little. Verified on the third face scan (dim room).

**Days 3–10.** Contacts sync: 6 matches out of 190. Two are her sisters. Approached her customers over a week and
got exactly one more — the young woman who teaches at the school opposite. So: three usable counterparties, none
of whom are large accounts.

**Day 12 — first value, of a sort.** Recorded the schoolteacher's running tab (she is the shop's second-largest
account, 380,000 soʻm, settled monthly on the 5th) and her sister's 900,000 family loan. Both were accepted.
On the 5th the teacher paid and recorded it and Firuza confirmed. That worked and it was pleasant.

**Days 13–24.** Two accounts is not a ledger. She kept both in the app and everything else on paper. She wanted
to write what each purchase was and there is no field for it (`DEBT-9`); she wanted to photograph the receipt roll
and there is no attachment anywhere (`NO-PHOTO`); she wanted a reminder on the 5th and there is none — a due date
paints a pill on her own screen and nothing leaves the app (`DUE-1`, `EFF-03`).

**Days 25–30.** Still installed, opened maybe twice a week, used for two accounts and one family loan.

**What she did instead.** Paper for 53 accounts. The app for the schoolteacher, her sister, and (from week three)
her brother in Russia.

**Day 7 review (uz)**
> 55 ta mijozimdan bittasi ilovada bor. Qolganlari yo'q. O'zi yaxshi ishlangan, lekin men uchun bo'sh turibdi.

> _Out of my 55 customers one is on the app. The rest aren't. It's well made in itself, but for me it's sitting
> empty._

**Day 30 review (uz)**
> opam bilan, bir o'qituvchi bilan ishlatyapman — ular uchun qulay, ikkalamiz ham ko'rib turamiz. Do'kon daftarini
> almashtira olmaydi, chunki mijoz ilovada bo'lishi shart. Nima olganini yozadigan joy ham yo'q, faqat sarlavha.

> _I use it with my sister and one teacher — for them it's convenient, both of us can see it. It can't replace
> the shop daftar, because the customer has to be on the app. There's also nowhere to write what they took, only
> a title._

`MyID: verified · first value: day 12 · still active (marginal) · week 2★ · month 2★ · recommend: maybe`

---

## 07 — Bahodir Rahmatov

**55 · male · Samarqand vil. (Urgut) · oziq-ovqat shop owner · ~5,000,000 soʻm/oy**
iPhone 8 (used, 2021) · iOS 16.7.10 · **no device passcode set** · Uzmobile 4G/3G · Oʻzbekcha, reads Cyrillic far better than Latin
**~70 accounts**, tobacco-and-textile wage households, settles after the 10th

**How he heard about it.** His son installed it on a visit home.

**Day 1.** Phone and OTP fine with his son's help. On step 3/6 he went to the other room to get his passport out
of the drawer. Coming back, the app showed "Ilova qulflangan" over the half-finished signup, and because he has
no passcode and no biometrics enrolled, the unlock button had been replaced by "Ilova qulfini o'chirish"
(`ONB-9`). He did not know what that meant, tapped it eventually, and got back in.

**Day 2.** The consent card was in English (`ONB-5`). His son was gone. He ticked it anyway, which is the exact
behaviour the finding predicts.

**Day 2–3 — MyID failed.** He does not have the biometric passport to hand; what he carries is the newer plastic
ID card. He typed its number, the field refused it with "Pasport ma'lumotlari formatini tekshiring", he tried it
with and without spaces four times, then found the old passport in a box and got as far as the camera. The face
scan failed six times in the shop's fluorescent light on an iPhone 8 front camera. On the sixth the card told him
to contact support. There is no support contact anywhere in the app (`ONB-15`, `FIT-SUPPORT`).

**Day 4–6.** Opened it twice more hoping something had changed. Home was a shield glyph and a "Tasdiqlash" button
that led back to the same failure. Nothing else in the app does anything (`FIT-GATE-1`, `ONB-7`).

**Day 6 — stopped.**

**Days 7–30.** The icon stayed on his home screen. He mentioned it to two other shopkeepers in the row as "u
pasport so'raydi", which is how the app's reputation actually propagates in Urgut.

**What he did instead.** Nothing changed. The same daftar he has used since 2009.

**Day 7 review (uz)**
> pasportni skaner qildim, yuzimni ham oldi, baribir bo'lmadi. "qo'llab-quvvatlashga murojaat qiling" deydi,
> qayerga murojaat qilaman? telefon raqami yo'q.

> _I scanned my passport, it took my face too, and it still didn't work. It says "contact support" — contact
> them where? There's no phone number._

**Day 30 review (uz)**
> Kirolmadim. Bitta ham qarz yozmadim. Shartnoma matni inglizcha ekan, o'g'lim yo'q edi, tushunmadim nimaga
> "roziman" bosdim. Bunaqa dastur qishloqda ishlamaydi.

> _I couldn't get in. I didn't record a single debt. The agreement text was in English, my son wasn't there, I
> didn't understand what I was agreeing to when I pressed "I agree". This kind of program doesn't work in a
> village._

`MyID: failed · first value: never · churned day 6 · week 1★ · month 1★ · recommend: no`

---

## 08 — Zulfiya Oʻrinboyeva

**51 · female · Fargʻona vil. (Rishton tumani, qishloq) · **village magazin** owner · ~4,200,000 soʻm/oy**
iPhone 8 (used, 2020, battery health 71%) · iOS 16.7.10 · 64 GB, 1.1 GB free · Uzmobile, **3G, frequently no signal** · Oʻzbekcha
**~84 accounts**, farming households; many settle after the cotton and fruit harvest, some pay partly in kind
(eggs, oil, a sack of onions)

**How she heard about it.** Her nephew in Qoʻqon sent the link on Telegram.

**Day 1.** The install itself took two attempts on 3G and she had to delete photos to make room. The app opened
in Uzbek (her phone is set to Uzbek keyboard/region but reports `en-UZ`, so she actually got English first and
her nephew talked her through the globe pill over the phone — `LOC-N16`, `ONB-18`).

**Day 1, the OTP trap.** She sent the code, switched to Messages to read it, and the app was killed in the
background on a 1.1-GB-free iPhone 8. Reopening it put her back on step 1/6 with an empty phone field and a
notice that verification starts over. Her perfectly valid code, sitting in her inbox, was unreachable. Retyped
nine digits, tapped Send Code, and got "47 soniyadan keyin qayta yuborish" (`ONB-11`). Repeated this four times
across the evening — the 3G kept the app from resuming — and on the fifth she hit the hourly cap and was told to
wait about 60 minutes.

**Day 2.** Got through the OTP at 07:30 when the network was quiet. The notification permission alert appeared
over a blurred screen mid-signup and she declined it because she did not know what it was (`ONB-8`, `ONB-14`).

**Days 2–4 — MyID failed.** Birth date and passport went in. The camera step: an iPhone 8 front camera, a shop
lit by one fluorescent tube and a window, 3G. The liveness step timed out twice on the network and failed four
times on the light. On day 4 she took the phone outside into the yard at midday and it failed again on a stalled
upload — the button spun for a full minute with no way to cancel (`NET-N1`).

**Day 4 — stopped.** She had spent, by her own reckoning, about two and a half hours over four days and had not
recorded one line.

**Days 5–30.** Not opened. Her nephew asked twice; she told him it wants a face photo and does not work here.

**What she did instead.** The same two exercise books — one for the shop, one for the deferred-until-harvest
accounts — and a mental note that a customer who pays in eggs cannot be entered into any app anyway.

**Day 7 review (uz)**
> kirolmadim. kod keldi, ilova o'chib qoldi, qaytadan yozsam "47 soniya kuting" deydi. keyin yuzimni suratga
> olmoqchi bo'ldi, 6 marta bo'lmadi. internetim sekin.

> _I couldn't get in. The code came, the app closed itself, and when I typed it again it says "wait 47 seconds".
> Then it wanted to photograph my face, six times it didn't work. My internet is slow._

**Day 30 review (uz)**
> Umuman ishlatolmadim. Qishloqda internet zaif, ilova internetsiz hech narsa ko'rsatmaydi. Yuz skaneri ham
> o'tmadi. Mijozlarim ham telefonga hech narsa o'rnatmaydi, ular hosildan keyin to'laydi. Menga daftar yetadi.

> _I couldn't use it at all. Internet is weak in the village and the app shows nothing without internet. The face
> scan didn't pass either. My customers won't install anything on their phones anyway, they pay after the
> harvest. The daftar is enough for me._

`MyID: failed · first value: never · churned day 4 · week 1★ · month 1★ · recommend: no`

---

## 09 — Otabek Sattorov

**34 · male · Fargʻona vil. (Qoʻqon sh.) · oziq-ovqat + maishiy shop owner · ~9,000,000 soʻm/oy**
iPhone 13 · iOS 26.4 · Ucell 4G · Oʻzbekcha
**~50 accounts** near a college, so an unusually young customer mix

**How he heard about it.** Instagram reels.

**Days 1–2.** Fast, confident onboarding. MyID verified. Liked the app's look and told two other shopkeepers
about it on day 2, before he had tried anything.

**Days 3–8.** Worked the counter for installs. Got **6** of 50 — all under 25, all college students or their
older brothers. Set up six pair chats.

**Day 9 — first value.** Recorded six running tabs (28,000–160,000 soʻm). All six accepted from the 1:1 chat
within a day. On the 10th two of them paid and recorded the cash; he confirmed. It worked exactly as designed
and he acknowledged that.

**Days 10–20.** And then it just... did not scale, in a way he described precisely. Each new line meant handing
the customer's own phone back to them at the counter mid-queue and waiting for a tap. There is no repeat-last, no
template, no duplicate — the same "non 8 000 + sut 12 000" line is retyped from an empty form every time
(`EFF-01`). There is no import for the 44 accounts already in the book (`EFF-02`). And on the 20th, when 19
people came to settle, the six app customers were the *slowest*, because each of them had to find the app, open
Pay, and record their own payment while he waited (`FLOW-01`).

**Day 16.** Set due dates on all six. Nothing happened on any of the dates. No push, no badge, no nudge button
anywhere (`DUE-1`, `EFF-03`, `SCHED-NONE`). He assumed he had configured something wrong; he had not.

**Day 21 — stopped.** "Ikkita daftar yuritib bo'lmaydi." He is right.

**Days 22–30.** Still installed. Opened once, on the 25th, to check a student's balance during an argument — and
it did settle the argument, which he mentioned in his review.

**What he did instead.** Back to one book. He now photographs the page into a Telegram channel he made for
himself, which he started *because* of this experiment and considers the actual takeaway.

**Day 7 review (uz)**
> 50 ta mijozdan 6 tasi o'rnatdi, yoshlar. Ular bilan ishlaydi, chiroyli. Qolgan 44 tasi bilan nima qilaman?

> _Out of 50 customers 6 installed it, the young ones. With them it works, it's nice. What do I do with the
> other 44?_

**Day 30 review (uz)**
> Bir marta janjalni to'xtatdi — talaba "to'lagandim" dedi, ilovada ko'rsatdim, tinchidi. Shuning uchun 2 yulduz
> emas, ko'proq berardim. Lekin ikkita daftar yuritib bo'lmaydi. Har bir yozuvni mijoz tasdiqlashi, to'lovni ham
> o'zi kiritishi kerak. Navbat turganda buni qilib bo'lmaydi.

> _It stopped one argument — a student said "I already paid", I showed him in the app, he calmed down. That's why
> I'd give more than 2 stars if I could. But you can't run two ledgers. The customer has to confirm every entry
> and enter the payment themselves. With a queue standing there you can't do that._

`MyID: verified · first value: day 9 · churned day 21 · week 2★ · month 2★ · recommend: no`

---

## 10 — Nigora Toʻxtasinova

**36 · female · Andijon vil. (Asaka sh.) · oziq-ovqat shop owner · ~7,000,000 soʻm/oy**
iPhone 11 · iOS 18.6.2 (storage full, refuses the 26 update) · Beeline 4G · Oʻzbekcha
**~45 accounts.** Her block is UzAuto Motors housing: salaried, card-paid, on the 10th, and phone-literate

**How she heard about it.** Her husband, who works at the plant, heard about it from a colleague.

**Days 1–3.** Onboarded cleanly. MyID verified first try. Contacts sync gave 11 matches out of 230.

**Days 4–8.** Targeted, and this is why she is one of the two success-adjacent personas: she did not try to move
45 accounts. She picked the **four biggest** — 310,000, 420,000, 560,000 and 800,000 soʻm, all UzAuto men whose
wives shop daily and whose tabs are the ones that actually keep her awake — and asked those four families
directly. All four installed and verified within five days.

**Day 8 — first value.** All four running tabs recorded and accepted. That is roughly 2.1 million soʻm of a
~4.6 million total book, i.e. 46% of her exposure, on 9% of her accounts.

**Days 9–30.** She kept it. On the 10th all four paid, three recorded it themselves and she confirmed; the fourth
handed her cash and forgot, and she had to message his wife on Telegram to get him to record his own payment,
which she found ridiculous and said so (`FLOW-01`). She adds a new line to each of the four maybe twice a week
and it takes about 40 seconds including waiting for the accept.

**Frictions she lives with.** No note field, so she keeps a parallel scrap of what was bought (`DEBT-9`). Activity
under "Nomaʼlum sana" (`ACT-1`), which she works around by keeping the four in chats instead. When a tab is fully
settled it disappears entirely from every list and there is no history anywhere in the app (`ACT-2`), which she
found alarming on the 11th and now screenshots before settling. English pushes she cannot read (`PUSH-LANG`).

**What she did instead.** Paper for 41 accounts. The app for 4 accounts and 46% of the money. She considers this
a real win and would keep it, while telling anyone who asks that it cannot be a shop's ledger.

**Day 7 review (uz)**
> Eng katta 4 ta qarzdorimni ilovaga o'tkazdim, hammasi zavodda ishlaydi, telefonni yaxshi biladi. Shular uchun
> qulay. Qolgan 41 tasi daftarda qoladi.

> _I moved my four biggest debtors into the app, they all work at the plant and know phones well. For them it's
> convenient. The other 41 stay in the daftar._

**Day 30 review (uz)**
> 4 ta katta hisobim uchun ishlatyapman va foydasi bor — endi "men to'lagandim" degan gap yo'q, ikkalamiz ham
> ko'rib turibmiz. Lekin 45 ta mijozni bunga o'tkazib bo'lmaydi. Va pulni men olsam ham, yozishni qarzdor o'zi
> qilishi kerak ekan — bu noto'g'ri. To'langan qarz butunlay yo'qolib ketadi, tarixi qolmaydi, buni tuzatinglar.

> _I use it for my 4 big accounts and there is real benefit — no more "but I paid you", both of us can see it.
> But you can't move 45 customers onto this. And even though I'm the one receiving the money, the debtor has to
> be the one who records it — that's wrong. A paid-off debt disappears completely, no history is left. Fix that._

`MyID: verified · first value: day 8 · still active · week 3★ · month 3★ · recommend: maybe`

---

## 11 — Anvar Mamajonov

**61 · male · Namangan vil. (Chust) · oziq-ovqat shop owner · ~5,500,000 soʻm/oy**
iPhone 8 (his son's old phone) · iOS 16.7.10 · Uzmobile 4G · Oʻzbekcha, **reads Cyrillic; Latin is slow and tiring**
**~66 accounts**, half of them households he has served for over fifteen years

**How he heard about it.** His son installed it during Hayit and set it up for him.

**Day 1.** The son did the phone and OTP. Anvar watched. When the app asked for the birth date and passport
series he stopped and asked what a shop needs his passport for. The son explained MyID is the government e-ID
and is official. Anvar's objection was not the passport. It was the face scan.

**Day 2 — refused.** He would not do the liveness capture. His reasoning, verbatim in the sim: a private
company he has never heard of does not get his face; the bank has it, the passport office has it, that is
enough. He also asked whether the tax office would see his nasiya turnover through it — a question the app
answers nowhere and which nothing in the product's copy addresses.

**Day 2 — stopped.** He never got past step 3/6. Everything behind it is a shield glyph and a Verify button
(`FIT-GATE-1`, `ONB-7`).

**Days 3–30.** Not opened. The son removed it on day 20.

**Note for the record.** `FIT-GATE-2` matters here: this refusal cost the product a 66-account shop, and the
gate that caused it is entirely client-side. wepay ships no identity middleware on any money route.

**What he did instead.** The daftar, in Cyrillic, as always.

**Day 7 review (uz)**
> Nega do'kon dasturi mening yuzimni skaner qilishi kerak? Pasport ham so'raydi. Men bunga rozi emasman.

> _Why does a shop program need to scan my face? It asks for a passport too. I don't agree to that._

**Day 30 review (uz)**
> O'g'lim o'rnatdi, men ishlatmadim. Yuz skaneri bo'lmasa ichkariga kirmaydi, hech narsa ko'rsatmaydi. Yozuvlari
> ham lotinda, men kirillda o'qiyman. Bizning yoshdagilar uchun emas.

> _My son installed it, I didn't use it. Without the face scan it won't let you in and shows nothing. The text is
> in Latin too, and I read Cyrillic. It's not for people our age._

`MyID: refused · first value: never · churned day 2 · week 1★ · month 1★ · recommend: no`

---

## 12 — Shahzoda Ismoilova

**29 · female · Qashqadaryo vil. (Qarshi sh.) · oziq-ovqat shop owner · ~6,000,000 soʻm/oy**
iPhone 12 (used) · iOS 26.4 · Mobiuz 4G · Oʻzbekcha
**~38 accounts**, a young mahalla; she took the shop over from her mother in 2024

**How she heard about it.** A Telegram channel for small business.

**Days 1–4.** Onboarded easily, MyID verified, liked the app a lot at first — she was the persona most positively
disposed to it in week one. Contacts sync gave 7 matches; two customers agreed to install.

**Day 5.** Recorded two real debts. One accepted.

**Day 6 — the turn.** On the accepted debt she saw a small sealed badge and the line **"Huquqiy dalil bilan qayd
etilgan"**. She opened the acceptance document and read the sentence about an evidence package that may be
provided to the creditor. She had not been asked about this on the form, there is no way to turn it off, and no
way to request it where it is absent (`LEGAL-CLAIM`, `GRP-4`, `DEBT-10`).

Her reaction is the one that matters: she did not object to legal weight in principle. She objected to *not being
asked*, and immediately extrapolated. If a private app is quietly attaching legal-evidence framing to a
neighbour's 40,000-soʻm bread tab, what else is it recording, and who sees the turnover? She asked in the
Telegram channel and got no clear answer. The app itself offers no support route to ask (`FIT-SUPPORT`).

**Days 7–12.** Stopped entering real amounts. Entered two more lines with rounded, wrong figures to see how it
behaved. Read the privacy policy link, which opens externally and is not about this.

**Day 13 — stopped.**

**Days 14–30.** Not opened. She was, on day 3, the most likely advocate in this cohort and by day 13 was warning
people off it in the same channel — which is the most expensive single outcome in the whole simulation.

**What she did instead.** Paper, and a resolution to be more careful about what she signs up to.

**Day 7 review (uz)**
> Boshida yoqdi, tez va tushunarli. Lekin qarzni yozganimdan keyin "huquqiy dalil bilan qayd etilgan" degan yozuv
> chiqdi. Men bunga rozilik bermagandim. Buni o'chirish tugmasi ham yo'q.

> _At first I liked it, fast and understandable. But after I recorded a debt a line appeared saying "recorded
> with legal evidence". I never agreed to that. There's no button to turn it off either._

**Day 30 review (uz)**
> Qo'shnimning 40 ming so'mlik nonini "huquqiy dalil" qilib yozadigan dastur menga kerak emas. Hech kim
> so'ramadi, hech qayerda tushuntirilmagan, kimga murojaat qilishni ham bilmadim — ilovada telefon ham, pochta
> ham yo'q. Ishonchim yo'q, o'chirdim.

> _I don't need a program that records my neighbour's 40,000-soʻm loaf of bread as "legal evidence". Nobody
> asked me, it's explained nowhere, and I couldn't even find who to contact — there's no phone and no email in
> the app. I don't trust it, I removed it._

`MyID: verified · first value: never · churned day 13 · week 3★ · month 1★ · recommend: no`

---

## 13 — Ulugʻbek Boymurodov

**45 · male · Surxondaryo vil. (Denov) · oziq-ovqat + xoʻjalik shop owner · ~7,500,000 soʻm/oy**
iPhone XR · iOS 18.7.2 · Ucell 4G · Oʻzbekcha
**~52 accounts** plus a side trade in construction materials on credit

**How he heard about it.** A supplier mentioned it.

**Day 1.** Read the Welcome screen, including the footnote about MyID, before tapping anything. Then read the
privacy policy link.

**Day 2–3 — refused.** His objection is the sharpest in the cohort and the product has no answer to it: a
government e-ID sign-in tied to a running record of who owes his shop how much is, in his reading, a turnover
declaration with extra steps. He does not want a searchable, timestamped, legally-framed record of 52 households'
credit at his shop existing on someone else's server under his verified national identity. He completed phone and
OTP, looked at step 3, and stopped.

**Day 3 — stopped.** Deleted on day 5.

**Days 4–30.** Not reinstalled. He described it to two other traders in Denov bozor in terms that will not help
adoption.

**Note for the record.** Nothing in the app's copy addresses tax or data-sharing at all, and the one consent
document that could is served in English (`ONB-5`). The MyID requirement is also, per `FIT-GATE-2`, entirely
self-imposed by the client.

**What he did instead.** Daftar. Larger construction-material credits get a handwritten tilxat with a witness,
which the app also cannot represent (`NO-WITNESS`).

**Day 7 review (uz)**
> Davlat ID orqali kirishni talab qiladi. Do'konimning nasiya aylanmasi kimningdir serverida, mening
> pasportimga bog'lanib turishini xohlamayman. Shuning uchun ishlatmadim.

> _It requires signing in through the state e-ID. I don't want my shop's credit turnover sitting on someone's
> server tied to my passport. That's why I didn't use it._

**Day 30 review (uz)**
> O'rnatdim, ko'rdim, o'chirdim. Yaxshi ishlangan bo'lsa kerak, lekin men uchun asosiy savolga javob yo'q: bu
> ma'lumot kimga ko'rinadi? Ilovada bu haqda bir og'iz yozilmagan, shartnoma esa inglizcha.

> _I installed it, looked, and deleted it. It's probably well made, but for me the main question has no answer:
> who can see this data? Not one word about it in the app, and the agreement is in English._

`MyID: refused · first value: never · churned day 3 · week 1★ · month 1★ · recommend: no`

---

## 14 — Nodira Jumayeva

**42 · female · Buxoro vil. (Gʻijduvon) · kichik oziq-ovqat shop owner · ~5,800,000 soʻm/oy**
iPhone X (used) · iOS 16.7.10 · Beeline 4G · Oʻzbekcha
**~48 customer accounts** — and, importantly, **one supplier**: the non yetkazuvchi who delivers bread daily on
credit and settles every Friday

**How she heard about it.** Her daughter.

**Days 1–4.** Onboarded, verified, synced. 4 matches out of 170. None of them are customers. One of them is the
bread supplier, who is 33 and uses everything.

**Day 6 — first value, in the other direction.** She gave up on customers within four days and instead started
recording **what she owes the supplier**: a daily delivery figure, 180,000–240,000 soʻm, settled Fridays. This
is the app's `I owe them` direction, and it behaves oddly: she creates the debt, and then *she* has to accept her
own IOU, because only participants decide and the sole participant is the creator (`DEBT-13`). The supplier is
never asked and never confirms the amount — the very thing she wanted him to do.

But the **payment** half works properly. On Friday she opens Pay, records the cash handover, he confirms it on
his phone, and both screens agree. Six Fridays in a row, no argument, which is six more than the previous
quarter.

**Days 7–30.** Kept exclusively for this. Roughly two minutes a week. Everything to do with her actual shop is
still on paper.

**Frictions.** She wanted the supplier to confirm the *delivery amount*, not just the payment, and there is no
way to make him a party to a debt she declares (`DEBT-13`). She wanted a photo of the delivery slip
(`NO-PHOTO`). She would like a repeat-last for the daily figure and there is none (`EFF-01`). And her Activity
tab, like everyone's, is one heading of "Nomaʼlum sana" (`ACT-1`), so the weekly log has no dates in it.

**What she did instead.** Paper for 48 customers. The app for one supplier relationship, which it does well.

**Day 7 review (uz)**
> Mijozlar uchun ishlatib bo'lmadi, hech kim o'rnatmaydi. Lekin non yetkazuvchi bilan har juma hisob-kitobni
> shu yerda qilyapmiz, ikkalamiz tasdiqlaymiz — shunisi yaxshi.

> _I couldn't use it for customers, nobody installs it. But every Friday I settle up with the bread supplier in
> it, both of us confirm — that part is good._

**Day 30 review (uz)**
> Bitta yetkazib beruvchim bilan ishlayapman, juma kunlari naqd pulni yozamiz, u tasdiqlaydi. Shu uchun 3 yulduz.
> Do'kon nasiyasiga esa mutlaqo yaramaydi — 48 ta mijozimning bittasi ham ilovada yo'q va bo'lmaydi ham. Har kuni
> bir xil summani qayta yozish ham charchatadi, "oldingisini takrorlash" degan narsa yo'q.

> _I work with one supplier, on Fridays we record the cash and he confirms. That's why 3 stars. For shop nasiya
> it's completely unsuitable — not one of my 48 customers is on the app and never will be. Retyping the same
> amount every day is tiring too, there's no "repeat the last one"._

`MyID: verified · first value: day 6 · still active (narrow) · week 3★ · month 3★ · recommend: maybe`

---

## 15 — Farrux Matyoqubov

**39 · male · Xorazm vil. (Urganch sh.) · oziq-ovqat shop owner · ~8,000,000 soʻm/oy**
iPhone 12 (used) · iOS 26.3 · Ucell 4G, weak in the shop's back room · Oʻzbekcha
**~73 accounts**, the largest book in the cohort after Ravshan's

**How he heard about it.** Facebook advert.

**Days 1–3.** Onboarded, verified, synced: 8 matches of 300. Two customers agreed to try.

**Days 4–9.** Recorded eleven lines against those two plus his brother. Then the sequence that finished it:

**Day 10.** Typed **1 500 000** where he meant **150 000** on his brother's line, tapped Create Debt, tapped
"Tasdiqlashga yuborish" in the follow-up alert, and his brother accepted it from the chat within a minute. There
is no edit and no reversal on a live obligation — only repayment (`EDIT-1`, `FIT-DEL`). His Home screen said his
brother owed him one and a half million soʻm and there was no way to make it not say that. He created a
counter-debt in the other direction, which produced two wrong numbers instead of one and, in a pair, netted them
automatically into something he could not reconstruct (`NET-1` works here, and confused him).

**Day 11.** Went to Activity to find the date the wrong line was written so he could explain it to his brother.
Every row in the tab was under **"Nomaʼlum sana"** (`ACT-1`). He described this in his review as the app not
knowing what day it is.

**Day 13.** Lost signal in the back room while recording a line; the button spun for a full minute with no cancel
(`NET-N1`), then failed, and the form's Cancel button had been disabled the whole time. Relaunched into an empty
app with an error card, because nothing is cached (`NET-N2`, `NET-01`). His daftar works in the back room.

**Day 15 — stopped.**

**Days 16–30.** Not opened. Still installed.

**What he did instead.** Daftar. He now writes the date on every line in red, which he did not do before, because
this experiment reminded him why it matters.

**Day 7 review (uz)**
> 73 ta mijozim bor, 2 tasi ilovada. Boshqasi o'rnatmaydi. Hozircha nima foydasi borligini tushunmadim.

> _I have 73 customers, 2 are on the app. The rest won't install it. So far I haven't understood what the benefit
> is._

**Day 30 review (uz)**
> Nolni ko'p bosib yuboribman — 150 mingni 1,5 million qilib yozdim, ukam tasdiqlab yubordi, tuzatish tugmasi
> yo'q, o'chirish ham yo'q. Teskari qarz yozdim, endi ikkita noto'g'ri raqam. Yana: "Faoliyat" bo'limida hamma
> yozuv "Noma'lum sana" ostida turadi. Daftarda har satrning sanasi bor. Shuni tuzatmaguningizcha bu daftar
> emas.

> _I pressed one zero too many — I wrote 150 thousand as 1.5 million, my brother accepted it, and there's no edit
> button and no delete. I wrote a reverse debt, now there are two wrong numbers. Also: in the Activity section
> every entry sits under "Unknown date". In a daftar every line has a date. Until you fix that this is not a
> daftar._

`MyID: verified · first value: never · churned day 15 · week 2★ · month 1★ · recommend: no`

---

## 16 — Yorqinoy Xolmatova

**57 · female · Jizzax sh. · small oziq-ovqat shop owner · ~3,900,000 soʻm/oy**
iPhone 8 (her daughter's old phone, 2019) · **iOS 15.8.4, never updated** · Uzmobile 4G · Oʻzbekcha, reads slowly
**~31 accounts**, the smallest book in the cohort, all long-standing neighbours

**How she heard about it.** Her daughter, who lives in Tashkent and worries about her mother's book being lost.

**Day 1.** The daughter installed it remotely and walked her through the phone number and the code over a voice
call. Yorqinoy managed the OTP on the second attempt (the six boxes cleared themselves after a mistyped digit and
there is no Verify button to retry with, so she had to retype all six — `ONB-12`).

**Day 2 — not attempted.** Step 3/6 asked for the passport series and the birth date, and the daughter explained
that the next screen would photograph her face. Yorqinoy said no. Not out of suspicion, exactly — out of
"men buni uddalay olmayman". She has never taken a selfie. The daughter did not push it.

**Days 3–5.** The daughter tried twice more. On day 4 they found the "Matn hajmi" setting and made everything
"Juda katta", which Yorqinoy genuinely appreciated and mentioned — it is the only feature in this cohort that got
an unprompted compliment from an older user. But behind the identity gate there is nothing to read at a larger
size: Home is a shield and a Verify button, Chats is one card (`FIT-GATE-1`, `ONB-7`).

**Day 5 — stopped.**

**Days 6–30.** Not opened. Icon still on the phone.

**What she did instead.** The same book. Her daughter now photographs it into Telegram whenever she visits, which
is the outcome the daughter actually wanted and got without the app.

**Day 7 review (uz)**
> Qizim o'rnatib berdi. Yuzimni suratga olishini eshitib, qo'rqib to'xtatdim. Undan keyin ilovada hech narsa
> ochilmadi. Harflarni kattalashtirsa bo'larkan, shunisi yaxshi.

> _My daughter installed it for me. When I heard it would photograph my face I got scared and stopped. After that
> nothing in the app would open. You can make the letters bigger, that part is good._

**Day 30 review (uz)**
> Men 57 yoshdaman, 31 ta qo'shnimning nasiyasini 20 yildan beri daftarga yozaman. Bu dastur avval pasport va
> yuz surati so'radi, keyin qo'shnilarim ham shuni qilishi kerak ekan. Bo'lmaydigan ish.

> _I'm 57, I've been writing my 31 neighbours' credit in a notebook for 20 years. This program first asked for a
> passport and a photo of my face, and then my neighbours have to do the same. That's not going to happen._

`MyID: not_attempted · first value: never · churned day 5 · week 1★ · month 1★ · recommend: no`

---

## 17 — Doniyor Xolboyev

**31 · male · Sirdaryo vil. (Guliston sh.) · oziq-ovqat shop owner · ~12,000,000 soʻm/oy**
iPhone 15 · iOS 26.5 · Humans 4G · Oʻzbekcha
**~41 nasiya accounts** — and **3 wholesalers** at Yangiyoʻl and Toshkent bozor from whom he buys on 7–14 day terms

**How he heard about it.** A Telegram channel for regional traders.

**Day 1–2.** Onboarded in three minutes. MyID verified first try. Contacts sync: 14 matches out of 380.

**Day 2 — the decision that made him the cohort's only 5★.** He tried three nasiya lines, understood the
counterparty rule within twenty minutes, and **abandoned the customer use case the same evening**. Not with
frustration — with a shrug. "Qo'shnilar ilovaga kirmaydi, bu tushunarli."

Then he looked at the other side of his book: the money *he* owes. Three wholesalers, 4–18 million soʻm at a
time, 7–14 day terms, settled in cash at the bozor, and the source of roughly two arguments a quarter about
whether a payment landed. All three are traders in their thirties with iPhones. He called them. All three
installed and verified within four days.

**Day 4 — first value.** First supplier debt recorded and settled. The flow, in his hands, is exactly what the
product is built for:

- He records what he owes ("Men qaytaraman"), COLLECT_ONLY. He has to accept his own IOU (`DEBT-13`) — which he
  finds silly but which costs one tap and, unlike the shop case, does not require anyone else's cooperation.
- On settlement day he is **the payer**, so `FLOW-01` does not touch him. He opens Pay, the amount is prefilled
  and capped at the remaining, and he records the cash handover.
- The wholesaler confirms it in their pair chat, with a dialog that names the exact figure. Both phones agree.
- On 12 October he handed over 9,400,000 and the network died mid-execute; he retried and the app resolved to
  the same request instead of opening a duplicate (`Idempotent retry`). He noticed and was impressed.
- Twice he paid in dollars against a soʻm debt. The rate line and the "you hand over" figure worked; what did not
  is that the wholesaler's confirm dialog showed only the soʻm figure, with no dollar amount anywhere, so he had
  to say the dollar number out loud (`PAY-3`).

**Days 5–30.** 22 recorded settlements across three suppliers, all confirmed, zero disputes. One near-dispute on
day 19 was resolved in eleven seconds by opening the chat. He estimates the app has saved him one argument and
about 400,000 soʻm of "men to'lagandim" ambiguity.

**Frictions he reports anyway.** The currency picker on the pair form is a 76-item pull-down with no search
(`DEBT-16`). "FX kursi" is not Uzbek (`PAY-19`, `LOC-N9`). Pushes are in English and say nothing (`PUSH-LANG`,
`PUSH-GENERIC`). And the Activity tab's "Nomaʼlum sana" heading annoys him as much as it annoys everyone else
(`ACT-1`) — he uses the chats instead.

**What he did instead.** Daftar for 41 nasiya customers, unchanged, and he expects it will stay that way. The app
for three supplier relationships, permanently.

**Day 7 review (uz)**
> Do'kon nasiyasiga ishlamaydi — qo'shnilar ilova o'rnatmaydi, bu aniq. Lekin men optovikchilarim bilan
> ishlatyapman, ikki tomon tasdiqlaydi, ancha qulay. Shu maqsad uchun tavsiya qilaman.

> _It doesn't work for shop credit — the neighbours won't install an app, that's clear. But I use it with my
> wholesalers, both sides confirm, it's much more convenient. For that purpose I recommend it._

**Day 30 review (uz)**
> Bir oyda 3 ta optovik bilan 22 marta hisob-kitob qildim, hammasi tasdiqlangan, bitta ham nizo bo'lmadi. Naqd
> pulni topshirganda ikkalamiz ham telefonda ko'rib turamiz — "men bergandim / men olmagandim" degan gap tugadi.
> Bir marta internet uzilib qoldi, qayta bosdim, ikkinchi marta yozmadi — to'g'ri ishlagan. Kamchiligi: bildirishnomalar
> inglizcha keladi va hech narsa yozmaydi, "Faoliyat" bo'limida sana yo'q. Do'kon daftari o'rniga emas, lekin
> ulgurji savdo uchun 5.

> _In one month I settled 22 times with 3 wholesalers, all confirmed, not one dispute. When I hand over cash we
> both see it on our phones — the "I gave it / I didn't get it" talk is finished. Once the internet dropped, I
> pressed again and it didn't record it twice — that worked correctly. Downsides: the notifications come in
> English and say nothing, and there are no dates in the Activity section. It's not a replacement for a shop
> daftar, but for wholesale trade, 5._

`MyID: verified · first value: day 4 · still active · week 4★ · month 5★ · recommend: yes`

---

## 18 — Shohruh Nazirov

**33 · male · Navoiy vil. (Zarafshon sh.) · oziq-ovqat shop owner · ~13,000,000 soʻm/oy**
iPhone 14 · iOS 26.5 · Beeline 4G (good — closed mining city) · Oʻzbekcha
**~55 accounts**, almost all NGMK employees paid by card on the 5th and the 20th

**How he heard about it.** A customer showed him.

**Why he is the cohort's second-best outcome.** Zarafshon is a closed company town: the population is younger
than the national average, employed by one employer, paid reliably twice a month, and phone-literate because
NGMK pushes everything through apps. It is the single most favourable environment in Uzbekistan for a product
that requires both sides to be registered.

**Days 1–3.** Onboarded, verified, synced: 19 matches out of 240. Approached his book systematically over a week,
starting with the largest tabs.

**Day 6 — first value.** **12 of 55 installed and verified.** Those twelve carry about 3.9 million of his
~7.2 million book (54%). Eleven of the twelve accepted their running tab within two days.

**Days 7–20.** On the 20th, nine of the twelve settled through the app. He stood at the counter and said
"ilovadan belgilab yuboring" and they did it, because they are 25–35 and it took them fifteen seconds each. He
confirmed nine handovers in about two minutes. That is a genuinely good outcome and he says so.

**Days 21–30.** Steady. Adds lines for the twelve as they shop, keeps the other 43 on paper.

**What still limits him, in his words.**
- He cannot enter a payment himself. Three of the twelve pay and forget, and he has to chase them to record their
  own repayment (`FLOW-01`). This is the single thing he asks to be changed.
- Twelve is not 55, and the remaining 43 are the older households (`FIT-01`).
- Adding the same "non + sut + choy" line is a full retype every time (`EFF-01`).
- No date headings in Activity (`ACT-1`), no history after settlement (`ACT-2`) — on the 20th, nine tabs closed
  and vanished, which alarmed him until he found them in the chats.
- No reminders on the 5th and the 20th; a due date does nothing (`DUE-1`, `EFF-03`).
- English pushes (`PUSH-LANG`).

**What he did instead.** Paper for 43. The app for 12 and 54% of the money. He intends to keep growing it and
thinks that in Zarafshon specifically it could reach 25–30.

**Day 7 review (uz)**
> 55 ta mijozimdan 12 tasi o'rnatdi — bizda shahar kichik, hamma NGMKda ishlaydi, telefonni biladi. 20-sanada
> 9 tasi ilova orqali hisoblashdi, 2 daqiqada tasdiqlab chiqdim. Yaxshi.

> _Out of my 55 customers 12 installed it — our city is small, everyone works at NGMK and knows phones. On the
> 20th, 9 of them settled through the app and I confirmed them all in 2 minutes. Good._

**Day 30 review (uz)**
> Bizning shaharda ishlayapti, chunki hamma yosh va oyliq kartaga tushadi. 12 ta hisobim shu yerda, pulimning
> yarmi. Bitta katta kamchiligi bor: mijoz naqd berganda men o'zim yozolmayman, u o'zi kiritishi kerak. Uchtasi
> doim unutadi va men ularni quvib yuraman. Shuni tuzatsangiz 5 yulduz beraman. Sana ko'rsatmasligi ham g'alati.

> _In our city it works, because everyone is young and paid by card. 12 of my accounts are in it, half of my
> money. There's one big flaw: when a customer pays cash I can't record it myself, they have to enter it. Three
> of them always forget and I chase them. Fix that and I'll give 5 stars. It's also strange that it doesn't show
> the date._

`MyID: verified · first value: day 6 · still active · week 3★ · month 4★ · recommend: yes`

---

## 19 — Polat Reymov

**46 · male · Qoraqalpogʻiston Respublikasi (Nukus sh.) · oziq-ovqat shop owner · ~6,200,000 soʻm/oy**
iPhone XR (used) · iOS 18.7.1 · Uzmobile 4G, patchy · Русский (Karakalpak at home; the app has no Karakalpak)
**~58 accounts**, a low-income neighbourhood where balances run small and long

**How he heard about it.** A relative in Tashkent.

**Days 1–3.** Onboarded in Russian without difficulty; MyID verified on the second face scan. Noted immediately
that there is no Karakalpak — not a defect in the ledger, but a real fact about the market he sells to, and the
reason he switched to Russian rather than Uzbek.

**Days 4–8.** Contacts sync: 3 matches out of 210. Asked around twenty customers. **One** installed, a young man
who works at a mobile phone kiosk. His customers' balances are 15,000–90,000 soʻm, carried for weeks, and the
idea that someone would register with a government e-ID and scan their face in order to owe 40,000 soʻm for
flour struck every single person he asked as absurd. Several laughed.

**Day 9 — stopped.** He did not reach first value: the one installed customer never accepted the two drafts
Polat sent, because a debt bubble in a chat opens a summary sheet and the push notification — which he had
declined during onboarding — is the practical route to the Accept card (`ACCEPT-1`, `ONB-8`).

**Days 10–30.** Not opened.

**What he did instead.** The daftar. He also pointed out something none of the other personas raised: at his
amounts, the cost of recording a debt has to be near zero, because the debt itself is near zero. Sixty seconds of
two people's attention is not worth a 25,000-soʻm bag of flour, no matter how good the record is.

**Day 7 review (ru)**
> Из 58 клиентов установил один человек. У меня долги по 20–50 тысяч сумов, никто не будет ради этого
> регистрироваться через паспорт и сканировать лицо.

> _Out of 58 customers one person installed it. My debts are 20–50 thousand soʻm, nobody is going to register
> with a passport and scan their face for that._

**Day 30 review (ru)**
> Ни одной записи так и не сделал. Единственный клиент, который поставил приложение, так и не подтвердил долг —
> я не понял, где он должен нажать. Каракалпакского языка нет. Для маленького магазина это не подходит: запись
> должна занимать три секунды, а тут нужны два человека и два телефона.

> _I never made a single entry. The one customer who installed the app never confirmed the debt — I couldn't work
> out where he was supposed to tap. There's no Karakalpak language. For a small shop this doesn't fit: an entry
> has to take three seconds, and here you need two people and two phones._

`MyID: verified · first value: never · churned day 9 · week 1★ · month 1★ · recommend: no`

---

## Cross-cutting findings for this cohort

Ranked by how many of the 19 personas were materially harmed.

| Rank | Ledger id | Personas hit | Why it is worse here than elsewhere |
|---|---|---:|---|
| 1 | `FIT-01` / `DEBT-1` | 19 | Every counterparty is a walk-in neighbour. 63 of 1,066 needed counterparties existed in-app (5.9%). |
| 2 | `FLOW-01` | 13 | The shop is always the creditor. It can never start a settlement, only confirm one the debtor chooses to start. This defeats even the fully-installed case (Viktor, Shohruh, Nigora, Otabek). |
| 3 | `FIT-GATE-1` / `FIT-GATE-2` | 19 | A face scan to write down a 40,000-soʻm loaf of bread. Three personas stopped here outright; the gate is client-side and the server requires none of it. |
| 4 | `ACT-1` | 11 | A daftar is a dated instrument. Every row in the app's ledger tab is filed under "Unknown date". Named unprompted by 6 personas; decisive for 2. |
| 5 | `EFF-01` | 9 | Several identical lines per day, retyped from an empty form. No repeat-last, no template, no duplicate. |
| 6 | `ACCEPT-1` / `ACCEPT-2` | 8 | Every line needs the customer's tap, and the only reliable route to that tap is an English push notification. Kills the queue case. |
| 7 | `DEBT-9` / `NO-PHOTO` / `CHAT-1` | 8 | A shop line is "2 non, 1 sut, 1 yogʻ". There is one free-text Title, no note, no photo, no message. |
| 8 | `ACT-2` / `CAP-200` / `BAL-2` | 6 | Settled lines vanish with no history; the ledger stops at 200 rows per direction and search only covers what is loaded. A 90-account shop passes 200 in three weeks. |
| 9 | `NET-01` / `NET-N1` / `NET-N2` | 5 | Back rooms, basements, village 3G. A 60-second hang with no cancel, and an empty app offline. The daftar works everywhere. |
| 10 | `DUE-1` / `EFF-03` / `SCHED-NONE` | 5 | Salary-day chasing is the shopkeeper's core recurring job and the app has no nudge of any kind. |
| 11 | `EDIT-1` / `FIT-DEL` | 4 | A mistyped zero on a live obligation is permanent; there is no reversal, only repayment. |
| 12 | `PAY-B1` | 3 | Killed the 24-hour shop's shift-handover use outright; only the pair route survived. |
| 13 | `LEGAL-CLAIM` / `GRP-4` / `DEBT-10` | 3 | Undisclosed legal-evidence framing on a neighbour's bread tab turned the cohort's most enthusiastic user into its loudest detractor by day 13. |
| 14 | `FIT-SUPPORT` / `ONB-15` | 4 | Four personas were told to contact support. There is no address, phone, Telegram or help row anywhere. |
| 15 | `PUSH-LANG` / `PUSH-GENERIC` | 7 | Uzbek-only shopkeepers receiving "There is a new update in your account." in English. |
| 16 | `ONB-5` | 4 | The one legally load-bearing tick, in English, on an otherwise-Uzbek screen, for the exact rural audience least able to read it. |
| 17 | `ONB-9` / `ONB-11` / `ONB-12` | 3 | Leaving the app to fetch a passport or read an SMS is *the* thing onboarding asks for, and both cost the session. |
| 18 | `GRP-1` / `GRP-REMOVE` / `DEBT-14` | 2 | The group workaround exposes every customer's balance to every other customer and cannot be undone. |

### The three shapes of workaround this cohort invented

1. **The puppet ledger** (Ravshan, Rimma). Register a spouse or child as a second account and record every
   customer's debt against them, with the customer's name typed into the Title. Mechanically it works. It costs
   two devices, an Accept tap per line, and a second Pay/Confirm round-trip per repayment, and it makes the
   family member's own Home screen show a million-soʻm debt. Both abandoned it inside two weeks.
2. **The group ledger** (Ravshan, Muhabbat). Put customers in a group so the creditor is fixed to you — which is
   the one place the product's direction model actually matches a shop. Dies instantly on privacy: every member
   sees the member list, nobody can be removed (`GRP-1`), and archiving is irreversible.
3. **The narrow ledger** (Doniyor, Shohruh, Nigora, Nodira, Viktor, Firuza). Stop trying to replace the daftar.
   Use the app for the handful of counterparties who are already registered adults with a reason to cooperate:
   wholesalers, salaried neighbours, one supplier. This is the only shape that survived to day 30, and in two
   cases it produced real, defended value.

### The single change this cohort asks for

Not offline. Not import. Not reminders, though all three came up. **Let the person who receives cash record that
they received it.** Eight personas independently described `FLOW-01` and two of them (Shohruh, Nigora) said in
as many words that fixing it alone would move them to five stars. It is also, of everything above, the cheapest:
the debtor already has an obligation, the creditor already has a Confirm surface, and the server already has a
cash-payment-request lifecycle — what is missing is the mirror-image entry point.
