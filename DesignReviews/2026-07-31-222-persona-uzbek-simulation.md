# Qarz-Qurs — 222-persona Uzbek longitudinal simulation

_2026-07-31 · HEAD `b3f9bfc` · 1.0.0 (45+) · backend `wepay` @ `7d7e9f7` · 63 remediation commits past the 2026-07-29 run_

> **SYNTHETIC PRE-MORTEM — NOT REAL USER RESEARCH.** All 222 people, their 30-day histories, ratings and
> reviews are fictional composites generated against a code-verified behaviour ledger. They are a way of
> finding structural risk before a TestFlight study. They are not testimonials, not retention forecasts, and
> not evidence that real Uzbek users like or dislike Qarz-Qurs.

Method: 6 readers built a capability/friction ledger from the current code; 4 skeptics tried to refute every
blocker/high finding before any persona could react to it (152 of 153 stood, 13 were downgraded as
overstated); 12 cohorts then simulated 222 people over 30 days. Every number below is computed by
[`aggregate.py`](2026-07-31-222-persona-sim/aggregate.py) parsing per-persona TSVs — no model arithmetic.

---

## 0. The gate that overrides the whole study

**Against `wepay` @ `7d7e9f7`, nobody can sign in at all. Production authentication is dead twice over.**

The persona study below therefore describes a **counterfactual build in which sign-in works**. It answers
"if users could get in, would they stay?" — a real and useful question — but the ratings must not be read as
"the app is mediocre." As shipped, it is unlaunchable, and no rating in this document is reachable.

| id | what is broken | evidence |
|---|---|---|
| `ONB-2` | **The backend never sends the SMS.** `otpCode()` returns the fixed `111111` outside production and a `random_int` in production; the plaintext is hashed straight into the challenge row and never returned, logged or dispatched. There is no SMS integration anywhere in the codebase — no Eskiz, no Play Mobile, no Twilio. In production the code is unknowable, so the OTP screen cannot be passed. | `RequestPhoneOtpAction.php:35,106-113`; exhaustive grep for any SMS gateway returns nothing |
| `ONB-1` | **Even with the right code, the client cannot decode the reply.** The app decodes `OTPVerificationPayload { token, user }`, both non-optional. The server returns `{data:{phone, phone_confirmed, phone_confirmation_token, expires_at}}` — no `token`, no `user`. Decode throws at step 2/6. | `Models/User.swift:25-28` vs `VerifyPhoneOtpController.php:25-32` |
| `ONB-4` | **"MyID is optional" is false.** Every "Skip for now" is a client-side lie: the only `createToken` call in the entire backend is in `CompleteMyIdAuthController.php:66`, reachable only from a *succeeded* MyID completion. A skipping user holds no bearer token, so the authenticated shell they land in can never load anything. | `CompleteMyIdAuthController.php:66` (sole `createToken` in `app/`) |
| `ONB-3` | `POST /auth/myid/session` requires `phone_number` and `phone_confirmation_token`; `MyIDSessionRequest` has no fields to send them, so MyID 422s on Continue. | `Models/User.swift:143-181` vs `CreateMyIdSessionController` |

Note the shape of `ONB-2`: `111111` in non-production means **every local and Debug run signs in fine**. This
is the same Debug=dev / Release=prod trap that made build 40's sign-in 100% dead in TestFlight while working
on every developer's machine. Static verification only — no live HTTP call was made against the deployed
production host, so the possibility that prod runs different code from this clone is not excluded.

---

## 1. Ratings after one week

**Mean 2.41 · median 2.0 · n=222**

| Stars | Count | Share | |
|---:|---:|---:|:--|
| ★★★★★ | 10 | 5% | ██ |
| ★★★★☆ | 33 | 15% | ██████ |
| ★★★☆☆ | 53 | 24% | ██████████ |
| ★★☆☆☆ | 67 | 30% | ████████████ |
| ★☆☆☆☆ | 59 | 27% | ███████████ |

At day 7, 95/222 (43%) had reached first value and 47/222 (21%) had already stopped opening the app. The week
distribution is dominated by the 2★ band — people who got *in*, understood the product, liked the idea, and
discovered they had nobody to use it with.

## 2. Ratings after one month

**Mean 2.18 · median 2.0 · n=222**

| Stars | Count | Share | |
|---:|---:|---:|:--|
| ★★★★★ | 12 | 5% | ██ |
| ★★★★☆ | 22 | 10% | ████ |
| ★★★☆☆ | 46 | 21% | ████████ |
| ★★☆☆☆ | 56 | 25% | ██████████ |
| ★☆☆☆☆ | 86 | 39% | ███████████████ |

Month 30: 143/222 (64%) ever reached first value, 104/222 (47%) churned, 133/222 (60%) would not recommend it.

### Week → month movement

| | Count |
|---|---:|
| Rating went **up** | 26 |
| Stayed **flat** | 121 |
| Went **down** | 75 |
| **Mean delta** | **−0.23** |

The month is not a collapse, it is a **hardening**. The 3★ and 4★ bands drain (53→46 and 33→22) almost
entirely into 1★ (59→86), while the 5★ band actually *grows* (10→12). Nobody changed their mind about the
product; they found out whether their particular counterparties would ever install it. Week 1 rates the
interface, month 1 rates the network.

The 12 users who rose did so by abandoning the feature they came for and keeping a smaller one — a to'y
organiser who gave up on 300 guests and kept two contractors, a shopkeeper who gave up on nasiya and kept
three wholesalers.

## 3. By cohort

| Cohort | n | Week | Month | Churn | Reached value | Rec = yes |
|---|---:|---:|---:|---:|---:|---:|
| Family and relative loans | 19 | 2.63 | **2.68** | 7 | 15 | 4 |
| Household, ijara and utilities | 18 | 2.78 | 2.50 | 8 | 12 | 3 |
| Migrant and multi-currency | 19 | 2.42 | 2.42 | 8 | 14 | 2 |
| Students and campus money | 18 | 2.72 | 2.33 | 6 | 14 | 3 |
| Freelancers and receivables | 18 | 2.56 | 2.33 | 7 | 12 | 3 |
| Mahalla, toʻy and community | 19 | 2.47 | 2.21 | 8 | 12 | 2 |
| Bozor traders and wholesale | 19 | 2.53 | 2.16 | 8 | 11 | 4 |
| Workplace loans and avans | 19 | 2.26 | 2.11 | 8 | 13 | 2 |
| Proof, privacy and sharia | 18 | 2.39 | 1.94 | 8 | 13 | 1 |
| Friends, cafes and trips | 18 | 2.11 | 1.94 | 12 | 11 | 1 |
| Doʻkon nasiya daftar | 19 | 2.11 | **1.79** | 13 | 8 | 2 |
| Accessibility, elderly, rural | 18 | **1.89** | **1.72** | 11 | 8 | 1 |

The two cohorts that look on paper like the product's core market — the neighbourhood shop daftar and the
mahalla/toʻy collection — finished 11th and 6th. Family lending, which nobody designed for, finished first,
because it is the only context where the counterparty is motivated enough to install anything: 71% of needed
family counterparties got onto the app, against 5.9% of a shop's nasiya customers.

## 4. What actually decided the ratings

**Counterparty coverage: 501 of 3,482 needed counterparties were reachable in-app — 14%.**

This is the strongest single predictor of a persona's rating, though not the only one: persona-level
r = 0.66, so coverage accounts for roughly 44% of the variance in month ratings. Ratings track *who the
persona needed to reach* at least as much as what the app does.

| Counterparties reachable | Personas | Mean month rating |
|---|---:|---:|
| 0% | 46 | **1.00** |
| 0–10% | 66 | 1.17 |
| 10–25% | 33 | 1.91 |
| 25–50% | 42 | 2.26 |
| over 50% | 81 | 3.07 |

**All 46 personas who could reach nobody gave exactly 1★ — no exceptions.** That band is not a usability
result; it is the product being unusable by definition, and it is a third of the 1★ population on its own.

The residual matters too. Friends and outings had 49% coverage — third-best in the study — and still
finished 9th at 1.94, because group flows die (`PAY-B1`) and because asking friends to accept a hashed
legal obligation over a dacha weekend is socially wrong. Coverage sets the ceiling; the product decides
how much of that ceiling it reaches.

| Friction | Personas hit | What it is |
|---|---:|---|
| `FIT-01` / `DEBT-1` | 78 / 61 | A debt can only be recorded against an already-registered, MyID-verified user who then taps Accept. No placeholder, no offline counterparty, anywhere. |
| `ACT-1` | 57 | The entire Activity tab renders under one heading: **"Nomaʼlum sana"** (Unknown date) — the backend never selects `created_at`. |
| `EFF-01` | 54 | No recurring debts, no repeat-last, no template, no duplicate. Month 2 rent is month 1 retyped from an empty form. |
| `FIT-GATE-1` | 47 | MyID gates the whole product, not just "protected actions". |
| `FLOW-01` | 45 | **A creditor cannot record that they received cash.** Only the payer can start a settlement. |
| `NO-PHOTO` | 39 | No photo, receipt or document can be attached to anything. |
| `CHAT-1` | 36 | The "chat" cannot carry a message — no text, no photo, no reaction. |
| `DUE-1` / `EFF-03` | 32 / 25 | Due dates paint a pill on your own screen. Nothing ever reminds the other person. |
| `ONB-5` | 29 | The mandatory consent document is served **in English only** — on the one screen where the tick is legally load-bearing. |
| `FIT-SUPPORT` | 28 | Five errors tell the user to "contact support". There is no support route in the app. |
| `FIT-04` | 26 | "Invite a Friend" generates a token and throws it away. The invite creates no link, and entering a code answers "not available yet". |
| `PAY-B1` | 20 | A group cash handover can never be confirmed — the receiver's app is never told it exists. |
| `BUNDLE-1` | — | Finalizing a bundle silently drops the share of anyone who hasn't accepted, and the payer absorbs it. |

`FLOW-01` deserves separate billing. Six of the twelve cohorts independently named it as their real wall, and
it is the cheapest fix in the list: **every collector in this study — shopkeeper, treasurer, landlord, foreman,
salon owner, mother — is the party being paid, and the app gives that party nothing to do.** The person with
the motivation is a spectator; the work is assigned to the person with none.

### The finding the ledger did not predict

**iOS-only is a harder counterparty wall than MyID.** Four cohorts reached this independently. Uzbekistan is
overwhelmingly Android, and this cohort's counterparties are labourers, seamstresses, students, pensioners and
market customers on Redmi, Infinix and Samsung. They cannot install at any price, for any incentive, no matter
what happens to `FIT-01` or MyID. In the student dorms and workplace cohorts, roughly half of all unreachable
counterparties were unreachable for this reason alone. Shipping 1.0.0 iPhone-only (`f4fa7ff`) is not a scope
decision in this market — it is the ceiling on the network the product depends on.

Three other unfiled gaps recurred: there is **no legal-entity counterparty** (which eliminated 100% of one
cohort's organisational debtors), **no staff/second-user role** (three of the four highest-value trader
personas have someone else at the counter), and **no Karakalpak localisation** — with Uzbek offered in Latin
script only, which everyone schooled before 1992 reads slowly.

## 5. The comments

### Week 1 — verbatim

**★★★★★**
> "55 million to my son-in-law and 20 to my sister, both recorded and both confirmed — for the first time in two years it is not in my head." — Marina Tsoy, 54, Tashkent

> "Finally an app I can see. Big font, dark theme, nothing flashing. My daughter borrowed for a kitchen and I wrote it down." — Klara Li, 68, Tashkent, early macular degeneration

**★★★★☆**
> "Normal, the debt direction is clear, but every date says Unknown date — is that a bug?" — Sardor Ismoilov

> "It does not work for shop credit because neighbours will not install an app, but with my wholesalers both sides confirm and it is far more convenient." — Doniyor Xolboyev, 31, Guliston

**★★★☆☆**
> "It works, but only 6 of my 25 customers are on it, so now I write in two places." — Sarvarbek Toshmatov, Kuyluk wholesaler

> "My fiancé records what he sends from Turkey and I confirm it, but we're forced to call our wedding savings a debt." — Ozoda Toʻrayeva

**★★☆☆☆**
> "It says nothing but numbers leaves your phone, but the whole address book gets uploaded, and without syncing you cannot open a single chat." — Zulfiya Karimova, 34, data analyst at a payments company

> "My supplier is Afghan with a +93 number and the app only takes +998, there is no way to add him at all." — Feruza Norqulova

**★☆☆☆☆**
> "kod kelmadi" (The code didn't come.) — Muhammadali Qodirov, 19, Namangan

> "I collect from 40 households for funerals and my 410-number phonebook matched exactly one person." — Aziza Mirzayeva, mahalla women's committee

> "Beautiful until step 3, where an English-only consent to biometric processing sits in the middle of an Uzbek screen." — Aziza Tursunova

### Month 1 — verbatim

**★★★★★**
> "180 million soʻmlik toʻy, hammasi ilovada. Oxirida hech kim janjallashmadi — bu bizda birinchi marta."
> _A 180 million soʻm wedding, all of it in the app. Nobody argued at the end — that's a first for us. It has gaps: you can't attach a photo, there's no place to write a note, and a paid debt disappears._ — Anvar Sobirov, 49, Urgut

> "работает. наличные он отдаёт, я подтверждаю, история остаётся в переписке… но спрашивать деньги больше не надо — за это пять."
> _It works. He hands over the cash, I confirm, the history stays in the thread. Minus: no reminders at all and nowhere to photograph the IOU. But I don't have to ask for money any more — five stars for that._ — Marina Tsoy

> "birinchi marta jumadan keyin 'kimga qancha qarzdorman' deb boshim ogʻrimadi."
> _For the first time my head didn't hurt after Friday wondering who I owe and how much. I paid Sarvarbek, he confirmed, it came off the list._ — Kamila Yigitaliyeva, 21, student

**★★★★☆**
> "Still the best thing we've tried for splitting. One serious bug: finalizing a bundle silently dropped a friend who hadn't accepted yet, and I ate 375,000 soʻm with no row anywhere naming him." — Jasurbek Abdullayev, 29, frontend developer

> "One month with 5 friends. Verdict: use 1-on-1 chats only, never groups. In a group, when you record a cash payment the other person's phone is never told it exists." — Aleksandr Tsoy, 22, iOS intern

**★★★☆☆**
> "Ошиблась в сумме фотографа — 12 000 000 вместо 1 200 000 — нажала «завершить», и исправить это невозможно. Никак."
> _I got the photographer's amount wrong — 12,000,000 instead of 1,200,000 — pressed finalize, and it's impossible to fix. No editing, no cancelling. I had to ring all three of them._ — Malika Ergasheva, 28, SMM manager

> "On the road they hand me the money, but I can't record that I received it — only the person who gave it can. One of them never recorded it, so the debt is left hanging." — Shahzod Berdiyev, 26, Samarqand guide

**★★☆☆☆**
> "Muammo shunda: gap puli har oy boshqa odamga tushadi, ilova esa faqat meni kreditor qilib yozadi."
> _The problem is this: the gap money goes to a different person every month, and the app can only ever record me as the creditor. So you can't actually record a gap, only the month I collect._ — Sarvarbek Toshmatov, 38, treasurer for 14 men

> "Разделили дачу на Чарваке. Оказалось, приложение помечает это как «юридическое доказательство»… Это ужин с друзьями, а не договор займа."
> _We split a dacha at Charvoq. It turns out the app marks it as 'legal evidence' and asks friends to accept an obligation against a hashed document. This is dinner with friends, not a loan contract._ — Anastasiya Kim, 29

**★☆☆☆☆**
> "Нельзя просто вписать фамилию должника. Человек обязан скачать приложение и пройти биометрию. У меня 8 водителей на андроиде. Всё."
> _You can't just type in a debtor's surname. The person is required to download the app and pass biometrics. I have 8 drivers on Android. That's it._ — Elena Tsoy, 41, chief accountant

> "Masjid tomiga pul yigʻish uchun pasport raqami va yuzimni suratga olish nima uchun kerak?"
> _Why do you need my passport number and a photograph of my face to collect money for a mosque roof? At the start it says 'you can do it later' and then nothing works at all. I deleted it._ — Shuhrat Xolmatov, 58, Gʻuzor

> "qoraqalpoqcha yoʻq, ruscha ochildi, oʻzbekchasi lotin — men oʻqiy olmayman. va pasportsiz umuman hech narsa."
> _There's no Karakalpak, it opened in Russian, and the Uzbek is Latin — I can't read that. And without a passport, nothing at all. It turns out it isn't for me._ — Ayjamal Qalliyeva, 52, school cook, Nukus

> "otam bergan 7 millionni yozolmadim. odam roʻyxatdan oʻtmasa hech narsa yozib boʻlmaydi. bu qarz daftari emas."
> _I couldn't record the 7 million my father lent. If the person isn't registered you can't write anything. This isn't a debt notebook._ — Umid Rahmatov

> "oʻchirdim" (deleted it) — Kamola Rasulova, 31

### The one loop that works

Every 5★ persona is the same shape: **two people, both on iPhone, both MyID-verified, one debt, a 1:1 chat,
and the payer driving the settlement.** In that configuration the product is genuinely good and people say so
without hedging — the direction picker is unambiguous, the two-sided cash confirmation ends the "I gave it /
you didn't" argument, and the receipt is honest about what did and didn't record. Groups are where it dies:
multiple personas independently converged on the same advice — *use 1:1 chats only, never groups.*

## 6. What to fix, in order of ratings recovered

1. **`ONB-1`/`ONB-2`/`ONB-3`/`ONB-4` — authentication.** Nothing else in this document matters until a real
   person can sign in on a Release build. Wire an SMS provider (Eskiz or Play Mobile), align the verify-otp
   contract, and either make MyID genuinely optional or delete every "Skip for now".
2. **`FLOW-01` — let the creditor record receipt.** Smallest change with the widest blast radius; six of
   twelve cohorts named it. Every collector in the study is currently a spectator.
3. **Reconsider iOS-only, or accept a hard ceiling on the network.** In this market the counterparty is on
   Android. This bounds every other fix.
4. **`FIT-01`/`DEBT-1` — a placeholder counterparty.** Let someone write "Karim, +998 90 xxx" and settle it
   as an unconfirmed one-sided record. This is what a daftar is, and it is the single most-requested thing.
5. **`ACT-1` — select `created_at`.** A ledger whose every row reads "Unknown date" is not a ledger. One line.
6. **`ONB-5` — translate the consent document.** An English-only biometric-consent tick shown to Uzbek users
   is a compliance problem, not only a UX one.
7. **`BUNDLE-1`, `PAY-B1`, uneditable finalize** — silent money loss and unconfirmable group handovers.
8. **`EFF-01` repeat-last, `NO-PHOTO` attachments, `FIT-04` working invites, a support route.**

## 7. Limits of this study

- **Synthetic.** No real user touched the app. Every persona and quote is generated.
- **Counterfactual on auth.** Cohorts simulated a build where `ONB-1`–`ONB-4` are fixed. On the real build the
  honest result is 222 × 1★, "the code didn't come."
- **iOS slice only.** Cohort sizes are proportions within iPhone users in Uzbekistan, a minority of the market.
  They are not population-representative.
- **Static verification.** No live HTTP call was made; backend rulings come from reading `wepay` @ `7d7e9f7`.
- **222 is a designed sample, not a random one** — deliberately weighted toward the contexts the product
  claims to serve, so the fit failures surface more sharply than they would in an untargeted recruit.
- One persona (`11-proof-sharia-19`) was dropped as a near-duplicate of a cohort-07 persona to land on
  exactly 222; cohort 11's internal counts were corrected to match.

Per-cohort detail, full 30-day narratives and every persona's two reviews:
[`2026-07-31-222-persona-sim/cohorts/`](2026-07-31-222-persona-sim/cohorts/).
