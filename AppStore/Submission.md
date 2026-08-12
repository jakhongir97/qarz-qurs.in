# Qarz-Qurs App Store submission

## Binary

- App Store ID: `6758552312`
- Bundle ID: `uz.qarz-qrus.in`
- Version: `1.0.0`
- Build: `51`
- Minimum iOS: `16.0`
- Devices: iPhone
- Primary category: Finance (owner must confirm)
- Price: Free (owner must confirm)
- App Store availability: Uzbekistan only
- Privacy URL: `https://qarz-qurs.uz/privacy`
- Support URL: `https://qarz-qurs.uz/support`
- TestFlight public link: `https://testflight.apple.com/join/jYyeGrYA`

The existing App Store record and bundle ID use `qrus`. Keep that identity for this
release; correcting it would require a new App Store app.

## Screenshot assets

Each localization gets its own set, captured with the app running in the language
that localization actually serves. iPhone only; the binary is iPhone-only
(`TARGETED_DEVICE_FAMILY = 1` in every configuration).

- English (U.K.) listing — **Uzbek** UI, iPhone 6.9-inch, 1320 × 2868 JPEG:
  `AppStore/Screenshots/en-GB/iphone-6.9/`
- Russian listing — **Russian** UI, iPhone 6.9-inch, 1320 × 2868 JPEG:
  `AppStore/Screenshots/ru/iphone-6.9/`

The English (U.K.) slot carries Uzbek screenshots on purpose. App Store Connect
offers no Uzbek metadata locale (see below), so Uzbekistan — the only market —
falls back to English (U.K.), which makes that slot the Uzbek shopfront. Shipping
English screenshots there would show every Uzbek buyer a UI they will never see.

All files are flattened without alpha. The three images emphasize group balances,
bundled expenses, and MyID. Both sets were captured on iPhone 16 Pro Max from the
`DebugUIStateRoute` rig (`group-detail-default`, `bundle-detail-default`,
`auth-myid-ready`) with the app forced to the target language.

Two things still need the owner before upload:

- **The cash-payment screenshot is missing on purpose.** The only route that renders
  it, `pay-review`, sets its navigation title from the debug catalog rather than the
  screen — `DebugPayReviewStateView` passes `DebugUIStateRoute.payReview.title`
  (`Features/Profile/DebugUIStateCatalog.swift:1442-1447`), i.e.
  `ui_state_pay_review_title` = "Payment / Review", where the shipping screen uses
  `title_send_payment` = "Record payment" (`Features/Payments/PayFlowView.swift:408`).
  That key is also absent from `ru.lproj`, so a Russian capture renders an English
  debug label. The previous shared set shipped that title. Point the fixture at the
  real title, then capture a fourth image per locale.
- **Fixture content is still English.** Chrome is fully localized, but the sample
  data the rig renders — "Studio Board", "Shared purchases, rent advances, and team
  supplies", "Floor Lamp", "Storage Bins" — is English in every language. Localize
  the fixtures if the store page should read entirely in-language.

## English (U.K.) metadata

Name (9/30):

> Qarz-Qurs

Subtitle (24/30):

> Track debts and expenses

Promotional text (121/170):

> Track debts and shared expenses in direct chats or groups, split amounts, record cash handovers, and keep balances clear.

Keywords (81/100):

> debts,expenses,split bills,cash,ledger,groups,friends,balances,money,shared costs

Description:

> Qarz-Qurs helps friends and groups keep track of who owes whom.
>
> Use direct chats or groups to:
>
> • Record debts and shared expenses  
> • Split amounts equally or set custom shares  
> • Add due dates and periods  
> • Bundle related group expenses  
> • Review and accept obligation terms  
> • Record cash handovers and require the receiver to confirm them  
> • See what you owe and what others owe you in one activity view  
> • Follow balances in multiple currencies  
> • Sync contacts to find people already using Qarz-Qurs
>
> Qarz-Qurs is a record-keeping tool. It does not move money, charge cards,
> initiate bank transfers, or provide loans. Cash exchanges happen outside the
> app; the app records their status after confirmation.
>
> Sign-in uses an Uzbekistan phone number. MyID identity verification is
> optional during sign-in and required before recording or settling protected
> debts and expenses; it can also be completed later from Profile. From Profile,
> you can manage language, contact sync, app lock, legal documents, privacy
> information, and account deletion.

## Uzbek marketing source copy

Uzbek is localized in the app binary, but App Store Connect does not currently
offer Uzbek metadata. Uzbekistan falls back to English (U.K.); retain this copy
for the website and other marketing channels.

Name (9/30):

> Qarz-Qurs

Subtitle (25/30):

> Qarz va xarajatlar hisobi

Promotional text (142/170):

> Shaxsiy chat yoki guruhda qarz va umumiy xarajatlarni kuzating, summalarni boʻling, naqd pul topshirishni qayd eting va balansni aniq saqlang.

Keywords (64/100):

> qarz,xarajat,hisob,naqd,toʻlov,guruh,doʻstlar,balans,boʻlish,pul

Description:

> Qarz-Qurs doʻstlar va guruhlarga kim kimdan qancha qarzdorligini aniq
> yuritishga yordam beradi.
>
> Shaxsiy chat yoki guruhlarda:
>
> • Qarz va umumiy xarajatlarni qayd eting  
> • Summani teng boʻling yoki ulushlarni alohida belgilang  
> • Toʻlov muddati va davrni kiriting  
> • Guruh xarajatlarini toʻplamga birlashtiring  
> • Majburiyat shartlarini koʻrib chiqing va qabul qiling  
> • Naqd pul topshirilganini qayd eting va qabul qiluvchidan tasdiq oling  
> • Qancha qarzingiz va sizga qancha qarzdorlik borligini Faollik boʻlimida kuzating  
> • Balanslarni turli valyutalarda kuzating  
> • Qarz-Qurs foydalanuvchilarini topish uchun kontaktlarni sinxronlang
>
> Qarz-Qurs faqat hisob yuritish vositasi. Ilova pul oʻtkazmaydi, kartadan
> mablagʻ yechmaydi, bank oʻtkazmasini boshlamaydi va qarz bermaydi. Naqd pul
> ilovadan tashqarida topshiriladi; ilova tasdiqlangandan keyin uning holatini
> qayd etadi.
>
> Kirish uchun Oʻzbekiston telefon raqami kerak. MyID orqali shaxsni tasdiqlashni
> kirishda yoki keyinroq bajarish mumkin; himoyalangan qarz va xarajatlarni qayd
> etish yoki yopishdan oldin u majburiy. Profil boʻlimida til, kontaktlarni
> sinxronlash, ilova qulfi, huquqiy hujjatlar, maxfiylik maʼlumoti va akkauntni
> oʻchirishni boshqarishingiz mumkin.

## Russian metadata

Name (9/30):

> Qarz-Qurs

Subtitle (22/30):

> Учёт долгов и расходов

Promotional text (128/170):

> Ведите долги и общие расходы в личных чатах и группах, делите суммы, записывайте передачу наличных и сохраняйте понятный баланс.

Keywords (100 bytes/100):

> наличные,платёж,группы,друзья,баланс,разделить,деньги

Description:

> Qarz-Qurs помогает друзьям и группам понимать, кто кому и сколько должен.
>
> В личных чатах и группах можно:
>
> • Записывать долги и общие расходы  
> • Делить сумму поровну или указывать свои доли  
> • Добавлять срок оплаты и период  
> • Объединять связанные расходы группы  
> • Просматривать и принимать условия обязательств  
> • Записывать передачу наличных и получать подтверждение от получателя  
> • Видеть, сколько вы должны и сколько должны вам, в разделе «Активность»  
> • Следить за балансами в разных валютах  
> • Синхронизировать контакты, чтобы найти знакомых в Qarz-Qurs
>
> Qarz-Qurs — это инструмент учёта. Приложение не переводит деньги, не
> списывает средства с карты, не запускает банковские переводы и не выдаёт
> займы. Наличные передаются вне приложения; Qarz-Qurs записывает статус после
> подтверждения.
>
> Для входа нужен номер телефона Узбекистана. Проверку личности MyID можно
> пройти при входе или позже; она обязательна перед записью или погашением
> защищённых долгов и расходов. В профиле можно управлять языком,
> синхронизацией контактов, блокировкой приложения, юридическими документами,
> информацией о конфиденциальности и удалением аккаунта.

## App Review notes

Replace every bracketed value before submission:

> Qarz-Qurs is a record-keeping service for debts, shared expenses, and manually
> confirmed cash handovers. It does not transfer money, charge cards or bank
> accounts, hold funds, or provide loans.
>
> Review access:  
> Phone number: [REQUIRED: +998 REVIEW NUMBER]  
> OTP procedure/code: [REQUIRED]  
> MyID identity: not required to review the app — see below.
>
> Tap "Skip for now" on the identity step. The app is fully usable without
> MyID: Home, Chats, Activity, group and pair history, agreements, receipts,
> the private notebook, Report, Block, Blocked users, Terms and Delete Account
> all work on a phone-only session. MyID is required only to CREATE or SETTLE
> an obligation with another person — a KYC boundary on the shared-money path,
> not on the app.
>
> A physical-device screen recording demonstrating the guideline 1.2 flow
> (EULA before sign-in → flag content → block user → content hidden instantly)
> is attached: [REQUIRED: VIDEO ATTACHMENT]
>
> Suggested review flow:
>
> 1. Sign in with the review phone number and tap "Skip for now" at the
>    identity step.
> 2. Contact sync is optional and may be skipped.
> 3. Home, Chats and Activity render real content on this phone-only session:
>    balances, existing direct chats and groups, activity history, agreements
>    and receipts.
> 4. Home → “Your notebook” → “Write a new entry.” Record a private entry (a
>    name and an amount). This is a full write on a session that skipped MyID:
>    the entry is one person's private note, the named person is never told it
>    exists, and it creates no obligation for anyone, so there is nothing to
>    verify.
> 5. Guideline 1.2 controls: long-press any money card in a chat for
>    Report and Block; both are also on the counterparty's profile
>    (toolbar person icon), and blocked users are managed under
>    Profile → Blocked users. Blocking hides the person's content on the
>    same frame. Terms with a zero-tolerance clause are agreed before the
>    phone field on the very first screen.
> 6. Account deletion is available from Profile → Delete Account.
> 7. Only if the shared-obligation path is to be exercised: verify identity from
>    the Profile identity card (“Verify”), open a direct chat or create a group,
>    add a debt or shared expense with equal or custom shares and finalize it,
>    review and accept the obligation terms, then choose “Record cash payment.”
>    No financial transaction occurs. The receiver must separately confirm that
>    physical cash was received before balances update. MyID verification needs
>    an Uzbek passport and a liveness scan:
>    [OPTIONAL: MyID review identity or scoped review bypass].
>
> The production backend will remain available during review. Contact
> [REQUIRED: MONITORED SUPPORT EMAIL] if review access fails.

Never enable a global production OTP bypass. Use an allowlisted provider test
number/code or another tightly scoped review-only path.

## App Privacy questionnaire

Conservative answers from the app and MyIdSDK 3.1.3 manifests are below. All
listed data is linked to the user and is not used for tracking.

| Data type | Source | Purpose |
|---|---|---|
| Name | App + MyID | App Functionality |
| Email Address | MyID | App Functionality |
| Phone Number | App + MyID | App Functionality |
| Physical Address | MyID | App Functionality |
| Coarse Location | MyID | App Functionality |
| Contacts | App | App Functionality |
| Other Financial Info | App | App Functionality |
| Photos or Videos | MyID | App Functionality |
| Audio Data | MyID | App Functionality |
| Other User Content | App | App Functionality |
| Sensitive Info | App + MyID | App Functionality |
| User ID | App | App Functionality |
| User ID | MyID | App Functionality, Analytics |
| Device ID | App | App Functionality |
| Device ID | MyID | App Functionality, Analytics |
| Product Interaction | MyID | App Functionality, Analytics |
| Performance Data | MyID | Analytics |
| Other Diagnostic Data | MyID | Analytics |
| Environment Scanning | MyID | App Functionality |
| Head data | MyID | App Functionality |
| Other Data Types | MyID | App Functionality |

- User ID and Device ID were previously declared as `App + MyID` for
  `App Functionality, Analytics`, which overstated the app: no analytics or
  telemetry SDK is linked (MyIdSDK is the only package dependency), and the app's
  own `Analytics.track` (`Core/Extensions.swift:863`) compiles to a `#if DEBUG`
  console print and to nothing in Release. The App side of both rows is therefore
  App Functionality only; every Analytics purpose left in this table belongs to
  MyID. Re-answer the App Store Connect questionnaire to match — this correction
  has to be made there too, not only here.
- Tracking: No
- Tracking domains: none declared
- App required-reason APIs: User Defaults (`CA92.1`), System Boot Time (`35F9.1`)
  — the app itself calls `ProcessInfo.processInfo.systemUptime` in shipping code
  (`AuthVerifyOTPView.swift:354`, `:746`) to measure elapsed time between two
  in-app events. This was previously recorded as User Defaults only, which
  understated the manifest.
- MyID required-reason APIs: File Timestamp (`0A2A.1`), System Boot Time
  (`35F9.1`), Disk Space (`85F4.1`), User Defaults (`CA92.1`)

Obtain written confirmation from MyID before omitting any SDK-declared category.
Legal must reconcile the public notice with these categories.

## Submission gates

The first gates are what build 47 died without. The server-side ones are
verifiable with unauthenticated curl against production — run them the morning
of the upload, not the week before; the App Store Connect and review-material
gates are checked by hand in ASC.

- [ ] Deploy the real service at the intended revision — the `wepay` repository,
  branch `dev`, **at or after `94a45d0`** (the moderation series `e152ec2..6a8179d`
  — reports, blocks, `NotObjectionable` screening, block masking — plus
  `94a45d0`, which ungates the 1.2 controls and terms acceptance for phone-only
  sessions; the 401-probes below cannot distinguish revisions, so the hash must
  be right at deploy time). The previously pinned `7d7e9f7` predates every
  moderation commit; deploying it ships a backend where Report and Block answer
  404 — the exact build-40 failure. Full detail:
  `DesignReviews/2026-08-07-backend-preship-deploy.md`. **The vendored
  `backend/` directory in this repo is a hand-authored contract sketch, roughly
  12 weeks behind live. It must never be deployed.** It invents rules the real
  server does not have and is missing real concepts (`is_netting`, for one).
- [ ] **Moderation routes exist on production.** Unauthenticated,
  `GET https://qarz-qurs.uz/api/reports/reasons` and
  `GET https://qarz-qurs.uz/api/me/blocks` both return **401** (route exists,
  auth demanded) — a **404 is a stop-ship**. Then, with a verified session,
  `GET /api/reports/reasons` returns the reason list and `GET /api/me/blocks`
  returns 200.
- [ ] `/api/legal/required?context=auth` serves version **`2026-08-05`** and its
  body contains the "Objectionable content and abusive behaviour" zero-tolerance
  section. Production served `2026-05-02` without the clause as late as
  2026-08-07 — the server copy always overrides the bundled document, so an
  undeployed `config/legal.php` shows the reviewer the clause-free terms no
  matter what the binary carries.
- [ ] App Store Connect → App Information → Age Rating → **"Messaging and
  Chat" = Yes** (clears 2.3.6; see `UGC-Remediation-1.2.md` Part A).
- [ ] The physical-device video (EULA → flag → block) is recorded and attached
  to the App Review notes, and the "Skip for now" path is walked on the review
  account itself: after skipping MyID, Home, Chats and Activity must show real
  content (at least one counterparty chat and one balance), and Report, Block,
  Blocked users and the notebook must all work. That walk is what the review
  notes now promise; a review account with no counterparty history would show
  the reviewer an empty app and read as the 5.1.1(v) rejection all over again,
  for a reason that is seeding, not gating.
- [ ] `https://qarz-qurs.uz/privacy` returns unauthenticated HTTPS 200.
- [ ] `https://qarz-qurs.uz/support` returns unauthenticated HTTPS 200.
- [ ] `PRIVACY_CONTACT_EMAIL` is a monitored production mailbox.
- [ ] `/api/me/cash-payment-requests` is live on production. The route has
  existed in `wepay` dev since `6b42a6e` (2026-07-29) and the client already
  ships the cash inbox as `.serverListed` against it — this gate only confirms
  the production deploy (the same one as the moderation gate) carries it, since
  without it a **group-scope** receiver cannot confirm cash at all. Verify:
  unauthenticated `GET https://qarz-qurs.uz/api/me/cash-payment-requests`
  returns 401, not 404.
  <!-- `/api/activity/export.csv` was removed from this gate: the client
       deliberately never calls it and exports locally instead
       (see ActivityViewSupport's local CSV builder), so blocking a release on
       an endpoint no code path reaches was a gate that could only ever fail
       for no reason. -->
- [ ] Production OTP, MyID, APNs, cash confirmation/dispute, and account deletion
  pass a real-device smoke test.
- [ ] MyID confirms the privacy categories actually collected by this integration.
- [ ] App Privacy, age rating, category, content rights, and export-compliance
  questions are complete in App Store Connect.
- [ ] Owner supplies legal entity/copyright, review contact, and review credentials.
- [ ] Native speakers approve Uzbek and Russian store/legal copy.
- [ ] iPhone screenshots are uploaded for English (U.K.) and Russian. Unticked
  deliberately: both sets were regenerated per locale (Uzbek UI for English (U.K.),
  Russian UI for Russian) and the iPad set was deleted, so whatever is currently in
  App Store Connect is the old shared English set plus, if it was uploaded, an iPad
  set that must be removed there.
- [ ] Accessibility claims are selected only after VoiceOver, Dynamic Type,
  Reduce Motion, contrast, and MyID hardware checks.
- [ ] Build `51` finished Apple processing and is selected for version `1.0.0`.
  (Build `45` was the previously processed binary; it predates the UGC
  remediations and must not be the one submitted.)
- [ ] Build `51` is testing in the internal `Friends` and external `People`
  groups with automatic tester notifications enabled.
- [ ] Build `51` passes a TestFlight real-device smoke test — including one
  report submitted end-to-end and one block/unblock against production.

`ITSAppUsesNonExemptEncryption` is `NO`; the app uses Apple/HTTPS encryption and
links MyID. PusherSwift is not a package dependency of the app target for 1.0.0
(realtime is off in both configurations), which keeps it and its transitive
NWWebSocket and TweetNaCl out of the binary and out of this answer. Retain MyID's
export-classification documentation and answer App Store Connect’s export
questions for the actual binary and distribution territories.
