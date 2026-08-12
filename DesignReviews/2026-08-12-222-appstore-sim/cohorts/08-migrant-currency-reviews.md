# Cohort 08 — Migrant and multi-currency money · App Store ratings, launch build 1.0.0 (50)

_Synthetic simulation of the SAME 19 personas from the 2026-07-31 run, now on the 2026-08-12 Uzbekistan App Store launch build against production. Ratings move only where a verified change-ledger ruling touches a persona's named wall._

**Cohort verdict in one line:** the launch build signs in and records debts, but NEW-PAY-WIRE-DRIFT (every Pay call errors against today's production) breaks the settlement loop that every remittance-repayer's July stars were built on; the only flow that survives end to end is debt-create-and-accept, and ONB-10 (+998-only) still walls off every foreign-number counterparty.

---

## 08-migrant-currency-01 — Sardorbek Qurbonov · 2★ · posted: no · uz-Latn · day 18

**To'lov yozilmayapti**

> Ukam bilan qarz yozish ishlaydi, lekin to'laganimni belgilasam har safar xato chiqadi. Qarzlar ochiq turaveradi. Onam baribir kirolmadi, rublni ham o'zim hisoblab yozaman, Ucell simkarta ham hali kerak. Ro'yxatdan o'tish yaxshilanibdi, lekin asosiy ishi buzilgan bo'lsa nima foyda.

_EN:_ "Payment recording is broken" — Recording a debt with my brother works, but marking it paid gives an error every single time, so the debts just sit open. My mother still can't get in and I still convert roubles myself on my Ucell SIM. Sign-up is smoother now, but the main job broke.

_Why this rating:_ 3→2. His July workaround was record-then-immediately-settle; NEW-PAY-WIRE-DRIFT kills the settle half on the live server, so records pile up open. ONB-11 FIXED (no more lost day to backgrounding) is onboarding-only; ONB-10, EFF-01, PUSH-LANG, NET-01 all unchanged; mother's PINFL wall untouched.

---

## 08-migrant-currency-02 — Xurshida Qurbonova · 1★ · posted: no · uz-Cyrl · day 3

**Кира олмадим**

> Юзимни олди, кейин «бу ҳисобни тасдиқлаб бўлмайди» деди. Ўғлим ҳам тушунмади. Ўчирганман, қайта ўрнатмайман.

_EN:_ "I could not get in" — It took my picture, then said this account can't be verified. Even my son couldn't work it out. I deleted it and I'm not reinstalling.

_Why this rating:_ 1→1, no retry. Her July frictions ONB-15/FIT-SUPPORT are FIXED (a support page now exists), but her actual wall — a PINFL already bound to another account — is not ruled fixed, and FIT-GATE-1/2 mean even a phone-only session shows her zero ledger. Churned in July; nothing that fixed would reach her.

---

## 08-migrant-currency-03 — Jasurbek Ergashev · 2★ · posted: yes · uz-Latn · day 12

**To'lash tugmasi ishlamayapti**

> Amakim bilan qarz yozganmiz, juda yaxshi yurgan edi — 40 milliondan 29 ga tushgan. Endi pul yubordim, To'lash ni bossam xato chiqadi. Ikki hafta har kuni urindim, bir xil xato, guruhda ham sinab ko'rdim. Qarz yozish ishlaydi, qabul qilish ishlaydi, faqat to'lovni yozib bo'lmaydi — qarz hech qachon kamaymaydi. Sadopaydan yuboraman, kvitansiyani Telegramga tashlayman, ilova esa 29 million deb turaveradi. Izoh yozish chiqibdi, rahmat. Lekin to'lov ishlamasa hammasi bekor. Tuzatishsa 5 qo'yaman, hozircha 2.

_EN:_ "The Pay button doesn't work" — My uncle and I had the debt written down and it ran well — from 40 million down to 29. Now I sent money, tap Pay and get an error. Two weeks of trying every day, same error, in the group too. Recording works, accepting works, only payments can't be written — so the debt never goes down. I send via Sadopay, drop the receipt into Telegram, and the app keeps saying 29 million. A note field appeared, thanks. But if Pay doesn't work it's all pointless. Fix it and I'll give 5; for now 2.

_Why this rating:_ 5→2, the cohort's hardest fall. His entire 5★ was the pay-confirm loop (40→29 mln with his uncle); NEW-PAY-WIRE-DRIFT makes that loop error 100% on production. DOC-NOTE FIXED (his D12 wish) is acknowledged but can't offset a dead core job. A betrayed promoter posts.

---

## 08-migrant-currency-04 — Rustam Ergashev · 3★ · posted: no · uz-Cyrl · day 21

**Насия ёзиш чиқибди, лекин мижозлар йўқ**

> Энди насия берганимни ўзим ёзаман, харидор тасдиқласа расмий қарз бўлади — мана шу тўғри йўл. Аммо ўттиз тўрт харидоримдан иккитасигина иловада. Жияним тўлов ёзай деса хато беради. Дафтар пештахта орқасида турибди.

_EN:_ "Nasiya writing arrived, but my customers aren't here" — Now I can write down the nasiya I gave myself and it becomes a proper debt once the customer confirms — that is the right way. But only two of my thirty-four customers are in the app, and when my nephew tries to record a payment it errors. The notebook stays behind the counter.

_Why this rating:_ 3→3. Gains and losses cancel: FLOW-01 PARTIAL plus NEW-LOAN-72H-WINDOW finally let the lender write the nasiya himself (his named wall), and the cash-loan flow is live on prod — but DEBT-1/FIT-01 UNCHANGED means his 34 debtors still mostly can't exist in-app, and NEW-PAY-WIRE-DRIFT breaks his nephew's repayment recording.

---

## 08-migrant-currency-05 — Dilshod Rahmonov · 2★ · posted: yes · ru · day 10

**Платёж не записывается**

> Долг записали, шурин принял — это работает. А платёж записать нельзя: каждый раз ошибка, пробовал и в паре, и в группе. Раньше три платежа подтвердили без проблем, теперь долг просто висит. Пока не почините — две звезды.

_EN:_ "Payments won't record" — We recorded the debt and my brother-in-law accepted — that works. But a payment can't be recorded: an error every time, tried in the pair and in a group. Before, three payments confirmed without a problem; now the debt just hangs. Two stars until they fix it.

_Why this rating:_ 4→2. His July 4★ was entirely the USD-debt/USD-payment cadence — the one clean path. NEW-PAY-WIRE-DRIFT kills payment recording on production, so the $2 100 balance can no longer move. PAY-9 PARTIAL and searchable currencies don't matter when Pay itself errors.

---

## 08-migrant-currency-06 — Nodira Rahmonova · 2★ · posted: no · uz-Latn · day 15

**Tasdiqlaydigan narsa kelmay qo'ydi**

> Erim to'lov yozsa xato chiqyapti, menga tasdiqlashga hech narsa kelmaydi. Maktab gapiga baribir to'g'ri kelmadi, hamkasbim ham ilovada yo'q. Men uchun foydasi qolmadi.

_EN:_ "Nothing arrives for me to confirm any more" — When my husband records a payment it errors, so nothing comes to me to confirm. It still doesn't fit our school gap fund, and my colleague still isn't in the app. Nothing left in it for me.

_Why this rating:_ 3→2. Her only working July value was confirming Dilshod's handovers; NEW-PAY-WIRE-DRIFT means no handover can be created for her to confirm. Her own walls — FIT-02 (no fund model for the school gap), DEBT-1/FIT-01 (colleague not registered), GRP-2 — are all unchanged.

---

## 08-migrant-currency-07 — Otabek Yo'ldoshev · 3★ · posted: no · uz-Latn · day 20

**Ro'yxatdan o'tish tuzaldi, qolgani eski**

> Endi kod kutib kun yo'qotmadim — chiqib kirsang joyida turadi. Ukam bilan yozish ishlaydi. Lekin dirham baribir yo'q hisobi, noto'g'ri yozilgan summa hali ham turibdi — kechirish tugmasi ham xato beradi.

_EN:_ "Sign-up fixed, the rest as before" — I didn't lose a day waiting for the code this time — leave and come back and it holds your place. Recording with my brother works. But dirhams still effectively don't exist, and a wrongly typed amount still just sits there — even the forgive button gives an error.

_Why this rating:_ 3→3. ONB-11 FIXED is exactly his named day-one wall, and his brother leg runs on debt-create-and-accept, which works on prod. But EDIT-1's permanent wrong amount now has a nominal remedy (Forgive) that answers 404 on the live server (NEW-FORGIVE-PROD-404), AED remains fallback-only (PAY-9 PARTIAL), and his mother's refusal stands (NEW-SKIP-NEEDS-PASSPORT confirms her objection). Net wash.

---

## 08-migrant-currency-08 — Gulnora Yo'ldosheva · 1★ · posted: no · uz-Cyrl · day 5

**Паспортсиз ўтказмайди**

> «Кейинроқ» тугмаси паспорт рақамини ёзмагунча чиқмас экан. Юз сканерга ҳам, паспорт беришга ҳам розимасман. Шу билан тамом.

_EN:_ "It won't let you past without a passport" — The 'skip for now' button doesn't even appear until you've typed your passport number. I don't agree to the face scan or to handing over my passport. That's the end of it.

_Why this rating:_ 1→1, no retry. Her refusal was considered, and NEW-SKIP-NEEDS-PASSPORT documents that the launch build still demands the passport form before Skip even appears — her exact objection. FIT-GATE-1/2 PARTIAL gives a phone-only tier with zero ledger, which is zero value for her. 0% coverage, 1★ holds.

---

## 08-migrant-currency-09 — Bekzod Toshmatov · 1★ · posted: yes · uz-Latn · day 2

**+7 raqamga yo'l yo'q**

> Qozoq sheriklarim baribir ro'yxatdan o'tolmaydi — +998 dan boshqa raqam qabul qilmaydi. Konteynerda internet yo'q, ilova bo'sh ochiladi. Bir marta o'chirganman, qaytmayman.

_EN:_ "No way in for +7 numbers" — My Kazakh partners still can't register — it accepts nothing but +998. In the container with no internet the app opens empty. I deleted it once and I'm not coming back.

_Why this rating:_ 1→1, churned in July and does not retry. His walls are all unruled or UNCHANGED: ONB-10 (+7 wholesalers = 70% of his ledger), NET-01 (no offline cache), NET-N1, PAY-7. Nothing in the ledger touches a single one. Angry churner posts on day 2.

---

## 08-migrant-currency-10 — Aziza Karimova · 2★ · posted: yes · ru · day 14

**Платежи падают, дат так и нет**

> Долг записать можно, платёж — нет: ошибка каждый раз, муж из Москвы пробовал, я здесь — одно и то же. Выгрузка в CSV по-прежнему без дат, все строки «Nomaʼlum sana». Google-таблица так и осталась главной книгой семьи.

_EN:_ "Payments fail and there are still no dates" — You can record a debt but not a payment: an error every time — my husband tried from Moscow, me from here, same thing. The CSV export still has no dates, every row says 'Unknown date'. The Google Sheet remains the family's real ledger.

_Why this rating:_ 3→2. Her July disqualifier ACT-1 (undated ledger/export) is ruled UNCHANGED, FLOW-01 still leaves the receiver a passenger, GRP-1 still can't remove a member — and now NEW-PAY-WIRE-DRIFT removes the one flow that did work (husband records, she confirms). An exacting bookkeeper posts the facts.

---

## 08-migrant-currency-11 — Sherzod Karimov · 1★ · posted: yes · en · day 3

**Client shipped ahead of the backend**

> Sign-in on production finally works, credit for that. But every settlement call fails: tap Pay on any debt, pair or group, and you get an error 100% of the time — the endpoints this build talks to aren't deployed. Forgive fails too, and the agreement screen errors. So you can create obligations you can never settle: recording works, accepting works, and then the ledger is write-only. Whoever cut this release didn't run one end-to-end payment against prod. One star until the backend ships.

_EN:_ (written in English — as above.)

_Why this rating:_ 2→1. He diagnoses NEW-PAY-WIRE-DRIFT, NEW-FORGIVE-PROD-404 and NEW-AGREEMENT-PROD-404 within days: build 50 calls endpoints production doesn't have. July's 2★ already priced in the currency layer (PAY-9 only PARTIAL); a write-only ledger is strictly worse. The cohort's bug-report reviewer posts fast.

---

## 08-migrant-currency-12 — Feruza Nazarova · 2★ · posted: no · uz-Latn · day 3

**O'zgarmagan**

> O'g'lim yozmasa men «pulni oldim» deb yozolmayman — bu o'zgarmabdi. Qaytib o'rnatmadim, daftar bilan qo'ng'iroq yetarli.

_EN:_ "Unchanged" — If my son doesn't record it, I still can't write 'I received the money' myself — that hasn't changed. I didn't reinstall; the notebook and a phone call are enough.

_Why this rating:_ 2→2, churned D19 in July and does not retry. Her exact wall is the receiver side of FLOW-01, and the PARTIAL ruling explicitly leaves it: cash repayments still must be recorded by the payer. ONB-10 also still excludes her second son. Nothing FIXED names her wall, so no retry, rating off the July experience.

---

## 08-migrant-currency-13 — Sanjar Nazarov · 2★ · posted: no · uz-Latn · day 16

**Yolg'iz qoldim**

> Onam allaqachon o'chirib yuborgan, endi to'lov yozish ham xato beradi. Kvitansiyani Telegramga tashlagan tezroq.

_EN:_ "Left alone in it" — My mother deleted it long ago, and now recording a payment errors as well. Dropping the receipt into Telegram is faster.

_Why this rating:_ 3→2. His mother (his only counterparty) churned and her wall is unfixed, so she is not coming back; his own named frictions EFF-03/DUE-1 (no reminders — the thing that lost her trust) are UNCHANGED; and NEW-PAY-WIRE-DRIFT breaks the repayment recording that was his one use. Telegram wins on speed again.

---

## 08-migrant-currency-14 — Muhammadali Xolmatov · 2★ · posted: no · uz-Latn · day 2

**Yarim daftar**

> 18 milliondan 7 tasi yozilgan, qolganiga hali ham yo'l yo'q — na ism yozish mumkin, na kod ishlaydi. Koreaga ketyapman, ro'yxat qog'ozda ketyapti.

_EN:_ "Half a notebook" — 7 of my 18 million got recorded and there is still no way to add the rest — you can't type a name and the codes don't work. I'm leaving for Korea and the list goes on paper.

_Why this rating:_ 2→2, churned D22 in July, does not retry (he is mid-departure). DEBT-1/FIT-01 UNCHANGED — still no free-text or placeholder counterparty for the button-phone uncle and Android neighbour — and FIT-04 PARTIAL still truthfully says invite codes don't work. His July verdict stands verbatim.

---

## 08-migrant-currency-15 — Zulfiya Ismoilova · 1★ · posted: no · uz-Latn · day 4

**Yuzimni olmadi**

> Oltinchi urinishda «bu hisobni tasdiqlab bo'lmaydi» degan, orqaga ham qaytarmagan. Yordam sahifasi chiqibdi deyishadi, lekin yuz skanersiz baribir hech narsa ochilmas ekan. Kirolmaganman, o'chirganman.

_EN:_ "It wouldn't take my face" — On the sixth try it said this account can't be verified and wouldn't even let me go back. They say there's a help page now, but without the face scan nothing opens anyway. I never got in; I deleted it.

_Why this rating:_ 1→1, no retry. ONB-15/FIT-SUPPORT are FIXED, but a working support link does not make a cracked front camera pass a liveness check, and FIT-GATE-1/2 confirm the phone-only tier still shows none of the ledger. Her failure mode (device+lighting treated as terminal) is untouched. 0% coverage, 1★ holds.

---

## 08-migrant-currency-16 — Aybek Seytnazarov · 2★ · posted: no · uz-Latn · day 19

**Otam uchun hech narsa o'zgarmadi**

> Qoraqalpoqcha yo'q, bildirishnoma inglizcha, Nukusda 3G da har bosish bir daqiqa. So'mda yozamiz, tenge ishlamaydi. Otam baribir men qo'ng'iroq qilganimda tasdiqlaydi.

_EN:_ "Nothing changed for my father" — No Karakalpak, notifications in English, and on Nukus 3G every tap takes a minute. We record in som, tenge doesn't work. My father still only confirms when I phone him.

_Why this rating:_ 2→2. Every one of his walls is ruled UNCHANGED: LOC-KAA (no Karakalpak anywhere), PUSH-LANG (English lock-screen pushes his father ignores), NET-N1 (minute-long spins on 3G), LOC-N5 (the detached 'ga' his father asked about). PAY-9 PARTIAL doesn't reach him — his records are UZS by hand anyway.

---

## 08-migrant-currency-17 — Ozoda To'rayeva · 4★ · posted: yes · uz-Latn · day 17

**To'y jamg'armasi uchun yaxshi**

> Aziz Turkiyadan yuborganini yozadi, men qabul qilaman, jami ikkalamizga ko'rinib turadi — bu oy ham birortasi yo'qolmadi. Endi izoh ham yozsa bo'ladi, nimaga yuborganini yozib qo'yamiz. Hali ham maqsad summasi yo'q, kvitansiya rasmini qo'shib bo'lmaydi, to'y pulini «qarz» deb yozamiz. Shunga 4.

_EN:_ "Good for our wedding fund" — Aziz records what he sends from Turkey, I accept it, and the total is visible to both of us — nothing got lost this month either. Now there's a note field too, we write down what each transfer was for. Still no target amount, no receipt photo, and wedding money has to be called a 'debt'. So 4.

_Why this rating:_ 4→4, the cohort's survivor. Her flow is debt-create-and-accept — the one loop NEW-PAY-WIRE-DRIFT does not touch, since they never record payments. DOC-NOTE FIXED is a felt improvement (what each transfer was for). Her caps on 5 are unchanged: FIT-02 (no fund/target), NO-PHOTO, LOC-N8. A content 4★ posts.

---

## 08-migrant-currency-18 — Vitaliy Pak · 2★ · posted: no · ru · day 6

**Для бизнеса не годится**

> Накладную не прикрепить, сумму после финализации не исправить, истории платежей нет, выгрузка вообще без дат. Для семьи из двух человек сойдёт, для фирмы — нет. Вернулся в Excel месяц назад и повода возвращаться не вижу.

_EN:_ "Not fit for business" — Can't attach a waybill, can't correct an amount after finalizing, no payment history, and the export has no dates at all. Fine for a two-person family, not for a firm. I went back to Excel a month ago and see no reason to return.

_Why this rating:_ 2→2, churned D24 in July, does not retry. His named wall LEGAL-CLAIM is only PARTIALLY answered (PROOF-1: a real signed document now exists) and the endpoint 404s on production (NEW-AGREEMENT-PROD-404), so even a retry would have shown his lawyer an error. NO-PHOTO, EDIT-1, ACT-1, ONB-10 all UNCHANGED. Rating off July.

---

## 08-migrant-currency-19 — Larisa Iskandarova · 1★ · posted: yes · ru · day 4

**Второй стороны не может быть**

> У дочери турецкий номер, а приложение принимает только +998 — значит, для меня оно не существует. «Пропустить проверку» ведёт в пустоту: без MyID не видно ни одного долга. Удалила.

_EN:_ "My counterparty can never exist" — My daughter has a Turkish number and the app accepts only +998 — so for me it doesn't exist. 'Skip verification' leads into emptiness: without MyID not a single debt is visible. Deleted.

_Why this rating:_ 1→1, no retry, 0% coverage — the iron law holds because nothing in the ledger gives a zero-coverage user standalone value (FIT-GATE-2: the phone-only tier is settings, help and a block list, not one som of ledger). ONB-10 is unruled, so her Istanbul daughter remains structurally impossible.

---

## Posting summary

Posted 7 of 19: three 1★ (Bekzod, Sherzod, Larisa), three 2★ (Jasurbek, Dilshod, Aziza), one 4★ (Ozoda). The middle shrugged; the elderly MyID casualties would not navigate an App Store review at all.
