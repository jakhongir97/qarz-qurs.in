# Cohort 05 — Household, ijara and utilities · App Store launch reviews (September 2026)

_222-persona synthetic App Store simulation · launch build 1.0.0 (50), released 2026-08-12 · same 18 personas as the 2026-07-31 run_

> **SYNTHETIC PRE-MORTEM — NOT REAL USER RESEARCH.** All reviews below are invented composites
> written against the verified change ledger. Nothing here may be quoted as user feedback.

The cohort's September story in one line: the split fix landed exactly where July predicted it would —
and `NEW-PAY-WIRE-DRIFT` took away the only loop that worked in July, because on the live server every
attempt to record a cash payment errors, in pairs and in groups. The recording half got better; the
settlement half died.

---

## 05-household-rent-01 — Nilufar Rahmonova · 2★ · posted: no · uz-Latn · day 26

**Boʻlish tuzaldi, toʻlov buzildi**

> 2 800 000 endi uchga oʻzi boʻlinadi, qizil yozuv yoʻq — shunisi yaxshi. Lekin Sevara naqd berganini yozmoqchi boʻlsa har safar xatolik chiqadi. Avval ishlardi-ku! Endi qarzni yozamiz, toʻlanganini yozolmaymiz. Gulbahor bilan uy egasi baribir tashqarida. Telegramdagi yozuv joyida qoladi.

_EN:_ "The 2 800 000 now splits three ways by itself, no red message — that part is good. But when Sevara tries to record the cash she handed over, an error comes up every time. It used to work! Now we record the debt but cannot record that it was paid. Gulbahor and the landlord are still outside. The Telegram pinned note stays."

_Why this rating:_ SPLIT-1/SPLIT-2 FIXED removed her named D3–D5 wall, but NEW-PAY-WIRE-DRIFT breaks the one settlement path her half-ledger had (Sevara records, she confirms) — a regression against her July 3★. FLOW-01 still gives the collector no receive action, FIT-01 keeps Gulbahor and Odil aka out, EFF-01 still retypes every month. 3★ → 2★.

---

## 05-household-rent-02 — Sevara Toshpoʻlatova · 2★ · posted: yes · uz-Latn · day 25

**Chek ishlamay qoldi**

> Shu ilova bizni "berdim/bermading" janjalidan qutqargan edi. Yangi versiyada "Naqd toʻlovni yozish" bossam xatolik. Necha kun urindim, har safar xato. Yana toʻlaganimni isbotlay olmayman. Iltimos tuzating, avvalgidek ishlasa 5 yulduz qoʻyaman.

_EN:_ "This app had saved us from the 'I gave it / no you didn't' fights. In the new version when I tap 'Record cash payment' — error. I tried for days, an error every time. Once again I cannot prove I paid. Please fix it, if it works like before I will give 5 stars."

_Why this rating:_ Her July 5★ rested entirely on the debtor-records-cash → creditor-confirms receipt. NEW-PAY-WIRE-DRIFT makes exactly that tap fail every time on the live server, so her February-fight scenario is back. EFF-01 and DUE-1 unchanged. A betrayed promoter posts. 5★ → 2★.

---

## 05-household-rent-03 — Gulbahor Ismoilova · 1★ · posted: yes · ru · day 8

**Паспорт ради тетрадки**

> Нилуфар уговорила попробовать ещё раз. Теперь хотя бы можно "пропустить" сканирование лица — но кнопка появляется только ПОСЛЕ того как введёшь паспорт. А без проверки всё равно ничего не открывается, одна заглушка "подтвердите MyID". Соглашение опять на английском. Удалила второй раз.

_EN:_ "Nilufar talked me into trying again. Now at least you can 'skip' the face scan — but the button only appears AFTER you have entered your passport. And without verification nothing opens anyway, just one 'verify with MyID' placeholder. The agreement is in English again. Deleted it a second time."

_Why this rating:_ Her named wall (ONB-4 dead shell) was FIXED and her flatmate nags, so she is the cohort's one retrier — and NEW-SKIP-NEEDS-PASSPORT plus FIT-GATE-2 (zero ledger without the scan) reproduce her objection exactly; ONB-5 keeps the tick-text English. 0% coverage, no standalone value → the iron 1★ holds.

---

## 05-household-rent-04 — Sardor Yoʻldoshev · 3★ · posted: no · uz-Latn · day 16

**Yarmi tuzalibdi**

> Endi izoh maydoni bor — svet, gaz, suvni alohida yozib qoʻydim, hujjatda ham chiqarkan. 592 000 ham endi uchga boʻlinadi. Lekin kvitansiya rasmini hali ham qoʻyib boʻlmaydi, akam +7 raqam bilan kirolmaydi, singlim toʻlovini yozsa xatolik chiqadi. Telegram guruhimiz oʻz joyida.

_EN:_ "There is a note field now — I wrote electricity, gas and water separately and it even shows on the document. 592 000 also splits three ways now. But you still cannot attach the receipt photo, my brother cannot get in with a +7 number, and when my sister records her payment it errors. Our Telegram group stays where it was."

_Why this rating:_ Two named walls FIXED (DOC-NOTE gives him the svet/gaz/suv breakdown, SPLIT-1 stops refusing 592 000/3) — cancelled by NEW-PAY-WIRE-DRIFT killing Dilnoza's repayment recording, while NO-PHOTO, ONB-10 (+7 Otabek) and FIT-01 (Bekzod's Redmi) stand. Flat at 3★.

---

## 05-household-rent-05 — Dilnoza Yoʻldosheva · 3★ · posted: no · uz-Latn · day 18

**Toʻladim, lekin qarzdor koʻrinaman**

> Akamga pulni qoʻliga berdim, ilovada yozay desam xatolik chiqadi. Ilovada hamon qarzdorman, vaholanki toʻlaganman. Telegramda hamma oldida yozilgandan koʻra baribir yaxshi, lekin sana hamon "Nomaʼlum sana".

_EN:_ "I handed my brother the money, but when I try to record it in the app an error comes up. In the app I still owe, even though I have paid. It is still better than being written about in Telegram in front of everyone, but the date still says 'Unknown date'."

_Why this rating:_ NEW-PAY-WIRE-DRIFT hits her D14 role directly — she was the side that records the cash, and now that tap errors, leaving her showing as a debtor after paying, which is the humiliation she came to escape. Privacy value keeps her using it; PUSH-LANG, ACT-1/ACT-2, EFF-01 unchanged. 4★ → 3★.

---

## 05-household-rent-06 — Rustam Gaynutdinov · 2★ · posted: no · ru · day 4

**Кнопки "получил" так и нет**

> Я арендодатель, деньги получаю я. Летом кнопки "получил" не было — и сейчас нет. Тетрадь надёжнее, в ней июнь не исчезает.

_EN:_ "I am a landlord, I am the one who receives the money. In the summer there was no 'received' button — and there still is not. The notebook is more reliable, June does not disappear from it."

_Why this rating:_ Churned day 24 in July over FLOW-01, and the ledger rules it PARTIAL in the wrong direction for him — the fix covers handing cash out as a loan, not receiving rent back. His exact wall stands, so he does not retry and rates the launch off July. EFF-01, FIT-01, ACT-2 unchanged. Flat at 2★.

---

## 05-household-rent-07 — Vadim Tsoy · 2★ · posted: yes · ru · day 21

**Клиент выпустили раньше сервера**

> Месяц на новой версии. Запись долга работает, подтверждение — нет: любая попытка записать оплату наличными падает с ошибкой, каждый раз, весь месяц. А двустороннее подтверждение было лучшей частью приложения. Кнопка "посмотреть соглашение" — тоже ошибка. Похоже, приложение собрано под бэкенд, который ещё не задеплоили. Остальное как было: аренда 3 500 000 каждый месяц с нуля, перевод по Uzcard по-прежнему надо выдавать за наличные, пуши на английском, в активности "Неизвестная дата", офлайна нет. Было 4 звезды, стало 2.

_EN:_ "A month on the new version. Recording a debt works, confirming does not: any attempt to record a cash payment fails with an error, every time, all month — and two-sided confirmation was the best part of the app. The 'view agreement' button also errors. Looks like the app was built against a backend that has not been deployed yet. The rest is as it was: the 3 500 000 rent from scratch every month, the Uzcard transfer still passed off as cash, pushes in English, 'Unknown date' in Activity, no offline. It was 4 stars, now it is 2."

_Why this rating:_ NEW-PAY-WIRE-DRIFT breaks the flow he called "лучшая часть приложения", and NEW-AGREEMENT-PROD-404 errors the new proof screen he would otherwise have credited; as a backend developer he names the client/server skew precisely. EFF-01, PAY-20, PUSH-LANG, ACT-1, NET-01 all unchanged. The cohort's long rant. 4★ → 2★.

---

## 05-household-rent-08 — Jamshid Ochilov · 4★ · posted: yes · uz-Latn · day 10

**Boʻlish endi ideal**

> Yangilanishda 137 000 ham uchga boʻlinadi, qoldiqni oʻzi taqsimlab beradi — zoʻr ish. Lekin naqd berilganini yozish endi xatolik beradi, baribir telegramda "berdim" deymiz. Sherzod koʻchib ketgan, hamon guruhdan oʻchirolmaymiz, nomini ham oʻzgartirib boʻlmaydi 😅 iPhone 12 da tez ishlaydi.

_EN:_ "In the update even 137 000 splits three ways, it distributes the remainder itself — great work. But recording handed-over cash now gives an error, so we still say 'I gave it' in Telegram. Sherzod moved out and we still cannot remove him from the group, and you cannot rename it either. Works fast on an iPhone 12."

_Why this rating:_ SPLIT-1 FIXED was in his named frictions and lands squarely on the kitchen fund; group settlement was already dead for him in July (PAY-B1), so NEW-PAY-WIRE-DRIFT changes the error, not the outcome — Telegram still closes the loop. GRP-1 and NET-1 unchanged. Full coverage keeps him the cohort's happiest user. Flat at 4★.

---

## 05-household-rent-09 — Shohrux Nurmatov · 1★ · posted: no · uz-Latn · day 2

**Android yoʻq**

> Pochcham Samsungda, ilova faqat iPhone uchun. Bir oʻzim uchun boʻsh ilova nimaga kerak. Yozda oʻchirganman, fikrim oʻzgargani yoʻq.

_EN:_ "My brother-in-law is on a Samsung, the app is iPhone-only. What do I need an empty app for, just for myself. I deleted it in the summer and my opinion has not changed."

_Why this rating:_ iOS-only is not a ledger ruling and FIT-01/DEBT-1 are UNCHANGED, so his single counterparty (Aliqul, Samsung A24) is as unreachable as in July. 0% coverage, no standalone value in the ledger → 1★ iron law. Churned; rates off July, day 2.

---

## 05-household-rent-10 — Farrux Sharipov · 1★ · posted: no · uz-Latn · day 3

**Oʻrnatish yetarli emas**

> Akam ilovani oʻrnatgan, lekin yuz skaneridan oʻtolmagan. Tasdiqlanmaguncha qarz ham yozilmaydi. Omborxona devori ishlayapti, ilova emas.

_EN:_ "My brother installed the app but could not pass the face scan. Until he is verified no debt can be recorded either. The shed wall works; the app does not."

_Why this rating:_ His wall was Anvar's terminal MyID failure, and FIT-01 is UNCHANGED — a debt still counts nowhere until the other side passes the scan and accepts, which Anvar's worn iPhone 8 camera can never do. DEBT-3/ONB-15/FIT-SUPPORT being FIXED does not unlock the ledger, so no retry. Flat at 1★.

---

## 05-household-rent-11 — Malika Yusupova · 3★ · posted: no · uz-Latn · day 24

**Yozuv bor, toʻlov yoʻq**

> Nozima bilan yana yozyapmiz, hammasi tez. Lekin oy oxiri hisob-kitobda toʻlovni yozish xatolik beradi — qarz ochiq osilib qolaverdi. 5-sanani hamon hech kim eslatmaydi, "oʻtgan oydagidek" tugmasi ham yoʻq. Tuzatishsa yana 4-5 yulduz.

_EN:_ "Nozima and I are recording again, everything is fast. But at month-end settling up, recording the payment gives an error — the debt just hangs open. Still nobody reminds you of the 5th, and there is still no 'same as last month' button. If they fix it, 4-5 stars again."

_Why this rating:_ Her alternating-months model ends every cycle in a settle-up, and NEW-PAY-WIRE-DRIFT errors that exact step, leaving the month open. EFF-01 (her named five-star condition), DUE-1 and NET-N1 unchanged. Best-case pair coverage keeps her aboard. 4★ → 3★.

---

## 05-household-rent-12 — Ozoda Qodirova · 2★ · posted: no · uz-Latn · day 3

**Oila uchun emas**

> Er-xotin orasida "qarz" deb yozishning oʻzi janjal chiqaradi. Oʻzim yozib, oʻzim qabul qilishim kerak edi. Yozda oʻchirganman, qaytmayman.

_EN:_ "Between husband and wife, just writing the word 'debt' starts an argument. I had to record it and then accept it myself. I deleted it in the summer and I am not coming back."

_Why this rating:_ She churned over register, not mechanics — the ledger offers no lighter mode, and NEW-HANDSHAKE confirms the accept-your-own-IOU choreography she found absurd is still the design. DOC-NOTE (her DEBT-9) is FIXED but she never hears of it. No retry; flat at 2★, rated off July.

---

## 05-household-rent-13 — Ulugʻbek Mamadaliyev · 1★ · posted: yes · uz-Latn · day 2

**Android qani?**

> Akalarim Redmi bilan Infinixda. iPhone boʻlmagan odamga bu ilova yoʻq narsa. Bitta oʻzimga daftar ham yetadi.

_EN:_ "My brothers are on a Redmi and an Infinix. For someone without an iPhone this app does not exist. For me alone a notebook is enough."

_Why this rating:_ Both counterparties are on Android and FIT-01/DEBT-1 are UNCHANGED; the improved phone-only tier (FIT-GATE-2) still contains not one som of ledger, so nothing gives him standalone value. 0% coverage → 1★ iron law. Churned day 9 in July; rates the launch off that, day 2.

---

## 05-household-rent-14 — Zulfiya Ergasheva · 1★ · posted: no · uz-Cyrl · day 4

**Камерам ўтказмади**

> Юз сканеридан беш марта ўтолмадим, телефоним эски. Тасдиқланмасанг ичида ҳеч нарса йўқ экан. Ўғлим ўчириб ташлаган, қайта ўрнатмадик.

_EN:_ "I failed the face scan five times, my phone is old. If you are not verified there is nothing inside, it turns out. My son deleted it and we did not reinstall."

_Why this rating:_ Her named ONB-15/FIT-SUPPORT are FIXED, but a working support link does not repair a scratched 7 MP camera — the scan itself still gates the entire ledger (FIT-GATE-1/2 PARTIAL, still zero money surfaces). 0% coverage, no standalone value → 1★ iron law; no retry.

---

## 05-household-rent-15 — Doniyor Rasulov · 2★ · posted: no · uz-Cyrl · day 20

**Тўловни ёзиб бўлмайди**

> Санжар сентябр ижарасини нақд берди, ёзай деса хатолик чиқади — илова ҳамон "қарздор" деб турибди. Бир пайтлар нотўғри ёзилган 19 000 000 ни ҳам ўчириб бўлмайди. Дўкон пастида интернет йўқ, у ерда умуман очилмайди. Дафтар ишончлироқ.

_EN:_ "Sanjar handed over the September rent in cash; when he tries to record it an error comes up — the app still shows him owing. The 19 000 000 typed wrong back then still cannot be deleted either. There is no internet under the shop and it does not open there at all. The pad is more reliable."

_Why this rating:_ NEW-PAY-WIRE-DRIFT removes the tenant-records / landlord-confirms loop that carried his July 3★; EDIT-1 (the immortal 19 000 000) and NET-01/NET-N2 (the stockroom) are unchanged. DOC-NOTE would please him, but a rent ledger that cannot mark rent paid loses the shop. 3★ → 2★.

---

## 05-household-rent-16 — Nodirabegim Otajonova · 3★ · posted: yes · uz-Latn · day 12

**Nihoyat boʻlinadi!**

> Oshxona pulini ilovaga qaytardik — 137 000 ham, 205 000 ham endi uchga boʻlinadi, qoldiqni oʻzi hisoblaydi. Shuning uchun bir yulduz qoʻshdim. Lekin naqd berilganini yozish xatolik beradi, Feruza tasdiqlolmaydi — hisob-kitob yana telegramda.

_EN:_ "We brought the kitchen money back to the app — both 137 000 and 205 000 now split three ways, it works out the remainder itself. That is why I added a star. But recording handed-over cash gives an error and Feruza cannot confirm — settling up is back in Telegram."

_Why this rating:_ The cohort's only riser: SPLIT-1/2/3 FIXED was her dominant named wall (the kitchen fund), and it now just works, pulling those transactions back into the app. NEW-PAY-WIRE-DRIFT keeps settlement in Telegram and Shahnoza (refused MyID) stays out. 2★ → 3★; mild delight posts.

---

## 05-household-rent-17 — Ayjamal Qalliyeva · 1★ · posted: yes · uz-Cyrl · day 3

**Мен учун эмас**

> Қорақалпоқча йўқ, лотинчани ўқий олмайман, русчаси ҳам қийин. Паспортим эски — киргизмади. Сув пулини дарвоза олдида гаплашиб бўламиз, шуниси осон.

_EN:_ "There is no Karakalpak, I cannot read the Latin script, and the Russian is hard too. My passport is old — it would not let me in. We settle the water money talking at the gate, that is easier."

_Why this rating:_ LOC-KAA and LOC-CYR are UNCHANGED, her non-biometric passport still fails the verification session, and even the improved skip tier sits behind the passport form and holds zero ledger (FIT-GATE-2). 0% coverage, no standalone value → 1★ iron law; churned day 3 in July, rates off that.

---

## 05-household-rent-18 — Aziza Xolmatova · 2★ · posted: no · ru · day 19

**Теперь и "наличные" не записать**

> Раньше приходилось врать, что перевод по Click — это наличные. Теперь нельзя даже это: кнопка оплаты каждый раз выдаёт ошибку. Долг записан, а погасить его в приложении невозможно. История по-прежнему исчезает, всё под "Неизвестной датой". Черновик остался черновиком.

_EN:_ "Before, I had to pretend a Click transfer was cash. Now not even that: the pay button throws an error every time. The debt is recorded but paying it off in the app is impossible. History still disappears, everything under 'Unknown date'. The draft has stayed a draft."

_Why this rating:_ PAY-20/PAY-9-MULTICUR stays PARTIAL in the way that matters to her — cash is still the only method for a household that settles by card — and NEW-PAY-WIRE-DRIFT now blocks even that workaround, so the sisters' ledger cannot close a month at all. ACT-1/ACT-2, DUE-1, FLOW-01 unchanged. 3★ → 2★.
