# Qarz-Qurs — 222-persona App Store rate & review simulation

_2026-08-12 · iOS HEAD `e1793bd` · 1.0.0 (build 50) · backend `wepay` @ `origin/dev` `f7f1a1e` · prod verified deployed at `94a45d0` (2026-08-07) · same 222-person panel as the [2026-07-31 run](2026-07-31-222-persona-uzbek-simulation.md)_

> **SYNTHETIC PRE-MORTEM — NOT REAL USER RESEARCH.** All 222 people, their ratings and their reviews are
> fictional composites generated against a code-verified behaviour ledger. They are not testimonials and not
> a forecast of real App Store ratings. They are a way of finding what a launch would surface, before it does.

Method: 6 readers ruled all July friction codes at today's HEAD against the real backend (`git show
origin/dev:` only — the stale wepay working tree was never read); 6 adversarial skeptics attacked every
ruling before any persona saw it (1 overturned, 10 adjusted, of 90); the **same 222 personas** — same lives,
same counterparties, July TSVs machine-joined id-by-id — then rated the launch build and wrote reviews.
Every number below is computed by [`aggregate.py`](2026-08-12-222-appstore-sim/aggregate.py); the model
never did arithmetic. Ledger: [`ledger.json`](2026-08-12-222-appstore-sim/ledger.json) — 32 FIXED, 17
PARTIAL, 21 UNCHANGED, 20 NEW.

Scenario: 1.0.0 (50) launches on the Uzbekistan App Store, iPhone-only, iOS 16+, **against the production
backend as it is actually deployed today**. Sign-in genuinely works (Eskiz SMS live — this run is *not*
counterfactual, unlike July's). Personas rate within 28 days. The app never asks for a rating (no
`SKStoreReviewController` anywhere), so posting is organic.

---

## 0. The gate that decides this run: the client shipped ahead of the server

**Build 50 implements the 2026-08-11 backend contract. Production is still the 2026-08-07 (`94a45d0`)
deploy. In between, the pay wire was rewritten — so on today's prod, tapping Pay to record a cash
repayment errors every time, in pairs and in groups** (`NEW-PAY-WIRE-DRIFT`), and the new debt/expense
Agreement screens 404 (`PROOF-DEPLOY` / `NEW-AGREEMENT-PROD-404`; the cash-loan evidence endpoint IS live
and loads). The skeptic pass upheld both findings.

This is the same Debug=dev / Release=prod trap that killed build 40's sign-in, in a new place: every local
and Debug run settles fine against dev, and the store build cannot settle at all.

- **96 of 222 personas** hit the dead Pay wire; **all 57 personas who rated lower than July carry it** in
  their frictions — every single downward move traces to the deploy gap, none to design.
- It lands precisely on the best users: July's 4–5★ band was built on the settle-to-zero loop — the
  shopkeeper's payday, the father-in-law's monthly 60 mln repayment, the salon's rent. Those are the
  personas who fell to 2★, and they post: "Тўловни ёзиб бўлмаяпти", "to'lovni tuzating, yana 5 qo'yaman".
- Mechanical counterfactual (down-movers keep their July stars): **panel mean 2.23 instead of 1.86**.
  The deploy gap alone costs −0.37 stars — the difference between "slightly better than July" and
  "visibly worse than July".

**The single highest-leverage action before submitting build 50 is a backend deploy** (pin ≥ the 08-11
contract; ideally `f7f1a1e` so the agreement verification code is real). Nothing else in this document
recovers as much rating for as little work.

---

## 1. The panel's true rating

**Mean 1.86 · median 2.0 · n = 222** (July month: 2.18)

| Stars | Count | Share | |
|---:|---:|---:|:--|
| ★★★★★ | 2 | 0.9% | █ |
| ★★★★☆ | 6 | 2.7% | █ |
| ★★★☆☆ | 36 | 16.2% | ██ |
| ★★☆☆☆ | 92 | 41.4% | ██████ |
| ★☆☆☆☆ | 86 | 38.7% | ██████ |

## 2. What the App Store listing would actually show

Organic posting only: **100 of 222 posted (45%)** — and the extremes post while the middle shrugs
(1★: 47/86 posted · 2★: 35/92 · 3★: 11/36 · 4★: 5/6 · 5★: 2/2).

**Listing after month 1: ≈ 1.8★ from 100 ratings.**

| Stars | Posted | Share |
|---:|---:|---:|
| ★★★★★ | 2 | 2% |
| ★★★★☆ | 5 | 5% |
| ★★★☆☆ | 11 | 11% |
| ★★☆☆☆ | 35 | 35% |
| ★☆☆☆☆ | 47 | 47% |

55 of the 100 reviews land in launch week — the churners' "tried it, deleted it" posts arrive on days 1–5,
before any active user has even hit payday. Review languages: 53 Uzbek Latin, 28 Russian, 11 Uzbek
Cyrillic, 8 English. The most damaging review a store browser will meet is the engineer's
(`08-migrant-currency-19`-adjacent, Sherzod): build 50 visibly calls Pay/Forgive/agreement endpoints the
server answers with errors — *"the client shipped before the backend"* — because it is the one review that
reads as verifiable fact, not temper.

## 3. Movement against July

**Up 11 · flat 154 · down 57 · mean delta −0.32.**

Flat dominates because the structural walls did not move: iOS-only, the registered+MyID-verified
counterparty requirement (`FIT-01`/`DEBT-1` UNCHANGED), and a phone-only tier that contains *no ledger at
all* (`FIT-GATE-2` PARTIAL — settings, help and a block list, not one som of debt). **July's iron law held
exactly: all 46 zero-coverage personas rated 1★ again, zero exceptions** — because nothing in the launch
build gives a lone user standalone value on their own phone.

The 11 risers are the personas whose *exact named wall* was ruled FIXED: the treasurer who finally records
a month where the pot isn't his (creditor picker), the kitchen fund that returns because 592 000 finally
divides by three (`SPLIT-1/2`), the privacy pair freed by find-people search + both-direction debts
(`DEBT-3`, `DEBT-DIRECTION`, `DEBT-14`), the two proof professionals crediting the agreement design while
docking the deploy, and the imam's son (3→4★): *"Fits the sunnah of writing debts down — no interest, no
penalty, a signed document remains, as Baqara 282 instructs. But there is still no witness button."*

## 4. By cohort

| Cohort | n | July | Now | Δ | Posted |
|---|---:|---:|---:|---:|---:|
| Proof, privacy and sharia | 18 | 1.94 | **2.22** | **+0.28** | 8 |
| Students and campus money | 18 | 2.33 | 2.17 | −0.17 | 6 |
| Mahalla, toʻy and community | 19 | 2.21 | 2.11 | −0.11 | 9 |
| Household, ijara and utilities | 18 | 2.50 | 2.00 | −0.50 | 7 |
| Family and relative loans | 19 | **2.68** | 1.89 | **−0.79** | 9 |
| Migrant and multi-currency | 19 | 2.42 | 1.89 | −0.53 | 7 |
| Workplace loans and avans | 19 | 2.11 | 1.79 | −0.32 | 8 |
| Freelancers and receivables | 18 | 2.33 | 1.78 | −0.56 | 7 |
| Friends, cafes and trips | 18 | 1.94 | 1.72 | −0.22 | 10 |
| Accessibility, elderly, rural | 18 | 1.72 | 1.67 | −0.06 | 9 |
| Bozor traders and wholesale | 19 | 2.16 | 1.63 | −0.53 | 10 |
| Doʻkon nasiya daftar | 19 | 1.79 | **1.42** | −0.37 | 10 |

The inversion is the tell: **July's best cohorts fell hardest** (family −0.79, household −0.50, migrant
−0.53) because they were the settlement-loop users — the deploy gap broke exactly what made them promoters.
The one riser is proof-sharia, the cohort whose asks (a signed exportable document, lender-initiated cash
loans with evidence, privacy) were answered *and* who settle rarely enough to dodge the dead Pay wire.
Doʻkon nasiya bottoms out at 1.42: its three walls (`FIT-01` customers won't scan passports for a shop,
`FLOW-01`'s receive-cash half, `ACT-1`) are all UNCHANGED, and its one working loop — two-sided cash
confirmation — is the thing the deploy gap kills.

## 5. What decided the ratings

**Coverage still rules: 503 of 3,482 needed counterparties reachable — 14.4%, statistically identical to
July's 14%.** No ledger ruling moved a single Android counterparty, +7-number relative, or
passport-refusing customer into reach.

| Counterparties reachable | Personas | Mean stars |
|---|---:|---:|
| 0% | 46 | **1.00** |
| 0–10% | 21 | 1.29 |
| 10–25% | 35 | 1.91 |
| 25–50% | 51 | 2.14 |
| over 50% | 69 | 2.36 |

Top frictions by persona count, with the verified ruling:

| Friction | Hit | Ruling | What a user meets today |
|---|---:|---|---|
| `NEW-PAY-WIRE-DRIFT` | 96 | **NEW** | Recording a cash repayment errors every time against today's prod |
| `FIT-01` | 77 | UNCHANGED | Still no "Karim, +998 90…" placeholder — counterparty must install, verify, accept |
| `DEBT-1` | 59 | UNCHANGED | Same wall, 1:1 flavour |
| `ACT-1` | 51 | UNCHANGED | The Activity ledger still dates every row "Nomaʼlum sana" — **July's fix list called this one line of SQL** |
| `EFF-01` | 48 | UNCHANGED | Month-2 rent is still month-1 retyped from a blank form |
| `FIT-GATE-1/2` | 46/22 | PARTIAL | Skip-MyID now yields a real session — containing zero ledger |
| `FLOW-01` | 39 | PARTIAL | Lender can now *give* cash on record (72h confirm); still cannot record *receiving* repayment |
| `DUE-1` | 34 | UNCHANGED | Due dates still never buzz the other person's phone |
| `CHAT-1` | 34 | UNCHANGED | Still not one typed word inside the app; talk stays in Telegram |
| `NO-PHOTO` | 33 | UNCHANGED | Still no receipt/nakladnaya photo on anything |
| `ONB-10` | 23 | *(unruled)* | +998-only: an Istanbul daughter or Moscow brother still cannot exist |
| `NEW-SKIP-NEEDS-PASSPORT` | 21 | NEW | "Skip" appears only *after* the passport form — the "why does a notebook need my passport?" refuser never sees it |

## 6. The 32 fixes landed — why they bought almost no stars

The fixes are real and personas *name them in reviews*: both-direction debts, the group creditor picker,
find-people search, member→1:1 chat, divisible-split honesty, the note field (`DOC-NOTE` — praised in five
cohorts), legal-evidence parity, localized signed documents (`DOC-LANG`), OTP resume, no more mid-signup
lock/push ambush, a support route that exists, group cash handovers finally confirmable by design
(`PAY-B1`), instant block, A11Y text sizes, the tab bar that stays.

They bought +11 personas because of three compounding facts: **(1)** the deploy gap ate the settlement loop
the fixes feed into; **(2)** most fixes land on *secondary* complaints — a persona's rating moves on their
*binding* wall, and for 77 personas that is still `FIT-01`, for 46 it is coverage-zero; **(3)** July's
ratings had already assumed working auth (that run was counterfactual), so fixing sign-in for real —
`AUTH-GATE` FIXED, the single biggest engineering win since July — was *already priced in*.

One fix backfired exactly as July predicted: the consent screen now honestly warns in Uzbek that **the
binding text is English** (`ONB-5` PARTIAL). The one persona who can read it refuses harder: *"I can read
it, which is exactly why I will not sign it. My neighbours would tick it blind. And there is still no
Karakalpak anywhere."*

## 7. The reviews — verbatim

Full wall: [`2026-08-12-222-appstore-sim/cohorts/*-reviews.md`](2026-08-12-222-appstore-sim/cohorts/) (222
reviews, original script + EN). The listing's front page after month 1, roughly:

> ★☆☆☆☆ **Do'konga to'g'ri kelmaydi** — "90 ta mijozimdan 4 tasi o'rnatdi, qolgani do'kon uchun pasport
> skaner qilmayman deydi. Pulni o'zim olsam ham yozolmayman… Daftarim stol tagida, o'sha ishlaydi."
> _(Ravshan, shopkeeper, 43)_

> ★★☆☆☆ **Тўловни ёзиб бўлмаяпти** — "Куёвим билан 60 миллионни ёздик… Лекин у пул берганда ёзмоқчи бўлса
> илова хато беради. Икки марта уриндик, бўлмади. Тузатинглар илтимос." _(Rustam, 5★ in July)_

> ★★★☆☆ **To'lovni tuzating, yana 5 qo'yaman** — "mol olganimda u yozadi, men qabul qilaman — bu qismi
> zo'r… lekin «to'lash»ni bossam xato chiqadi. hozircha to'lovni telegramda yozib turibmiz." _(Malika,
> bozor trader, July's only 5★ in her cohort)_

> ★★★★☆ **Qarz yozish sunnatiga mos, guvoh yetishmaydi** — "foiz yo'q, jarima yo'q — toza… imzolangan
> hujjati qoladi — Baqara 282 aytganidek. Lekin guvoh tugmasi hali ham yo'q." _(Ibrohim, qori)_

> ★★★★★ **Toʻyni janjalsiz yopdik** — "180 million, oxirida hech kim tortishmadi, bizda birinchi marta.
> iPhone 13 da tez ishlaydi." _(Anvar — 100% coverage, nothing left to settle before the wire broke)_

> ★★★★★ **Наконец вижу свои записи** — "Крупный шрифт, тёмная тема… читаю без лупы, лучше чем Payme и мой
> банк. Почините «Неизвестную дату» — это единственное." _(Klara Li, 74)_

> ★☆☆☆☆ **Still a passport for a notebook** — "Skip only appears after you have typed in your passport
> number, and the skipped tier shows you nothing… My objection was never the scan UX, it is the deal."
> _(Aziza, the one churner who retried)_

> ★☆☆☆☆ **Қишлоқда ишламайди** — "Интернет йўқ жойда ҳеч нарса кўрсатмайди, олдин ёзганини ҳам. Қарз
> дафтари интернетсиз ҳам ўқилиши керак. Дафтарга қайтдим." _(Bahodir, rural)_

Notably, this 1.8★ board is full of **bargaining reviews** — "fix it and I put five back", "add a repeat
button and it is five stars". The panel still wants the product it met; that is unusual goodwill for a
sub-2★ listing, and it evaporates if launch actually happens like this.

## 8. What to do, in order of ratings recovered

1. **Deploy the backend before submitting build 50.** Pin ≥ the 2026-08-11 contract (ideally `f7f1a1e`).
   This alone is −0.37 panel stars, every one of the 57 downgrades, and the credible "shipped before the
   server" review. Verify with the unauthenticated-curl probe (404 = missing, 401 = live) on `/pay`-path
   routes and `GET /agreements` **before** upload — the same check that caught the moderation 404s on 08-07.
2. **`ACT-1`.** Second run in a row; 51 personas; July's report called it one line. A ledger where every
   row reads "Nomaʼlum sana" disqualifies the app for every accountant-shaped persona.
3. **The receive-cash half of `FLOW-01`.** The lender-initiated *give* flow shipped and the imam's son felt
   it; the shopkeeper collecting repayments is still a spectator. Doʻkon nasiya stays at 1.42 until this.
4. **A placeholder counterparty (`FIT-01`/`DEBT-1`).** 77 personas, second run unchanged. This plus №3 is
   the paper daftar. Until then, coverage (14.4%) caps everything at ~2.3.
5. **Move "Skip" in front of the passport form** (`NEW-SKIP-NEEDS-PASSPORT`) and put a ledger — even
   read-only — behind it (`FIT-GATE-2`). Every MyID-refuser rated 1★ again; the ghost-records finding
   (notified of debts they cannot see) will eventually be a 1★ review with screenshots.
6. **Due-date pushes to the counterparty (`DUE-1`)** — the permission screen now *promises* reminders the
   product never sends, which three cohorts read as a lie.
7. iOS-only remains the ceiling on everything (unchanged, acknowledged, priced into every cohort).
8. Translate the consent document (`ONB-5`), Cyrillic Uzbek (`LOC-CYR`), an offline read cache (`NET-01`),
   receipt photos (`NO-PHOTO`), repeat-last (`EFF-01`).

## 9. Limits

- **Synthetic.** No real user touched the app; every quote is generated.
- **The deploy-gap timing is the study's pivot.** If the backend ships before the app does, §0 mostly
  vanishes and the honest expectation is the counterfactual ≈2.2 — i.e., July's number, because the
  remaining walls are July's walls.
- Backend rulings come from reading `origin/dev` plus route-existence probes; no authenticated live calls.
- Posting propensity (45%) uses heuristic organic rates; real first-month volume would likely be lower,
  but the *shape* (extremes post, middle shrugs) is the robust part.
- Same designed panel as July — deliberately weighted toward the product's claimed contexts, not
  population-representative; iPhone owners only by construction.
- One integrity correction: `03-family-loans-12`'s `counterparties_needed` drifted 3→1 in generation and
  was restored to the July value (rating unaffected; she is a zero-coverage 1★ either way).

Per-persona data: [`2026-08-12-222-appstore-sim/cohorts/`](2026-08-12-222-appstore-sim/cohorts/) — 12
TSVs (aggregated exactly by [`aggregate.py`](2026-08-12-222-appstore-sim/aggregate.py), integrity-joined
against the July panel) + 12 review files with every review in its original script.
