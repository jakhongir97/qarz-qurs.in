# Cohort 12 — Accessibility, elderly, low literacy and rural connectivity

_2026-07-31 · HEAD `b3f9bfc` · build 1.0.0 (45) · 18 synthetic personas_

> **SYNTHETIC PRE-MORTEM — NOT REAL USER RESEARCH.** Every person below is a fictional composite.
> Nothing here is a testimonial, a retention forecast, or evidence of real sentiment. The only value of
> this document is that every reaction is anchored to a verified friction in the build-45 ledger, or to a
> fact checked directly against HEAD and labelled as such.

---

## Simulation ground rules (read this before believing any number)

**The auth wall is held constant, not wished away.** The ledger records three blockers on the way in:
`ONB-1` (`POST /auth/verify-otp` returns no session, the client's decode fails, nobody passes step 2/6),
`ONB-2` (no SMS integration exists anywhere in wepay), and `ONB-3` (`POST /auth/myid/session` 422s on two
fields the client has no code to send). Simulated literally, all 18 personas are 1★ on day 1, no
downstream friction is observable, and this cohort carries zero accessibility signal.

So this cohort is simulated on the **counterfactual build where the OTP round trip and the MyID session
call both complete** — everything downstream is then simulated exactly as the ledger describes it. Two
consequences, stated plainly:

1. **The ratings below are a ceiling, not a forecast.** On today's HEAD every one of these 18 people is a
   1★ who never saw a second screen. Week mean 1.89 / month mean 1.72 is what the product scores for this
   population *after* its three largest defects are fixed.
2. **The identity wall is still simulated for the people who genuinely hit it.** MyID is a real
   government e-ID needing a biometric passport and a live face scan. Four of the 18 never get through
   it: one refuses biometrics on principle (`ONB-4`, `FIT-GATE-1`), one has only an old non-biometric
   paper passport, and two fail the liveness scan — one in a dim Urganch room on an SE 2020 front camera,
   one because her hands shake. That is 4/18 = 22% lost at identity, and for this population that is a
   conservative number, not a pessimistic one.

### Three things checked directly against HEAD, because they dominate this cohort and are not in the ledger

**(a) The deployment target is iOS 16.0 — and that is a real, uncredited strength.**
`Qarz-Qurs.xcodeproj/project.pbxproj:1224,1245,1283,1376` all read `IPHONEOS_DEPLOYMENT_TARGET = 16.0`.
An iPhone 8 or iPhone X capped at iOS 16.7.10 — the single most common phone in a 60-something Uzbek
pensioner's hand — **can install this app**, when a great many Uzbek fintech apps have already moved to
iOS 17+. Seven of the 18 personas below are on an iPhone 8, 8 Plus, or SE 2020, and none of them is
blocked by the OS. Nobody in this cohort ever sees the iOS 26 glass UI, and it costs them nothing.

**(b) There is no Uzbek Cyrillic locale, and no Karakalpak locale.**
`ls Resources/` returns exactly `en.lproj`, `ru.lproj`, `uz.lproj` — Latin Uzbek only. Uzbekistan
completed the Latin transition on paper in the 1990s and in practice never: people schooled before about
1992 read Uzbek in Cyrillic fluently and Latin Uzbek slowly, letter by letter. The app's only offer to
them is Русский, which works for the city-schooled and fails for the village-schooled, whose Russian is
weak. Four personas below are in exactly that gap. Qoraqalpogʻiston (≈2 mln people, Karakalpak is an
official language) gets nothing at all; both Karakalpak personas here fall back to Russian.

**(c) The in-app text-size control is unreachable until after the passport and the face scan.**
`AppTextScale` defaults to `.system` (`Core/AppPreferences.swift:43-46`) and the only picker that changes
it lives in Profile (`Features/Profile/ProfileViewSections.swift:211-234`), behind full onboarding and
behind `FIT-GATE-1`. A presbyopic user who has *not* already raised iOS's own Dynamic Type must therefore
read the Welcome copy, the 9-digit phone field, the six-box OTP row, the English consent card (`ONB-5`)
and the passport form at whatever size their son left the phone on. The feature that would have helped
them is on the far side of the wall it would have helped them cross.

### What the ledger gets right about this cohort, and what it misses

The accessibility investment in this build is **real and unusually thorough for the Uzbek market**: a
Dynamic Type floor that never shrinks a larger system setting, per-option plain-language subtitles
("Eng yirik matn, oʻqish oson"), an in-app light/dark picker, comprehensive Reduce Motion gating, a
VoiceOver-labelled OTP field with an announced expiry, a hinted phone field, an error banner that
announces itself, and a fixed glass hit-region. Personas 03, 09 and 16 all say so unprompted.

It stops dead at the money. `A11Y-N1`, `A11Y-N2` and `A11Y-N3` are the Receive/Pay hero, the debt-detail
hero and the expense-detail hero — the three largest numbers in the product and the only three a user is
here for — and all three are spoken as digit fragments or not at all. `A11Y-N4` records that no
accessibility pass has ever been run on a device. This cohort is the bill for that.

---

## Cohort at a glance

| # | Name | Age | Region | Accessibility / connectivity profile | Device / iOS | MyID | Inst/need | 1st val | D7 | D30 | Churn |
|---|---|---:|---|---|---|---|---:|---:|---:|---:|---:|
| 01 | Toshpoʻlat Ergashev | 68 | Tashkent vil. (Chirchiq) | Presbyopia, AX3 text; son set the phone up | iPhone 8 / 16.7.10 | verified | 1/6 | d3 | 2 | 2 | — |
| 02 | Rahima Qurbonova | 71 | Xorazm (Urganch) | Uzbek **Cyrillic** only; weak Russian; largest text | SE 2020 / 18.6 | failed | 0/5 | — | 1 | 1 | d4 |
| 03 | Sardor Xudoyberganov | 34 | Tashkent city | **VoiceOver**, blind since 19 | iPhone 13 / 26.0 | verified | 5/9 | d6 | 2 | 3 | — |
| 04 | Zebo Ismatova | 58 | Fargʻona (Qoʻqon) | Limited literacy, navigates by icon+colour; bozor container = no signal | iPhone XR / 18.7 | verified | 2/23 | — | 1 | 1 | d9 |
| 05 | Bahodir Sultonov | 62 | Surxondaryo (Sherobod) | Presbyopia; village 3G with dead zones | iPhone 8 Plus / 16.7.10 | verified | 1/9 | — | 1 | 1 | d6 |
| 06 | Nargiza Yoʻldosheva | 47 | Tashkent city | **Hard of hearing**, lives on visual banners | iPhone 12 / 26.0 | verified | 4/9 | d4 | 3 | 2 | — |
| 07 | Muhabbat Tojiboyeva | 66 | Andijon | Presbyopia; 12-woman gap circle | iPhone 11 / 18.6 | verified | 3/12 | d10 | 2 | 1 | d17 |
| 08 | Qahramon Boʻriyev | 59 | Qashqadaryo (Gʻuzor) | **Essential tremor**, mis-taps | iPhone XR / 18.7 | verified | 2/7 | — | 2 | 1 | d22 |
| 09 | Klara Li | 64 | Tashkent city | Low vision (early AMD); largest text + dark | iPhone 13 / 26.0 | verified | 4/4 | d2 | 5 | 5 | — |
| 10 | Ollaberdi Qalliyev | 57 | Qoraqalpogʻiston (Nukus) | Karakalpak first language, Cyrillic reader | SE 2020 / 18.5 | verified | 1/8 | — | 1 | 1 | d11 |
| 11 | Gulchehra Nazarova | 55 | Samarqand | Presbyopia; **refuses biometrics to a private app** | iPhone 11 / 18.6 | refused | 0/6 | — | 1 | 1 | d2 |
| 12 | Anvar Yormatov | 73 | Jizzax | 3 grades of school; grandson installed it; **no biometric passport** | iPhone 8 / 16.7.10 | not_attempted | 0/4 | — | 1 | 1 | d1 |
| 13 | Feruza Ochilova | 61 | Namangan | Presbyopia; mahalla doʻkon with 64 daftar customers | iPhone XR / 18.7 | verified | 3/64 | — | 1 | 1 | d13 |
| 14 | Shuhrat Qodirov | 56 | Sirdaryo (Guliston) | Mild presbyopia, uses in-app "Katta" | iPhone 12 / 26.0 | verified | 5/9 | d5 | 3 | 3 | — |
| 15 | Dilbar Rasulova | 69 | Buxoro | Arthritis + hand tremor; liveness scan fails | SE 2022 / 26.0 | failed | 0/5 | — | 1 | 1 | d5 |
| 16 | Ravshanbek Toʻrayev | 52 | Navoiy (Zarafshon) | Deuteranomaly; 8 h/day underground, no signal | iPhone 13 / 26.0 | verified | 4/7 | d4 | 3 | 3 | — |
| 17 | Rimma Yakupova | 63 | Tashkent city | Largest text; son installed it remotely from Moscow | iPhone 11 / 18.6 | verified | 0/3 | — | 2 | 1 | d8 |
| 18 | Doniyor Allanazarov | 31 | Qoraqalpogʻiston (Moʻynoq) | Village school on 3G, frequent dead zones | SE 2020 / 18.6 | verified | 4/7 | d12 | 2 | 2 | — |

**Week mean 1.89 · Month mean 1.72 · 11/18 churned · 8/18 reached any first value · 6/18 by day 7 ·
counterparty coverage 39/197 (20%) · recommend: 1 yes / 5 maybe / 12 no**

_Star distribution — week: 5★×1, 4★×0, 3★×3, 2★×6, 1★×8. Month: 5★×1, 4★×0, 3★×3, 2★×3, 1★×11.
Week→month movement: 1 up, 13 flat, 4 down (mean −0.17). MyID: 14 verified / 2 failed / 1 refused /
1 not attempted. Language: 12 uz, 6 ru, 0 en — this cohort contains no English speakers, which is
itself the finding._

---

## 01 — Toshpoʻlat Ergashev

**68, M, Chirchiq, Tashkent viloyat. Retired master turner, "Chirchiqqishloqmash". Pension 1.6 mln UZS
plus occasional lathe work in a neighbour's garage.**
iPhone 8 handed down by his son Bekzod in 2024, iOS 16.7.10 — 4.2 GB free, battery health 71%, and it
will never see iOS 17, let alone the glass UI. Ucell, 4G at home. Bekzod set the phone up end to end:
iOS Dynamic Type at the third accessibility size, Bold Text on, the app in **Русский** because his father
reads Cyrillic comfortably and Latin Uzbek slowly. MyID **verified** — Bekzod held the phone, read the
passport series out loud and steered the face scan while his father sat still, which took four minutes.

**What he is replacing.** A school exercise book with a rubber band round it. Six lines in it: 2 mln to
his brother for a car gearbox, 800k to the neighbour Sobir for coal, three small ones to men from the
garage, and 3 mln that Bekzod sends him back in instalments.

**Days 1–3.** He never went through onboarding himself, which is the only reason he is inside the app at
all. He left the app at the passport step to fetch the document from the sideboard and came back to a
full-screen **App Locked** wall over an unfinished signup (`ONB-9`); he thought he had broken the phone
and put it down until Bekzod came back. Day 3 he recorded his first debt — the 3 mln Bekzod owes him —
and it worked. Bekzod accepted it from his own phone within the hour. That is the entire installed base
of his ledger: one person, his son.

**Days 4–14.** He tried to add his brother Sobir. Sobir has a Redmi. He tried the neighbour: keypad
phone. The two garage men: one Android, one refuses to install anything. `DEBT-1` is absolute for him —
there is no free-text name anywhere, no placeholder person, no unsent IOU, so five of his six lines
cannot be entered even as a note to himself. He asked Bekzod whether you could "just write the name" and
Bekzod said no.

**Days 15–30.** He opens the app roughly twice a week to look at the one number. He likes that the
number is enormous and readable — at his text size the balance hero fills half the screen and he does
not need his glasses for it, which he says about no other app on the phone. He dislikes that the Activity
list has one heading, **Неизвестная дата** (`ACT-1`), because his exercise book has dates on every line
and this does not. The exercise book stays in the sideboard drawer with the other five debts in it.

**What he did instead.** Kept the exercise book for five of six debts. Uses the app as a single-line
receipt for his son.

> **Day 7 (ru, 2★)** — "Сын установил, сам бы не смог. Шрифт большой, это хорошо. Но соседа записать
> нельзя, у него не айфон. Одна запись всего."
>
> _"My son installed it, I couldn't have done it myself. The font is big, that's good. But you can't write
> down my neighbour, he doesn't have an iPhone. One entry, that's all."_

> **Day 30 (ru, 2★)** — "Месяц. Один долг в телефоне, пять в тетрадке. И даты не показывает — «неизвестная
> дата» у всех. Тетрадка старая, но там дата есть."
>
> _"A month. One debt in the phone, five in the notebook. And it doesn't show dates — 'unknown date' for
> all of them. The notebook is old but it has the date."_

---

## 02 — Rahima Qurbonova

**71, F, Urganch, Xorazm. Retired Uzbek-language teacher, village school #22. Pension 1.5 mln.**
iPhone SE 2020 bought used at the Urganch bozor by her daughter, iOS 18.6, 700 MB free. Uzmobile, 3G at
home and 4G only near the centre. Presbyopia; iOS text already at the second accessibility size. She
taught the alphabet reform in 1995 and never once read a book in Latin script; she reads Uzbek Cyrillic
at speed and Latin Uzbek at the pace of a first-grader. Her Russian is village-school Russian from 1968.
MyID **failed**.

**What she is replacing.** Nothing, honestly. Her daughter installed it because the qishloq WhatsApp
group said it was "a debt notebook that the state checks", and Rahima is owed 4.5 mln by two former
colleagues from a to'y two years ago that she has never had the nerve to ask about.

**Day 1.** The phone reported `ru-UZ`, so the app opened in Russian (`LOC-N16`). She found the small grey
globe pill in the corner after some hunting and switched to Oʻzbekcha — and it got harder, not easier.
"Oʻzbekcha" in Latin is not the Uzbek she reads. She switched back to Russian and read it slowly.

**Day 2.** Phone, code, then the consent screen: an English legal card dropped into the middle of an
otherwise Russian screen (`ONB-5`), three English bullets and an English toggle sentence, with Continue
dead until it is switched on. She could read none of it. She turned it on because there was no other
button.

**Days 2–4.** Four face scans. Her sitting room has one window facing a wall and a 40 W bulb; the SE
2020's front camera in that light produced a refusal every time, twice after a 50-second wait on 3G with
the button greyed out and no way to cancel (`NET-N1`). On the fourth failure the card told her the
verification could not be completed and to **contact support** — and there is no support anywhere in the
app: no phone number, no email, no Telegram, no help row (`FIT-SUPPORT`). She asked her daughter, who
said she would look into it, and did not.

**Day 4.** Deleted. She could not have deleted the account even if she had wanted to; she never had one.

**What she did instead.** Nothing. The 4.5 mln is still unasked-for and unwritten-down.

> **Day 7 (uz, 1★)** — "yozuvlarini oʻqiy olmadim. lotinchada qiyin, ruschada ham hammasi tushunarli emas.
> rasmga olganda hadeb boʻlmadi deydi."
>
> _"I couldn't read the writing. Latin is hard, and in Russian not everything is clear either. When it
> photographed me it kept saying it didn't work."_

> **Day 30 (uz, 1★)** — "Kirolmadim. Yuzimni 4 marta oldi, hech qabul qilmadi, keyin «qoʻllab-quvvatlashga
> murojaat qiling» deydi — qayerga murojaat qilaman? Telefon raqami ham yoʻq. Oʻchirdim."
>
> _"I never got in. It scanned my face four times, never accepted it, then said 'contact support' — where
> do I contact? There isn't even a phone number. I deleted it."_

---

## 03 — Sardor Xudoyberganov

**34, M, Tashkent city (Chilonzor). Massage therapist at a rehabilitation centre. 5 mln UZS/month.
Totally blind since a retinal detachment at 19. VoiceOver user for fourteen years, Uzbek voice where
available and Russian TTS where not.**
iPhone 13, iOS 26.0, Beeline, 4G. Runs the app in **Oʻzbekcha**. MyID **verified** on the third attempt:
the passport fields were fine (the birth-date field carries a hint, and the inline validation reason is
announced on change — he noticed and approved), but the liveness scan is a sighted interaction by
construction and a colleague had to aim the phone.

**What he is replacing.** A Telegram saved-messages thread and his memory. He and four colleagues at the
centre run a rolling float — someone covers lunch, someone covers a taxi, someone borrows 200k until the
15th. He is the one who remembers, which is why he wanted a ledger that speaks.

**Days 1–2.** Onboarding is the best-behaved part of the app for him and he says so. The phone field is
labelled and hinted ("+998" is correctly hidden as decoration and put in the hint instead of being
re-read after every digit — he specifically praises this). The OTP row is hidden from VoiceOver and the
invisible field underneath is labelled with a live value, so he hears what he has typed. The error banner
announces itself. The MyID status card announces every state change.

**Day 2.** He also finds the flaw in the same screen. There is no Verify button (`ONB-1` design), the
sixth digit auto-submits, and any refusal wipes all six digits (`ONB-12`). For a VoiceOver user, a
silent field that empties itself with no button to press is disorienting: he pressed nothing, and
everything vanished. He got in on the second code.

**Days 3–6.** Five of nine colleagues install. First real value on **day 6**: three live debts, one of
them a 350k he had genuinely forgotten. He rates the *structure* highly — direction is stated in a full
sentence naming the person, not just a segmented control, which is exactly right for a screen reader.

**Days 7–20.** The money does not speak. The Receive/Pay hero — the biggest and most consequential number
on the screen — is read as "besh yuz, nol nol nol soʻm", because the accessibility label joins raw display
strings with ASCII grouping spaces (`A11Y-N1`). The debt-detail hero has no spoken form at all
(`A11Y-N2`); he swipes onto a 46-point figure and hears digit fragments. The app has a purpose-built
fix for exactly this and it was applied to Home, Chats and Activity and not to the three screens where
the number is the point. He learned to navigate to Home to hear a total correctly and then back.

**Days 21–30.** Two more findings. `ACCEPT-1`: for a standalone group expense the only route to the
Accept card is the push notification, and a notification he swipes away while walking is gone — for a
VoiceOver user, swipe-dismissal is a routine accident. `PAY-4`: the confirm dialog for a cash handover
names an amount and never names which debt it settles, and with three open items against the same
colleague he is being asked to swear to a bare number he cannot cross-check. He confirms anyway, because
the alternative is not confirming.

**What he did instead.** Kept the app for the five colleagues who installed. Kept Telegram saved messages
for the four who did not, and for the "which debt was that" problem the confirm dialog leaves open.

> **Day 7 (uz, 2★)** — "VoiceOver bilan kirish qismi zoʻr ishlangan, buni tan olaman — telefon maydoni,
> xatolik xabari, hammasi oʻqiladi. Lekin asosiy summani «besh yuz, nol nol nol» deb oʻqiydi. Ilova pul
> haqida, pulni esa oʻqiy olmaydi."
>
> _"The sign-in part is genuinely well made with VoiceOver, I'll give it that — the phone field, the error
> message, it all reads. But it reads the main total as 'five hundred, zero zero zero'. The app is about
> money and it can't read the money."_

> **Day 30 (uz, 3★)** — "Bir oy ishlatdim, foydasi bor. Kim kimdan qarzdorligini gap bilan aytadi, bu
> koʻrmaydigan odam uchun juda muhim. Ikki narsa: katta summalar raqam-raqam boʻlib oʻqiladi, va naqd
> pulni tasdiqlashda qaysi qarz ekani aytilmaydi — men shunchaki ishonaman. Tuzatsalar 5 qoʻyaman."
>
> _"I used it a month, there is value. It says in words who owes whom, which matters a lot for a blind
> person. Two things: the big amounts are read digit by digit, and when confirming cash it doesn't say
> which debt it is — I just trust it. Fix those and I'll give it 5."_

---

## 04 — Zebo Ismatova

**58, F, Qoʻqon, Fargʻona. Sells headscarves and gauze from a container at the Qoʻqon bozor. Income
variable, 3–5 mln in a good month.**
Four years of school. She reads numbers perfectly, reads words slowly and with effort, and navigates
every app she owns by icon shape and colour. iPhone XR, iOS 18.7, bought used, 200 MB free and the
Camera refuses to open some days. Mobiuz, 4G in the street and **no signal inside the container** — the
bozor rows are metal boxes and the phone drops to nothing. App in Oʻzbekcha. MyID **verified**, her
daughter did the typing.

**What she is replacing.** A spiral notebook with 23 names in it and a column of numbers. Regulars take
scarves on credit and pay at the weekend.

**Days 1–5.** She found the two colours immediately — green for money coming to her, red for money going
out — and that part of the design works for her exactly as intended. Everything else is words. The
Receive and Pay screens call each line an "element" (`LOC-N4`): *Toʻlov uchun elementlar yoʻq*,
*Nomsiz element*. She reads "element" as the thing in a kettle. The settled state has five different
Uzbek names across the app (`LOC-N3`) — *Toʻlangan*, *Hisob-kitob qilingan*, *Hisoblashtirilgan* — and she
cannot tell whether a paid customer and a settled customer are the same thing, so she does not trust the
list.

**Day 6.** The mode picker. She was recording a 180k scarf debt and picked **Aniq toʻlash** because it
means "pay exactly" and that is what she wanted (`DEBT-6`). It is the mode where the money comes back
the other way afterwards. The one-line caption underneath explains this in a sentence she did not read,
because she does not read captions. Her daughter caught it two days later.

**Days 7–9.** Two of 23 customers were reachable. Twenty-one are on Android, or have no smartphone, or
have a smartphone their son controls. She spent day 8 trying the invite flow, which asks for a number,
produces a share message with her own phone number in it, and links nobody (`FIT-04`, `DEBT-2`); the
section footer says outright that invite codes cannot be redeemed. And the container has no signal, so
every attempt to record a sale at the moment of the sale ended with a spinner and then an error
(`NET-01`, `NET-N2`) — there is no cache, no queued write, nothing typed survives.

**Day 9.** Deleted.

**What she did instead.** The spiral notebook, unchanged. She now photographs the page and sends it to
her daughter on Telegram at the end of the week, which she started doing because of this app and which
she says is the only useful thing that came out of it.

> **Day 7 (uz, 1★)** — "yozuvlar tushunarsiz. «element» nima? mijozimni element demayman. do'konda internet
> ham yo'q, ichkarida tutmaydi."
>
> _"The writing makes no sense. What is an 'element'? I don't call my customer an element. And there's no
> internet in the shop, it doesn't get signal inside."_

> **Day 30 (uz, 1★)** — "23 ta mijozimdan 2 tasi bor ekan. Qolganini yozib ham boʻlmaydi, ism yozadigan
> joyi yoʻq. Daftarim yaxshiroq, u konteynerda ham ishlaydi."
>
> _"Of my 23 customers only 2 are on it. You can't even write the rest down, there's no place to type a
> name. My notebook is better, it works inside the container too."_

---

## 05 — Bahodir Sultonov

**62, M, Sherobod tumani, Surxondaryo. Retired agronomist; buys and resells grain and cotton seed in
small lots. ~3 mln UZS/month.**
iPhone 8 Plus, iOS 16.7.10, Ucell. His village has 3G that works before nine in the morning and after
ten at night, and a 2 km stretch of the Sherobod road with nothing at all. Presbyopia; his daughter set
iOS text to the largest non-accessibility size. App in Oʻzbekcha. MyID **verified**, on the fourth
attempt, standing outside his gate where the signal is best, with the sun behind him.

**What he is replacing.** A pocket diary. He lends seed money to four farmers in spring and collects
after harvest — 2 to 6 mln each, the largest sums in this cohort — plus five small neighbour debts.

**Days 1–2.** Onboarding on rural 3G is where `NET-N1` stops being a code smell and becomes the product.
There is no request timeout configured anywhere in the app; the URLSession default is 60 seconds, and on
a stalled-but-live 3G radio the primary button greys out and spins for the whole minute with no cancel
and no escape. He counted three of these in signup. On the second, he force-quit the app between "code
sent" and "code entered" — and `ONB-11` put him back on step 1/6 with an empty phone field, no way to
enter the code sitting in his Messages app, and a cooldown counting down on the Send button.

**Days 3–5.** He got in. Then he discovered `NET-N2` / `NET-01`: nothing is cached. Opening the app in a
dead zone gives grey placeholder blocks and then an error card. His ledger — the thing he installed this
for — is invisible whenever he is more than two kilometres from home, which is most of a working day. A
pocket diary works in a basement.

**Day 5.** He also learned the app cannot tell it is offline (`NET-N3`). There is no NWPathMonitor
anywhere; each screen fails independently, so a trip into the fields produces four separate error
banners with four separate Retry buttons instead of one honest "you have no connection".

**Day 6.** Uninstalled. One farmer had installed; he never recorded a single seed debt, because the four
that matter are 40k-som Androids from the Denov bozor.

**What he did instead.** Pocket diary. He now also keeps a Telegram note to himself, which he did not do
before.

> **Day 7 (uz, 1★)** — "Qishloqda ishlamaydi. Tugmani bosasan, bir daqiqa aylanadi, keyin xato. Internet
> yoʻq joyda hech narsa koʻrsatmaydi, hatto oldin yozganini ham."
>
> _"It doesn't work in a village. You press the button, it spins for a minute, then an error. Where
> there's no internet it shows nothing at all, not even what you wrote before."_

> **Day 30 (uz, 1★)** — "Oʻchirdim. Dala yoʻlida telefon tutmaydi, ilova esa faqat internet bilan ishlaydi.
> Qarz daftari internetsiz ham koʻrinishi kerak."
>
> _"Deleted it. There's no signal on the field road and the app only works with internet. A debt notebook
> should be visible without internet too."_

---

## 06 — Nargiza Yoʻldosheva

**47, F, Tashkent city (Sergeli). Runs a home tailoring business with two assistants. ~6 mln UZS/month.
Severe hearing loss since a childhood meningitis; one hearing aid, lip-reads in good light, does not use
the telephone at all. Every negotiation in her working life happens in Telegram text.**
iPhone 12, iOS 26.0, Ucell, 4G. Russian-schooled, app in **Русский**. MyID **verified** without drama.

**What she is replacing.** Telegram. Cloth suppliers, two assistants, and about six customers who pay in
instalments for wedding outfits. She cannot ring anyone about money, so the written record is not a
convenience for her, it is the only channel she has.

**Days 1–4.** Genuinely promising. Four of nine counterparties installed within three days — her two
assistants, one supplier's daughter, one regular customer — because she can *write* the ask and does not
have to phone anyone. First value **day 4**: three instalment plans and a 1.2 mln fabric debt recorded,
with the direction stated in a sentence rather than an arrow, which she liked.

**Days 5–12.** The notification channel — her only out-of-app signal, and the reason she chose an app
over paper — turns out to say nothing. Every push arrives with the title "Qarz Qurs" and, for the six
cash-handover event types, the body **"There is a new update in your account."** (`PUSH-GENERIC`), in
English, on a phone whose entire UI is Russian (`PUSH-LANG`, `PUSH-N1`). She cannot tell a confirmed
handover from a disputed one from a deleted debt without opening the app; she has no audio fallback and
no phone call to make. For a hearing person the generic banner is an annoyance. For her it is the whole
feature failing.

**Days 13–22.** The second blow is `CHAT-1`. The screen is shaped exactly like a messenger — grouped
bubbles, avatars, timestamps, a bar pinned to the bottom — and the bar holds two pills and no text field.
She cannot write "this is for the crepe, not the satin" against a line. She cannot attach a photo of the
fabric receipt (`NO-PHOTO`). When a customer disputed 400k she had to move the argument back to Telegram,
which is where the app was supposed to take it *from*.

**Days 23–30.** `DUE-1` / `EFF-03` finishes it. She set due dates on all six instalment plans expecting
the app to do the chasing she cannot do by phone. Nothing happens on the day: no push, no badge, no SMS,
no "remind them" button anywhere. The due date paints a pill on her own screen and that is the entire
mechanism.

**What she did instead.** Still opens it — she likes the balance view and the four people who installed
are real. But the actual work moved back to Telegram: she screenshots the app's balance card and pastes
it into the chat with a typed sentence, because the app cannot carry the sentence.

> **Day 7 (ru, 3★)** — "Удобно, что всё записано и видно кто кому должен. Но уведомления приходят
> по-английски и всегда одно и то же — «there is a new update». Я не слышу, я только по экрану читаю,
> мне это ничего не говорит."
>
> _"Convenient that everything is written down and you can see who owes whom. But the notifications come
> in English and are always the same — 'there is a new update'. I can't hear, I only read the screen, and
> that tells me nothing."_

> **Day 30 (ru, 2★)** — "Похоже на мессенджер, а написать нельзя ни слова. Фото чека не прикрепишь.
> Срок ставишь — и никто никому не напоминает. В итоге всё равно всё в телеграме, просто теперь ещё и
> скриншот отправляю."
>
> _"It looks like a messenger and you can't write a single word. You can't attach a photo of a receipt.
> You set a due date and nobody reminds anybody. In the end everything is still in Telegram, only now I
> send a screenshot as well."_

---

## 07 — Muhabbat Tojiboyeva

**66, F, Andijon city. Retired ward nurse. Pension 1.7 mln plus injections she gives at home.**
iPhone 11 from her son, iOS 18.6, Beeline, 4G. Presbyopia; she found the in-app **Matn hajmi → Juda
katta** setting on day 2 and calls it the best thing in the app. Schooled in Cyrillic; reads Latin Uzbek
slowly but manages. MyID **verified** — she trusts it precisely because it is a davlat xizmati and she
already has it on my.gov.uz.

**What she is replacing.** A gap. Twelve women, 500,000 soʻm each per month, the pot rotates: whoever's
turn it is takes 6 mln. She keeps the rota in her head and the payments on the back of a calendar.

**Days 1–9.** She got in comfortably and then spent nine days looking for the feature. There is no fund
model in this product (`FIT-02`): no pot, no target amount, no contribution progress, nothing owned by
the group. A gap can only be expressed as N separate one-directional debts each owed personally to
whoever typed them in, which is not what a gap is — the money is owed *to the circle*, and the recipient
rotates. She created a group, added the three women she could find in directory search, and recorded
their contributions as debts to herself, which is wrong and which she knew was wrong.

**Day 10.** First value of a sort: those three lines are correct and she stopped writing them on the
calendar. Nine women could not be added: five Android, two keypad, one whose daughter refused on her
behalf, one who has an iPhone but will not do a face scan.

**Days 11–17.** Two things wear her down. She retypes the same twelve-line contribution list from an
empty form every month (`EFF-01`) — there is no recurring debt, no repeat-last, no template, no
duplicate; the "Davr" field looked like it would help and is a decorative free-text label nothing ever
reads. And the Activity tab shows every row under **Nomaʼlum sana** (`ACT-1`), which for a rota that is
entirely about *when* is not usable.

**Day 17.** She stopped opening it. Did not delete — it is still on the third home screen.

**What she did instead.** Back of the calendar, plus the "Gap 2026" Telegram group where she posts a
photo of it.

> **Day 7 (uz, 2★)** — "Harfni kattalashtirsa boʻlarkan, buni yoqtirdim, koʻzoynaksiz oʻqiyman. Lekin gap
> uchun hech narsa yoʻq — umumiy kassa degan tushuncha yoʻq ekan, hammasini bittalab yozasan."
>
> _"You can make the letters big, I liked that, I read it without glasses. But there's nothing for a gap —
> there's no such concept as a shared pot, you write everything one by one."_

> **Day 30 (uz, 1★)** — "12 ayoldan 3 tasi kirdi. Har oy oʻsha roʻyxatni yangidan yozish kerak, nusxa
> olish yoʻq. Sana ham koʻrinmaydi. Kalendarim orqasi tezroq."
>
> _"3 of 12 women got in. Every month you have to write the same list again from scratch, there's no copy.
> And no dates. The back of my calendar is faster."_

---

## 08 — Qahramon Boʻriyev

**59, M, Gʻuzor, Qashqadaryo. Taxi driver on the Qarshi road, twenty-two years. ~4.5 mln UZS/month.
Essential tremor, diagnosed three years ago; it is worst in the afternoon and worst when he is watched.**
iPhone XR, iOS 18.7, Ucell. He mis-taps constantly and knows it — he uses two thumbs and a slow deliberate
press, and he has switched off every "swipe to delete" he could find in every app he owns. App in
Oʻzbekcha. MyID **verified** on the fifth attempt: the liveness scan wants a steady phone at a steady
distance and his hands will not do that; he propped it against the windscreen in the end.

**What he is replacing.** A running tab with three other drivers on the rank — fuel fronted, change
covered, a 500k float — plus two passengers who owe him regular fares.

**Days 1–6.** Two of seven install (the two youngest drivers). He records four debts. Then the first
mis-tap: the direction control is a two-segment picker, "Menga qaytaradi" / "Men qaytaraman", one tap
apart, and he flipped it on a 600k fuel debt so the app recorded him as the debtor. He noticed on the
detail screen two days later.

**Day 8.** He cannot fix it. `EDIT-1`: there is no edit, no cancel, no void on anything finalized — the
backend has no update route at all, the only Delete is for an untouched draft you created, and Close only
unlocks after the whole thing is paid off. The wrong direction is permanent. His options were to persuade
the other driver to reject it, or to record a second, opposite debt to cancel it out, which he did, and
which now makes his ledger read as two 600k debts that net to zero instead of one debt.

**Day 15.** The one that ended it. In the pair chat, a pending cash handover renders **Confirm** and
**Dispute** as two adjacent 44-point capsules. His thumb landed on Dispute for a real 300k handover his
colleague had genuinely made. One tap and the request is terminally DISPUTED (`PAY-15`): no reason field,
no appeal, no re-open, no message. The payer sees "Not recorded" and never learns why. He had to hand the
money back in cash and have the whole thing re-done, and his colleague was not gracious about it.

**Days 16–22.** He stopped recording anything and just looked at it. On day 22 he deleted it.

**What he did instead.** Back to the rank's shared paper on the dispatcher's desk. He notes his own share
in the iPhone Notes app, where a mistake can be corrected.

> **Day 7 (uz, 2★)** — "Qoʻlim titraydi, notoʻgʻri bosib qoʻydim — qarz teskari yozildi. Tuzatib boʻlmaydi
> ekan, oʻchirish ham yoʻq. Bu menga toʻgʻri kelmaydi."
>
> _"My hands shake, I pressed the wrong thing — the debt got recorded backwards. Turns out you can't fix
> it, there's no delete either. This isn't for me."_

> **Day 30 (uz, 1★)** — "Xato bosib «nizo» tugmasini bosib qoʻydim, 300 mingni oʻrtogʻim naqd bergan edi,
> ilova uni bekor qildi. Sababini yozadigan joy ham yoʻq, orqaga qaytarib ham boʻlmaydi. Bir tegishda
> odamning puli yoʻqoladi. Oʻchirdim."
>
> _"I hit 'dispute' by mistake — my friend had actually handed over 300,000 in cash and the app cancelled
> it. There's no place to write why and no way to undo it. One touch and a man's money disappears.
> Deleted."_

---

## 09 — Klara Li

**64, F, Tashkent city (Mirzo Ulugʻbek). Korean-Uzbek. Retired laboratory technician, polyclinic #14.
Pension 2.1 mln plus rent from a garage.**
Early age-related macular degeneration: central vision blurring, peripheral fine. She runs iOS at the
largest non-accessibility size with Bold Text, uses **dark mode** because glare is worse than small text
for her, and holds the phone at 15 cm. iPhone 13 her daughter bought her, iOS 26.0, Beeline, 4G. Russian
first language, app in **Русский**. MyID **verified** first time at the Davlat xizmatlari markazi, where
the clerk did the scan.

**What she is replacing.** A page in a Moleskine her son-in-law gave her, which she can no longer read
back reliably — that is the actual reason she wanted this.

**Days 1–2.** Her whole ledger is four people and all four are in the app: two daughters, a son-in-law,
and Lyudmila from the next entrance who has an iPhone 12. This single fact — a fully installed
counterparty graph — is why she is the only 5★ in this cohort, and it is worth stating plainly that
nothing about her is a product achievement except that the product did not get in the way.

First value **day 2**: 8 mln lent to her elder daughter for a kitchen, recorded, accepted, visible.

**Days 3–14.** She finds the accessibility work and uses all of it. **Koʻrinish → Tund** for dark mode.
**Matn hajmi → Juda katta**, whose subtitle told her in plain words what it does. Reduce Motion is already
on system-wide and the app honours it everywhere — no shimmer loops, no roll-up animation on the money,
no scaling transitions — which for her is not a preference but the difference between a readable number
and a smear. The balance hero at her settings is enormous and does not clip. She says, correctly, that
it is more readable than Click, Payme or her bank's app.

**Days 15–30.** Two grumbles and neither is fatal. The Activity tab puts everything under **Неизвестная
дата** (`ACT-1`), which she thinks is simply a bug someone forgot. And there is no history: when her
son-in-law finished repaying, the line disappeared from every screen (`ACT-2`) and she wanted to be able
to look at it and feel satisfied. She keeps the Moleskine for the closed ones now, which she finds funny.

**What she did instead.** Nothing — this is the one persona in the cohort for whom the app fully replaced
the paper for live debts.

> **Day 7 (ru, 5★)** — "Наконец приложение, которое я вижу. Крупный шрифт, тёмная тема, ничего не мигает.
> Дочь заняла на кухню — записала, всё видно. Спасибо."
>
> _"Finally an app I can see. Big font, dark theme, nothing flashing. My daughter borrowed for a kitchen —
> I wrote it down, it's all visible. Thank you."_

> **Day 30 (ru, 5★)** — "Месяц пользуюсь, тетрадку убрала. Единственное — во вкладке «Активность» у всех
> записей стоит «Неизвестная дата», и когда долг закрыт, он вообще исчезает, посмотреть потом нельзя.
> Поправьте, а так лучшее приложение на моём телефоне по читаемости."
>
> _"A month in, I've put the notebook away. The only thing — in the Activity tab everything says 'Unknown
> date', and when a debt is closed it disappears entirely, you can't look at it later. Fix that; otherwise
> it's the most readable app on my phone."_

---

## 10 — Ollaberdi Qalliyev

**57, M, Nukus, Qoraqalpogʻiston. Baker at a private non-zavod; also sells flour in 50 kg sacks to
relatives on credit. ~3.2 mln UZS/month.**
Karakalpak first language, schooled in Karakalpak Cyrillic; his Uzbek is spoken not read, his Russian is
functional. iPhone SE 2020, iOS 18.5, Uzmobile — Nukus is 4G in patches and his mother's village on the
Moʻynoq road has 3G at best. App set to **Русский**, because Latin Oʻzbekcha is not a script he reads
and Karakalpak is not offered at all. MyID **verified** at the second attempt.

**What he is replacing.** Flour credit. Eleven relatives and neighbours, 400k to 1.2 mln each, settled
after they sell whatever they are selling.

**Days 1–7.** The language situation is the whole first week. He can operate in Russian but he reads it
at maybe two thirds his Karakalpak speed, and the app is dense with words: five names for "settled"
(`LOC-N3` — he only sees the Russian, which is at least consistent, but the concept keeps changing shape
in his head), consequence captions under every picker, a mode segment whose label and meaning disagree
(`DEBT-6`). He picks his way through it and gets one debt recorded on day 6 with his cousin, who works
at the airport and has an iPhone.

**Days 8–11.** One of eight. He then hits the thing that would have saved the other seven and does not
work: `FIT-04` / `DEBT-2`. Contacts → Invite a Friend takes a number, produces a share message with his
own number in it, and links nobody; the server generates a token and throws it away. He sent it to four
people, all of whom asked him what to do with it.

**Day 11.** Stopped. He kept the cousin's debt in the app out of curiosity and does everything else on
paper.

**What he did instead.** A ruled A4 pad in the bakery office, one line per sack.

> **Day 7 (ru, 1★)** — "Каракалпакского нет, узбекская только латиница — я на латинице не читаю. Остаётся
> русский. Приложение для Нукуса не делали, видно."
>
> _"There's no Karakalpak, and Uzbek is Latin only — I don't read Latin. That leaves Russian. Clearly the
> app wasn't made for Nukus."_

> **Day 30 (ru, 1★)** — "Пригласил четверых по номеру, ссылка ничего не открывает, никого не добавило.
> Один брат из одиннадцати в приложении. Так это не работает."
>
> _"I invited four people by number, the link opens nothing, it added nobody. One brother out of eleven is
> in the app. It doesn't work like this."_

---

## 11 — Gulchehra Nazarova

**55, F, Samarqand city (Bogʻishamol). Tajik-Uzbek family, Samarqand Tajik at home, Uzbek and Russian
outside. School librarian. 2.8 mln UZS/month.**
iPhone 11, iOS 18.6, Ucell, 4G. Presbyopia; iOS text one notch up. App in Oʻzbekcha. MyID **refused**.

**What she was replacing.** Nothing yet — she was curious. Her sister-in-law mentioned it. She is owed
1.4 mln by two colleagues and owes 3 mln on a fridge.

**Day 1.** She read the Welcome screen carefully, which is more than most people do. It says MyID is
needed and links a privacy policy. She tapped through, entered her number, got in, and reached step 3/6:
birth date, passport series and number, a consent toggle whose text is in **English** on an otherwise
Uzbek screen (`ONB-5`), and then a live camera face scan.

She stopped. She has MyID; she uses it on my.gov.uz for her utility subsidies. But my.gov.uz is the
state, and this is a private app asking for her passport number and her face so that she can write down
that Gulnora owes her 700,000 soʻm. She read the English card twice with her phone's translate and it
mentions biometric and liveness processing. She decided no.

**Day 2.** She looked for the way to use it without that, because both onboarding steps offer a
full-width **"Skip for now"** button which reads exactly like a way in (`ONB-4`, `ONBOARD-6`). She took
it. The app landed her on Home with a zero balance, a shield glyph where the chats should be, and a
"Record a debt" button that does not open a form — it opens the MyID sheet (`ONB-7`, `FIT-GATE-1`). The
Chats tab is one full-screen Verify card. Nothing is recordable, draftable or savable in any mode.

She deleted it the same evening. Her verdict, which is exactly right and which the ledger confirms at
`FIT-GATE-2`: nothing on the server requires this. wepay @7d7e9f7 has no identity middleware and no
identification check on any money route. The wall she refused is a client-side policy.

**What she did instead.** A note in her phone's Notes app, three lines.

> **Day 7 (uz, 1★)** — "Qarz yozib qoʻyish uchun pasport va yuz skaneri soʻraydi. Bank emassiz-ku. «Keyinroq»
> tugmasi bor, lekin bosgandan keyin hech narsa ishlamaydi."
>
> _"It asks for a passport and a face scan just to write down a debt. You're not a bank. There's a 'later'
> button, but after you press it nothing works."_

> **Day 30 (uz, 1★)** — "Oʻrnatgan kunimning ertasiga oʻchirdim. Rozilik matni inglizchada — oʻzbek
> ekranning oʻrtasida inglizcha shart. Nimaga rozi boʻlayotganimni oʻqiy olmasam, imzo qoʻymayman."
>
> _"I deleted it the day after installing. The consent text is in English — an English condition in the
> middle of an Uzbek screen. If I can't read what I'm agreeing to, I don't sign."_

---

## 12 — Anvar Yormatov

**73, M, Jizzax (Zomin tumani). Retired tractor driver, kolxoz "Doʻstlik". Pension 1.4 mln.**
Three grades of school in 1959. He reads numbers and the letters of his own name; he does not read
running text in either script and never has. He uses the phone for calls, for the camera, and for
recognising the green Telegram icon when his grandson sends him a voice message. iPhone 8 handed down,
iOS 16.7.10, Ucell, 4G in the tuman centre. MyID **not attempted**.

**What he wanted.** His grandson Javohir, 22, installed it for him after his grandfather complained that
he could not remember who had taken what after his wife's yodgorlik — four relatives took between 500k
and 2 mln and nobody wrote it down.

**Day 1, the whole story.** Javohir got to step 3/6 in about six minutes, read that it needed the
passport series and number and a face scan, and went to the sideboard. Anvar's passport is the old paper
booklet issued in 2003 with no chip. There is no biometric passport, no ID card, and getting one means
a trip to the Davlat xizmatlari markazi in Jizzax city with photographs, which Javohir was not going to
organise that afternoon and which Anvar was never going to do for a debt notebook.

There is no path around it. The Skip buttons lead to a shell (`ONB-7`), the passport field accepts
exactly two capital Latin letters and seven digits and nothing else (`ONB-10`), and the whole ledger is
behind the gate (`FIT-GATE-1`). Javohir uninstalled it the same evening.

He is recorded here as a 1★ with a churn day of 1 because that is what happened. The review below was
typed by Javohir on his grandfather's phone, which is also what happens.

**What they did instead.** Javohir wrote the four names in the Notes app in large type and reads them
aloud to his grandfather when asked.

> **Day 7 (uz, 1★)** — "Bobomga oʻrnatdim, pasport soʻradi. Bobomda biometrik pasport yoʻq, 73 yoshda,
> qayerdan olsin. Oʻchirdik."
>
> _"I installed it for my grandfather, it asked for a passport. My grandfather doesn't have a biometric
> passport, he's 73, where's he supposed to get one. We deleted it."_

> **Day 30 (uz, 1★)** — "Keksa odam uchun emas ekan. Qarz daftariga yuz skaneri nima kerak? Nomni yozib
> qoʻyadigan oddiy joy boʻlsa boʻldi edi."
>
> _"It's not for an old person. Why does a debt notebook need a face scan? A simple place to type a name
> would have been enough."_

---

## 13 — Feruza Ochilova

**61, F, Namangan city (Yangi Namangan mahallasi). Owns a mahalla doʻkon — bread, oil, sweets, phone
credit. 8–11 mln UZS/month turnover, maybe 5 mln to her.**
iPhone XR, iOS 18.7, Beeline, 4G. Presbyopia; she uses the in-app **Juda katta** and reading glasses on a
cord. App in Oʻzbekcha; Cyrillic-schooled, reads Latin adequately after thirty years of shop signage.
MyID **verified**, no trouble.

**What she is replacing.** The daftar. Sixty-four names, most of them owing between 20,000 and 400,000
soʻm, settled on payday and pension day. This is the single most cited use case for this product and she
is the person it is supposedly for.

**Days 1–4.** She installed it wanting exactly one thing: to stop the daftar being the only copy. Three
of 64 customers are reachable — her son's friend, the young couple in flat 12, and the mobile-credit
courier. `DEBT-1` and `FIT-01` are total for the other 61: there is no free-text name, no placeholder
person, no unsent IOU anywhere in the product, and even if there were, the debt is inert until the named
person taps Accept.

**Days 5–9.** She persists with the three, and hits the finding that is arguably the most damning single
line in this cohort. **She cannot record that she was paid.** On a row she is owed money on there is no
settlement action at all: the Pay affordance is computed as `type == .pay`, so a receive row's menu offers
only Copy amount and Share (`FLOW-01`). Only the payer can start a settlement. The young couple from flat
12 handed her 180,000 soʻm across the counter and there was nothing she could tap. She asked them to open
the app; they did, three days later, and she had to walk them through the pay sheet at the counter with
two other customers waiting.

**Days 10–13.** The rest is small by comparison. Retyping the same lines with no repeat or template
(`EFF-01`). No reminders, no nudge, no chase button of any kind (`DUE-1`, `EFF-03`) — she chases by
leaning out of the door and calling across the yard, which the app cannot improve on but also does not
try to. Nothing at all is cached, so the two minutes a day her Beeline drops means the ledger is gone
(`NET-01`).

**Day 13.** Stopped using it. The daftar never left the counter.

**What she did instead.** The daftar, exactly as before. She did start photographing the open page at
closing, which is a genuine (if accidental) behaviour change.

> **Day 7 (uz, 2★)** — "64 ta mijozim bor, 3 tasi ilovada. Qolganini yozib boʻlmaydi — ism yozadigan joy
> yoʻq. Katta harf sozlamasi yaxshi ekan, faqat yozadigan narsa yoʻq."
>
> _"I have 64 customers, 3 are in the app. You can't write the rest — there's no place to type a name. The
> big-text setting is good, only there's nothing to write."_

> **Day 30 (uz, 1★)** — "Eng ajablanarlisi: mijoz pulni menga naqd berdi, men uni ilovada belgilay olmadim.
> Faqat toʻlovchi bosishi kerak ekan. Doʻkonchi oʻzi qabul qilganini yoza olmasa, bu qanaqa qarz daftari?"
>
> _"The most astonishing thing: the customer handed me the cash and I couldn't mark it in the app. Only the
> payer can press it. If a shopkeeper can't record that she received the money, what kind of debt notebook
> is this?"_

---

## 14 — Shuhrat Qodirov

**56, M, Guliston, Sirdaryo. Engineer at the tuman water management office. 5.5 mln UZS/month.**
iPhone 12, iOS 26.0, Mobiuz, 4G in town. Mild presbyopia; he found **Matn hajmi → Katta** on day 1 and
left it there. App in Oʻzbekcha. MyID **verified** first attempt.

**What he is replacing.** A carpool. Five colleagues share two cars to the pumping stations; whoever
fills up gets reimbursed, and it is settled roughly monthly in a Telegram thread that nobody enjoys.

**Days 1–5.** Five of nine install — the carpool plus one. First value **day 5**: three fuel fills
recorded and split, and the Telegram argument about who had paid for the Yangiyer run is settled by
looking at a screen. He is quietly positive.

**Days 6–13.** `SPLIT-1` and `SPLIT-2`, repeatedly. A tank of fuel is 100,000 soʻm and there are three of
them in the car. The form previews "Teng boʻlinadi — 3 kishidan har biri ≈ 33 333 soʻm" with an
approximation sign that reads as reassurance, leaves the Create button fully enabled with no warning
under it, and then refuses the tap with a red banner about equal distribution. Because a soʻm cannot be
split below 100, this refuses roughly two thirds of all three-way splits: 100,000/3, 250,000/4, 47,000/3
all fail. The only workaround is Custom, where he does the long division himself and types 33,334 +
33,333 + 33,333 into three fields (`SPLIT-3`). He now rounds every fuel fill to a divisible number before
entering it, which is a workaround he invented and which quietly corrupts his own numbers.

**Days 14–30.** He keeps using it, at a reduced ambition. He notes `NET-1` when the office wifi drops,
and `ACT-1` in passing. He does not chase the four who did not install; two are on Android and that is
that.

**What he did instead.** Kept the Telegram thread for the four who are not in the app, and rounds the
amounts for the five who are.

> **Day 7 (uz, 3★)** — "Mashina benzinini boʻlish uchun oldik, ishlayapti. Faqat 100 mingni 3 ga boʻlolmaydi
> — «teng boʻlinmaydi» deb rad qiladi. Har safar summani yaxlitlab yozaman."
>
> _"We got it for splitting the car's petrol, it works. Only it can't divide 100,000 by 3 — it refuses,
> saying it doesn't split equally. Every time I round the amount off."_

> **Day 30 (uz, 3★)** — "Normalniy. 5 ta hamkasb bor, telegramdagi janjal kamaydi. Lekin teng boʻlish
> masalasi jahlni chiqaradi: ekranda «≈33 333» deb turadi, tugmani bossang qabul qilmaydi. Nega
> koʻrsatasan unda?"
>
> _"Normal. Five colleagues are on it, fewer arguments in Telegram. But the equal-split thing is
> infuriating: the screen says '≈33 333' and then the button won't accept it. Why show it then?"_

---

## 15 — Dilbar Rasulova

**69, F, Buxoro city (Gʻijduvon yoʻli). Retired seamstress at the "Buxoro" atelier; still takes in
alterations. Pension 1.6 mln plus about 800k of sewing.**
Rheumatoid arthritis in both hands for eleven years, plus an intention tremor. She types with one
knuckle. Presbyopia on top. iPhone SE 2022 her granddaughter bought her, iOS 26.0, Ucell, 4G. App in
Oʻzbekcha. MyID **failed**.

**What she wanted.** Six women in the neighbourhood pay her for alterations in instalments and she keeps
losing track.

**Days 1–3.** Typing nine digits of a phone number took her three attempts and she was pleased when it
worked. The passport step defeated her: the field accepts exactly two capital Latin letters followed by
seven digits and refuses anything else with "Check the format of the passport data" (`ONB-10`), and with
her hands she produced a duplicated digit or a stray character on five of seven tries. Her granddaughter
typed it in the end.

**Days 3–5.** Then the face scan, six attempts across two days. The liveness flow wants the phone held
steady at a fixed distance while you turn your head; she cannot hold anything steady at a fixed distance.
She tried propping it on a book, which put her face at the wrong angle. On the last attempt the card went
terminal and told her to **contact support** (`ONB-15`, `FIT-SUPPORT`) — Back disabled, the button
relabelled Close, and no phone number, email, Telegram handle or help row anywhere in the app to act on
the instruction.

**Day 5.** Her granddaughter deleted it for her.

**What she did instead.** Her granddaughter made her a table in a school exercise book with wide ruled
columns, which Dilbar can fill in with a marker pen.

> **Day 7 (uz, 1★)** — "Qoʻlim ogʻriydi, tugmalarni bosolmayman. Pasport raqamini 5 marta xato yozdim.
> Nevaram yozib berdi, keyin yuzni oladigan joyda toʻxtab qoldik."
>
> _"My hands hurt, I can't press the buttons. I typed the passport number wrong five times. My
> granddaughter typed it, then we got stuck at the face-scanning part."_

> **Day 30 (uz, 1★)** — "6 marta yuzimni olishga urindi, boʻlmadi — qoʻlim titraydi, telefonni tutib
> turolmayman. Oxirida «qoʻllab-quvvatlashga murojaat qiling» deb yozdi, lekin ilovada telefon raqam ham,
> pochta ham yoʻq. Keksa va kasal odam uchun bu ilova yopiq."
>
> _"It tried to scan my face 6 times and failed — my hands shake, I can't hold the phone still. At the end
> it said 'contact support', but there's no phone number and no email in the app. For an old or ill person
> this app is closed."_

---

## 16 — Ravshanbek Toʻrayev

**52, M, Zarafshon, Navoiy. Electrician, NGMK mining complex. 7 mln UZS/month.**
Deuteranomaly (red-green colour vision deficiency), diagnosed at school, never a problem until apps
started using colour as the only signal. Eight hours a shift underground with no signal of any kind.
iPhone 13, iOS 26.0, Ucell. Russian-schooled, app in **Русский**. MyID **verified**.

**What he is replacing.** A brigade float — seven men, tools bought and reimbursed, a shared bathhouse
subscription, a fridge somebody fronted.

**Days 1–4.** Four of seven install, which for this cohort is good. First value **day 4**. He is
positive about the design's colour discipline and says so: the app almost never leaves colour to do the
work alone. The direction is stated in a full sentence naming the person, the balance rows carry words
and signs as well as tint, the mode picker has a text caption under each option. For someone who cannot
reliably separate a red pill from a green one, this is the difference between usable and not, and he
notices it because most Uzbek apps fail it.

**Days 5–18.** The connectivity is the story instead. Underground he has nothing, and the app caches
nothing (`NET-01`, `NET-N2`): opening it in the shaft gives grey placeholders and an error, so the
brigade's ledger is unreadable during the exact eight hours the brigade is together. Coming up, the app
cannot tell it was offline (`NET-N3`) and produces four separate failure banners on four screens with
four separate Retry buttons.

**Days 19–30.** He settles into a rhythm: he types things in on the bus home. He rates it a fair 3 and
means it — it is the only cohort member who ends the month with a working multi-person ledger and
unresolved complaints rather than one or the other. His outstanding gripes are `ACT-1` (no dates on the
one tab that is supposed to be a dated ledger) and `PAY-6` — every push about cash says "There is a new
update in your account.", in English, on his Russian phone.

**What he did instead.** Types on the bus. Keeps the brigade's Telegram group for the three who are not
in the app.

> **Day 7 (ru, 3★)** — "Нормально сделано — везде подписи, не только цвет. У меня дальтонизм, обычно
> красный-зелёный не различаю, тут понятно. Под землёй, правда, вообще ничего не показывает."
>
> _"Decently made — there are labels everywhere, not just colour. I'm colour-blind, usually I can't tell
> red from green, here it's clear. Underground, though, it shows nothing at all."_

> **Day 30 (ru, 3★)** — "Месяц, четверо из бригады в приложении, счёт сходится. Минусы: без сети пусто, а я
> под землёй смену стою, и уведомления на английском «there is a new update», толку ноль. Даты в
> «Активности» вообще нет."
>
> _"A month, four of the brigade are in the app, the accounts add up. Minuses: with no network it's empty
> and I'm underground for a shift, and the notifications are in English, 'there is a new update', zero
> use. And there's no date at all in Activity."_

---

## 17 — Rimma Yakupova

**63, F, Tashkent city (Yunusobod). Tatar-Uzbek. Retired music-school teacher, piano. Pension 1.9 mln.**
iPhone 11 her son Ruslan sent from Moscow, iOS 18.6, Beeline, 4G. Presbyopia; iOS text two notches up,
plus the in-app **Juda katta** which she found and liked. Russian first language, app in **Русский**.
MyID **verified** — she went to the Davlat xizmatlari markazi with her neighbour and it took an hour.

**What she wanted.** Ruslan works construction outside Moscow and sends 15,000–25,000 RUB home most
months, some of it a gift and some of it repayment of the 30 mln soʻm she put into his flat deposit.
Neither of them can remember which is which. He set the app up for her over a video call on day 1,
patiently, from 3,000 km away, and told her he would install it his end that evening.

**Day 2.** He could not. Step 1/6 shows a fixed grey **+998** with no chevron, no tap target and no
country picker of any kind, beside a nine-digit field (`ONB-10`). Ruslan's working SIM is a Russian +7
MTS number; his Uzbek number has been dormant for two years and the SIM is in a drawer in Tashkent. The
passport step additionally asserts `is_resident: true` unconditionally. The single highest-value
remittance-tracking user in her entire life cannot create an account.

**Days 3–8.** She tried the two others. Her daughter-in-law in Moscow is on a Samsung. Her sister in
Chirchiq has a keypad phone. Zero of three. She had a verified account, a beautifully readable interface
at her text size, and nobody to record anything with — the app's own empty state told her so: "A debt has
two sides. Start a chat with a contact first" (`ONB-16`).

**Day 8.** Stopped opening it. Left it installed, because Ruslan set it up and she did not want to seem
ungrateful.

**What she did instead.** Ruslan now sends a Telegram message every time with the amount and the word
"qarz" or "sovgʻa" in it, and she screenshots them into a folder. This works.

> **Day 7 (ru, 2★)** — "Сын установил мне из Москвы, а сам зарегистрироваться не смог — там только +998,
> другую страну выбрать нельзя. Смысл тогда какой."
>
> _"My son installed it for me from Moscow, and then couldn't register himself — it only takes +998, you
> can't choose another country. So what's the point."_

> **Day 30 (ru, 1★)** — "Шрифт крупный, всё видно, спасибо. Только записывать не с кем: сын в России с
> российским номером, невестка на андроиде, сестра с кнопочным. Пустое приложение с красивыми буквами."
>
> _"The font is big, everything's visible, thank you. Only there's nobody to record anything with: my son
> is in Russia with a Russian number, my daughter-in-law is on Android, my sister has a keypad phone. An
> empty app with pretty letters."_

---

## 18 — Doniyor Allanazarov

**31, M, Moʻynoq, Qoraqalpogʻiston. Physics teacher, village school. 3.4 mln UZS/month.**
Karakalpak first language, fluent written Uzbek (Latin, he is the generation that was schooled in it) and
Russian. iPhone SE 2020 bought used in Nukus, iOS 18.6, 1.4 GB free. Uzmobile: 3G in Moʻynoq on a good
day, nothing on the Qongʻirot road, and the school building itself is a dead spot except by the second-
floor window. App in **Oʻzbekcha**. MyID **verified** — it took forty minutes and three attempts over 3G,
standing at that window.

**What he is replacing.** A teachers' room WhatsApp thread and a shared paper for the staff tea-and-lunch
kitty, plus small loans between seven colleagues.

**Days 1–11.** The connectivity tax is relentless and mostly invisible in the ledger because the ledger
reads code, not radios. `NET-N1`: no request timeout is configured anywhere, so a stalled 3G radio hangs
the primary button for the full 60-second URLSession default with the CTA disabled and no cancel; he
counted eleven of these in the first week and force-quit for four of them. `PERF-1`: opening the staff
group blocks the entire timeline behind one network request per expense, six at a time, nothing rendered
until the last batch returns — over 3G with 30-odd expenses that is a genuinely long wait on a spinner.
`PAY-13`: every visit to the Activity tab fires a request at `GET /me/cash-payment-requests`, a route the
backend does not serve, which 404s silently — a guaranteed-useless round trip on metered prepaid data,
every appearance, every pull-to-refresh.

**Day 12.** First value. Four of seven colleagues installed and the lunch kitty is finally legible; he
stops arguing about whose turn it is to buy the non.

**Days 13–30.** He keeps it, with reservations, and he is the persona most conscious of data cost. He
notes that nothing is cached (`NET-N2`) so every look at the ledger is a fresh download, and that the app
never knows it is offline (`NET-N3`) so a walk to the shop produces a cascade of separate error banners.
He is also the only person in this cohort who mentions the download size, and he is right to: 208
debug-catalogue strings ship inside the Release bundle in both English and Uzbek, roughly 17 KB each, for
screens no Release build can reach (`LOC-N17`).

**What he did instead.** Kept WhatsApp for the three who did not install. Opens the app at the second-
floor window, deliberately, twice a day.

> **Day 7 (uz, 2★)** — "3G da juda sekin. Tugmani bosasan — bir daqiqa aylanadi, bekor qilib ham
> boʻlmaydi, faqat ilovani yopasan. Guruhni ochish ham uzoq."
>
> _"Very slow on 3G. You press the button, it spins for a minute, you can't even cancel, you just close the
> app. Opening the group takes ages too."_

> **Day 30 (uz, 2★)** — "Maktabda 4 ta hamkasb bor, tushlik kassasi endi tushunarli — shu foydasi. Lekin
> internetsiz umuman ishlamaydi, oldin koʻrganingni ham koʻrsatmaydi. Bizda internet doim yoʻq. Trafikni
> ham koʻp yeydi."
>
> _"Four colleagues at school are on it, the lunch kitty is finally clear — that's the benefit. But it
> doesn't work at all without internet, it won't even show what you already looked at. We don't always
> have internet here. And it eats a lot of data."_

---

## What this cohort establishes

**1. The identity gate is the accessibility gate.** Four of 18 never got in, and every one of the four
failed at MyID, not at the ledger: a refused biometric on principle (11), a non-existent biometric
passport at 73 (12), a liveness scan in a dim room on an old front camera (02), and a liveness scan
defeated by a tremor (15). MyID's own hardware assumptions — hold a phone steady, at a distance, in good
light, with a chipped passport — encode an able-bodied, well-lit, documented user. `FIT-GATE-2` records
that the server requires none of this. For this population the gate is not a security control, it is
an eligibility test.

**2. The accessibility work that exists is real, and it is all in the chrome.** Personas 03, 09 and 16 —
a VoiceOver user, a low-vision user and a colour-deficient user — independently credit the Dynamic Type
floor, the plain-language subtitles, dark mode, Reduce Motion, the labelled and hinted auth fields, the
announced errors, and the discipline of never letting colour carry meaning alone. Then all three hit the
money: `A11Y-N1`, `A11Y-N2`, `A11Y-N3` are the Receive/Pay hero, the debt hero and the expense hero, and
they are unspoken or spoken as digit fragments. Three of six money surfaces got the fix; the three that
did not are the three the user came for. `A11Y-N4` — no accessibility pass ever run on a device — is
exactly the shape of defect this pattern produces.

**3. Script, not language, is the localisation gap.** The app ships uz-Latn, ru and en. It has no
Uzbek Cyrillic and no Karakalpak. Personas 02, 07, 10 and 13 all read Uzbek Cyrillic faster than Uzbek
Latin; the two whose Russian is strong (01 and 10) coped by switching to Русский, and the two whose
Russian is weak (02, 13) did not. `LOC-N16` is filed as "an Uzbek phone resolves to
Russian" — the deeper version is that for everyone schooled before 1992 the Russian fallback *is* the
Uzbek experience, and the Latin build is decoration.

**4. Rural is not a slow city.** `NET-N1` (no request timeout, 60-second hang, no cancel), `NET-N2` /
`NET-01` (no cache of any kind), `NET-N3` (no reachability monitor) and `PERF-1` compound into a product
that is unusable in exactly the places a paper daftar is strongest. Personas 05, 16 and 18 all describe
the same shape: the app works at home in the evening and is a blank screen everywhere the money actually
changes hands. Persona 05's line is the summary — a debt notebook should be readable without internet.

**5. Irreversibility is an accessibility defect.** `EDIT-1` (no edit or void, ever) and `PAY-15` (a
one-tap terminal dispute with no reason field and no appeal) are filed as workflow gaps. For a user with
a tremor they are the reason he left: he mis-tapped a direction control and could not fix it, then
mis-tapped Dispute and destroyed a real 300,000 soʻm handover. Every irreversible control in this product
is also a trap for the population with the highest mis-tap rate, and the app has no undo anywhere.

**6. The creditor cannot record being paid, and the elderly creditor is the whole market.** `FLOW-01` is
the most consequential single line for personas 13, 07 and 01: a shopkeeper, a gap secretary and a
pensioner, all of them structurally always the creditor, none of them able to record that cash arrived.
Only the payer can start a settlement, and the payer in each case is the less engaged party. This one
finding converts three would-be daily users into three people who opened the app to look at it.

**7. The counterparty ceiling is 20% and mostly not a code problem.** 39 of 197 needed counterparties
were reachable in-app. `DEBT-1` and `FIT-01` are real and absolute — there is no free-text name anywhere
— but the larger share of the gap in this cohort is Android, keypad phones, and one +7 Russian SIM
(`ONB-10`) that the app cannot accept at all. Fixing `DEBT-1` would let these 18 people write down what
they are owed. Nothing in the codebase would let them get paid through it.
