# Cohort 02 — Doʻkon nasiya daftar · App Store rating sim (launch build 50, 2026-08-12)

_Synthetic pre-mortem — the same 19 fictional personas as the 2026-07-31 run, re-rated against the verified change ledger. Not real user research._

Cohort verdict in one line: the three walls that decided July — FIT-01 (the customer must register + MyID + accept), FLOW-01 (the shop can never record cash it receives), ACT-1 (an undated ledger) — are all UNCHANGED, so nobody who churned came back; and the one loop that had survived (two-sided cash settlement) is broken on the launch build by NEW-PAY-WIRE-DRIFT, which pulled all four narrow-ledger survivors down.

---

## 02-dokon-daftar-01 — Ravshan Qurbonov · 1★ · posted: yes · uz-Latn · day 3

**Do'konga to'g'ri kelmaydi**

> 3 hafta sinab ko'rganman. 90 ta mijozimdan 4 tasi o'rnatdi, qolgani do'kon uchun pasport skaner qilmayman deydi. Pulni o'zim olsam ham yozolmayman, mijoz yozishi kerak. Hamma yozuv "Noma'lum sana" ostida turadi. Daftarim stol tagida, o'sha ishlaydi.

_EN:_ **Not right for a shop** — I tried it for three weeks. Of my 90 customers 4 installed it, the rest will not scan a passport for a shop. Even when I take the money I cannot record it, the customer has to. Every entry sits under Unknown date. My daftar is under the counter and it works.

_Why this rating:_ Churned day 19 in July at 1★ and does not retry. His walls — FIT-01 (UNCHANGED), FLOW-01 receive-cash (still only PARTIAL, and only for cash loans he would hand out, not nasiya goods), ACT-1 (UNCHANGED "Unknown date") — all stand, so the July iron law holds at 1★.

---

## 02-dokon-daftar-02 — Muhabbat Ergasheva · 1★ · posted: no · uz-Latn · day 4

**Do'konga yaramaydi**

> Nasiya yozish uchun mijoz o'zi ro'yxatdan o'tib, MyID qilib, har bir yozuvni tasdiqlashi kerak ekan. 60 ta qo'shnimni bunga ko'ndira olmayman. Smena pulini ham guruhda tasdiqlab bo'lmagan edi. Telegram va qog'oz qulayroq.

_EN:_ **No use for a shop** — To write a nasiya line the customer must register, do MyID and confirm every entry themselves. I cannot talk 60 neighbours into that. The shift cash could not be confirmed in a group either. Telegram and paper are easier.

_Why this rating:_ Churned day 14 at 1★, does not retry. PAY-B1 is nominally FIXED but the recording side rides the Pay call that NEW-PAY-WIRE-DRIFT breaks on production, so even a retry would have reproduced her group-cash failure; her real wall, customers-in-a-shared-ledger, is FIT-01/GRP-1 and both are UNCHANGED. Stays 1★.

---

## 02-dokon-daftar-03 — Sherzod Qodirov · 2★ · posted: no · uz-Latn · day 5

**smena uchun yaxshi edi**

> pul topshirishni ikkalamiz tasdiqlashimiz zo'r edi, shunisi yoqqan. lekin do'kon nasiyasiga to'g'ri kelmaydi — mijoz o'zi yozib o'zi tasdiqlashi kerak. xo'jayin daftarga qaytdi, men ham o'chirganman.

_EN:_ **it was good for the shift** — Both of us confirming the shift cash was great, I liked that part. But it does not suit shop nasiya — the customer has to record and confirm everything themselves. The boss went back to paper, I deleted it too.

_Why this rating:_ Uninstalled day 24 in July; the boss did not return so neither does he. Rates the launch off his July experience: the pair handover was real value (his day-5 first value), FLOW-01/PAY-B1 walls unchanged. Flat at his July 2★.

---

## 02-dokon-daftar-04 — Viktor Kim · 2★ · posted: yes · ru · day 14

**Оплату сломали**

> Вёл три счёта, в целом работало. После релиза клиент нажимает «оплатить» — ошибка, и так каждый раз, оплату записать нельзя вообще. Заметку к долгу наконец добавили, это плюс. Но продавец по-прежнему не может сам отметить полученные наличные. Вернул всё в Excel, жду обновления.

_EN:_ **They broke payments** — I was keeping three accounts and it more or less worked. After the release a customer taps pay and gets an error, every single time — a payment cannot be recorded at all. They finally added a note field on a debt, that is a plus. But the seller still cannot mark cash he received himself. Moved everything back to Excel, waiting for an update.

_Why this rating:_ Still-active user who got the launch build as an update. NEW-PAY-WIRE-DRIFT kills settlement on his three remaining accounts; DOC-NOTE (FIXED) gives him the note field he asked for in July, which he credits. FLOW-01 receive-cash and FIT-01 unchanged. The win and the regression offset: flat at 2★, but the review content shifts from "wrong logic" to "broken payments".

---

## 02-dokon-daftar-05 — Rimma Yunusova · 1★ · posted: no · ru · day 2

**Не для моего магазина**

> Мои покупатели — пенсионеры с кнопочными телефонами. Приложение требует, чтобы должник сам зарегистрировался по паспорту и подтверждал каждую запись. Ни одного реального долга записать не смогла. В тетради хотя бы дата есть всегда.

_EN:_ **Not for my shop** — My customers are pensioners with button phones. The app requires the debtor to register with a passport and confirm every entry themselves. I could not record a single real debt. In a notebook there is at least always a date.

_Why this rating:_ Churned day 11 at 1★, zero of her pensioner customers can ever be counterparties — FIT-01 UNCHANGED is the whole story, ACT-1 UNCHANGED seconds it. No ruling touches her. 1★.

---

## 02-dokon-daftar-06 — Firuza Berdiyeva · 2★ · posted: no · uz-Latn · day 25

**Ikki kishi uchun yaxshi edi**

> Opam va maktabdagi o'qituvchi bilan ishlatardim. Endi nima olganini yozadigan joy qo'shilibdi, yaxshi bo'libdi. Lekin 5-sanada o'qituvchi to'lovni yozmoqchi edi — xato chiqaverdi, bo'lmadi. Do'konga esa baribir emas, 55 mijozimdan bittasi ilovada.

_EN:_ **It was good for two people** — I was using it with my sister and the schoolteacher. Now there is a place to write what was bought, that is an improvement. But on the 5th the teacher tried to record her payment and it kept giving an error. For the shop it is still nothing — one of my 55 customers is on the app.

_Why this rating:_ Marginal active who kept the launch build. DOC-NOTE (FIXED) answers her July "nowhere to write what was taken"; NEW-PAY-WIRE-DRIFT breaks the teacher's monthly settlement on Sept 5 (day 24). One named win, one new break, FIT-01 unchanged — flat at 2★.

---

## 02-dokon-daftar-07 — Bahodir Rahmatov · 1★ · posted: yes · uz-Cyrl · day 2

**Кира олмадим**

> Паспортимни ҳам, юзимни ҳам скандан ўтказдим, барибир бўлмади. «Ёрдам хизматига мурожаат қилинг» дейди — қаерга? Битта ҳам қарз ёзолмадим. Қишлоқ дўкони учун эмас бу.

_EN:_ **Could not get in** — I ran my passport and my face through the scanner and it still did not work. It says contact support — where exactly? I could not record a single debt. This is not for a village shop.

_Why this rating:_ MyID failed in July (plastic-ID format, six face-scan failures on an iPhone 8 under fluorescent light) and he churned day 6; he does not retry, so the FIXED support route (ONB-15/FIT-SUPPORT) and skippable scan never reach him — and even a skip would land him in the FIT-GATE-2 tier with zero ledger. 0% coverage → 1★.

---

## 02-dokon-daftar-08 — Zulfiya Oʻrinboyeva · 1★ · posted: no · uz-Latn · day 3

**ishlatolmadim**

> kod bilan ovora bo'ldim, yuz skaneri olti marta o'tmadi. qishloqda internet sekin, ilova internetsiz hech narsa ko'rsatmaydi. mijozlarim hosildan keyin to'laydi, ularga ilova kerak emas. daftarim yetadi.

_EN:_ **could not use it** — I struggled with the code, the face scan failed six times. The internet is slow in the village and the app shows nothing without internet. My customers pay after the harvest, they do not need an app. My daftar is enough.

_Why this rating:_ Her top friction ONB-11 (the OTP restart trap) is genuinely FIXED, but she churned day 4 and told her nephew it does not work here; even a nagged retry ends at the same face scan on 3G (NET-N1 UNCHANGED) or in the no-ledger skip tier (FIT-GATE-2), against 0% counterparty coverage. Iron law: 1★.

---

## 02-dokon-daftar-09 — Otabek Sattorov · 2★ · posted: no · uz-Latn · day 4

**Yoshlar bilan ishlaydi, navbatda emas**

> 6 ta talabam bilan ishlagan, bitta janjalni ham to'xtatgan — shunisi rost. Lekin navbat turganda har yozuvga mijozning tasdig'ini kutib bo'lmaydi. Eslatma ham yo'q, muddat kelganda telefon jim turadi. Ikkita daftar yuritib bo'lmaydi.

_EN:_ **Works with the young, not with a queue** — It worked with my six student customers and even stopped one argument — that much is true. But with a queue standing there you cannot wait for the customer to confirm every entry. There is no reminder either, the phone stays silent when a date comes. You cannot run two ledgers.

_Why this rating:_ Churned day 21 at 2★ and does not retry. His walls — FIT-01, FLOW-01 at the counter, EFF-01 retyping, DUE-1 dead due dates — are all UNCHANGED in the ledger. Flat 2★ off the July experience.

---

## 02-dokon-daftar-10 — Nigora Toʻxtasinova · 2★ · posted: yes · uz-Latn · day 9

**To'lov yozish ishlamay qoldi**

> 4 ta katta hisobim uchun rostdan foydasi bor edi, "men to'lagandim" degan gap yo'qolgan edi. 20-sanada to'rttasi ham to'lovni yozolmadi — har safar xato chiqadi. Pulni men olsam ham yozish mijozda edi, endi u ham ishlamayapti. Tuzatilguncha daftarga qaytdim.

_EN:_ **Recording payments stopped working** — It was genuinely useful for my four big accounts, the "but I already paid you" talk was gone. On the 20th none of the four could record their payment — it throws an error every time. Recording was already on the debtor even though I take the money, and now even that does not work. Back to the daftar until they fix it.

_Why this rating:_ July 3★ → 2★, attributable to NEW-PAY-WIRE-DRIFT: her four UzAuto households hit the broken Pay call on the Aug 20 payday (day 8-9). FLOW-01 receive-cash, ACT-1 and the no-history-after-settle complaint (ACT-2) remain. Down one star.

---

## 02-dokon-daftar-11 — Anvar Mamajonov · 1★ · posted: no · uz-Cyrl · day 5

**Юз сканери шартми?**

> Дўкон дастурига нега юзимни сканер қилишим керак? Мен рози эмасман. Ёзувлари ҳам лотинча, мен кириллда ўқийман. Бизнинг ёшдагиларга мос эмас.

_EN:_ **Is the face scan mandatory?** — Why must I scan my face for a shop program? I do not agree to that. The text is in Latin too and I read Cyrillic. Not right for people our age.

_Why this rating:_ Refused the face scan on day 2 in July; his son removed the app. Skip-for-now would technically admit him past the scan, but FIT-GATE-2 leaves the phone-only tier with not one som of ledger, and LOC-CYR is UNCHANGED — no standalone value at 0% coverage, so the iron law keeps him at 1★.

---

## 02-dokon-daftar-12 — Shahzoda Ismoilova · 1★ · posted: yes · uz-Latn · day 2

**Ishonch yo'q**

> Qo'shnimning 40 ming so'mlik nonini "huquqiy dalil" qilib yozadigan dastur menga kerak emas. Hech kim mendan so'ramagan edi, tushuntirish ham yo'q edi. O'chirganman, qaytmayman.

_EN:_ **No trust** — I do not need a program that files my neighbour's 40,000-som loaf of bread as legal evidence. Nobody asked me and nothing explained it. I deleted it and I am not coming back.

_Why this rating:_ July's loudest detractor, churned day 13. DEBT-10's fix (the create form now discloses legal-evidence mode up front) is exactly her "nobody asked" complaint — but she does not retry, and her deeper who-sees-the-turnover worry is answered nowhere. Rates the launch off July: 1★, posted early and sharp.

---

## 02-dokon-daftar-13 — Ulugʻbek Boymurodov · 1★ · posted: yes · uz-Latn · day 3

**Asosiy savolga javob yo'q**

> Davlat ID orqali kirishni talab qiladi. Do'konimning nasiya aylanmasi kimningdir serverida pasportimga bog'lanib turishini xohlamayman. Bu ma'lumotni kim ko'radi — bir og'iz javob yo'q, shartnomasi esa inglizcha. O'rnatdim, ko'rdim, o'chirdim.

_EN:_ **The main question has no answer** — It demands signing in through the state e-ID. I do not want my shop's credit turnover sitting on someone's server tied to my passport. Who sees this data — not one word of an answer, and the agreement is in English. Installed, looked, deleted.

_Why this rating:_ Refused on principle in July. NEW-SKIP-NEEDS-PASSPORT is his persona verbatim: Skip appears only after the passport number is handed over, so his objection is untouched; ONB-5 is only PARTIAL (the binding text is still English). 0% coverage, no standalone value: 1★.

---

## 02-dokon-daftar-14 — Nodira Jumayeva · 2★ · posted: no · uz-Latn · day 10

**Juma hisob-kitobi ham buzildi**

> Yagona foydasi non yetkazuvchim bilan juma kungi hisob-kitob edi — ikkalamiz tasdiqlardik. Yangilanishdan keyin to'lovni yozsam xato beradi; ikki juma o'tdi, yozolmadik. Mijozlar uchun esa baribir yaramaydi, hech kim o'rnatmaydi. Tuzatishsa qaytaman.

_EN:_ **Even the Friday settlement broke** — The one real use was settling with my bread supplier on Fridays — both of us would confirm. After the update recording the payment gives an error; two Fridays have passed and we could not write it. For customers it was never any use anyway, nobody installs it. If they fix it I will come back.

_Why this rating:_ July 3★ → 2★ on NEW-PAY-WIRE-DRIFT: she is the payer in her one working relationship, and Pay fails on both post-launch Fridays. DEBT-13 (the supplier still never confirms the declared delivery amount) and EFF-01 (no repeat-last) remain from July. Down one star, does not post — she waits.

---

## 02-dokon-daftar-15 — Farrux Matyoqubov · 1★ · posted: yes · uz-Latn · day 3

**Xatoni tuzatib bo'lmaydi**

> 150 mingni adashib 1,5 million deb yozganman, ukam tasdiqlagan — tuzatish yo'q, o'chirish yo'q. Hamma yozuv "Noma'lum sana" ostida turadi. Daftarda har satrning sanasi bor, shuning uchun daftar qoladi.

_EN:_ **A mistake cannot be fixed** — I mistyped 150 thousand as 1.5 million, my brother accepted it — there is no edit and no delete. Every entry sits under Unknown date. In a daftar every line has a date, so the daftar stays.

_Why this rating:_ Churned day 15 at 1★. EDIT-1 is not in the change ledger (unchanged), ACT-1 UNCHANGED; the new Forgive button that could have waved his wrong debt away 404s on production anyway (NEW-FORGIVE-PROD-404), and he never retried to find it. 1★.

---

## 02-dokon-daftar-16 — Yorqinoy Xolmatova · 1★ · posted: no · uz-Cyrl · day 4

**Уддалай олмадим**

> Қизим ўрнатиб берган эди. Юзимни суратга олар экан, қўрқиб тўхтатдим. Ҳарфларни катталаштирса бўларкан, шуниси яхши экан. Лекин 31 қўшнимнинг насияси дафтарда, шу осонроқ.

_EN:_ **I could not manage it** — My daughter installed it for me. When I heard it would photograph my face I got scared and stopped. You can make the letters bigger, that part is good. But my 31 neighbours' credit is in the notebook and that is easier.

_Why this rating:_ Never attempted MyID and does not retry. A11Y-SIZE (FIXED, and her one compliment) sits behind a gate she will not pass; the skip tier still requires the passport form and contains no ledger (NEW-SKIP-NEEDS-PASSPORT, FIT-GATE-2). 0% coverage → 1★.

---

## 02-dokon-daftar-17 — Doniyor Xolboyev · 2★ · posted: yes · uz-Latn · day 6

**To'lov ishlamayapti, tuzatinglar**

> Optovikchilarim bilan bir oyda 22 marta hisob-kitob qilganman, 5 yulduzga arziydigan ish edi. Yangi versiyada naqd to'lovni yozsam har safar xato beradi, uch kun urindim. Qarz yozish ishlaydi, to'lash ishlamaydi — savdogar uchun eng kerakli joyi shu edi. Tezroq tuzatinglar, yulduzlarni qaytaraman.

_EN:_ **Payment does not work, fix it** — I settled 22 times in a month with my wholesalers, it deserved 5 stars. In the new version recording a cash payment throws an error every single time, I tried for three days. Writing the debt works, paying it does not — and for a trader that was the whole point. Fix it quickly and I will give the stars back.

_Why this rating:_ The cohort's only July 5★, and the steepest attributable fall: he is always the payer, so NEW-PAY-WIRE-DRIFT breaks all 22 of his monthly settlements on the launch build against production. Debt recording, the searchable currency list (his July DEBT-16 gripe, now fixed) and his records survive, which is why 2★ and not 1★ — an advocate turned urgent bug reporter.

---

## 02-dokon-daftar-18 — Shohruh Nazirov · 2★ · posted: yes · uz-Latn · day 9

**20-sanada sharmanda bo'ldim**

> Avval 12 mijozim ilovada edi, 20-sanada ikki daqiqada hammasini tasdiqlab chiqardim. Bu safar navbatda turib 9 tasi to'lov yozmoqchi bo'ldi — hammasida xato. Mijoz oldida noqulay. Pulni qo'limga olganimda o'zim yozishni ham so'ragandim, u ham hali yo'q. Ishlaganida 4 bergandim, hozir 2.

_EN:_ **The 20th was an embarrassment** — Before, my 12 customers were in the app and on the 20th I confirmed everything in two minutes. This time nine of them stood in the queue trying to record their payment — an error on every one. Awkward in front of customers. I had also asked to record cash I receive myself — still nothing. When it worked I gave 4, now 2.

_Why this rating:_ July 4★ → 2★ on NEW-PAY-WIRE-DRIFT: his nine-settlements-in-two-minutes payday loop failed publicly at the counter on Aug 20. His single named ask — creditor records received cash (FLOW-01) — moved only for hand-out cash loans, which do not fit goods nasiya, so it reads as unmoved to him. Growth of his 12 installed counterparties stalls (kept at 12).

---

## 02-dokon-daftar-19 — Polat Reymov · 1★ · posted: yes · ru · day 4

**Не для маленького магазина**

> Из 58 клиентов приложение поставил один, и тот долг так и не подтвердил. Никто не будет сканировать лицо ради 30 тысяч сумов за муку. Каракалпакского языка нет. Запись должна занимать три секунды — здесь нужны два человека и два телефона.

_EN:_ **Not for a small shop** — Out of 58 customers one installed the app and even he never confirmed the debt. Nobody will scan their face over 30 thousand som of flour. There is no Karakalpak language. An entry has to take three seconds — here you need two people and two phones.

_Why this rating:_ Churned day 9 at 1★ without first value. FIT-01 and his micro-amount economics are UNCHANGED, LOC-KAA is UNCHANGED (no Karakalpak anywhere), and the accept-route improvements (PAIR-BUBBLE, named pushes) never reach a man who left and whose one counterparty declined notifications. 1★.
