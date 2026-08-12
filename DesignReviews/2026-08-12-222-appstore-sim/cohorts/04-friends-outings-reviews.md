# Cohort 04 — Friends, cafes, osh and trips · App Store launch reviews (September 2026)

**Same 18 personas as the 2026-07-31 run · Qarz-Qurs 1.0.0 (build 50), launched 2026-08-12 · ratings against the verified change ledger.**

The cohort-shaping fact of the launch window: `NEW-PAY-WIRE-DRIFT` — the Pay call fails against the live server in pairs and in groups, so the 1:1 settle loop that earned this cohort's only 4★ and 5★ in July is dead in the shipping build, while the fixes that landed (splits, direction, people search, sign-in) all sit on the *recording* side.

---

## 04-friends-outings-01 — Sarvarbek Toshmatov · 2★ · posted: yes · uz-Latn · day 16

**Yozadi, yopolmaydi**

> endi 100 mingni 3 ga bo'lsa xato bermaydi, buni tuzatishibdi. lekin do'stim osh puliga naqd berdi — olganimni o'zim yozolmayman, u "to'lash"ni bossa xatolik chiqadi. har safar. qarz ro'yxati faqat o'sib boradi, yopib bo'lmaydi. eslatma yo'q, xabar yozib bo'lmaydi. yana Telegram

_EN:_ **Records, cannot close** — Now even 100k by 3 splits without an error, they fixed that. But my friend gave me cash for the osh - I cannot record receiving it, and when he taps Pay it errors. Every time. The debt list only grows and cannot be closed. Still no reminders, still no messages. Telegram again.

_Why this rating:_ SPLIT-1/SPLIT-2 FIXED (his named D16 pain) is real but his #1 wall FLOW-01 is UNCHANGED (creditor still cannot record received cash) and NEW-PAY-WIRE-DRIFT breaks even the payer-side workaround he used in July; EFF-03/CHAT-1/ACT-1 UNCHANGED. Flat at 2★.

---

## 04-friends-outings-02 — Dilnoza Raximova · 2★ · posted: no · uz-Latn · day 18

**To'lab bo'lmayapti**

> yozish oson, qabul qilish ham ishladi, bildirishnoma ekrani endi tushuntirib beradi. lekin kamilaga 30 mingni qaytarib yozmoqchi bo'ldik — har safar xatolik. to'laganman, ro'yxatda esa qarzim turibdi. iyulda shu joyi ishlardi, endi yo'q

_EN:_ **Cannot pay it back** — Recording is easy and accepting worked this time - the notifications screen actually explains itself now. But when I paid Kamila back her 30,000 and we tried to record it, it errors every time. I paid, yet my debt sits on the list. In July this exact part worked; now it does not.

_Why this rating:_ ONB-8 FIXED (her July trap) means her share is never stranded this time — but her July 3★ was carried by the pair settle loop, and NEW-PAY-WIRE-DRIFT kills exactly that. Down 3→2, attributable to the wire drift.

---

## 04-friends-outings-03 — Jasurbek Abdullayev · 1★ · posted: yes · uz-Latn · day 2

**Pulni yo'qotadi**

> bundle qildim, bir do'stim hali qabul qilmagan ekan — 65 mingi indamay menga tushdi, ogohlantirish yo'q, orqaga qaytarish yo'q. summani xato yozsang tahrirlash ham yo'q. pul bilan ishlaydigan ilovada bunday bo'lmaydi. o'zimga telegram bot yozib oldim, o'sha ishlayapti

_EN:_ **It loses money** — I made a bundle and one friend had not accepted - his 65,000 silently landed on me, no warning, no undo. Mistype an amount and there is no edit either. In a money app this cannot happen. I wrote myself a Telegram bot and that is what works.

_Why this rating:_ Churned D27 in July and does not retry: BUNDLE-1 only PARTIAL (the never-accepter is still silently eaten and the finalize warning still names nobody), EDIT-1 not in the ledger at all, ACT-1 UNCHANGED. Rates the launch off his July loss. 1★, day 2.

---

## 04-friends-outings-04 — Kamila Yigitaliyeva · 3★ · posted: yes · uz-Latn · day 21

**To'lash tugmasi xato beradi**

> qancha qarzim borligi bitta raqamda ko'rinib turadi, menga aynan shu kerak. kirish ham endi oson, sms rostdan keladi. lekin sarvarbekka pulni berib yozmoqchi bo'lsak — xatolik, har safar. to'laganman, qarz esa ro'yxatdan o'chmayapti. iPhone 8 da ishlaydi, sekinroq. to'lashni tuzatsalar 5 qo'yaman

_EN:_ **The pay button gives an error** — What I owe shows as one number and that is exactly what I need, and sign-in with a real SMS is easy now. But when I handed Sarvarbek the money and we tried to record it - an error, every time. I paid, yet the debt will not come off the list. Works on an iPhone 8, slowly. Fix paying and I will give 5.

_Why this rating:_ The July 5★ fan. Her core loop — pay, he confirms, it clears, "I know I am square" — is broken by NEW-PAY-WIRE-DRIFT; what survives is the "what do I owe" hero figure and clean sign-in (AUTH-GATE FIXED). DEVICE-OLD confirms the iPhone 8 still carries it. Down 5→3, and she says exactly what restores the 5.

---

## 04-friends-outings-05 — Aleksandr Tsoy · 2★ · posted: yes · en · day 14

**Client shipped before its backend**

> Launch build, two weeks with five friends. Sign-in is real now, splits are fixed, the direction picker and people search work - genuine progress. But you cannot CLOSE a debt: Pay errors every time against production, in pairs and in groups. Forgive errors. View agreement errors. Build 50 records debts it can never settle - the loop that worked in the beta is the one broken at launch. Ship the backend and this is a 4.

_EN:_ (written in English)

_Why this rating:_ The cohort's diagnostician retried and reverse-engineered the deploy gap: NEW-PAY-WIRE-DRIFT + NEW-FORGIVE-PROD-404 + NEW-AGREEMENT-PROD-404. His July 4★ was earned by the working pair loop; with settlement dead at launch and NET-1/PERF-1 unruled, down 4→2 — precise, fair, and damning.

---

## 04-friends-outings-06 — Otabek Rasulov · 3★ · posted: no · uz-Latn · day 12

**Endi teng bo'linadi**

> 35 mingni 3 ga endi o'zi bo'lib beradi, bir so'm farqni ham aytadi — shu kerak edi. lekin 3G da hali ham har bosganda bir daqiqa kutasan, bekor qilib bo'lmaydi. internetsiz umuman hech narsa ko'rinmaydi. yo'lovchi to'lovni yozsa xatolik chiqadi. daftar bardachokda turibdi

_EN:_ **Splits finally work** — It splits 35,000 by 3 itself now and even notes the one-som difference - thanks, that is what I needed. But on 3G you still wait a minute per tap with no cancel, and with no internet nothing shows at all. And when a passenger records a payment it errors. The notebook stays in the glovebox.

_Why this rating:_ SPLIT-1/SPLIT-2 FIXED — both in his July top_frictions and the defining pain of every fuel run — lifts him 2→3. Capped there: NET-N1 and NET-01/NET-N2 UNCHANGED (the underpass still beats the app) and NEW-PAY-WIRE-DRIFT blocks settling. He heard about the split fix from the cluster and came back; he had never deleted it.

---

## 04-friends-outings-07 — Nodirbek Xolmatov · 1★ · posted: yes · uz-Latn · day 3

**Begona odam guruhdan chiqmaydi**

> iyulda guruhga adashib notanish odamni qo'shib yuborgandim — hali ham chiqarib bo'lmaydi, guruh nomini ham o'zgartirib bo'lmaydi. 14 kishidan 9 tasi baribir ilovada yo'q, ismini yozib qo'yolmaysiz. ro'yxat baribir Telegramda. nima o'zgardi?

_EN:_ **The stranger is still in the group** — In July I accidentally added a stranger to the bachelor party group - you still cannot remove them or rename the group. Nine of my fourteen guests are still not in the app and you cannot just type a name. The list lives in Telegram anyway. What changed?

_Why this rating:_ Churned D18; his walls are all still standing: DEBT-1/FIT-01 UNCHANGED (nine of fourteen unreachable), GRP-1 UNCHANGED (no remove, no rename), FIT-04 only PARTIAL (still no link). Does not retry; rates off July. 1★.

---

## 04-friends-outings-08 — Gulnora Yoʻldosheva · 2★ · posted: yes · ru · day 6

**Код приходит, дальше паспорт**

> В июле код вообще не приходил, сейчас пришёл сразу — уже лучше. Но дальше просят паспорт и скан лица, без этого ни долги, ни списки не открываются вообще. Для учительской обеденной тетрадки это слишком. Идея хорошая, но мы остались с тетрадкой.

_EN:_ **The code comes now, then a passport** — In July the code never came; now it arrived straight away - better already. But then they ask for a passport and a face scan, and without it no debts or lists open at all. For a teachers' lunch notebook that is too much. Good idea, but we stayed with the notebook.

_Why this rating:_ Her exact named wall ONB-2 is FIXED and the staffroom would tell her, so she retried — the one churner whose retry is earned. She gets past SMS for the first time and hits the next gate: NEW-SKIP-NEEDS-PASSPORT + FIT-GATE-1 mean no ledger without a passport, which she refuses for lunch money (myid_status → refused). Up 1→2 on the fixed wall; no higher because she ends with zero usable product.

---

## 04-friends-outings-09 — Shahzod Berdiyev · 2★ · posted: no · uz-Latn · day 15

**Yozadi, yig'ib bermaydi**

> taksi 250 mingni 4 ga to'g'ri bo'ldi. lekin yo'lda pulni berishganda hamkasbim yozmoqchi edi — xatolik, necha marta urindik. qarz osilib turaveradi. eslatma yo'q, har safar bir xil safarni qaytadan yozaman. hali ham "Alisher ga" deb yozadi, qo'shimcha ajralib turibdi

_EN:_ **Records, cannot collect** — It split the 250,000 taxi by four correctly. But when they handed me cash on the road my colleague tried to record it - error, however many times we tried. The debt just hangs. Still no reminder, still retyping the same trip, and it still writes "Alisher ga" with the suffix detached.

_Why this rating:_ His July 3★ verdict was "good record, useless collector". The record half held; the collector half got worse: FLOW-01 still one-sided, DUE-1/EFF-03 and EFF-01 UNCHANGED, LOC-N5 UNCHANGED, and NEW-PAY-WIRE-DRIFT now breaks even the payer-records-it workaround he coached colleagues through on the hard shoulder. Down 3→2.

---

## 04-friends-outings-10 — Anastasiya Kim · 2★ · posted: yes · ru · day 4

**Красиво, но всё ещё не про нас**

> Поставила релиз посмотреть. Теперь хотя бы честно предупреждают до создания, что каждый долг — юридический документ. Но платить по-прежнему можно только наличными — ни Click, ни Payme, а у нас наличных ни у кого нет. Чек или скрин перевода прикрепить нельзя. Дизайн отличный. Удалила второй раз.

_EN:_ **Beautiful, still not for us** — Installed the release to have a look. At least they now warn honestly, before you create, that every debt is a legal document. But you can still only pay in cash - no Click, no Payme - and nobody among us carries cash. You cannot attach a receipt or a transfer screenshot. Great design; deleted it a second time.

_Why this rating:_ PAY-20 (cash-only rail) has no ledger ruling — unchanged; NO-PHOTO UNCHANGED; DEBT-10 FIXED only turns the silent legal stamping into a disclosed one, which fixes the surprise but not her social objection (GRP-4). A brief professional re-look, same conclusion, flat 2★.

---

## 04-friends-outings-11 — Bekzod Toshpoʻlatov · 2★ · posted: no · uz-Latn · day 10

**Endi kirdim, lekin**

> iyulda pasportim o'tmasdi, endi hammasi ishladi, yuz skaneridan ham o'tdim. ikki do'stim bilan qarz yozdik. lekin to'laganda xatolik deydi, qarz yopilmaydi. uch do'stim baribir ilovada yo'q. choyxonada baribir og'zaki hisob-kitob

_EN:_ **Finally got in, but** — In July my passport would not go through; now the whole flow worked and I even passed the face scan. Recorded debts with my two friends. But on paying it says error and the debt never closes, and three of my friends are still not in the app. At the choyxona we still settle out loud.

_Why this rating:_ ONB-3 FIXED is exactly why he failed in July (client bug, not his documents), so his retry verifies (myid_status failed → verified) — plus ONB-9 and FIT-SUPPORT FIXED. Up 1→2, capped by 2-of-5 coverage (DEBT-1 UNCHANGED) and NEW-PAY-WIRE-DRIFT making recorded choyxona debts unclosable.

---

## 04-friends-outings-12 — Muhammadali Qodirov · 1★ · posted: no · uz-Latn · day 2

**kod kelmagan edi**

> iyulda besh marta so'raganman, kod kelmagan, tugma bir daqiqa aylanib turgan. qayta urinib ko'rmadim. do'stlarimda baribir ilova yo'q, 20 ming uchun hech kim yozib o'tirmaydi

_EN:_ **The code never came** — I did not try again; in July I asked five times, the code never came and the button spun for a minute with no cancel. None of my friends have the app anyway, and nobody writes down 20,000.

_Why this rating:_ ONB-2/ONB-11 are FIXED but nobody in his circle installed, so nobody nags him to retry — he rates off July. And the iron law holds: 0 of 4 counterparties, and no ledger ruling gives a zero-coverage persona standalone value (DEBT-1/FIT-01 UNCHANGED, no solo daftar). 1★.

---

## 04-friends-outings-13 — Zilola Nazarova · 1★ · posted: no · uz-Latn · day 3

**Gap uchun emas**

> gapimizda to'qqiz ayol, iPhone ikkitamizda xolos. umumiy qozon degan narsa yo'q, faqat bir kishiga yoziladigan qarz. pasport va yuz skanerini ham so'raydi — erim to'g'ri aytgan ekan. bizga umuman mos kelmadi

_EN:_ **Not for a gap** — Nine women in our gap and two iPhones. There is no shared pot, only debts written to one person. And it asks for a passport and a face scan - my husband was right. It does not fit us at all.

_Why this rating:_ Nothing on her list moved: FIT-02 (no pot/fund) has no ruling, ONB-5 only PARTIAL (the tick sentence is still English), FIT-GATE-1 still walls the unverified, and iOS-only still excludes seven of nine women. MyID stays refused; no retry; 1★ off July.

---

## 04-friends-outings-14 — Ozodbek Ergashev · 1★ · posted: no · uz-Latn · day 4

**Eski pasport o'tmaydi**

> pasportim eski turdagi, seriyasi formatiga baribir to'g'ri kelmaydi. endi "o'tkazib yuborish" uchun ham avval pasport raqamini yozish kerak ekan. benzin pulini yozish uchun biometrik pasport olamanmi? WhatsAppdagi ro'yxat ishlayapti

_EN:_ **Old passport still rejected** — My passport is the old type and the series still does not fit their format. And even Skip now needs a passport number typed first. Should I go and get a biometric passport to write down petrol money? The WhatsApp list works.

_Why this rating:_ ONB-10 (two-letter/seven-digit format, no alternative document) has no ledger ruling — unchanged. ONB-4 FIXED does not reach him: NEW-SKIP-NEEDS-PASSPORT means Skip only appears after a passport number his booklet cannot produce, and FIT-GATE-2's phone-only tier holds zero ledger anyway. myid_status stays failed; 1★.

---

## 04-friends-outings-15 — Aziza Yusupova · 2★ · posted: no · uz-Latn · day 8

**Rasm hali ham yo'q**

> yangi versiyani ochib ko'rdim. endi qarzga izoh yozsa bo'ladi, yaxshi. lekin kvitansiya rasmini hali ham qo'yib bo'lmaydi, chatga bir og'iz so'z yozib bo'lmaydi, har safar hammasi qaytadan teriladi. Telegram skrinshot bilan osonroq

_EN:_ **Still no photos** — Opened the new version to check. You can write a note on a debt now, good. But you still cannot attach a receipt photo, cannot write a single word in the chat, and you retype the same trip every time. Telegram with screenshots stays easier.

_Why this rating:_ She kept the app installed precisely to check the next version, so she looks. DOC-NOTE FIXED answers her DEBT-9 aside (a note field exists at creation), but her top walls — CHAT-1, NO-PHOTO, EFF-01, EFF-02 — are all UNCHANGED/unruled. Flat 2★.

---

## 04-friends-outings-16 — Rustam Yoʻldoshev · 1★ · posted: yes · uz-Latn · day 3

**Havola baribir yo'q**

> konsertga 8 ta chipta olgandim, 7 kishidan yig'ish kerak edi. ilovaga 2 tasini qo'sha oldim xolos, qolganlari ro'yxatdan o'tmagan, ism yozadigan joy yo'q. taklif tugmasi havola bermaydi, kod kiritsang "hali ishlamaydi" deydi — halol yozibdi, lekin tugma nega turibdi? 1 440 000 dan ilovada 360 mingi turdi. o'chirganman

_EN:_ **Still no invite link** — I bought eight concert tickets and had to collect from seven people. I could only ever add two - the rest are not registered and there is nowhere to type a name. The invite button gives no link and the code screen says not available yet - honest, but why is the button there? Of 1,440,000 the app held 360,000. Deleted.

_Why this rating:_ Churned D8 after the concert; the event is over and no ruling reopens his case: DEBT-1/FIT-01 UNCHANGED (five of seven simply not registered), FIT-04 only PARTIAL (honest message, still no link or code). DEBT-3's fixed people-search finds only the registered. Does not retry; 1★ off July.

---

## 04-friends-outings-17 — Aygul Seytnazarova · 1★ · posted: yes · uz-Latn · day 4

**Shartnoma hali ham inglizcha**

> rozilik matni hali ham inglizcha, faqat endi tepasida o'zbekcha "majburiy matn inglizcha" degan ogohlantirish bor. men o'qiy olaman, aynan shuning uchun imzolamayman — kafe hisobi uchun yuz skaneri va biometrika. qo'shnilarim esa nimaga rozi bo'layotganini bilmay belgilab qo'yadi. qoraqalpoqcha esa umuman yo'q

_EN:_ **The contract is still English** — The consent text is still in English; now there is an Uzbek warning above it saying the English text is the binding one. I can read it, which is exactly why I will not sign it - a face scan and biometrics for a cafe bill. My neighbours would tick it blind. And there is still no Karakalpak anywhere.

_Why this rating:_ A brief professional re-look (she teaches English; the consent text is her subject). ONB-5 PARTIAL makes things more honest, not more acceptable — July's synthesis predicted literacy raises refusal, and the new "English is binding" banner sharpens her exact objection. LOC-KAA UNCHANGED. MyID stays refused; 1★.

---

## 04-friends-outings-18 — Timur Sabirov · 2★ · posted: yes · ru · day 24

**Обещает напоминания, которых нет**

> Экран разрешений обещает уведомить, «когда подходит срок платежа, который вам должны». Поставил сроки на семь долгов — ни одного уведомления, функции не существует. Оплату записать нельзя: каждое нажатие «Оплатить» — ошибка сервера, у всех, весь месяц. Пуши приходят на английском при русском телефоне. CSV-экспорт по-прежнему сделан отлично — единственное, что доделано. 2.

_EN:_ **Promises reminders that do not exist** — The permissions screen promises to notify when a payment you are owed comes due. I set due dates on seven debts - not one notification; the feature does not exist. Recording a payment fails: every tap on Pay is a server error, for everyone, all month. Pushes arrive in English on a Russian phone. The CSV export is still excellent - the only finished thing. 2.

_Why this rating:_ The methodical power user reads every disclosure, so PUSH-PROMISE-DUE (a promised due-date reminder that DUE-1 confirms never fires) lands on him personally as a broken promise; NEW-PAY-WIRE-DRIFT kills settlement of the plov debts; NET-1 unruled, PUSH-LANG UNCHANGED. His one July delight (the CSV) survives. Down 3→2.
