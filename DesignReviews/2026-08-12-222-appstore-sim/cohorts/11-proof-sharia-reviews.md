# Cohort 11 — Proof, privacy and sharia · App Store ratings, September 2026

_Launch build 1.0.0 (50), released 2026-08-12. Same 18 personas as the 2026-07-31 simulation._
_Synthetic pre-mortem — every rating movement is anchored to a ruling in the verified change ledger._

---

## 11-proof-sharia-01 — Sherzod Umarov · 3★ · posted: yes · ru · day 9

**Уже документ, но сервер не поспевает**

В июле «зафиксировано с юридическим доказательством» было просто надписью. Теперь форма заранее предупреждает, что запись имеет юридическую силу, и появилась выгрузка соглашения в PDF — обе подписи, хеш. Но на живом сервере по обычному долгу кнопка выдаёт ошибку, работает только по наличному займу. Код проверки виден на экране, а на бумаге его нет. ЭЦП по-прежнему нет. Направление верное, в суд пока рано.

_EN:_ **A document now, but the server lags behind** — In July 'recorded with legal evidence' was just a caption. Now the form warns up front that the record carries legal force, and there is a PDF export of the agreement with both signature lines and the hash. But on the live server the button errors for an ordinary debt — only the cash-loan evidence loads. The verification code shows on screen and is missing from the paper, and there is still no state e-signature. Right direction; not court-ready yet.

_Why this rating:_ 2★→3★. DEBT-10 FIXED (his "inverted" #2 friction: uniform legal-evidence standing, disclosed on the form) and PROOF-1/PROOF-SHARE PARTIAL deliver the export he demanded in design — but PROOF-DEPLOY means the debt/expense agreement endpoint 404s on production, PROOF-CODE-PAPER strips the verification code off the PDF, and NO-ECP keeps it below court grade. Credit for the design, one star withheld for the deploy.

---

## 11-proof-sharia-02 — Ibrohim Qori-Yusupov · 4★ · posted: yes · uz-Latn · day 12

**Qarz yozish sunnatiga mos, guvoh yetishmaydi**

Yana tekshirdim: foiz yo'q, jarima yo'q — toza. Endi bergan qarzimni o'zim yozaman, olgan odam bir tugma bilan tasdiqlaydi va imzolangan hujjati qoladi — Baqara 282 aytganidek. Lekin guvoh tugmasi hali ham yo'q, oyatda ikki guvoh deyilgan. Mahalla sandig'imiz uchun ham joy yo'q, 30 xonadondan 5 tasigina kira oldi — hammasiga iPhone kerak. Daftarning halolligi uchun 4 yulduz.

_EN:_ **Fits the sunnah of writing debts down, but no witness** — I checked again: no interest, no penalty anywhere — clean. Now I can write down a loan I gave myself and the borrower confirms with one tap, and a signed document remains, as Baqara 282 instructs. But there is still no witness button — the verse says two witnesses. And there is no place for our mahalla fund: only 5 of 30 households could get in, all of it needs an iPhone. Four stars for the honesty of the ledger.

_Why this rating:_ 3★→4★. FLOW-01 PARTIAL gives him exactly his job — lender writes the cash loan, borrower one-taps confirmation — and CASH-EVIDENCE means the signed loan document actually loads on today's production (the one proof surface that does). SHARIA UNCHANGED keeps his riba audit clean. NO-WITNESS and FIT-02 (no sandiq) unchanged, coverage stuck at 5/30 by the iOS wall — that is why not 5★.

---

## 11-proof-sharia-03 — Nodirbek Rasulov · 3★ · posted: no · uz-Latn · day 14

**Nasiyani o'zim yozaman endi, lekin to'lov yozilmayapti**

Yangiliklar rost: nasiyani endi o'zim yozib qo'yaman, mijoz faqat tasdiqlaydi, izoh ham yoziladi — «35 tonna, 12-ombor» deb. Naqd qarzning imzolangan hujjatini saqlab qo'ysa bo'ladi. Lekin mijoz pul qaytarganda yozay desak har safar xatolik chiqadi — to'langan qarzlar ochiq turibdi. Nakladnoy suratini hali ham qo'shib bo'lmaydi, hamma yozuv hali ham «Noma'lum sana» ostida.

_EN:_ **I can write the nasiya myself now, but payments error** — The new things are real: I write the nasiya myself and the customer only confirms, and I can finally write a note like '35 tonnes, warehouse 12'. The signed cash-loan paper can be saved. But when a customer pays money back, recording it fails with an error every time, so paid debts sit open. Still no photo of the delivery note, and every entry still sits under 'Unknown date'.

_Why this rating:_ 3★→3★, movement cancels out. Gains: FLOW-01 PARTIAL (lender-initiated nasiya — his named wall) and DOC-NOTE FIXED (his DEBT-9 note field, verbatim wish from July). Loss: NEW-PAY-WIRE-DRIFT kills repayment recording against today's server — in July at least the buyer could record the handover; now nobody can, so his open lines cannot close. NO-PHOTO and ACT-1 unchanged.

---

## 11-proof-sharia-04 — Dilorom Ne'matova · 1★ · posted: no · uz-Cyrl · day 2

**Тасдиқламаса — ёзмайди**

Поччам 12 миллионни «бўлмаган» дейди. Дастур у тасдиқламаса ёзмайди. Менга айнан шунинг учун керак эди-ку. Ҳалиям шундай экан. Ўчирдим.

_EN:_ **If he doesn't confirm, it won't write it** — My brother-in-law says the 12 million never happened. The app will not record it unless he confirms. But that is exactly what I needed it for. They say it is still like that. I deleted it.

_Why this rating:_ 1★ held. FIT-01/DEBT-1 UNCHANGED — the counterparty must still install, verify and Accept, so the denied 12 mln remains unrecordable and no ledger ruling gives a 0%-coverage persona standalone value. Churned d6 in July; rates the launch off that experience and does not retry. Would not navigate to the review box, so no post.

---

## 11-proof-sharia-05 — Zulfiya Karimova · 3★ · posted: no · ru · day 10

**Контакты больше не заложники**

В июле без выгрузки всей телефонной книги нельзя было открыть ни один чат. Теперь есть поиск по номеру — нашла коллегу без всякой синхронизации, работает. Появились блокировка и жалобы, давно пора. Но в группу меня по-прежнему могут добавить без согласия, а запись возврата наличных сейчас просто падает с ошибкой.

_EN:_ **Contacts are no longer hostages** — In July you could not open a single chat without uploading your whole address book. Now there is a people search by number — I found a colleague without syncing anything, it works. Block and report finally exist. But anyone can still add me to a group without consent, and recording a cash repayment currently just fails with an error.

_Why this rating:_ 2★→3★. DEBT-3 FIXED (directory search, no phonebook) was her defining wall — "privacy is an on/off switch" no longer holds — and UGC-BLOCK-INSTANT/UGC-VISIBILITY FIXED deliver the block button she called indefensible to omit. Held to 3★ by DEBT-14 unchanged (consentless group add) and NEW-PAY-WIRE-DRIFT. Temperamentally private — does not post.

---

## 11-proof-sharia-06 — Aybek Seytnazarov · 1★ · posted: yes · uz-Latn · day 3

**+7 bilan bo'lmaydi**

Qarz odam bilan emas, telefon raqami bilan bog'lanar ekan. Amakivachcham Qozog'istonda, +7 raqami bilan ro'yxatdan o'tolmaydi — faqat +998. Migranti bor oilaga foydasi yo'q. O'chirdim, qaytmayman.

_EN:_ **+7 doesn't work** — It turns out the debt is tied to a phone number, not a person. My cousin is in Kazakhstan on a +7 number and cannot register — only +998. Useless for families with migrants. Deleted it and I am not coming back.

_Why this rating:_ 1★ held. ONB-10 (+998-only, no country picker) appears nowhere in the ledger — his exact wall is untouched, his cousin still cannot register, coverage stays 0/1 and the iron law applies. Churned d11 in July; rates off that and posts a short deletion notice early.

---

## 11-proof-sharia-07 — Hasan Tojiboyev · 1★ · posted: yes · uz-Cyrl · day 5

**Дафтар қайтди**

22 насия мижозимдан 3 тасида айфон бор — қолганлари учун бу дастур йўқ нарса. Ҳамма ёзув «Номаълум сана» остида туради, санасиз дафтар дафтар эмас. Дафтаримни пештахтага қайтариб қўйганман. Фоиз йўқлиги учун раҳмат, лекин юлдуз битта.

_EN:_ **The daftar came back** — Of my 22 nasiya customers, 3 have iPhones. For the rest this app does not exist. Every entry sits under 'Unknown date' — a ledger without dates is not a ledger. I put my notebook back on the counter. Thank you for having no interest, but one star.

_Why this rating:_ 1★ held. His two named walls are both unmoved: FIT-01 coverage (iOS-only leaves 19 of 22 customers outside — the ledger changes nothing about who can install) and ACT-1 UNCHANGED ("Unknown date" over every row). FLOW-01 PARTIAL would let him write nasiya himself, but only 3 customers could ever confirm, so it does not reach him. Churned d13; does not retry.

---

## 11-proof-sharia-08 — Malika Sattorova · 3★ · posted: no · uz-Latn · day 16

**Raqam bitta bo'ldi, guvoh yo'q**

To'y puli bo'yicha hamma bir xil raqamni ko'rib turibdi, janjal kamaydi. Endi izoh ham yozsa bo'ladi — «to'yxona depoziti» deb. Lekin qaynotamni guvoh qilib qo'shib bo'lmadi, rasm ham, xabar ham yo'q — Telegram baribir yonida. Naqd qaytarganimni yozay desam xatolik beraverdi.

_EN:_ **One number for everyone, still no witness** — The whole family looks at the same number for the wedding money and there are fewer arguments. Now you can even write a note like 'wedding-hall deposit'. But I could not add my father-in-law as a witness, there are no photos and no messages — Telegram still sits next to it. And when I tried to record a cash repayment it kept erroring.

_Why this rating:_ 3★→3★. DOC-NOTE FIXED gives her the exact note she asked for ("to'yxona depoziti, 12-mart") and DEBT-DIRECTION FIXED cleans up her "I owe them" flow — but NO-WITNESS (her father-in-law) and CHAT-1 are unchanged, and NEW-PAY-WIRE-DRIFT breaks the cash-settlement recording that worked for her in July. Wins and the new settlement wall offset.

---

## 11-proof-sharia-09 — Rustam Yagudin · 3★ · posted: no · ru · day 11

**Выгрузка появилась — сервер не отвечает**

Перекос исправили: любой долг теперь юридическая запись, и форма предупреждает об этом до создания. PDF соглашения с обеими подписями и хешем — то, о чём я писал. Но на живом сервере по обычному долгу кнопка отдаёт ошибку, работает только по займу наличными; код проверки на бумагу не печатается, ЭЦП нет. Клиентам пока рекомендую тилхат.

_EN:_ **The export appeared — the server doesn't answer** — The inversion is fixed: every debt is now a legal record and the form discloses it before you create. The agreement PDF with both signature lines and the hash is what I asked for. But on the live server the button errors for an ordinary debt and only the cash-loan evidence loads; the verification code is not printed on the paper, and there is no state e-signature. For clients I still recommend a tilxat.

_Why this rating:_ 2★→3★. DEBT-10 FIXED resolves the "перевёрнуто" inversion he named unprompted, and PROOF-1/PROOF-SHARE PARTIAL is the acceptance export he built his July verdict on — but PROOF-DEPLOY (prod 404 for debt/expense agreements), PROOF-CODE-PAPER and NO-ECP UNCHANGED keep his professional recommendation at "good habit, not a document". Drafted a note he never sent in July; same temperament — no post.

---

## 11-proof-sharia-10 — Feruz Nazarov · 2★ · posted: no · uz-Latn · day 4

**Takrorlash tugmasi yo'q**

Ikki haydovchi, o'sha-o'sha 150 ming, haftada olti kun — har safar bo'sh formadan, haftasiga 12 marta. Shablon yo'q, takrorlash yo'q. Pulni olganimni o'zim yozolmayman, faqat to'lovchi yozadi. Foiz-jarima yo'qligi to'g'ri, lekin daftar tezroq. Qaytib ketdim.

_EN:_ **Still no repeat button** — Two drivers, the same 150 thousand, six days a week — typed into an empty form every time, twelve times a week. No template, no repeat. And I cannot record that I received the money myself, only the payer can. No interest and no penalty is right, but the notebook is faster. I went back to it.

_Why this rating:_ 2★ held. EFF-01 UNCHANGED (no recurring/template — his #1) and FLOW-01 still payer-initiated for repayments, which is the direction all his money flows; NEW-PAY-WIRE-DRIFT would make it worse if he retried. Churned d17; rates the launch off July and shrugs — no post.

---

## 11-proof-sharia-11 — Ozoda Matyakubova · 1★ · posted: yes · uz-Latn · day 2

**Do'kon daftariga pasport so'raydi**

Nasiya daftarim uchun yuz skaneri va pasport so'radi. Do'kon daftariga bularning nima keragi bor? Ichkariga kirmadim ham. Mijozlarimning ismi va puli davlat ko'radigan joyda turishini istamayman. O'chirdim, boshqa rastadagilarga ham aytdim — ovora bo'lmanglar.

_EN:_ **It asks a shop notebook for a passport** — For my nasiya notebook it asked for a face scan and my passport. What does a shop ledger need that for? I never got inside. I do not want my customers' names and money sitting where the state can see them. Deleted it and told the other stallholders not to bother.

_Why this rating:_ 1★ held, myid_status stays refused. FIT-GATE-1/FIT-GATE-2 PARTIAL gives the phone-only tier settings and help but not one som of ledger, and NEW-SKIP-NEEDS-PASSPORT means even "Skip" now requires the passport form first — her exact objection, made worse. NET-01 UNCHANGED (no offline) would kill it in her container anyway. 0/18 coverage, iron law. Vocal at the bozor, posts early.

---

## 11-proof-sharia-12 — Shohruh Alimov · 4★ · posted: yes · uz-Latn · day 8

**100 mingni 3 ga bo'lish tuzatilibdi :)**

Yotoqxona uchun zo'r edi, endi yanayam yaxshi — 100 mingni 3 kishiga bo'lsang o'zi hisoblab tashlaydi, 99 ming yozib o'tirmaymiz :) Lekin yangi muammo: to'lovda Pay bossang har safar xatolik. Hozircha kim to'laganini og'zaki eslab yuribmiz. Tuzatishsa 5 yulduz qo'yaman.

_EN:_ **Splitting 100k three ways is fixed :)** — It was already great for the dorm, now better — split 100 thousand three ways and it just works, no more typing 99 thousand. But a new problem: tapping Pay when settling errors every single time, so for now we remember who paid out loud. Fix that and I give 5 stars.

_Why this rating:_ 4★→4★, lift and drag cancel. SPLIT-1/SPLIT-2 FIXED removes his most frequent named bite (the 33,333 buzz), but NEW-PAY-WIRE-DRIFT breaks settlement recording for his heavy-use group against today's server — the accounts stay right at creation and wrong at settlement. Cheerful temperament, posts with a smiley.

---

## 11-proof-sharia-13 — Sanobar Yo'ldosheva · 1★ · posted: no · uz-Latn · day 6

**Gap uchun sandiq yo'q**

Bizning gap — navbat bilan olinadigan umumiy sandiq. Bu yerda esa har bir ayolga alohida qarz, guvoh yo'q, navbat varag'ining suratini ham qo'yib bo'lmaydi. 16 ayoldan baribir 2 tasi kirdi xolos. Qog'ozda qoldik — devordagi varaqqa har oy ikki guvoh imzo chekadi.

_EN:_ **There is no pot for our gap** — Our gap is a shared pot taken in turns. Here it is a separate debt to each woman, no witness, no photo of the signed turn-list. Only 2 of 16 women could get in anyway. We stayed on paper — the sheet on the wall gets two witnesses' signatures every month.

_Why this rating:_ 1★ held. DEBT-5/FIT-03 FIXED (creditor picker) would soften "they all come out owing me", but her structural walls — FIT-02 (no fund/pot), NO-WITNESS, NO-PHOTO — are all UNCHANGED and coverage is stuck at 2/16 by the device wall. Churned d8; does not retry, and after being publicly blamed once she does not post publicly either.

---

## 11-proof-sharia-14 — Bahodir Ismoilov · 4★ · posted: no · ru · day 13

**Телефонную книгу можно не отдавать**

Главное исправили: есть поиск людей по номеру, телефонную книгу отдавать больше не обязательно. Личный чат открывается из группы, долг пишется в обе стороны, появилась блокировка. Мой обходной путь через группы больше не нужен. Минусы: партнёр в России с +7 так и не может зарегистрироваться, а запись возврата наличных сейчас падает с ошибкой.

_EN:_ **You can keep your phonebook to yourself now** — The main thing is fixed: there is a people search by number, so contacts sync is no longer mandatory. A personal chat opens from a group, a debt can be recorded in either direction, and block finally exists. My group workaround is not needed any more. Minuses: my partner in Russia with a +7 still cannot register, and recording a cash repayment currently fails with an error.

_Why this rating:_ 3★→4★, the cohort's biggest beneficiary. Four of his seven July frictions ruled FIXED: DEBT-3 (directory search), DEBT-4 (group member → 1:1 chat — the button that "did not exist in nature"), DEBT-5/FIT-03 (creditor picker, debts no longer one-directional), FIT-BLOCK (block/report exist). Held from 5★ by ONB-10 unchanged (the 30 mln Russia partner, his original reason) and NEW-PAY-WIRE-DRIFT. Measured type — does not post.

---

## 11-proof-sharia-15 — Nigora Yusupova · 2★ · posted: yes · uz-Latn · day 9

**O'zbekchasi hali ham muharrir ko'rmagan**

«Siz Alisher ga qarzdorsiz» — qo'shimcha hali ham ajralib yozilgan. «Juftlik» ham, «Push habarnomalar» ham joyida. Pul haqidagi dasturda so'z aniq bo'lishi shart. Yangilik: nihoyat murojaat qiladigan joy bor — ro'yxatimni yubordim, kutyapman. Do'stimning 6 millioni esa u MyID ni tugatmagani uchun hali ham yozilmagan.

_EN:_ **The Uzbek still hasn't seen an editor** — 'Siz Alisher ga qarzdorsiz' — the suffix is still written detached. 'Juftlik' and 'Push habarnomalar' are still there. In an app about money the wording must be exact. What is new: there is finally a place to write to them — I sent my list and I am waiting. My friend's 6 million is still unrecorded because she never finished MyID.

_Why this rating:_ 2★ held. LOC-N5 UNCHANGED confirms her entire July catalogue stands ("nobody who speaks the language checked it"), and FIT-01 unchanged keeps the 6 mln unrecordable. The one movement — FIT-SUPPORT FIXED — finally gives her list somewhere to go, which earns a sentence but not a star. A professional cataloguer: posts the precise review she was always going to write.

---

## 11-proof-sharia-16 — Ulug'bek Xolmatov · 2★ · posted: no · uz-Cyrl · day 15

**Хатони тузатиб бўлмайди**

Фоиз ва жарима йўқлиги учун раҳмат — текширдим, тоза. Лекин 500 минг ўрнига 5 миллион ёзиб юборсангиз, на тузатиб, на ўчириб бўлади — июлдаги хатойим ҳалиям гуруҳда турибди. «Кечириш» тугмаси чиқибди, лекин боссангиз хатолик беради. Доллардаги қарзларим қоғозда қолаверади.

_EN:_ **A mistake cannot be corrected** — Thank you for having no interest and no penalty — I checked, it is clean. But type 5 million instead of 500 thousand and it can be neither corrected nor deleted — my July mistake is still sitting in the group. A 'Forgive' button appeared, but tapping it gives an error. My dollar debts stay on paper.

_Why this rating:_ 2★ held. EDIT-1, his decisive July wall, appears nowhere in the ledger; the one adjacent hope — FORGIVE — is PARTIAL and answers NEW-FORGIVE-PROD-404 on the live server, so the wrong 5 mln still cannot be waved away. SHARIA UNCHANGED keeps his approval of the riba audit; PAY-9-MULTICUR PARTIAL does not clear his spot-and-agreed standard for dollars. Vocal in his workshop row, not online.

---

## 11-proof-sharia-17 — Vitaliy Pak · 1★ · posted: yes · ru · day 3

**Замкнутый круг**

Три передачи наличных висят с июля. На одном экране «должен 2,4 млн», на следующем — «уже оплачено». Аккаунт удалить нельзя, пока висит долг, а долг висит из-за их же бага. Приложение снёс, аккаунт остался у них. Перешли на Google Таблицы — всё работает.

_EN:_ **A closed circle** — Three cash handovers have been stuck since July. One screen says 'you owe 2.4 million', the next says 'already paid'. You cannot delete your account while a debt is open, and the debt is open because of their own bug. I deleted the app; the account stayed with them. We moved to Google Sheets and everything works.

_Why this rating:_ 1★ held. PAY-B1 is ruled FIXED — his exact wall — but the ledger's own caveat (NEW-PAY-WIRE-DRIFT: recording the handover fails against today's server) means a retry would jam one step earlier, and his partners already moved to Google Sheets, so he does not retry. FIT-DEL unchanged keeps the account he could not delete as the parting insult. Angry, articulate, posts on day 3.

---

## 11-proof-sharia-18 — Oybek Sharipov · 1★ · posted: no · uz-Latn · day 4

**Olganingni yozib bo'lmaydi**

Bahsimiz kim qancha to'lagani haqida edi. Dastur aynan shuni yozmaydi: to'lov tarixi yo'q, qarz beruvchi olgan pulini o'zi yozolmaydi, o'tgan sanani qo'yib bo'lmaydi. Choy ustida kelishib oldik, endi har bir pulni konvert orqasiga yozamiz.

_EN:_ **You can't record what you received** — Our argument was about who paid how much. That is exactly what the app will not write: no payment history, the creditor cannot record cash he received, you cannot set a past date. We settled over tea and now write every handover on the back of an envelope.

_Why this rating:_ 1★ held. His need is receiver-initiated, back-dated payment history; FLOW-01 PARTIAL explicitly leaves "I received it" unwritable, PAY-18/ACT-2 have no ruling, and FIT-01/DEBT-13 still bar the disputed principal. The dispute is already settled over tea — the job expired. Churned d20; rates off July, shrugs, no post.

---

## Cohort roll-up (movement only, no arithmetic)

- Moved up: 01 (2→3, DEBT-10 + partial proof export), 02 (3→4, lender-initiated cash loan + live signed evidence), 05 (2→3, directory search + block), 09 (2→3, inversion fixed + export designed), 14 (3→4, four frictions ruled FIXED).
- Held by offset: 03, 08, 12 — each earned a lift from a FIXED/PARTIAL ruling and lost it to NEW-PAY-WIRE-DRIFT breaking settlement on the live server.
- Held by unchanged walls: 04, 06, 07, 10, 11, 13, 15, 16, 17, 18 — FIT-01/DEBT-1, ONB-10, EFF-01, EDIT-1, FIT-02/NO-WITNESS, ACT-1 and the MyID gate all carried over.
