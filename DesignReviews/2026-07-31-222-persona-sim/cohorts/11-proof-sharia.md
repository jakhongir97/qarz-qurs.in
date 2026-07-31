# Cohort 11 — Proof, privacy, conflict and sharia-conscious users

_2026-07-31 · HEAD `b3f9bfc` · build 1.0.0 (45) · 19 synthetic personas_

> **SYNTHETIC PRE-MORTEM — NOT REAL USER RESEARCH.** Every person below is a fictional composite.
> Nothing here is a testimonial, a retention forecast, or evidence of real sentiment. The only value of
> this document is that every reaction is anchored to a verified friction in the build-45 ledger.

## Simulation ground rules (read this before believing any number)

**The auth wall is held constant, not wished away.** `ONB-1` (verify-otp returns no session, the client
decode fails) and `ONB-2` (no SMS integration exists anywhere in wepay) stop **100% of new users at step
2/6**. Simulated literally, all 19 personas are 1★ on day 1 and the cohort carries zero product-fit
signal. So this cohort is simulated on the **counterfactual build where sign-in works** — a
staging-pointed TestFlight where the OTP round trip completes — and everything downstream of step 2/6 is
simulated exactly as the ledger describes it.

Two consequences, stated plainly:

1. **These ratings are a ceiling, not a forecast.** On today's HEAD all 19 are 1★ people who never saw a
   screen. The 1.89 month mean is what the product scores *after* its single largest defect is fixed.
2. **The `ONB-*` and `FIT-GATE-*` frictions are still simulated for the people who genuinely hit them.**
   Two of the 19 never get past identity — one refuses MyID outright on tax-visibility grounds
   (`FIT-GATE-1`, `ONB-4`), one is blocked because her counterparty holds a +7 SIM (`ONB-10`).

**This cohort exists to test one claim the product makes about itself: that it produces a record.** So
three ledger findings that are "medium" or contested elsewhere behave like blockers here, and one
finding that is rated `high` turns out to be the cohort's single most important sentence.

---

## The cohort's thesis, in one line from persona 04

> **"Kelishgan qarzni yozadi, kelishmagan qarzni yozmaydi. Kelishgan qarzga dalil kerak emas-ku."**
> _"It records a debt you agree on, and won't record one you don't. But a debt you agree on doesn't need
> proof."_

`FIT-01` and `DEBT-13` require the counterparty to be a registered, MyID-verified user who taps **Accept**
before an obligation exists. `EFF-02` means there is no import. Together they define the product's
addressable set as *debts both parties already agree about*. That is the exact complement of the set this
cohort came for. Six of 19 personas installed the app to document a debt that was **already denied,
already disputed, or already ghosted**, and for all six the product is structurally incapable of the job —
not by a bug, but by design.

This is not in the ledger as a friction id because no single line of code causes it. It is the
composition of `FIT-01` + `DEBT-13` + `EFF-02` + `FLOW-01`.

---

## Cohort at a glance

| # | Name | Age | Region | Role / proof need | MyID | Installed / needed | 1st value | D7 | D30 | Churn |
|---|---|---:|---|---|---|---:|---:|---:|---:|---:|
| 01 | Sherzod Umarov | 44 | Tashkent city | Advokat, wants court-usable records | verified | 4/9 | d3 | 3 | 2 | — |
| 02 | Ibrohim Qori-Yusupov | 27 | Namangan | Imam's son, qarzi hasana circle | verified | 5/30 | d4 | 4 | 3 | — |
| 03 | Nodirbek Rasulov | 39 | Tashkent viloyat | 80 mln dispute with ex-partner | verified | 6/13 | d5 | 2 | 3 | — |
| 04 | Dilorom Neʼmatova | 52 | Samarqand | Brother-in-law denies 12 mln | verified | 0/1 | — | 1 | 1 | d6 |
| 05 | Zulfiya Karimova | 34 | Tashkent city | Fintech analyst, refuses contacts upload | verified | 3/7 | d9 | 2 | 2 | — |
| 06 | Aybek Seytnazarov | 31 | Qoraqalpogʻiston | Cousin in Kazakhstan on +7 | verified | 0/1 | — | 2 | 1 | d11 |
| 07 | Hasan Tojiboyev | 58 | Fargʻona | Observant shopkeeper, writes debts down | verified | 3/22 | d6 | 2 | 1 | d13 |
| 08 | Malika Sattorova | 29 | Andijon | Wedding money inside the husband's family | verified | 3/5 | d4 | 3 | 3 | — |
| 09 | Rustam Yagudin | 47 | Tashkent city | Notary's assistant, tests it against a tilxat | verified | 5/8 | d5 | 3 | 2 | — |
| 10 | Feruz Nazarov | 36 | Buxoro | Taxi fleet, refuses any late penalty | verified | 2/5 | d7 | 2 | 2 | d17 |
| 11 | Ozoda Matyakubova | 44 | Xorazm | Bozor stall, refuses MyID over tax fear | refused | 0/18 | — | 1 | 1 | d3 |
| 12 | Shohruh Alimov | 23 | Jizzax | Student, ghosted for 1.8 mln | verified | 4/5 | d2 | 4 | 4 | — |
| 13 | Sanobar Yoʻldosheva | 41 | Qashqadaryo | Mahalla gap after last year's blow-up | verified | 2/16 | — | 1 | 1 | d8 |
| 14 | Bahodir Ismoilov | 33 | Surxondaryo | Customs broker, privacy power-user | verified | 6/10 | d6 | 3 | 3 | — |
| 15 | Nigora Yusupova | 37 | Tashkent city | Editor, 6 mln to a friend went bad | verified | 3/6 | d4 | 2 | 2 | — |
| 16 | Ulugʻbek Xolmatov | 49 | Fargʻona | Silk workshop, checks the app for riba | verified | 4/9 | d3 | 3 | 2 | — |
| 17 | Vitaliy Pak | 40 | Tashkent city | Two kiosks, three partners | verified | 3/3 | d4 | 3 | 1 | d26 |
| 18 | Oybek Sharipov | 35 | Navoiy | 20 mln, disputes how much came back | verified | 1/1 | — | 2 | 1 | d20 |
| 19 | Zebo Rahimova | 30 | Samarqand | Telegram shop, nasiya to strangers | verified | 0/40 | — | 1 | 1 | d7 |

**Week mean 2.32 · Month mean 1.89 · 9/19 churned · 13/19 reached any first value · 9/19 by day 7 ·
recommend: 1 yes / 5 maybe / 13 no**

---

## 01 — Sherzod Umarov

**44, M, Tashkent city (Yakkasaroy). Advokat, civil and commercial practice, 11 years' licence.
~25 mln UZS/month.** iPhone 15 Pro, iOS 26.0 — one of the few in this cohort who actually sees the glass
UI. Beeline, 4G. Runs the app in **Русский**; his own paperwork is Uzbek Latin but he reads Russian
faster. MyID verified in 90 seconds — he authenticates on my.gov.uz and e-sud several times a week and
regards it as the one genuinely trustworthy piece of the stack.

**What he is replacing.** Nothing of his own. He installed it because three clients in eight months have
walked into his office with a phone and a WhatsApp screenshot and asked whether it counts as proof. He
wanted to know whether he could start telling people "use this instead."

**Day 1–2.** Onboarding clean. He read the public offer on step 3/6 and stopped: the whole consent card
is in English on a Russian-language screen (`ONB-5`) — heading, three bullets, and, worse, the toggle
label itself, which is the sentence being agreed to. He noted that a consent whose text the consumer
cannot read is exactly the kind of thing he gets paid to attack, and screenshotted it.

**Day 3 — first value.** He recorded a real 4 mln loan to his brother-in-law, who installed and accepted
in eleven minutes. The Accept card impressed him: a proper obligation statement, a labelled summary, an
acceptance he had to affirm. He wrote in his notes: *"identity is MyID, the acceptance is explicit,
timestamped, and the user signed a document — that is better than a WhatsApp screenshot by a wide
margin."*

**Days 4–9.** Then he looked for the artifact. There is none. The acceptance snapshot the server holds —
versioned document text, SHA-256 content hash, timestamp, IP, user agent, device id, app version — is
never displayed, never downloadable, never shareable (`LEGAL-CLAIM`). The only thing a user can produce is
a plain-text share-sheet receipt and the Activity CSV, which is assembled on-device from loaded pages
(`ACT-2`, `CAP-200`). He also found the sealed badge reading "Recorded with legal evidence" is a caption,
not a control, and appears on the strength of a flag alone.

**Day 12 — the finding that ended it for him.** He recorded a second debt, this time inside a test group,
and noticed the group item carried the legal-evidence document language while his 1:1 loan carried
"This is a normal in-app obligation acceptance record. It is not marked for legal evidence package
export." (`DEBT-10`). The serious two-party loan gets the weaker record; the casual group split gets the
stronger one; the form discloses neither and offers no control. He called this "перевёрнуто" — inverted.
He also noted `DEBT-11`: the signed document never states the settlement mode, so a `REPAY_EXACT` debt is
signed without the fact that the money comes back the other way.

**Days 13–30.** He kept it, used it for two more small personal loans, and stopped recommending it to
clients. His summary: the evidentiary machinery exists and is decent; none of it is reachable by the
person who would need it.

> **Day 7 (ru, 3★)** — "Идея правильная и MyID тут в тему. Но «зафиксировано с юридическим
> доказательством» — это просто надпись. Выгрузить сам документ с подписью и хешем нельзя, только csv."
>
> _"The idea is right and MyID belongs here. But 'recorded with legal evidence' is just a caption. You
> can't export the signed document with its hash, only a CSV."_

> **Day 30 (ru, 2★)** — "Месяц гонял на своих делах. В переписке 1 на 1 юридическая пометка не ставится
> вообще, а в группе ставится всегда и без спроса. Как адвокат я это в суд не понесу, пока нет выгрузки
> акцепта."
>
> _"Ran it on my own cases for a month. In a one-to-one the legal marker isn't set at all, and in a group
> it's always set without asking. As a lawyer I'm not taking this to court until you can export the
> acceptance."_

**What he did instead:** he keeps telling clients to write a tilxat and, above 10 mln, to notarize it.

---

## 02 — Ibrohim Qori-Yusupov

**27, M, Namangan city. Teaches Arabic at a school; helps his father, the mahalla imam, administer a
qarzi hasana (interest-free) lending circle of about 30 households. ~3.5 mln UZS/month.**
iPhone 11 bought used at Malika in 2022, iOS 17.6 — the phone reports 900 MB free and refuses to update,
so he never sees iOS 26. Ucell, 4G. Oʻzbekcha. MyID verified first try; he trusts it precisely because it
is a davlat xizmati and, in his words, "hukumat allaqachon biladi" — the state already knows.

**What he is replacing.** A hardback notebook his father has kept since 2011, plus a Telegram group where
people announce that they've paid. The circle lends 500,000–5,000,000 with no increase, ever, and no due
date pressure.

**Day 1.** He came to the app for a specific reason: Baqara 282 instructs believers to write debts down,
and he had been arguing for two years that the notebook should be digital. His first check was for riba,
and the app passed cleanly: no interest field, no late fee, no penalty, no service charge on a debt
anywhere. He was genuinely pleased.

**Days 2–4.** He got five circle members installed — the five young men with iPhones. On day 4 he recorded
his first real loan, 1.2 mln to a neighbour's son, who accepted the same evening. First value, and he
liked it: the direction sentence in plain Uzbek naming the person, the amount hero, the counterparty's
explicit acceptance.

**Day 5 — the witness.** He went looking for how to add his father as a **guvoh**. There is no witness
role anywhere: a group has exactly two roles, owner and member, and both are participants who end up in
the split maths (`NO-WITNESS`). He tried adding his father to a group and immediately saw his father
appear as a selectable debtor in the next expense form. He read out the verse to make his point: the
instruction is not only to write, it is to write *and* bring two witnesses. The product has no
representation of a person who observes and does not owe.

**Days 6–11 — the box.** The circle's actual object is a sandiq: a pot with a target, contributions in,
loans out. The app has no fund, no pool, no target amount, no contribution progress — a collection can
only be modelled as N separate one-directional debts owed personally to whoever typed them in (`FIT-02`).
He tried it: 30 separate debts owed to *him personally* is theologically and socially wrong, since the
money is the mahalla's, not his. He stopped after four.

**Days 12–20.** He kept using it for individual loans among the five installed members. Two frictions
annoyed him weekly. First `DEBT-6`: "Aniq toʻlash" reads in Uzbek as "pay exactly", which is what an
ordinary loan is; he selected it once for a plain qarz before the caption stopped him, and afterwards he
warned the others by voice message. Second, the group-debt acceptance document's language about an
"evidence package to the creditor on request" (`GRP-4`) sat badly with him — the ethic of qarzi hasana is
leniency toward a debtor in difficulty, not enforcement, and he did not like that the framing was applied
without being asked.

**Days 21–30.** Still active, five users, eleven recorded loans, seven accepted. He wants it to work.

> **Day 7 (uz, 4★)** — "Foizi yoʻq, jarima yoʻq — shuning uchun yoqdi. Qarzni yozib qoʻyish sunnat.
> Lekin mahalla sandigʻimiz uchun joy yoʻq."
>
> _"No interest, no penalty — that's why I liked it. Writing a debt down is the sunnah. But there's no
> place for our mahalla fund."_

> **Day 30 (uz, 3★)** — "Otam bilan 30 xonadonlik qarzi hasana halqamiz bor, faqat 5 tasi kira oldi.
> Guvoh qoʻshib boʻlmaydi — Qurʼonda ikki guvoh deyilgan, bu yerda guvoh degan tugmaning oʻzi yoʻq.
> Foiz yoʻqligi uchun rahmat."
>
> _"My father and I run a 30-household interest-free circle; only 5 could get in. You can't add a
> witness — the Qur'an says two witnesses, and here there is no witness button at all. Thank you for
> having no interest."_

**What he did instead:** the notebook stays. He now photographs each notebook page monthly and posts it
to the Telegram group, which he considers a better witness system than the app.

---

## 03 — Nodirbek Rasulov

**39, M, Chirchiq, Tashkent viloyat. Construction-materials trader (cement, armatura), two warehouses.
~18 mln UZS/month.** iPhone 13 Pro, iOS 26.0. Uzmobile, 4G. Oʻzbekcha. MyID verified.

**What brought him.** Eighteen months ago his business partner Ulugʻbek walked away owing him
**80,000,000 soʻm** on a shared cement consignment. There is no contract, one bank transfer of 22 mln,
and the rest was cash. Ulugʻbek now says the balance was settled. Nodirbek has an active claim with a
lawyer and no documentary spine for the cash half. A cousin sent him the app.

**Day 1 — the thing he came for is impossible.** He tried to enter the 80 mln retroactively and hit the
wall from three directions at once. There is no import of any existing record (`EFF-02`). There is no
placeholder counterparty — the picker lists only registered users (`DEBT-1`). And even if Ulugʻbek were
installed, the debt does not exist until *Ulugʻbek accepts it* (`FIT-01`, `DEBT-13`). The one person on
earth who will never tap Accept is the person he is in dispute with. He spent forty minutes looking for a
"my claim, unconfirmed" mode. There is none.

**Days 2–4.** He nearly deleted it. What stopped him was reframing: he could not document the past, but
he could make sure it never happened again. He got six people installed — two warehouse foremen, three
regular buyers, one supplier — out of thirteen he wanted.

**Day 5 — first value.** He recorded a 14 mln nasiya sale to a buyer who accepted within the hour. Seeing
the buyer's explicit acceptance land was, he said, the first time in two years he felt something had been
*written down properly*. He recorded five more that week; four accepted, one buyer installed and never
finished MyID (`FIT-01`).

**Days 6–15.** Working use. Problems accumulated in a specific order:

- `NO-PHOTO`: he cannot attach the delivery note (nakladnaya) photo, which is the actual evidence in his
  trade. The camera is used in exactly one place in the product — the MyID face scan.
- `DEBT-9` and `CHAT-1`: no note field, no message. His debts read "Sement" and nothing else. He cannot
  record "35 tonna, 12-omborga, Sardor qabul qildi."
- `ACT-1`: the entire Activity tab renders under one heading, **"Nomaʼlum sana"** — Unknown date. For a
  man building a paper trail, an undated ledger is close to comic.

**Days 16–24.** Two buyers repaid in cash. He recorded the handovers as the payer only where he was the
one paying; where he was the *receiver* he found there is no way to record having received cash
(`FLOW-01`) — the buyer had to do it from his own phone, and one of them took four days. Once settled, the
rows vanished from Activity and both balance lists (`ACT-2`), leaving him with no record that the 14 mln
had ever existed. He exported the CSV on day 22 and found it contained only what was still open.

**Days 25–30.** Still active. He now exports the CSV every Friday and mails it to himself, treating the
app as an entry surface and his mailbox as the archive.

> **Day 7 (uz, 2★)** — "Eski 80 mln ni yoza olmadim — sherigim tasdiqlashi kerak ekan, u esa boʻlmagan
> deydi. Yangilarini yozyapman."
>
> _"I couldn't record the old 80 million — my partner has to confirm it, and he says it never happened.
> I'm recording the new ones."_

> **Day 30 (uz, 3★)** — "Yangi savdolarim uchun ishlaydi, 4 kishi tasdiqladi va bu jiddiy narsa. Lekin
> nakladnoyni surat qilib qoʻsholmaysan, izoh yozolmaysan, toʻlangani esa roʻyxatdan butunlay yoʻqoladi.
> Har juma csv chiqarib oʻzimga pochta qilaman."
>
> _"It works for my new sales, 4 people confirmed and that is a serious thing. But you can't attach a
> photo of the delivery note, you can't write a note, and anything paid disappears from the list
> completely. Every Friday I export the CSV and mail it to myself."_

**What he did instead:** for the 80 mln, his lawyer is reconstructing from bank statements and witnesses.
The app plays no part in that case and never will.

---

## 04 — Dilorom Neʼmatova

**52, F, Samarqand city. Uzbek language and literature teacher, school #29, 27 years' service.
~3.1 mln UZS/month.** iPhone 8 handed down from her son, iOS 16.7 — cannot run iOS 18, let alone iOS 26.
Uzmobile, 4G. Oʻzbekcha, but she was schooled entirely in Cyrillic and reads Latin Uzbek slowly. MyID
verified on the third attempt, at her son's flat where the light was better.

**What brought her.** In 2024 she lent her pochcha (sister's husband) **12,000,000 soʻm** for a car
repair — cash, in her kitchen, no paper, her sister present. He has repaid nothing and, since March, says
the money was a gift for their daughter's wedding. Her sister has stopped taking sides. Her son, who
works in IT in Tashkent, installed the app on her phone and told her it would "fix this."

**Days 1–3.** Onboarding took three sessions across two days. The face scan failed twice in her kitchen
(iPhone 8 front camera, one ceiling bulb) and succeeded on the third try at her son's. The mid-signup
notification prompt (`ONB-8`) appeared while she was still working out what the app was and she pressed
"Don't Allow" reflexively, which she never undid. Between sessions she twice returned to a full-screen
**App Locked** wall (`ONB-9`) — app lock is on by default and she had never been asked about it.

**Day 4 — the discovery.** She got in, tapped the "+" on Home, and reached "Pick a person". Her pochcha
is not a Qarz-Qurs user. She synced contacts; he did not appear, because the server returns only numbers
that match a registered account. She rang her son. He explained, then explained again, then finally said
the sentence out loud: *the debt only exists once the other person accepts it.*

**Day 5.** She asked her pochcha, by phone, to install an app and confirm a 12 mln debt. He laughed and
hung up. She then spent an hour looking for a way to write it down anyway — a note, an unsent record, a
"claim" — and found the app's own instruction ("Record a debt") open the MyID sheet on one path and a
person-picker on the other, but never a text field for a name (`DEBT-1`, `EFF-02`).

**Day 6 — churn.** She stopped opening it. She left it installed because her son asked her to.

**Day 19.** Her son tried once more, from his own phone, to record it as a group debt and add his uncle by
directory search — which is possible (`GRP-2`) — but a group debt is always owed to whoever created the
form (`DEBT-5`, `FIT-03`), so it would have recorded his uncle as owing *him*, and it still needed
acceptance. He gave up too.

> **Day 7 (uz, 1★)** — "12 million qarzni yozib qoʻymoqchi edim. Pochcham «boʻlmagan» deydi. Dastur ham
> u tasdiqlamasa yozmaydi. Menga aynan shuning uchun kerak edi-ku."
>
> _"I wanted to write down a 12 million debt. My brother-in-law says it never happened. And the app won't
> record it unless he confirms. But that is exactly what I needed it for."_

> **Day 30 (uz, 1★)** — "Kelishgan qarzni yozadi, kelishmagan qarzni yozmaydi. Kelishgan qarzga dalil
> kerak emas-ku."
>
> _"It records a debt you agree on, and won't record one you don't. But a debt you agree on doesn't need
> proof."_

**What she did instead:** she wrote out, by hand, a two-page account of the loan with the date, the
amount and her sister's presence as witness, and gave a copy to her brother. That document — a tilxat
written eighteen months late — is now the only record that exists.

---

## 05 — Zulfiya Karimova

**34, F, Tashkent city (Mirzo Ulugʻbek). Data analyst at a payments company. ~32 mln UZS/month.**
iPhone 14, iOS 26.0. Beeline, 4G, plus home wifi. **Русский** in the app, English at work. MyID verified
without hesitation — her employer runs KYC and she regards MyID as the least of her exposures.

**What brought her.** She lends 2–5 mln fairly often to two colleagues and a cousin and has never had a
problem; what she wanted was a record she controls. She is professionally paranoid about address books:
she works next to a fraud team.

**Day 1 — the privacy read.** She read step 6/6's line — *"We only use phone numbers to find friends
already on Qarz-Qurs — nothing else leaves your phone"* — and immediately separated the two claims. "We
only *use* numbers" is not "we only *send* numbers", and the sync posts the entire phonebook to the
server, which then discards the numbers that don't match. Her objection, written verbatim in her own
notes: *"мой контакт-лист целиком уезжает на чужой сервер, а «мы удалим лишнее» — это обещание, а не
архитектура."* She skipped the sync.

**Days 2–8 — the trap closes.** With contacts skipped she could not start a single 1:1 chat. Contacts
offers no add-by-number, no directory lookup, no way to reach anyone who is not a matched phonebook link;
its search field only filters rows already loaded (`DEBT-3`). She found the app's own invite path, typed
her colleague's number, and got back "This person already has an account. Add them from your contacts." —
an instruction pointing at the screen that cannot do it. She tested the group route and found she could
reach anyone by directory phone search (`GRP-2`), but a group debt is always owed to the creator
(`DEBT-5`) and the form's advice to "open a direct chat with them" leads nowhere (`DEBT-4`).

**Day 9 — she caves.** She created a fresh iOS contact card set — deleted nothing, just accepted it — and
synced. Three of her seven people appeared. First value the same evening: a 3 mln loan to a colleague,
accepted in six minutes. She was annoyed at herself.

**Days 10–19.** Two more findings sharpened her view. `DEBT-14`: a stranger can add her to a group by
name-prefix or phone search with no invitation, no consent step and no notification in the add action,
and then file a debt naming her — the debt requires acceptance, but the unwanted group and the
legally-framed document arrive first. And `FIT-BLOCK`: there is no block and no report anywhere in the
app, in any of the three languages. For a product where any registered user can open a money thread
against you, she considered that indefensible.

**Days 20–30.** Still installed, still used for three people, still resentful. She has not recommended it
to anyone at work.

> **Day 7 (ru, 2★)** — "Написано «ничего кроме номеров не покидает телефон», а по факту заливается вся
> книга контактов целиком. И без синхронизации нельзя открыть вообще ни один чат."
>
> _"It says 'nothing but numbers leaves your phone', but in fact the whole address book gets uploaded.
> And without syncing you can't open a single chat at all."_

> **Day 30 (ru, 2★)** — "Сдалась и залила контакты, иначе приложение бесполезно. Приватность тут не
> опция, а выключатель всего приложения. Плюс любой человек может добавить меня в группу и записать на
> меня долг, а кнопки «заблокировать» нет."
>
> _"I gave in and uploaded my contacts, otherwise the app is useless. Privacy here isn't an option, it's
> an on/off switch for the whole app. Also anyone can add me to a group and file a debt against me, and
> there's no block button."_

**What she did instead:** she keeps a private Notes file with dates and amounts, and uses the app only as
the acceptance mechanism.

---

## 06 — Aybek Seytnazarov

**31, M, Nukus, Qoraqalpogʻiston. School IT teacher; repairs phones at home in the evenings.
~4 mln UZS/month.** iPhone XR bought used in 2021, iOS 18.7 — the XR cannot run iOS 26. Uzmobile, 3G at
home, 4G near the centre. Karakalpak is his first language; the app has no Karakalpak, so he runs it in
Oʻzbekcha and reads it fine. MyID verified.

**What brought him.** In February he lent his cousin **3,500,000 soʻm** for a bus ticket and a month's
rent; the cousin left for Aqtobe in Kazakhstan and now sends money home irregularly. Nothing was written.
Aybek wanted a record both of them could see, mostly so the family aunts would stop mediating.

**Days 1–2.** Onboarding fine. He synced contacts, found nobody, and messaged his cousin the invite text.

**Days 3–10.** His cousin tried. He is on a Kazakh +7 SIM. Step 1/6 shows a fixed, non-tappable "+998"
beside a 9-digit numeric field: there is no country control at all, and the wire value is always `998` +
9 digits (`ONB-10`). His cousin's old Uzbek number is dead. Over eight days they tried: an Uzbek SIM
posted by bus (never arrived), his cousin's brother's number (wrong person on the acceptance document),
and finally his cousin buying a roaming Ucell eSIM, which he abandoned when he saw the passport-and-face
requirement on top of it.

**Day 11 — churn.** Aybek deleted it. His comment to his brother: the app doesn't record a debt between
two people, it records a debt between two phone numbers, and one of ours is in another country.

He noted one more thing on the way out, professionally: with 3G at home, every failed request sat on the
primary button for the full 60-second URLSession default before erroring, with no cancel (`NET-N1`), and
with no signal the app shows nothing at all — no cached balance, no cached chat (`NET-N2`, `NET-01`).

> **Day 7 (uz, 2★)** — "Amakivachcham Qozogʻistonda, +7 raqami bilan roʻyxatdan oʻta olmaydi. Faqat
> +998. Boshqa davlat tanlash yoʻq."
>
> _"My cousin is in Kazakhstan, he can't register with a +7 number. Only +998. There's no country
> picker."_

> **Day 30 (uz, 1★)** — "Qarzim odam bilan emas, telefon raqami bilan bogʻlanar ekan. Migrantlar uchun
> umuman ishlamaydi. Oʻchirdim."
>
> _"It turns out my debt is tied to a phone number, not to a person. It doesn't work for migrants at
> all. Deleted."_

**What he did instead:** a pinned message in their Telegram chat with the amount and the date, edited
each time money arrives.

---

## 07 — Hasan Tojiboyev

**58, M, Qoʻqon, Fargʻona. Retired schoolteacher (36 years), now runs a small hardware doʻkon on the
corner. ~7 mln UZS/month.** iPhone 11 bought used at the Qoʻqon bozor in 2023, iOS 18.5. Ucell, 4G.
Oʻzbekcha, but he is Cyrillic-schooled and sounds out Latin words; his son set the app up. MyID verified
— his son did the whole thing on his behalf while he held the phone still.

**What he is replacing.** A daftar under the counter, 22 regular customers on nasiya, amounts
50,000–900,000, settled at salary time. He is observant, refuses to add anything for lateness, and quotes
the verse about writing debts down when anyone asks why he keeps the book so carefully.

**Days 1–5.** Slow going. He liked two things immediately: there is nowhere in the app to add interest or
a penalty, and the Profile screen let him raise the text size app-wide without going into iOS Settings —
he set "Juda katta" and said it was the first app that had ever asked.

**Day 6 — first value.** Three of his 22 customers have iPhones. He recorded a 400,000 nasiya for one of
them and it was accepted the next morning. He was pleased for about a day.

**Days 7–12.** The rest did not follow. Of the other 19: eleven on Android, five on keypad phones, two on
iPhones too old for the deployment target, one refused MyID for a shop ledger. He tried the invite flow
and got a share message containing his own phone number and no link, under a footer admitting invite
codes cannot be redeemed in the app (`FIT-04`, `DEBT-2`, `DEBT-20`).

Two other things wore him down. `ACT-1`: the whole Activity tab under one heading reading **"Nomaʼlum
sana"**, which for a man whose entire method is dating each line is not a cosmetic problem. And the Uzbek
itself: `LOC-N4`'s "element" on the Receive and Pay screens ("Toʻlov uchun elementlar yoʻq"), and five
different words for "settled" across screens (`LOC-N3`). He asked his son whether "Hisoblashtirilgan" was
a word. It is not.

**Day 13 — churn.** He put the daftar back on the counter and stopped opening the app.

> **Day 7 (uz, 2★)** — "Foiz qoʻshadigan joyi yoʻq — bu toʻgʻri, shuning uchun 2 yulduz beryapman.
> Lekin 22 qarzdorimdan 3 tasida iphone bor."
>
> _"There's nowhere to add interest — that's right, and that's why I'm giving 2 stars. But of my 22
> debtors, 3 have iPhones."_

> **Day 30 (uz, 1★)** — "Hamma yozuv «Nomaʼlum sana» degan sarlavha ostida turibdi. Sanasi boʻlmagan
> qarz daftari — daftar emas. Daftarimni qaytarib qoʻydim."
>
> _"Every entry sits under a heading that says 'Unknown date'. A debt book with no dates is not a debt
> book. I put my notebook back."_

**What he did instead:** the daftar, unchanged, plus a habit his son taught him of photographing the page
each Sunday.

---

## 08 — Malika Sattorova

**29, F, Andijon city. Pharmacist at a private apteka. ~4.5 mln UZS/month.** iPhone 12, iOS 26.0.
Beeline, 4G. Oʻzbekcha. MyID verified.

**What brought her.** For her wedding in 2025 her husband's family put in **25,000,000 soʻm** across four
contributors — two brothers-in-law, an aunt, and her father-in-law — with no agreement about what was a
loan and what was a gift. Eighteen months on, one brother-in-law has begun mentioning "the money" at
family gatherings. She wanted everyone looking at the same number before it turned into something worse.

**Days 1–3.** She got three of the five installed: both brothers-in-law (young, iPhones) and the aunt's
daughter acting for her aunt. The father-in-law has a Samsung and would not have used it anyway.

**Day 4 — first value.** She recorded three separate 1:1 debts, one per contributor, with herself as the
debtor ("I owe them"). All three had to be accepted — and here she hit `DEBT-13`: on "I owe them" the
*creator* is the only participant who accepts, so she had to send each debt for approval and then sign her
own IOU. Five steps for what she experienced as one decision, and the people she says she owes were never
asked. Her brother-in-law's reaction was, in fact, the useful part: he saw the numbers in the app and
corrected one of them downward by 2 mln, which is exactly the conversation she wanted.

**Days 5–14.** Steady, low-volume use. Two gaps mattered to her:

- `NO-WITNESS`: she wanted her father-in-law on the record as the person who was present, since he is the
  family authority. There is no observer role; adding him to a group would have made him a participant in
  the split.
- `DEBT-9` and `CHAT-1`: she cannot write "toʻyxona depoziti, 12-mart" against a line. Title only, and
  the acceptance document's own "Note" row is always blank because no create path ever sends one.

**Days 15–30.** She settled 6 mln of it in cash and hit the receiver-side problem in mirror image: she was
the payer, so she could record the handover, and her brother-in-law confirmed it from the pair chat within
an hour. That worked. She did notice that after confirming, the settled amount disappeared from every
list (`ACT-2`) and there is no payment history anywhere (`PAY-18`) — the confirmed handover survives only
as a row inside the chat thread.

> **Day 7 (uz, 3★)** — "Toʻyga olingan pulni yozib qoʻydik, 3 qarindosh tasdiqladi — bu yaxshi boʻldi.
> Lekin izoh yozadigan joy yoʻq, qaynotamni guvoh qilib qoʻsholmadim."
>
> _"We wrote down the wedding money and 3 relatives confirmed it — that turned out well. But there's no
> place to write a note, and I couldn't add my father-in-law as a witness."_

> **Day 30 (uz, 3★)** — "Oilada janjal kamaydi, hamma bir xil raqamni koʻrib turibdi. Lekin na rasm,
> na xabar yozib boʻladi. Telegram baribir yonida turadi."
>
> _"There are fewer arguments in the family, everyone is looking at the same number. But you can't attach
> a photo or write a message. Telegram still sits next to it."_

**What she did instead:** kept Telegram for the conversation and the app for the number.

---

## 09 — Rustam Yagudin

**47, M, Tashkent city (Chilonzor). Tatar-Uzbekistani. Runs a small yuridik xizmat office next to a
notary; drafts contracts, tilxats and claims. ~14 mln UZS/month.** iPhone 12, iOS 18.6 — he refuses `.0`
releases on principle and will update in October. Beeline. **Русский**. MyID verified.

**What brought him.** Clients ask him twice a week to draft a расписка for a private loan. He wanted to
know whether an app record could substitute, because it would be a service he could recommend and charge
nothing for.

**Days 1–4.** He ran a proper test: three real loans with three clients who agreed to install, plus two
staged ones with his own staff. Five installed of the eight he asked.

**Day 5 — first value, and a genuine compliment.** He read the acceptance flow carefully and was
impressed. Identity is MyID-verified, the acceptance is explicit rather than implied, the document is
versioned, and the server stores a SHA-256 content hash of the exact text alongside the timestamp, IP,
user agent, device id, app version and locale, refusing any later acceptance of a different document. In
his professional opinion that is materially stronger than the WhatsApp screenshots he normally sees.

**Days 6–16 — and then the four problems.**

1. **None of it can leave the app** (`LEGAL-CLAIM`). No PDF, no signed export, no verification page, no
   way to hand a client anything but a plain-text share receipt. A hash nobody can see or check is not
   evidence, it is a rumour about evidence.
2. **No ЭЦП.** Uzbek practice for a document with real weight is an electronic digital signature or a
   notarized paper. The app produces neither, and the badge saying "Huquqiy dalil bilan qayd etilgan" —
   which a client reads as court-usable proof — is stamped on the strength of a server flag, before
   anyone has accepted anything.
3. **`GRP-4`**: every group expense is force-marked as a legal instrument, with no disclosure on the form
   and no way to opt out (the validator rejects an explicit `false`). Meanwhile **`DEBT-10`**: a private
   1:1 loan is silently *not* marked. He wrote in his notes that the product applies its strongest legal
   framing to a restaurant bill and its weakest to a 20 mln loan.
4. **`ONB-5`**: the offer and personal-data consent — the one tick that is legally load-bearing — is
   English-only, on a Russian and Uzbek market. He considered this the most likely thing to be
   challenged.

**Days 17–30.** He kept it for two clients whose counterparties were already users, and stopped
mentioning it otherwise. He drafted a one-page note to the developer he never sent.

> **Day 7 (ru, 3★)** — "Хеш, MyID, IP, время акцепта — всё это внутри есть, и это серьёзно сделано.
> Только показать клиенту нечего: выгрузки акцепта нет."
>
> _"Hash, MyID, IP, acceptance timestamp — it's all in there and it's seriously done. Only there's
> nothing to show the client: there's no export of the acceptance."_

> **Day 30 (ru, 2★)** — "Групповой расход автоматически становится «юридическим» без спроса и без
> возможности отключить, а личный заём — наоборот, никогда. Это перевёрнуто. И согласие на обработку
> данных на английском — в Узбекистане."
>
> _"A group expense automatically becomes 'legal', without asking and with no way to turn it off, while a
> private loan never is. That's inverted. And the personal-data consent is in English — in Uzbekistan."_

**What he did instead:** he still writes tilxats. He now tells clients the app is "хорошая привычка, но не
документ" — a good habit, not a document.

---

## 10 — Feruz Nazarov

**36, M, Buxoro city. Tajik-Uzbek. Owns five cars run as a taxi fleet; drivers pay him a daily plan.
~12 mln UZS/month.** iPhone 13, iOS 26.0. Mobiuz, 4G. Tajik at home, app in Oʻzbekcha. MyID verified.

**What he is replacing.** A WhatsApp note-to-self and a lot of remembering. Each driver owes 150,000–
200,000 per day; some fall two or three days behind. He is observant and has never charged a soʻm for
lateness, which he mentions unprompted and is proud of.

**Days 1–6.** Two of five drivers have iPhones; the other three are on Redmi and Galaxy A-series. He got
the two on and recorded their plan debts. Day 7 was his first real value: one driver fell three days
behind, and instead of the usual argument they both looked at the same figure.

**Days 7–16.** The daily grind killed it. There is no recurring debt, no template, no repeat-last, no
duplicate anywhere in the app or the server (`EFF-01`). Two drivers × six days a week meant typing the
same title and the same 150,000 into an empty form twelve times a week, each time also picking a mode and
a direction. The "Period" field looked like it might automate something; it is decorative free text that
nothing reads (`EFF-03`, `EXP-3`).

He also hit `FLOW-01` repeatedly: when a driver handed him cash — which is every single day — only the
*driver* can start the settlement, and one of his two drivers would not open the app for days at a time.
Feruz could see the debt but could not close it.

**Day 17 — churn.** He stopped. His last action was a CSV export he never opened.

> **Day 7 (uz, 2★)** — "Foiz va jarima yoʻq — bu toʻgʻri. Lekin har kuni bir xil 150 mingni qoʻlda
> yozaman, takrorlash tugmasi yoʻq."
>
> _"No interest and no penalty — that's right. But every day I type the same 150 thousand by hand,
> there's no repeat button."_

> **Day 30 (uz, 2★)** — "5 haydovchimdan 2 tasi kira oldi, qolganlari android. Pulni olganimni oʻzim
> yoza olmayman — faqat toʻlovchi yozadi. Daftarga qaytdim."
>
> _"2 of my 5 drivers could get in, the rest are on Android. I can't record that I received the money
> myself — only the payer can. I went back to the notebook."_

**What he did instead:** back to the WhatsApp note-to-self, with a photo of the day's cash.

---

## 11 — Ozoda Matyakubova

**44, F, Urganch, Xorazm. Fabric stall at the Urganch bozor, in a container. ~9 mln UZS/month, highly
variable.** iPhone XR bought used in 2022, iOS 18.6 — cannot run iOS 26. Ucell; 3G near the stall, often
nothing at all inside the container row. Oʻzbekcha. **MyID refused.**

**What brought her.** Eighteen regular customers on nasiya, a school exercise book, and a bad month last
autumn when two customers denied the amounts. Her niece told her about the app.

**Days 1–3.** She reached step 3/6 and stopped dead. The screen asked for her birth date, her passport
series and number, and a live scan of her face. Her reaction was not about biometrics in the abstract: it
was that the *state* is on the other end of MyID and her stall's nasiya book has never been visible to
anyone. She said, and meant, "soliqchi koʻrib qolsa nima boʻladi" — what happens if the tax man sees it.
She was also not reassured that the Welcome screen had told her MyID was optional; she took the "Skip for
now" and landed on a Chats tab that is one full-screen **"MyID orqali tasdiqlang"** card with a single
button (`FIT-GATE-1`, `ONB-4`), a Home with the same card where the chats strip should be, and nothing
recordable anywhere.

She then looked for a phone number to ask a question. There is none anywhere in the app — Legal & Privacy
has exactly two rows, Terms and Privacy Policy (`FIT-SUPPORT`).

**Day 3 — churn.** She deleted it and told two other stallholders not to bother.

Note for the record: her refusal is not irrational and is not a UX failure to be copy-written away. The
product asks a bozor trader to bind a private cash ledger to a government identity before she is allowed
to write a single line. `FIT-GATE-2` establishes that no wepay route requires this — it is a client-side
policy — which makes it, for her, a price with nothing on the other side.

> **Day 7 (uz, 1★)** — "Yuzimni skanerlab, pasportimni soʻradi. Doʻkon daftariga bularning nima keragi
> bor?"
>
> _"It scanned my face and asked for my passport. What does a shop ledger need all that for?"_

> **Day 30 (uz, 1★)** — "Ichkariga kirmadim. Mijozlarimning ismi va puli begona serverda turishini
> istamayman. Telefon raqami ham yoʻq soʻrasang."
>
> _"I never got inside. I don't want my customers' names and money sitting on someone else's server.
> And there's not even a phone number to ask."_

**What she did instead:** the exercise book, and since November she photographs each customer's page and
sends it to them on Telegram — which she now describes, correctly, as her proof system.

---

## 12 — Shohruh Alimov

**23, M, Jizzax city. Fourth-year economics student, lives in the dormitory. ~1.5 mln UZS/month
(stipend + parents).** iPhone SE (2020) bought used, iOS 26.0. Ucell, 4G, campus wifi. Oʻzbekcha. MyID
verified in two minutes.

**What brought him.** A coursemate borrowed **1,800,000 soʻm** in December, promised it by February, and
has since stopped replying. Shohruh has a Telegram chat as his only evidence and wanted something firmer.

**Day 1.** He tried to record the 1.8 mln. The coursemate is not on the app, will not install, and even if
he did, the debt requires his acceptance (`FIT-01`, `DEBT-13`). Shohruh worked this out in about ten
minutes and, being 23, shrugged and used the app for something else.

**Day 2 — first value.** He and four dormmates — all iPhone owners, all already MyID-verified for their
bank cards — started splitting food and taxi money. This is the one configuration in this cohort the
product genuinely fits: small circle, everyone installed, amounts small, settlement face-to-face, good
wifi.

**Days 3–30.** Heavy, cheerful use. Roughly forty group expenses and eleven 1:1 debts in the month. His
irritations were real but small next to the value:

- `SPLIT-1` and `SPLIT-2` bit him constantly. 100,000 for three people previews as "≈ 33 333 soʻm" with an
  enabled Create button, then buzzes and refuses, because a soʻm cannot be split further. He learned to
  type 99,000 or to use Custom and do the long division himself (`SPLIT-3`).
- `ACCEPT-1`: twice a flatmate's share sat unaccepted for days because the only route to the Accept card
  for a standalone group expense is the push notification, and one of them has notifications off.
- `ACT-1` again: "Nomaʼlum sana" over everything, which he found funny rather than damning.
- `EDIT-1`: one mistyped expense is permanently in the thread.

> **Day 7 (uz, 4★)** — "Yotoqxonada ovqat va taksi pulini boʻlishishga zoʻr. Lekin pulini bermay ketgan
> kursdoshimni yoza olmadim — u roʻyxatdan oʻtmagan."
>
> _"Great for splitting food and taxi money in the dorm. But I couldn't record the coursemate who left
> without paying — he isn't registered."_

> **Day 30 (uz, 4★)** — "Bir oy 4 kishi ishlatdik, hisob toza, janjal yoʻq. 3 kishiga 100 mingni boʻlsang
> qabul qilmaydi, 99 ming yozishga oʻrgandik :) Toʻlangani roʻyxatdan yoʻqolib ketadi, sana ham koʻrinmaydi."
>
> _"Four of us used it for a month, the accounts are clean, no arguments. It won't accept splitting
> 100,000 three ways, we learned to type 99,000 :) Anything paid disappears from the list, and there are
> no dates either."_

**What he did instead:** for the 1.8 mln, nothing — he has written it off and still has the Telegram chat.

---

## 13 — Sanobar Yoʻldosheva

**41, F, Qarshi, Qashqadaryo. Mahalla women's committee member; secretary of a 16-woman gap.
~3 mln UZS/month.** iPhone 11, iOS 26.0 (her son updated it). Humans, 4G. Oʻzbekcha. MyID verified on the
second try.

**What brought her.** Last autumn the gap ended in a public argument about whether one woman had paid her
turn. Sanobar, as secretary, was blamed. She wanted a record that was not her own handwriting.

**Days 1–5.** She got two of the sixteen installed. The rest: nine Android, three keypad, one iPhone 7,
one who refused MyID. She persisted anyway because the two who installed were the two she most needed —
including the woman from last autumn.

**Days 6–8 — the shape is wrong.** A gap is a rotating pot: everyone contributes monthly, one person
receives. The app has no fund, no pot, no target, no contribution tracking (`FIT-02`) — a collection can
only be N separate one-directional debts owed personally to whoever created them. Recording the gap this
way would make Sanobar the personal creditor of fifteen women, which is precisely the accusation she was
trying to escape.

She also looked for a witness role, because a gap's whole social structure is public observation
(`NO-WITNESS`), and for a way to attach the photo of the signed turn-list she keeps (`NO-PHOTO`). Neither
exists.

**Day 8 — churn.** She stopped. The gap continues on paper with two witnesses signing each turn, which is
what it had before the argument and what it went back to after.

> **Day 7 (uz, 1★)** — "Gapimiz uchun umumiy sandiq yoʻq ekan. Har bir ayolga alohida qarz yozish kerak,
> hammasi menga qarzdor boʻlib chiqadi. Bizning gap bunday emas."
>
> _"There's no shared pot for our gap. You have to write a separate debt for each woman, and they all
> come out owing me. That's not what our gap is."_

> **Day 30 (uz, 1★)** — "Oʻtgan yilgi janjal takrorlanmasin deb oʻrnatgandim. Guvoh yoʻq, sandiq yoʻq,
> rasm ham qoʻyib boʻlmaydi. Qogʻozda qoldik."
>
> _"I installed it so last year's argument wouldn't repeat. No witness, no pot, you can't even attach a
> photo. We stayed on paper."_

**What she did instead:** a ruled A3 turn-sheet on the wall of the meeting room, signed by two women each
month. Analogue, and it has the witness role the app does not.

---

## 14 — Bahodir Ismoilov

**33, M, Termiz, Surxondaryo. Customs broker. ~15 mln UZS/month.** iPhone 14 Pro, iOS 26.0. Beeline, 4G.
Russian and Uzbek; app in **Русский**. MyID verified without concern — he authenticates against state
systems daily for work.

**What brought him.** Two things. A 30 mln loan to a partner who moved to Russia and pays back
irregularly, and a working habit of small inter-colleague loans in an industry where everyone knows
everyone. His privacy concern is narrow and professional: his phonebook is a client list, and he will not
upload it.

**Days 1–5 — the workaround.** He skipped contacts sync, hit `DEBT-3` immediately (no add-by-number, no
directory lookup, search filters only loaded rows), and then did something almost nobody else in the
cohort did: he read the group flow and realised **Group → Add members** is a server-backed search over the
entire user directory, matching a 7+ digit phone or a 3+ character name prefix, with people added
immediately as ACTIVE members with no invitation and no consent step (`GRP-2`, `DEBT-14`). He created a
group called "Rabochie", added six colleagues by phone number without ever granting contacts permission,
and used group debts.

**Day 6 — first value.** Two 5 mln colleague loans recorded and accepted. The workaround holds.

**Days 7–20 — where the workaround runs out.** A group debt's creditor is hardcoded to whoever opened the
form (`DEBT-5`, `FIT-03`): everything he records is owed *to him*. When a colleague fronted money for him,
he could not record it at all. The form's own caption told him to "open a direct chat with them" — and
there is no route from a group member to a 1:1 chat anywhere in the product; the app's only
pair-creation entry point is Contacts, which requires the phonebook he refused to give (`DEBT-4`). He
described this as the app instructing him to press a button that does not exist.

He also noticed, uneasily, that the workaround he was using is the same mechanism by which a stranger
could add *him* to a group and file a debt naming him, with no consent step and no block anywhere in the
app (`DEBT-14`, `FIT-BLOCK`).

**Days 21–30.** Still active, six colleagues, eleven debts, one-directional. The 30 mln partner in Russia
was never reachable — a +7 number cannot register (`ONB-10`) — so his original reason remains
undocumented.

> **Day 7 (ru, 3★)** — "Контакты не дал — и оказалось, что личный чат тогда вообще не открыть. Обошёл
> через поиск в группе, работает. Но там долг всегда мне, и никогда наоборот."
>
> _"I didn't give contacts — and it turned out you then can't open a personal chat at all. I got around it
> through the group search, it works. But there the debt is always owed to me, never the other way."_

> **Day 30 (ru, 3★)** — "Пользоваться можно, если не отдавать телефонную книгу и всё делать через
> группу. Само приложение пишет «откройте личный чат» — а такой кнопки в природе нет. И партнёр в
> России с +7 зарегистрироваться не может."
>
> _"You can use it if you don't hand over your address book and do everything through a group. The app
> itself says 'open a direct chat' — and no such button exists in nature. And my partner in Russia with a
> +7 can't register."_

**What he did instead:** kept a spreadsheet for the Russia partner and used the app only for colleagues.

---

## 15 — Nigora Yusupova

**37, F, Tashkent city (Yunusobod). Uzbek-language editor at a publishing house; edits textbooks.
~8 mln UZS/month.** iPhone 12 mini, iOS 26.0. Ucell, 4G. Oʻzbekcha. MyID verified.

**What brought her.** She lent a close friend **6,000,000 soʻm** in 2024 for a medical bill. The friend
has paid back 1.5 mln and now behaves as though the matter is finished. Nigora will not confront her and
wanted something neutral standing between them.

**Days 1–3.** The friend did install — this is one of the few cases in the cohort where the counterparty
cooperated — but never completed MyID. She got as far as the passport screen and stopped, and the app's
own Contacts row for her then reads "They need to verify with MyID before you can start a money chat."
(`FIT-01`, `FIT-GATE-1`). So the debt Nigora came for still could not be recorded.

**Day 4 — first value, sideways.** She recorded three small debts with her sister and two colleagues
instead. Modest, but real.

**Days 5–30 — the professional reading.** Nigora is a language editor and could not stop cataloguing. She
kept a list, which is reproduced here because every item is in the ledger:

- "Push habarnomalar" in Profile — a misspelling of *xabarnomalar*, and a different word from
  "bildirishnoma" used two screens away (`LOC-N1`).
- "Element" eleven times on the Receive and Pay screens, which in Uzbek reads as a chemical element
  (`LOC-N4`). The same file uses "yozuv" and "band" for the same idea elsewhere.
- Case suffixes detached after interpolated names: "Siz Alisher ga qarzdorsiz" instead of "Alisherga"
  (`LOC-N5`). She noted, correctly, that even attaching them would not be enough, because the dative
  harmonises after k/q — "Malikka", not "Malikga".
- Five renderings of "settled", one of which, "Hisoblashtirilgan", is not a word (`LOC-N3`).
- "Juftlik" as the label for a 1:1 money conversation, which reads as *a couple* (`LOC-N8`).
- "Hisobni Oʻchirish" — the single title-cased string in the entire file, on the irreversible action
  (`LOC-N10`).
- "4 element" without the mandatory numeral classifier, while the app's own stringsdict gets "%d ta
  element" right one screen away (`LOC-N11`).

**Days 20–30.** Still installed, lightly used. She sent the list to nobody because there is no support
route in the app (`FIT-SUPPORT`).

> **Day 7 (uz, 2★)** — "Ishlashi mumkin, lekin oʻzbekchasi muharrirdan oʻtmagan. «Element», «Juftlik»,
> «Push habarnomalar» — bittasi ham toʻgʻri emas."
>
> _"It could work, but the Uzbek hasn't been through an editor. 'Element', 'Juftlik', 'Push habarnomalar'
> — not one of them is right."_

> **Day 30 (uz, 2★)** — "Bitta holatga besh xil nom: «Toʻlangan», «Hisob-kitob qilingan»,
> «Hisoblashtirilgan» — oxirgisi umuman soʻz emas. Ism qoʻshimchalari ajratib yozilgan: «Alisher ga
> qarzdorsiz». Pul haqidagi dasturda soʻz aniq boʻlishi shart. Dasturchiga yozmoqchi edim, ilovada
> murojaat qiladigan joy yoʻq."
>
> _"Five names for one state: 'Toʻlangan', 'Hisob-kitob qilingan', 'Hisoblashtirilgan' — the last isn't a
> word at all. Name suffixes are written detached: 'Alisher ga qarzdorsiz'. In an app about money the
> wording has to be exact. I wanted to write to the developer; there's nowhere in the app to do it."_

**What she did instead:** nothing about the 6 mln. She has decided to let it go, which she says is easier
than asking a friend to scan her face.

---

## 16 — Ulugʻbek Xolmatov

**49, M, Margʻilon, Fargʻona. Owns a small silk workshop, eight weavers. ~11 mln UZS/month. Saving for
hajj.** iPhone 13, iOS 18.7 — he has not updated and does not intend to. Ucell, 4G. Oʻzbekcha. MyID
verified.

**What brought him.** He advances thread and yarn money to weavers and small sums to two suppliers, and
he is meticulous that nothing he does carries an increase. He had heard the app "has no interest" and
wanted to verify that himself.

**Days 1–3 — the audit.** He went looking for riba and found none: no interest field, no late fee, no
penalty, no service charge, and the only lateness signal in the whole product is a passive overdue pill
on your own screen (`DUE-1`). He approved. He recorded his first advance on day 3 and it was accepted.

**Day 4 — the scare.** Creating a second debt he selected **"Aniq toʻlash"** (Repay Exact), because in
Uzbek that reads as *pay exactly this amount*, which is exactly what a qarz hasan is. The caption
underneath stopped him: the mode means the person *collecting* must hand the same sum back afterwards,
opening a reverse obligation against the lender once the loan is repaid (`DEBT-6`). He switched back to
"Faqat yigʻish", but he was shaken, and he told the other two workshop owners in his row to "watch that
button". He would have preferred the labels to describe the money, not the mechanism.

**Days 5–12 — the currency question.** Two of his supplier debts are in dollars. He looked at the pay flow
and did not like what he saw for his own reasons: the app converts at a rate the server re-derives at
execution rather than the one shown at review (`PAY-8`), and the receipt admits the drift after the fact.
For a man who is careful that a currency exchange is spot and agreed, "we convert at the rate shown when
you review" being untrue is not a UX bug, it is a category he avoids. He kept his dollar debts on paper.

**Day 14 — the mistake that cannot be undone.** He typed **5,000,000** where he meant 500,000 on a group
expense and finalized it. There is no edit, no cancel, no void: the backend has no update route for an
expense in any scope, and delete requires DRAFT status with zero obligations (`EDIT-1`). The wrong figure
is permanently in the thread and every participant was asked to accept it. He had to ring three people
and ask them to reject.

**Days 15–30.** Reduced use — four counterparties, soʻm only, no groups.

> **Day 7 (uz, 3★)** — "Foiz va jarima yoʻqligi juda yaxshi, buning uchun rahmat. Lekin «Aniq toʻlash»
> tugmasi chalgʻitadi: men oddiy qarz deb tanladim, pastdagi izohni oʻqib toʻxtadim."
>
> _"It's very good that there's no interest and no penalty, thank you for that. But the 'Repay Exact'
> button is misleading: I chose it thinking it was an ordinary loan, and only stopped after reading the
> caption underneath."_

> **Day 30 (uz, 2★)** — "500 ming oʻrniga 5 million yozib yuboribman. Tuzatib ham, oʻchirib ham
> boʻlmaydi — guruhda shu xato turibdi va hammadan qabul qilishni soʻradi. 3 kishiga qoʻngʻiroq qilib
> «rad eting» dedim. Dollarli qarzlarni qogʻozda qoldirdim, kurs koʻrsatilganidan boshqa chiqadi."
>
> _"I typed 5 million instead of 500 thousand. It can't be corrected or deleted — the mistake just sits
> in the group and it asked everyone to accept it. I had to phone 3 people and tell them to reject. I
> left my dollar debts on paper, the rate comes out different from the one shown."_

**What he did instead:** soʻm advances in the app, dollar dealings in a notebook.

---

## 17 — Vitaliy Pak

**40, M, Tashkent city (Sergeli). Korean-Uzbekistani. Owns two coffee kiosks with three partners.
~20 mln UZS/month.** iPhone 15, iOS 26.0. Beeline, 4G. **Русский**. MyID verified on day 2 after a day of
hesitating — his reasoning was that his bank already holds his biometrics, so the marginal exposure was
small.

**What brought him.** Four people, shared costs, cash everywhere, and one argument in June about who had
put in what for a grinder. He wanted the four of them looking at one ledger. On paper he is the ideal
user: small closed group, everyone on iPhone, everyone MyID-capable, all in one city.

**Days 1–4 — it works.** All three partners installed. He created a group, recorded seven shared expenses
with equal and custom splits, and everyone accepted. He was genuinely enthusiastic and said so to two
other kiosk owners.

**Days 5–14 — the cash problem.** Then they started settling, which for them means one partner handing
another 2–3 mln in notes at the kiosk. And a group cash handover in this product can never be confirmed
(`PAY-B1`): the payer records it and sees "Cash confirmation pending"; the receiver gets a push reading
"There is a new update in your account." that deep-links to the group chat, where **nothing about the
handover renders at all** — the timeline is built only from expenses, debts and bundles, and the group's
pending-cash card lists only the reader's own outgoing handovers. The receiver has no surface on which to
confirm.

It got worse in the way the ledger predicts. The pending request silently locked the debt out of payment
while every "how much do I owe" screen still showed the full amount (`PAY-B2`), so his partner tapped Pay
again, hit Review, and landed on a green "Already Paid — Nothing left to pay for this item" seal
(`PAY-16`). Two screens, one tap apart, asserting opposite facts, with 2.4 mln in cash already on the
counter. After 24 hours even Vitaliy's own local reminder of the handover expired (`PAY-1`), leaving the
group with a debt nobody could pay and no request anyone could cancel.

**Days 15–25.** Three handovers stuck in this state. They went back to settling in Telegram and treating
the app as read-only.

**Day 26 — churn, and one last insult.** He went to Profile → Delete Account and was refused: "Settle
every open amount before deleting your account." with a single OK button and no support link
(`FIT-DEL`, `FIT-SUPPORT`). The open amounts are open *because of the cash bug*. He deleted the app off
the phone instead and left the account behind.

> **Day 7 (ru, 3★)** — "Вчетвером зашли, расходы делятся нормально, спорить перестали. Но партнёр отдал
> наличные и подтвердить это в группе не может — у него на экране этого просто нет."
>
> _"The four of us got in, expenses split fine, we stopped arguing. But my partner handed over cash and
> can't confirm it in the group — it simply isn't on his screen."_

> **Day 30 (ru, 1★)** — "Три передачи налички зависли навсегда. На одном экране «должен 2,4 млн», на
> следующем «уже оплачено, платить нечего». Хотел удалить аккаунт — не даёт, пока висит долг. А долг
> висит из-за их же бага. Замкнутый круг, снёс приложение."
>
> _"Three cash handovers are stuck forever. On one screen 'you owe 2.4 million', on the next 'already
> paid, nothing to pay'. I wanted to delete my account — it won't let me while a debt is open. And the
> debt is open because of their own bug. A closed circle; I deleted the app."_

**What he did instead:** a shared Google Sheet, which one of the partners had suggested on day 1.

---

## 18 — Oybek Sharipov

**35, M, Navoiy city. Shift engineer at the mining-metallurgical combine. ~13 mln UZS/month.**
iPhone 12, iOS 26.0. Uzmobile, 4G. Oʻzbekcha. MyID verified.

**What brought him.** In 2024 he lent a friend **20,000,000 soʻm** for a car. The friend has returned
money four times, in cash, in amounts nobody wrote down. Oybek's count is 8 mln; his friend's count is
15 mln. Neither is lying on purpose. That gap — 7 mln and a friendship — is the whole reason he installed
the app.

**Days 1–4.** The friend actually installed, and verified. This is one of only two cases in the cohort
where a disputed counterparty cooperated. Oybek was hopeful.

**Day 5 — the record cannot be built.** The remaining balance cannot be entered, because entering a debt
means entering the *original* obligation and neither of them agrees on what remains. He tried recording
20 mln and letting the payments reduce it. The friend would have to accept a 20 mln debt today, which he
refused on the reasonable grounds that he has already paid most of it (`FIT-01`, `DEBT-13`, `EFF-02`).

**Days 6–14 — the deeper problem.** Even if they had agreed, the app could not have recorded the history.
A creditor cannot record that they received cash: the Pay affordance is computed only for rows where you
are the debtor, and all three cash routes act on a request the *payer* created (`FLOW-01`). There is no
receiver-initiated "record received", no collect action, no history of past payments anywhere
(`PAY-18`, `ACT-2`). The one thing this dispute needs — a dated list of what came back and when — is the
one thing the product structurally does not keep.

He tried the reverse: asking his friend to record each past payment from his own phone. His friend
recorded one, dated today, for an amount from last September. There is no way to set the date of a
handover.

**Day 20 — churn.** He stopped opening it. Two weeks later he and his friend split the difference at
11.5 mln over tea, which is how it would have ended anyway.

> **Day 7 (uz, 2★)** — "U 8 million qaytardi, men buni yoza olmadim — faqat toʻlovchi yozar ekan. Oʻtgan
> yilgi toʻlovni bugungi sana bilan yozdi."
>
> _"He paid back 8 million and I couldn't record it — only the payer can. He recorded last year's payment
> with today's date."_

> **Day 30 (uz, 1★)** — "Bahsimiz kim qancha toʻlagani haqida edi. Dastur aynan shuni yozmaydi: toʻlov
> tarixi yoʻq, olganingni oʻzing yoza olmaysan. Choy ustida oʻzimiz kelishdik."
>
> _"Our argument was about who paid how much. That is exactly what the app won't record: there's no
> payment history and you can't record what you received. We settled it ourselves over tea."_

**What he did instead:** split the difference, verbally, and now writes every cash handover on the back of
the same envelope.

---

# Cohort findings

## 1. The product can only document debts that are not in dispute

This is the cohort's central result and it is not a friction id. `FIT-01` + `DEBT-13` require the
counterparty to be registered, MyID-verified and willing to tap Accept. `EFF-02` means nothing historical
can be imported. `FLOW-01` means the creditor cannot even record money they received.

Six of 19 personas (**04, 06, 15, 18, 19**, and **03**'s primary case) installed specifically to document
a debt that was already denied, already ghosted, or already contested. **Zero** of the six could record
it. Persona 04 stated the consequence more clearly than any ledger line does: *a debt you agree on
doesn't need proof.*

The product's addressable set is the exact complement of the proof market. This is a positioning problem,
not a bug list, and no combination of the open findings fixes it. What would: **an unconfirmed,
one-sided record** — "I claim X owes me, as of this date, unaccepted" — visibly marked as unilateral. It
is weaker evidence than an accepted obligation and vastly stronger than nothing, and it is what a tilxat
already is.

## 2. `LEGAL-CLAIM` is rated `high`/`OVERSTATED` and behaves like the cohort's #2 blocker

The ledger is right that the badge is not empty: the acceptance snapshot really does carry the versioned
document text, a SHA-256 content hash, timestamp, accepting user, IP, user agent, device id, app version
and locale. Two professionals in this cohort (**01** advokat, **09** notary's assistant) independently
inspected it and independently called it *better than a WhatsApp screenshot*.

And both then rated the product down, for the same reason: **none of it can leave the app.** No PDF, no
signed export, no verification URL, no way to show a third party anything but a plain-text share receipt
and a CSV that omits everything already settled (`ACT-2`) and caps at 200 rows (`CAP-200`).

An exportable acceptance certificate — the document text, the hash, the MyID-verified parties, the
timestamp — is the single highest-leverage feature for this entire cohort, and per the ledger the data
already exists server-side. Nothing needs to be invented; it needs to be rendered.

## 3. `DEBT-10` + `GRP-4` are inverted, and the two legal professionals both said so unprompted

A restaurant bill in a group is force-marked as a legal instrument with no disclosure and no opt-out
(`GRP-4`; the validator rejects an explicit `false`). A 20 mln private loan between two people is
silently *not* marked (`DEBT-10`), and its acceptance document explicitly says so. The form mentions
neither in either direction.

Personas 01 and 09 both reached the same one-word verdict — "inverted" / "перевёрнуто" — from different
starting points. `DEBT-11` compounds it: the signed document never states the settlement mode, so a
`REPAY_EXACT` obligation is signed without the fact that the money comes back the other way.

## 4. `NO-WITNESS` is medium in the ledger and is a first-order requirement here

Four personas (**02** imam's son, **08** wedding money, **13** gap secretary, and **09** professionally)
needed a third party on the record who does not owe anything. A group has exactly two roles, owner and
member, and both are participants in the split maths.

The Qurʼanic instruction persona 02 quotes (Baqara 282) is not only "write it down" — it is write it down
*and bring two witnesses*. For the observant segment the product implements half of a verse. For the
mahalla-institutions segment (gap, sandiq, to'yona) the witness is the institution's entire integrity
mechanism. A non-participant observer role is a small model change with disproportionate cultural weight.

## 5. Riba-cleanliness is a real, unadvertised strength — and nobody is told

Three observant personas (**02, 07, 16**) audited the app for interest, late fees and penalties and all
three found it clean. Persona 07 gave 2★ and explicitly said the absence of interest was *why* it was not
1★. Persona 16 approved and then nearly recorded a reversing obligation because `DEBT-6`'s "Aniq toʻlash"
reads as "pay exactly" in Uzbek.

Two consequences:
- The store listing, the Welcome screen and the description say nothing about this. In the launch market
  it is a first-order purchase reason and it is invisible until you go looking.
- `DEBT-6` is rated `medium`. In this cohort it is the one label that can turn a qarz hasan into
  something the user believes is impermissible. Rename the modes after the money ("Qaytarib berish
  shart emas" / "Aynan shuncha qaytariladi"), not after the mechanism.

## 6. Privacy is not a setting; it is an on/off switch for the whole product

`DEBT-3` makes contact sync effectively mandatory: skip it and there is no add-by-number, no directory
lookup and no way to open a single 1:1 chat, because Contacts holds the app's only `createPair` call site.
Persona **05** held out nine days and caved. Persona **14** found the only real workaround — group
directory search (`GRP-2`) — and it costs him `DEBT-5`/`FIT-03` (every debt owed to him, never the
reverse) and dead-ends on `DEBT-4` (the form tells him to open a direct chat; no such route exists).

Two further items landed hard with the privacy-anxious: the sync copy ("nothing else leaves your phone")
describes intent rather than transmission, and `DEBT-14` + `FIT-BLOCK` mean a stranger can add you to a
group and file a debt naming you, with no consent step and no block or report anywhere in the app in any
language.

**A single "add by phone number" row in Contacts would resolve most of this**, and the backend already
serves the directory search that would power it.

## 7. MyID: 16 verified, 1 refused, 1 verified-but-abandoned-by-the-counterparty

Only one persona refused outright (**11**, bozor stall, Xorazm) and her reason was tax visibility, not
biometrics — she will not bind a private cash ledger to a state identity. One persona's counterparty
(**15**'s friend) verified nothing and stalled the whole debt. Personas over 50 needed two or three
attempts on old front cameras in poor light.

The notable pattern is that this cohort *accepts* MyID more readily than others would — several
personas said the state-backed identity is the strongest part of the product and the reason to prefer it
over a Telegram screenshot. `FIT-GATE-2` is therefore the wrong lesson to draw: the gate is not resented
because it is MyID, it is resented because it also gates *the counterparty*, and one unverified friend
kills the record for both people.

## 8. `ACT-1` and `ACT-2` are disqualifying for a proof cohort specifically

Seven personas named one or both. An Activity tab where every row renders under a single heading reading
**"Nomaʼlum sana"** (Unknown date) is not a cosmetic defect in a product sold as a record. `ACT-2` — a
settled debt vanishing from Activity, Home and both balance lists with no history and, in groups, no
payment record at all — removes the artifact at exactly the moment it becomes evidence of *completion*,
which is the second thing a proof user needs after evidence of existence.

Persona 03 built his own workaround: a weekly CSV export mailed to himself. That is a user manually
implementing the archive the product should keep.

## 9. Ratings summary and what moved them

| Rating | Count | The one thing that decided it |
|---|---:|---|
| 4★ | 1 | Small closed iPhone circle, splits work, proof need quietly abandoned (12) |
| 3★ | 4 | Real forward-looking value, but no export, no photo, no witness (02, 03, 08, 14) |
| 2★ | 6 | Got in, got some value, hit a structural wall (01, 05, 09, 10, 15, 16) |
| 1★ | 7 | Never recorded the debt they came for (04, 06, 07, 11, 13, 17, 18) |

The single 4★ is the persona whose proof need failed and who stayed for a different job entirely. Every
persona who came for proof and stayed for proof capped at 3★, and every one of them capped there for the
same reason: **the record exists and cannot be produced.**
