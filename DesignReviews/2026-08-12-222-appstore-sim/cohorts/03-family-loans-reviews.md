# Cohort 03 — Family and relative loans · App Store rating simulation

_222-persona panel, September 2026 wave · launch build 1.0.0 (50), Uzbekistan App Store, released 2026-08-12 · n = 19 · same personas and counterparties as the 2026-07-31 run_

> **SYNTHETIC PRE-MORTEM — NOT REAL USER RESEARCH.** These are the same fictional composites as July, re-run against the verified change ledger for the launch build. Ratings and reviews are simulated stress artifacts, not testimonials.

**The cohort's September story in one line:** the creation-side walls this cohort named in July mostly fell (notes, splits, creditor picker, direction, legal-evidence on pair debts, honest notification opt-in) — but `NEW-PAY-WIRE-DRIFT` means every cash-repayment recording fails against the live server, and this cohort's entire value loop is slow cash repayment of large family loans. The July 4–5★ personas were exactly the settlement-loop users, and every one of them fell to 2★. The July 1★ personas (button phone, +7 SIM, Android sibling, old passport, MyID refusal) hit walls the ledger rules UNCHANGED and all stayed at 1★.

---

## 03-family-loans-01 — Rustam Yoʻldoshev · 2★ · posted: yes · uz-Cyrl · day 18

**Тўловни ёзиб бўлмаяпти**

Куёвим билан 60 миллионни ёздик, иккаламиз ҳам кўриб турибмиз, шуниси яхши. Лекин у пул берганда ёзмоқчи бўлса илова хато беради. Икки марта уриндик, бўлмади. Қарз турибди, тўлов ёзилмаяпти. Тузатинглар илтимос.

_EN:_ "Payments cannot be recorded" — My son-in-law and I recorded the 60 million and we both see it, that part is good. But when he pays and tries to record it the app gives an error. We tried twice, it did not work. The debt sits there and the payment cannot be written. Please fix it.

_Why this rating:_ July 5★ was built entirely on the monthly pay→confirm loop; NEW-PAY-WIRE-DRIFT kills repayment recording on the live server, so his balance froze at 60 mln while real cash moved. DOC-NOTE (his note-field ask) is FIXED but cannot outweigh a dead settlement loop. DUE-1 and PUSH-LANG remain. 5★→2★, and the broken thing he loved is exactly what makes him post.

---

## 03-family-loans-02 — Sardor Ismoilov · 2★ · posted: yes · ru · day 9

**Оплата не работает вообще**

Долг записали нормально, направление понятное. Но кнопка оплаты падает с ошибкой каждый раз, с любой суммой. Похоже, клиент обновили, а сервер — нет. Даты так и висят «Неизвестная дата». Почините сервер — вернусь.

_EN:_ "Pay does not work at all" — We recorded the debt fine and the direction is clear. But the pay button fails with an error every single time, any amount. Looks like the client got updated and the server did not. The date still hangs as Unknown date everywhere. Fix the server and I will come back.

_Why this rating:_ As the payer he hits NEW-PAY-WIRE-DRIFT on every attempt and, being a backend developer, correctly diagnoses client/server drift in the review. His July PAY-B2/PAY-16 contradiction is moot because Pay never succeeds at all now; ACT-1 (his named "Unknown date" bug) is UNCHANGED. 4★→2★.

---

## 03-family-loans-03 — Dilnoza Raximova · 3★ · posted: no · uz-Latn · day 21

**Yaxshilanibdi, lekin toʻlov ishlamayapti**

Endi xabarnomani oʻzim tanlayman, soʻramasdan yoqib yubormaydi — bu men uchun muhim edi. Yozuv joyida turibdi. Lekin akam qaytargan pulini belgilay olmadi, xato chiqaverdi. Va qarz yopilmaguncha hisobni oʻchirib boʻlmasligi haligacha bor.

_EN:_ "Improved, but payment does not work" — Now I choose notifications myself and it does not switch them on without asking - that mattered to me. The record is in place. But my brother could not mark the money he returned, it kept erroring. And you still cannot delete your account until the debt is closed.

_Why this rating:_ ONB-8 FIXED directly answers her July privacy incident — she declines notifications at the explained opt-in, so nothing ever names her brother on the lock screen (and she never has to discover that MUTE-NO-MUTE means the mute switch would not have saved her). NEW-PAY-WIRE-DRIFT blocks her brother's one repayment attempt, and FIT-DEL (unruled) still traps her account. Up-pull and down-pull cancel: 3★ flat. Private by temperament, she does not post.

---

## 03-family-loans-04 — Feruza Qodirova · 1★ · posted: yes · uz-Latn · day 3

**Oilaga toʻgʻri kelmaydi**

Besh aka-uka-singilmiz. Rossiyadagi akamning raqami +7 — kirolmaydi. Singlimda Samsung — kirolmaydi. Iyulda ukam bergan naqdini belgilagan edi, men tasdiqlay olmadim. Telegramda davom etyapmiz. Bu ilova faqat hammada iPhone boʻlsa ishlaydi.

_EN:_ "Does not fit a family" — We are five siblings. My brother in Russia has a +7 number and cannot get in. My sister has a Samsung and cannot get in. In July my brother marked the cash he handed me and I could not confirm it. We carry on in Telegram. This app only works if everyone has an iPhone.

_Why this rating:_ Churned day 18 in July and does not retry: her structural walls — +7 SIM (ONB-10, unruled), the Android sister (iOS-only), ACCEPT-1 — are all untouched, so 2-of-4 coverage cannot move. PAY-B1 is ruled FIXED but she never comes back to feel it (and NEW-PAY-WIRE-DRIFT would starve it anyway). Rates the launch off her July experience: 1★, posted early and angry.

---

## 03-family-loans-05 — Oybek Nurmatov · 2★ · posted: no · uz-Latn · day 14

**Toʻlov yozilmayapti**

Akamga har hafta pul qaytaryapman. Yozmoqchi boʻlsam har safar xato beradi. Qarz yozildi, toʻlovlari yozilmayapti — endi xotinlar yana bahslashadi. Eslatma ham yoʻq, xabar ham yozib boʻlmaydi.

_EN:_ "Payments will not record" — I pay my brother back every week. When I try to record it, an error every time. The debt got written but the payments do not - now the wives will argue again. Still no reminders, and you cannot write a message.

_Why this rating:_ He repays weekly, so NEW-PAY-WIRE-DRIFT hits him more times than anyone in the cohort, and his entire scenario — proving to the wives what was returned — depends on recorded repayments. NEW-HANDSHAKE still makes his "I owe them" a three-tap self-signing; DUE-1 and CHAT-1 UNCHANGED. 3★→2★; mild temperament, shrugs rather than posts.

---

## 03-family-loans-06 — Gulnora Yoʻldosheva · 1★ · posted: no · ru · day 4

**Со старым паспортом не пускает**

Паспорт у меня старый, не биометрический. Дальше просто не пускает. Племянник говорит, поддержка теперь есть, а что поддержка сделает с паспортом. Пишу как раньше, в тетрадь.

_EN:_ "Cannot get in with an old passport" — My passport is old, not biometric. The app simply will not let me any further. My nephew says support exists now, but what will support do about my passport. I write in my exercise book the old way.

_Why this rating:_ Her exact wall — the old non-biometric booklet failing the passport mask (ONB-10) — is unruled, and NEW-SKIP-NEEDS-PASSPORT means even the new Skip sits behind a passport form she cannot complete; FIT-GATE-2's phone-only tier holds zero ledger anyway. FIT-SUPPORT/ONB-15 are FIXED but cannot change her passport. Churned day 3 in July, does not retry, 1★ off memory; at 63 she grumbles to family, not to the App Store.

---

## 03-family-loans-07 — Jasurbek Abdullayev · 2★ · posted: no · uz-Latn · day 12

**Qaynogʻam baribir kirmaydi**

Asosiy muammo oʻzgarmadi: qaynogʻam pasport skaneridan bosh tortadi, usiz hech narsa yozib boʻlmaydi. Shartlar endi saytda oʻzbekcha bor ekan, koʻrsatdim — baribir yuz skaneriga koʻnmadi. 12 million haliyam hech qayerda yoʻq.

_EN:_ "My brother-in-law still will not get in" — The main problem has not changed: my brother-in-law refuses the passport scan, and without it nothing can be recorded. The terms are on the website in Uzbek now and I showed him - he still would not agree to the face scan. The 12 million is still nowhere.

_Why this rating:_ His wall is the qaynogʻa's refusal to hand a private app a face scan — FIT-01 UNCHANGED, and NEW-SKIP-NEEDS-PASSPORT plus FIT-GATE-2 mean even a skipped signup demands the passport and shows no ledger, so the refusal stands. ONB-5 PARTIAL gives him the Uzbek terms on the website (he tries it, it fails to persuade — the objection was never the text). 2★ flat.

---

## 03-family-loans-08 — Nodira Ergasheva · 2★ · posted: yes · ru · day 16

**Поиск валюты добавили, оплата умерла**

Валюту теперь можно найти поиском, спасибо. Но сама оплата не проходит вообще — сестра жмёт «оплатить», каждый раз ошибка. Для приложения про долги это несерьёзно. Запись держу, а рассчитываемся по-прежнему через Payme.

_EN:_ "Currency search added, payment died" — You can find the currency by search now, thank you. But payment itself does not go through at all - my cousin taps pay and gets an error every time. For an app about debts that is not serious. I keep the record; the actual settling stays in Payme.

_Why this rating:_ PAY-9-MULTICUR PARTIAL fixes her named week gripe (searchable currency list, DEBT-16) — but NEW-PAY-WIRE-DRIFT means her cousin's soʻm repayments against the USD leg cannot even reach the (still-terminal, PAY-15) confirm dialog. NEW-LOAN-UZS-ONLY keeps her dollar lending out of the proper loan flow. A banker rates a dead payment endpoint harshly: 3★→2★, posts a crisp review.

---

## 03-family-loans-09 — Shuhrat Ochilov · 2★ · posted: no · uz-Latn · day 5

**Olganimni yozolmayman**

Menga naqd berishsa, olganimni oʻzim yozib qoʻyolmayman — haliyam faqat pul bergan odam yozadi. Omborda internet yoʻq, ilova u yerda boʻsh turadi. Daftar ikkala joyda ham ishlaydi. Qaytmadim.

_EN:_ "I cannot record what I received" — When someone hands me cash I still cannot write down that I received it - only the payer can record it. There is no internet at my yard and the app sits empty there. The notebook works in both places. I did not come back.

_Why this rating:_ Churned day 24 in July on FLOW-01, and the ledger rules exactly his half of it UNCHANGED: the lender-initiated flow covers handing cash out, not receiving repayment — the wedding-plov 3 million would still wait on his kuyov's phone. NET-01 (his offline yard) and DUE-1 also UNCHANGED. No reason to retry; 2★ off July, does not post.

---

## 03-family-loans-10 — Zulfiya Xolmatova · 2★ · posted: no · uz-Latn · day 19

**Endi toʻlov ham ishlamaydi**

Iyulda guruhdan qochib, alohida chatlarda yozgandim — boʻlgandi. Endi opa-singillarim boʻlib-boʻlib qaytaryapti, toʻlovni bosishsa xato chiqadi. Boʻlish endi toʻgʻri boʻlinarkan, lekin toʻlovsiz nima foyda. Guruhni ham haligacha oʻchirib boʻlmaydi.

_EN:_ "Now payment does not work either" — In July I escaped the group and recorded it in separate chats, and it worked. Now my sisters repay in instalments and when they tap pay it errors. The split divides properly now, but what use is that without payments. And you still cannot delete a group.

_Why this rating:_ Her July 4★ was the 1:1 workaround whose whole point was the working pair cash-confirm loop — NEW-PAY-WIRE-DRIFT breaks it for both sisters' instalments. SPLIT-1/2 FIXED and PAY-B1 FIXED would have redeemed her abandoned group, but nothing flows into them while Pay fails; GRP-1 (her zombie group) UNCHANGED. 4★→2★.

---

## 03-family-loans-11 — Bekzod Raximov · 2★ · posted: no · uz-Latn · day 15

**Tasdiqlash ishlamay qoldi**

Menga yoqqani — opam toʻlovimni tasdiqlashi edi. Endi toʻlov yozsam har safar xato beradi. Izoh maydoni qoʻshilibdi, yaxshi, lekin asosiysi ishlamasa nima qilay. Shartnoma rasmini qoʻyadigan joy ham haliyam yoʻq.

_EN:_ "Confirmation stopped working" — The thing I liked was my sister confirming my repayments. Now recording a payment gives an error every time. A note field got added, good, but the main thing does not work. And there is still nowhere to attach a photo of the contract.

_Why this rating:_ His stated delight — "my repayments are not just my word" — requires the payer-initiated Pay call that NEW-PAY-WIRE-DRIFT breaks on every attempt. DOC-NOTE FIXED answers his DEBT-9 complaint and he credits it; NO-PHOTO (the ijara shartnoma photo) and CHAT-1 UNCHANGED. 4★→2★, quiet type, does not post.

---

## 03-family-loans-12 — Aziza Tursunova · 1★ · posted: yes · en · day 4

**Still a passport for a notebook**

I came back at launch to check. Sign-in genuinely works now, support exists, and there is finally a Skip on the face scan - but Skip only appears after you have typed in your passport number, and the skipped tier shows you nothing: no debts, no chats, just Verify cards. My objection was never the scan UX, it is the deal. Let me write a name and an amount with no MyID and I will change this to five stars. The consent I am agreeing to is still English-only on the screen itself.

_EN:_ (written in English)

_Why this rating:_ The one churner who plausibly retries — she follows the product professionally and Skip shipping is exactly the kind of change her design channels would carry. NEW-SKIP-NEEDS-PASSPORT restates her objection instead of answering it (passport form still mandatory), FIT-GATE-2 gives the skipped tier zero ledger, FIT-01 still forbids a counterparty-free record, ONB-5 still shows English consent on-screen. 0% coverage by her own refusal → the iron law holds: 1★, and she posts the cohort's long structured review again.

---

## 03-family-loans-13 — Islom Yusupov · 2★ · posted: no · uz-Latn · day 4

**Sanasiz daftar**

Hamma yozuv «Nomaʼlum sana» ostida turardi. Yoʻlda ochsang tugma bir daqiqa aylanib keyin xato berardi. Sanasi yoʻq qarz daftarining menga keragi yoʻq. Oʻchirganman, qaytmayman.

_EN:_ "A notebook without dates" — Every record sat under Unknown date. On the road the button would spin for a minute and then error. A debt notebook without dates is no use to me. I deleted it and I am not coming back.

_Why this rating:_ Churned day 21 in July on ACT-1, and the ledger rules it UNCHANGED — the Activity ledger still shows every debt under "Unknown date". NET-N1, NET-01 and DUE-1 (his road-network attrition) all UNCHANGED too. Nothing that broke him was fixed, so he does not retry: 2★ off July, early, unposted.

---

## 03-family-loans-14 — Marina Tsoy · 2★ · posted: yes · ru · day 13

**Было пять звёзд**

Два долга записаны, оба подтверждены — за это держу две звезды, а не одну. Но приём оплаты сломан: зять отдаёт наличные, жмёт «оплатить» — ошибка. Каждый раз. Договор посмотреть тоже нельзя, та кнопка тоже с ошибкой. Напоминаний как не было, так и нет. Почините — верну пять.

_EN:_ "It was five stars" — Two debts recorded, both confirmed - that is why I keep two stars and not one. But taking a payment is broken: my son-in-law hands over the cash, taps pay - error. Every time. You cannot view the agreement either, that button errors too. Reminders still do not exist. Fix it and I will put five back.

_Why this rating:_ The cohort's other July 5★, and the same collapse: her three-a-month cash-confirm rhythm dies on NEW-PAY-WIRE-DRIFT. DEBT-10 FIXED finally puts the legal-evidence standing on her 75 mln of family loans — her named friction — but NEW-AGREEMENT-PROD-404 makes the document button error when her lawyer nephew asks to see it. DUE-1 and NO-PHOTO UNCHANGED. Decisive person, posts a bargaining review: 5★→2★.

---

## 03-family-loans-15 — Umid Rahmatov · 1★ · posted: yes · uz-Latn · day 2

**Roʻyxatdan oʻtmaganga yozib boʻlmaydi**

Amakimda tugmali telefon. Uni qoʻshib boʻlmaydi, qarzni ham yozib boʻlmaydi. Otamning 7 millioni uchun oʻrnatgandim — Notes ga yozib qoʻydim, ilovani oʻchirdim. Qarz daftari deydi-yu, daftarchalik ham ish bermaydi.

_EN:_ "You cannot write a debt to an unregistered person" — My uncle has a button phone. You cannot add him and you cannot write the debt. I installed it for my father's 7 million - I wrote it in Notes and deleted the app. It calls itself a debt notebook but does not even manage what a notebook does.

_Why this rating:_ FIT-01/DEBT-1 UNCHANGED — there is still no way to record against a person who is not a registered, verified user, and his uncle owns a Nokia. FIT-04 PARTIAL still offers no working invite for a button phone. 0% coverage, no standalone value anywhere in the ledger for him → the iron law holds: 1★, churned day 5 in July, posts a short early review.

---

## 03-family-loans-16 — Kamola Sattorova · 3★ · posted: yes · uz-Latn · day 22

**Takrorlash tugmasi qani**

Uchinchi va toʻrtinchi boʻlib pul berdim, har safar formani boshidan toʻldirdim — bir xil odam, bir xil summa. Izoh yozadigan joy chiqibdi, rahmat. Lekin takrorlash tugmasi haliyam yoʻq. Qoʻyilsa besh yulduz, vaʼda.

_EN:_ "Where is the repeat button" — I gave the third and fourth instalments and each time filled the form from scratch - same person, same amount. A note field appeared, thank you. But there is still no repeat button. Add it and it is five stars, I promise.

_Why this rating:_ Her use is creation-side (recording tranches, no repayments in-window), so she never hits NEW-PAY-WIRE-DRIFT. Her named 5★-blocker EFF-01 is UNCHANGED — the Period box now admits it is just a label, but the same form still gets retyped per tranche. DOC-NOTE FIXED gives her the note field she wanted; DUE-1 still leaves reminders to her pharmacy calendar. 3★ flat, and she posts exactly the bargain she stated in July.

---

## 03-family-loans-17 — Sanjar Qurbonov · 1★ · posted: no · uz-Latn · day 5

**+7 raqam kirolmaydi**

Pochchoyim Novosibirskda, raqami +7. Haliyam faqat +998 ekan. Yozishadigan odamim kirolmasa, ilovaning menga keragi yoʻq. Oʻshandayoq oʻchirganman, qaytganim yoʻq.

_EN:_ "A +7 number cannot get in" — My brother-in-law is in Novosibirsk and his number is +7. It is still +998 only. If the person I need to record with cannot get in, the app is no use to me. I deleted it back then and did not come back.

_Why this rating:_ ONB-10's +998-only phone entry is unruled by the ledger, so his migrant pochchoyi still cannot register at all; NEW-LOAN-UZS-ONLY and PAY-9-MULTICUR's CBU dependency would keep rouble repayments second-class even if he could. 0% coverage, MyID still refused, no standalone value → iron law: 1★. Deleted in July, does not retry, does not post.

---

## 03-family-loans-18 — Aigul Seitniyazova · 2★ · posted: yes · ru · day 17

**Делить научилось, платить — нет**

4 700 000 на троих теперь делится само, даже пишет, что доли отличаются на сум — за это спасибо. Но брат отмечает наличные — каждый раз ошибка, подтверждать мне по-прежнему нечего. И каракалпакского языка как не было, так и нет. Считаем в приложении, рассчитываемся в тетради.

_EN:_ "It learned to divide, not to pay" — 4,700,000 by three now divides itself and even says the shares differ by a som - thank you for that. But my brother marks the cash and gets an error every time, so there is still nothing for me to confirm. And Karakalpak still does not exist. We count in the app and settle in the notebook.

_Why this rating:_ SPLIT-1/2 FIXED is precisely her named monthly wall — the three-way dialysis split now just works and she credits it. But NEW-PAY-WIRE-DRIFT reproduces her July day-14 dead end from the same seat: her brother's cash recording errors, so she again has nothing to confirm (PAY-B1's fix starves). LOC-KAA and EFF-01 (monthly recurrence) UNCHANGED. 3★→2★, posts a fair, itemised review.

---

## 03-family-loans-19 — Muzaffar Toshpoʻlatov · 3★ · posted: no · uz-Cyrl · day 24

**Ҳужжат бор дейди, очилмайди**

Энди ҳар бир қарзда ҳуқуқий далил деган ёзув бор — июлда йўқ эди, менга айнан шу керак эди. Лекин шартномани кўриш тугмасини боссам хато чиқади, қоғозни қўлимга ололмайман. Тилхат расмини қўядиган жой ҳам ҳалиям йўқ. Ҳозирча сейфдаги қоғоз ишончлироқ.

_EN:_ "It says there is a document but it will not open" — Now every debt carries the legal-evidence line - it was not there in July and it was exactly what I asked for. But when I tap view the agreement an error comes up and I cannot get the paper into my hands. Still nowhere to attach a photo of the tilxat. For now the paper in the safe is more reliable.

_Why this rating:_ DEBT-10 FIXED puts the legal-evidence standing on his quda debt — his named July friction — but NEW-AGREEMENT-PROD-404/PROOF-DEPLOY makes the view/share/verify screens error on the live server, so the ex-militsiya man still cannot produce a paper (and NO-ECP means a lawyer would still shrug at it). NO-PHOTO keeps the tilxat in the safe. Up-pull neutralised: 3★ flat, and at his measured temperament he does not post.

---

_End of cohort 03 September wave. Machine-readable rows in `03-family-loans.tsv`; `prior_month_stars` joins 1:1 against the July TSV `month_stars`._
