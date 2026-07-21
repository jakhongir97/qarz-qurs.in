# Qarz-Qurs full product audit and remediation

Date: 2026-07-21
Final verification updated: 2026-07-22
Scope: iOS application, `wepay-main` backend snapshot, `wepay-dev` backend snapshot, and the supplied real-device authentication trace

## Executive verdict

The reviewed code is substantially safer, simpler, and more professional than the supplied baseline. The iOS experience was rebuilt around native interaction patterns, the fake or unsupported product surface was removed, the mobile/backend contracts were reconciled, and high-risk backend paths were hardened around authorization, identity data, payments, bundles, consolidation, account lifecycle, and archived groups.

This working tree is an implementation and remediation candidate, not a release-ready build and not proof that the currently deployed service is production-ready. Launch approval remains conditional on a real GitLab PHP 8.3/PostgreSQL run, a production-like staging migration and smoke test, provisioned OTP/MyID/APNs infrastructure, physical-device auth and optional realtime validation, public DNS/TLS cutover checks, owner/legal privacy review plus App Store Connect privacy labels, and a signed archive/App Store validation.

## Inputs and reconciliation decision

- The newer `wepay-dev` snapshot is the canonical backend imported at `backend/`.
- Useful compatibility work found only in `wepay-main` was retained, notably the late legalization-column compatibility migration.
- The existing iOS repository was audited against the backend routes, requests, resources, enums, capability response, and financial state transitions.
- The supplied device trace was used only as sanitized diagnostic evidence. No phone number, OTP, bearer token, identity response, or other credential is reproduced in this report.

## Real-device authentication evidence

The trace contains 42 REST requests. Every recorded REST request completed with HTTP 200 or 201, including the OTP, MyID, current-user, and normal authenticated application flows. That demonstrates that the basic authentication session and REST transport were working on the device at the time of capture.

Realtime was a separate failure: the websocket transport repeatedly failed with POSIX errors 53 and 89 and eventually backed off to 120 seconds. It did not invalidate the successful REST session. The app now treats realtime as an opt-in capability and defaults it off until a deployed host passes a real-device TLS/websocket handshake.

### 2026-07-22 live authentication check

A fresh, credential-safe check against the deployed Debug API confirmed the OTP half of authentication: requesting the OTP returned HTTP 201, verification returned HTTP 200, the account was marked phone-confirmed, and the short-lived confirmation capability was returned. No credential, OTP, token, or capability value is retained in this report.

The same check isolated the reported MyID failure to the old iOS production-only client gate, not to face recognition: the Debug build calls `https://dev.qarz-qurs.uz/api`, and that deployed API returned a complete, valid MyID session labelled `debug`; iOS rejected the session before the SDK client could launch. The corrected policy accepts `debug`, `dev`, `sandbox`, `test`, and `testing` responses and configures the MyID SDK as `.debug`; `production` and `prod` configure it as `.production`; unknown or incomplete contracts still fail closed before presentation. The local backend accepts only exact `debug` + `https://api.devmyid.uz` and `production` + `https://api.myid.uz` pairs. No claim is made that a complete MyID recognition was validated on physical hardware after this final rebuild.

## Product and UI/UX audit

### Baseline problems

The original interface mixed decorative gradients, oversized cards, custom glass effects, duplicated summaries, ambiguous actions, and playful visual language with a financial product. Core flows were also overloaded: chats tried to act like a natural-language command system, payment screens advertised providers that were not wired end-to-end, and internal API/debug tools appeared inside the product surface. This increased cognitive load and created false expectations.

### Remediation delivered

| Area | Result |
|---|---|
| Navigation | Reduced to four predictable native tabs: Home, Chats, Activity, and Profile. The final pass uses the native tab and navigation bars, including system Liquid Glass on iOS 26 and the standard clear fallback on iOS 18. Push navigation still selects the correct chat tab. |
| Home | Rebuilt as a financial dashboard with one net position, clear receive/pay totals, frequent contacts, recent obligations, and contextual Pay Now actions. |
| Chats | Replaced the command-like composer and fake natural-language parser with a conventional direct/group conversation list and explicit financial actions. |
| Pair/group threads | Reduced chrome, clarified context and balances, kept actions close to the relevant obligation, and made menus compact instead of presenting large inactive slabs. |
| Activity | Added clear total/open/settled filtering, a truthful empty state, and a universal pending-cash recovery inbox with receiver confirm/dispute and payer cancel actions. CSV export remains available through the real backend path. |
| Payment | Presents only the supported cash-confirmation workflow. Source currency, payment currency, and converted equivalent are labelled separately. |
| Auth | Rebuilt OTP and MyID progression around keyboard-safe scrolling and pinned actions, removed geometry-driven invalid frames and auto-launch races, blocks duplicate requests, validates SDK contracts before advancing, and maps throttling/session-expiry errors to user-facing copy. |
| Profile | Removed internal API tools and unsupported integrations from the customer interface. |
| Visual system | Rebuilt around warm monochrome foundations, large typography, one dominant inverse surface, soft 16–34 point radii, flat supporting rows, and consistent light/dark behavior. |
| Accessibility | Important icon-only controls have labels; native buttons, menus, lists, navigation, and segmented controls retain platform behavior. |
| Privacy | Authenticated content is omitted while the app lock is active, onboarding is treated as authenticated, and a generic shield covers every inactive/background snapshot. Profile now links to the public privacy notice. |
| Financial recovery | Pending cash confirmations are recoverable after dismissing a sheet or relaunching; role-safe actions require a native confirmation prompt. |

### 2026-07-22 owner-directed visual correction

The first remediation simplified behavior but did not go far enough visually. It still contained too many equally weighted cards, timid fixed-size labels, repeated summaries, and screens that felt assembled rather than art-directed. After owner review, that visual result was rejected and replaced instead of being defended.

The new direction uses the supplied interface references as principles rather than templates: warm off-white and near-black foundations, one dominant inverse financial surface, large rounded typography, generous negative space, 16–34 point continuous corner radii, restrained shadows, flat supporting rows, and a native four-tab bar. Color is reserved for genuine errors and destructive confirmation. Identity, financial routing, validation, and platform accessibility remain functional rather than becoming decorative mockups.

The correction covers:

- a rebuilt Home hierarchy with one net-position hero, two large receive/pay entry points, frequent people, and a flat recent timeline;
- one unified Chats list plus cleaner pair/group conversations with explicit Add and Pay actions;
- large, simplified Activity and Profile roots;
- phone, OTP, MyID, and profile-setup authentication surfaces using the same visual language;
- payment review with human source titles rather than internal IDs;
- expense, debt, bundle, group, pair, and participant creation flows with the amount or title as the dominant input and infrequent controls under More Options;
- expense, debt, bundle, and group detail views with one strong summary, flat detail rows, and one dominant next action; and
- consistent light, dark, narrow-width, and accessibility-size fallbacks without custom gradients, decorative blur slabs, or hand-built glass backgrounds. Native iOS 26 bars and compact controls are allowed to adopt system Liquid Glass.

### 2026-07-22 compact authentication and keyboard correction

The authentication shell now treats every width below 390 points as compact, so the 375-point iPhone SE/mini class receives the intended smaller title, subtitle, hero, field, card, button, padding, and spacing metrics instead of the full-size layout. The typography still uses Dynamic Type text styles; keyboard presentation condenses spacing without changing the selected title style, preventing the keyboard from causing a visible typography jump.

- Phone, birth-date, OTP, and profile-name entry use native SwiftUI focus. The passport remains one uninterrupted field but deliberately uses a narrow `UITextField` bridge: it starts with the ASCII-capable keyboard for exactly two Latin letters, normalizes them to uppercase, then changes to the number pad for seven ASCII digits on the next main-loop turn with `reloadInputViews`. Deleting across the boundary changes it back, and pasted content is normalized through the same `AA1234567` contract.
- Birth date is displayed and edited strictly as `DD.MM.YYYY`, while a confirmed value is converted to ASCII `YYYY-MM-DD` before the MyID session request. Gregorian component round-tripping rejects impossible dates and the reference-day check rejects future dates; ISO values restored from state convert back to the display order.
- Focused rows have stable scroll targets. The shared `ScrollViewReader` follows the keyboard notification duration and curve, scrolls the active target into view on presentation, and preserves the user's position on dismissal; it does not estimate keyboard height or apply manual vertical offsets.
- Phone request, OTP verification, and birth-date focus hand off without explicitly dismissing the keyboard, so the first three entry steps read as one continuous input sequence. Verified OTP cannot trap the user in a stale auto-submit loop: MyID details return directly to phone editing, loading states block conflicting back actions, and late asynchronous responses advance only when their originating step is still active.
- The primary action remains in the native bottom safe-area inset that follows the keyboard, but its surrounding surface is now fully clear: no fill, material, blur, or translucent slab. Redundant secondary footer actions were removed or moved into scrollable content, leaving at most one sticky CTA.
- Every step uses the same 0.28-second directional offset-and-fade transition for forward/back navigation; Reduce Motion falls back to the shorter opacity treatment. The real-device-only keyboard accessory toolbar was removed, eliminating its extra height, background, and simulator/device mismatch.
- English and Uzbek auth instructions were shortened so the important action remains scannable on small screens without sacrificing accessibility text wrapping.

A focused regression covers strict local/ISO birth-date conversion, leap/impossible/future dates, ASCII-only passport normalization, debug/production MyID environment resolution, the 375 x 667-point compact layout, and keyboard-state typography stability. On the exact current source, the generic Simulator build-for-testing and signed generic-device Debug and Release builds pass; the Debug artifact is build 29, points to `https://dev.qarz-qurs.uz/api`, and has a valid Apple Development signature. Both localization catalogs pass property-list parsing and exact 951/951 key parity. Final test execution, iPhone SE screenshots, and keyboard-transition video remain open because an independent recheck found the shared CoreSimulator/Xcode first-launch service still leaving `simctl` commands hung; this is a local tooling blocker, not an iOS compile failure.

The customer surface no longer uses numeric source, scope, or user IDs as presentation fallbacks. Missing display metadata falls back to a localized semantic type such as Expense, Debt, Group, or Member; the real IDs remain available only for routing and financial integrity.

The visual pass covered auth, Home, Chats, Activity, payment review, creation flows, bundle/group details, pair chat, and group chat in both light and dark appearances. Representative accessibility-extra-large captures were also inspected. The reproducible harness is `scripts/capture_ui_state_screenshots.py`; the reviewed sets are `/private/tmp/qarz-final-redesign-light`, `/private/tmp/qarz-final-redesign-dark`, and `/private/tmp/qarz-final-redesign-accessibility`. The later native-tab/native-toolbar correction compiled successfully, but its final automated recapture is still required because CoreSimulator stopped booting during the last verification session.

## iOS/backend integration audit

| Finding | Severity before | Remediation |
|---|---:|---|
| Release could silently use an unsafe/missing API address | Critical | Debug and Release have explicit HTTPS API URLs; production URL validation fails closed for insecure/local hosts. |
| Bearer token persisted outside secure storage | Critical | Session token storage is Keychain-only; legacy persisted token material is removed. |
| A 401 could leave the app appearing signed in | High | Unauthorized responses clear credentials and publish one session-expired event that returns the app to auth. |
| Realtime failure caused endless noisy reconnects | High | Realtime is disabled by default, validated separately from REST, and retry delay is capped with controlled backoff. |
| Mobile assumed unsupported server features | High | Server capabilities decode explicitly and missing capabilities fail closed. Cash is the only enabled payment method. |
| Participant decision response shape differed from iOS models | High | Compact expense/debt decision responses decode correctly and the detail view refetches canonical state. |
| Cash request amount used the screen currency | High | Each request formats its own currency; the current flow currency is only a fallback for legacy data. |
| Balance fixtures treated major-unit strings as minor units | Medium | Fixtures and a contract regression now enforce backend major-decimal-string semantics. |
| Payment execution could omit idempotency | Critical | Every iOS execution request carries a required UUID idempotency key. |
| A stale response could overwrite a newer login session | Critical | Every request carries an immutable session identity; late old-session 200/401 responses are rejected and cannot clear or populate the new session. |
| Backend enum/status values diverged from the app | High | Borrow/consolidation source values and partial/pending/rejected expense/debt states now match the backend exactly. Unknown routing metadata fails closed. |
| Consolidation preview terms could drift before creation | Critical | Creation requires the exact reviewed input and the complete unique obligation IDs returned by that preview; reviewer cards render immutable terms, items, FX, legal note, and hash. |
| Payment review existed only on the client | Critical | Execute requires a short-lived server-encrypted proof bound to actor, scope, input, currencies, FX, method, exact allocation, and reservation state. |
| Fixed-target pay allowed a conflicting source currency | High | The target currency is locked for source filtering while the tender/pay currency remains explicit. |
| Draft expense deletion was missing on iOS | Medium | Pair and group draft expenses use the existing authorized DELETE routes with creator-only UI and destructive confirmation. |
| Expense/debt/bundle/group money presentation defaulted to UZS or combined currencies | High | Backend currency codes flow through every amount; mixed currencies render separately instead of being arithmetically combined. |
| Contact discovery and pair creation applied different relationship rules | High | The authenticated contact list now returns the owner's valid one-way synced matches so every listed contact can open a pair; the broader group-user directory remains reciprocal and private. |
| Group payloads could expose broad user models or lose member names | High | Group queries project only user ID plus first/last name, the response maps the actual `full_name` accessor, and sensitive identity attributes are hidden on the user model as defense in depth. |
| Debug networking could disclose payloads or opaque capabilities | High | Debug request and response bodies are metadata-only; invite/capability values, verification paths, sensitive query values, and realtime subscription output are redacted or suppressed. |
| Product privacy disclosure was incomplete | High | The app manifest declares the linked data categories actually used, Profile links to the public policy, and the backend exposes `/privacy` with a production contact and deployment smoke gate. |

## Backend authorization and privacy audit

- Every authenticated API route now uses Sanctum authentication, active-user enforcement, and a per-user authenticated rate limit.
- Inactive users receive a 401 and their existing tokens are revoked. Sanctum token expiration defaults to 43,200 minutes and has a real aged-token regression.
- Suspending an administrator rotates the remember token and revokes Sanctum plus database sessions. The active-user guard also covers Horizon and both Log Viewer surfaces.
- The user directory is scoped instead of exposing all accounts. The broad group directory remains reciprocal, pair creation accepts the same valid one-way contact links returned by `/contacts`, and pair/group actions still require a legitimate financial or membership relationship.
- Contact sync normalizes Uzbek phone formats, caps the batch size, records provenance, operates atomically, and uses explicit rate limits.
- Contact invite links are random, hashed/phone-bound, expiring, retained for audit, and limited to active verified users.
- Archived groups are read-only. Mutating routes use an active-group guard; list responses exclude archives; only the owner can archive.
- Group leave and account deletion are blocked while active financial obligations, approvals, or cash confirmations remain. Account deletion closes/anonymizes the user while preserving ledger identity.
- CSV export neutralizes spreadsheet formulas and protects generated cell content.
- Debug API logging is compiled only in Debug. HTTP bodies are never printed: JSON logs expose only object/array counts and non-JSON logs only type/byte count. Query values and verification paths redact phone/auth/invite/capability material, decoding errors use the sanitized path, and realtime failures expose only status, byte count, and error code while the vendor debug callback is suppressed.
- Backend request logging records correlation/path/client metadata, not bodies. MyID response logging defaults off and identity logs are metadata-only.
- The privacy manifest declares linked name, phone number, contacts, other financial information, other user content, sensitive information, user ID, and device ID for app functionality, with no tracking. It also declares the required-reason UserDefaults use.
- Profile links to `https://qarz-qurs.uz/privacy`; the backend serves the same `/privacy` notice and fails production preflight when the privacy contact is not a valid production email.
- Deployment preflight validates candidate environment files before replacing the live file, rejects routine `APP_KEY`/`IDENTITY_LOOKUP_KEY` drift, requires production-safe provider and public-HTTPS values, checks decoded secret bytes, and switches code only after old writers stop and migrations succeed.
- GitLab now blocks deployment behind a PHP 8.3/PostgreSQL test job. Deploys require a pinned SSH known-host value, bind HTTP/Reverb/PostgreSQL ports to loopback, validate the public TLS origin, and keep candidate writers stopped if public `/up` or `/privacy` cutover checks fail.

## Authentication and identity hardening

- OTP challenges have expiry, resend cooldown, maximum attempts, IP limits, and phone limits.
- Production/random OTP delivery requires a configured HTTPS provider. A fixed code is disabled by default and can only operate for an explicit development allowlist.
- MyID session and completion endpoints have independent IP and identity-based throttles.
- MyID completion uses a short-lived random one-time capability whose hash alone is stored. It is bound to the phone-confirmed user, normalized phone, passport, birth date, and provider session; foreign, conflicting, expired, and replayed results are rejected.
- Sensitive identity attributes are encrypted at rest.
- PINFL lookup uses a deterministic HMAC blind index backed by a dedicated stable `IDENTITY_LOOKUP_KEY`; the plaintext value is not used as the index.
- Forwarded headers are trusted only for explicitly configured proxies. An empty proxy list trusts none.
- The compatibility migration and identity migration include checks designed for staged rollout rather than assuming one historical schema.

## Financial integrity audit

### Payment execution

- Direct execution is cash-only unless the server feature gate is deliberately changed.
- A payer-global UUID idempotency claim is created before execution.
- The claim stores a canonical SHA-256 request fingerprint and an immutable response snapshot.
- Retrying the same UUID and same request returns the original result; reusing it with a changed payload returns 409.
- Preview issues a five-minute encrypted review proof. Execute re-locks and recomputes the allocation, then rejects changed input, expired proof, or stale reservation/balance state before writing cash requests.
- Obligation and allocation rows are locked in deterministic order.
- Cash requests reserve exact obligation allocations, receive an explicit `expires_at`, and cannot be confirmed after expiry.
- Cross-currency requests persist the exact reviewed tender amount, tender currency, and FX rate, apportioned deterministically across receivers without losing minor units.
- A scheduled, batched command expires stale requests every five minutes and releases their reservation effect.
- Pending pair and group requests have a least-privilege current-user recovery feed so receiver confirmation, dispute, or payer cancellation remains reachable after relaunch.

### Auto-netting

- Pair and feature-gated group netting operate only within the same currency.
- Recorded payments and active cash reservations are both subtracted before calculating an offset.
- Open obligations and reservation rows are locked deterministically.
- Partial reservations are supported: only the unreserved remainder can be netted.
- The active-cash predicate is shared across payment preview, bundling, consolidation, financial exit, and auto-netting to prevent future expiry-rule drift.

### Expense bundles

- One expense can belong to only one bundle, enforced in both application logic and the database.
- Only the creator can add items, and only while the bundle is a draft.
- The selected expense, individual obligations, and membership/bundle state are revalidated inside the transaction.
- Expenses with payment history or an active cash reservation cannot move into a bundle.
- Finalization locks source rows and requires every participant decision, preventing omitted debt or duplicate obligations.

### Obligation consolidation

- Consolidation is feature-gated and defaults off for controlled rollout.
- A proposal reserves its exact source obligations and has an explicit expiry.
- Active cash confirmations block consolidation; expired cash requests do not.
- Acceptance revalidates and locks all source obligations before replacing them.
- A scheduled command expires stale proposals every 15 minutes and releases reservations.
- Mixed-currency conversion remains explicit in the acceptance document and hash.

## Lifecycle and migration audit

New additive migrations own all new hardening columns, indexes, and constraints. Historical migrations no longer attempt to remove columns introduced later, so a full rollback/forward cycle does not corrupt ownership. SQLite-incompatible `GREATEST` usage was replaced in the tested hardening path, and a round-trip migration regression documents the expected behavior. Laravel's database-session schema and the reverse contact lookup index are included for production behavior and scale.

The relevant 2026-07-21 migrations cover:

1. legalization compatibility;
2. encrypted identity data and lookup hashes;
3. exclusive bundle membership;
4. cash payment integrity/idempotency/expiry;
5. consolidation reservations and expiry;
6. MyID completion capabilities;
7. durable contact invites and contact provenance;
8. reviewed cross-currency cash tender evidence;
9. database sessions; and
10. reverse contact lookup indexing.

## Removed misleading or dead product surface

The remediation deleted more than 7,000 lines from the tracked iOS diff while adding the smaller replacement flows and tests. Removed customer-facing or dead paths include:

- the fake natural-language chat intent parser and its multi-screen command workflow;
- Apple Pay/Stripe/external intent code that had no complete backend settlement path;
- internal API tools;
- unused external payment models and classifiers;
- DebugSwift and Stripe package dependencies that no supported product path used;
- decorative or duplicated components that did not improve financial comprehension;
- test-broadcast backend surface.

This is intentionally a narrower product: every visible financial action should now map to a real supported backend state transition.

## Verification evidence

### Passed

- The earlier remediation checkpoint passed the complete 50/50 iOS suite on an iPhone 16 Pro iOS 18.5 simulator. On the exact current source, generic Simulator build-for-testing plus signed generic-device Debug and Release builds passed. The updated tests cover explicit debug/production MyID mapping, unsupported environments, the 375 x 667-point compact auth metrics, and keyboard-state typography stability.
- Light/dark and accessibility-extra-large visual captures passed manual inspection for auth, Activity cash recovery, payment review, creation, detail, and conversation states before the final native-bar correction. A final native-bar recapture remains open because CoreSimulator's `launchd_sim` stopped responding.
- `git diff --check` passed.
- `Info.plist`, both localized InfoPlist files, and `PrivacyInfo.xcprivacy` passed property-list validation; the privacy manifest is present in both verified Debug and Release app bundles.
- Swift package resolution JSON passed `jq` validation.
- GitLab CI and deploy-Compose YAML parsing, deploy-preflight shell syntax, and the preflight self-test passed locally; this validates the checked-in controls, not an actual remote deployment.
- English and Uzbek localization catalogs pass property-list validation and have exact key parity: 951 keys each.
- PHP 8.2 lint checked all 488 PHP files: 487 passed. The sole intentional parse failure is the typed class constant in `MyIdResponse`, which requires PHP 8.3 as declared by `composer.json`; it is valid for the project runtime.

### Not executable in this workspace

The Laravel suite was not executed in this workspace because `backend/vendor` is absent and the project requires PHP `^8.3` / Laravel 13. The changed MyID PHP files pass syntax checks and the deployment preflight self-test passes. The repository contains the broader payment, bundle, consolidation, archive, identity, contact, privacy, deployment-preflight, token-expiry, migration, and financial-exit regressions. GitLab defines a blocking PHP 8.3/PostgreSQL job with locked Composer dependencies, frontend build, deployment-file validation, and the full Composer test command, but an actual successful remote pipeline run remains a mandatory release gate.

The current iOS test bundle compiles, but the final `test-without-building` launch could not execute because CoreSimulator failed to start `launchd_sim`, then stopped responding to `simctl`. This is recorded as a local simulator-runtime blocker rather than a product-code failure; the current suite must be rerun after Simulator/Xcode or the Mac is restarted.

No claim is made that the local backend changes are already active on the public service. The supplied device trace describes the previously deployed behavior: its REST authentication endpoints succeeded while websocket connection attempts failed and backed off. Realtime remains disabled until the post-deployment physical-device TLS/websocket test passes. Staging and production must be retested after deployment.

## Deployment gates

### Mandatory before release

1. Create a PostgreSQL staging clone and a verified backup.
2. Run the real blocking GitLab pipeline with PHP 8.3, PostgreSQL, locked Composer dependencies, the frontend build, deployment preflight self-test, and the complete Laravel suite. Do not infer success from the checked-in CI definition.
3. Run every migration forward on the staging copy and inspect constraints/indexes; exercise the documented round-trip only on disposable data.
4. Keep `APP_KEY` stable. Generate and securely store an independent 32+ byte `IDENTITY_LOOKUP_KEY`; do not rotate it without a coordinated PINFL hash rebuild.
5. Set production-safe environment values: `APP_ENV=production`, `APP_DEBUG=false`, a public HTTPS `APP_URL` matching `DEPLOY_PUBLIC_URL`, restricted log viewer/admin domains, explicit `TRUSTED_PROXIES` IPs/CIDRs, and loopback-only service bindings behind the TLS edge.
6. Provision the deploy SSH key and an independently verified pinned host-key value; do not replace host verification with runtime key scanning.
7. Publish the real public DNS/TLS origin, then require the fail-closed cutover checks for both `/up` and `/privacy` to pass before candidate writers start.
8. Set a monitored production privacy contact, have the owner/legal reviewer approve the public notice, and make App Store Connect privacy labels match the app's actual data use and manifest.
9. Configure the production OTP delivery endpoint/token and leave `AUTH_OTP_FIXED_CODE` plus its allowlist empty.
10. Configure production MyID credentials, use the production environment, and keep `MYID_LOG_RESPONSES=false`.
11. Run Redis, the queue worker/Horizon, and `schedule:run`; confirm the five-minute cash-expiry and 15-minute consolidation-expiry jobs execute without overlap.
12. `PAYMENTS_DIRECT_ENABLED` gates the supported direct-cash workflow. Keep it false until the cash preview/execute/confirm/expire smoke test passes, then enable it deliberately for the cash release. Non-cash providers remain unsupported regardless of this flag.
13. Keep group auto-netting and consolidation disabled for the initial rollout unless their staged regression suite and operational behavior are explicitly accepted.
14. Keep iOS `REALTIME_ENABLED=NO` until the configured Reverb host, app key, auth route, DNS, certificate, private channel, and `scope.updated` event pass a physical-device test. REST polling/refresh remains the correctness fallback.
15. Configure APNs credentials/topic and exercise push deep links while signed in, signed out, foregrounded, and backgrounded on physical devices.
16. Produce a signed archive and pass App Store validation after capabilities, privacy labels, policy URL, entitlements, and production configuration are final.

### Required staging smoke test

- New OTP login, resend cooldown, wrong-attempt exhaustion, expiry, and inactive-user rejection.
- MyID onboarding and duplicate-identity prevention without sensitive response logging.
- `/me`, capabilities, scoped users, one-way synced contacts, invite redemption, pair creation, reciprocal group-user discovery, group creation, and privacy-safe member names.
- Pair and group expense/debt participant approval and post-decision refetch.
- Cash pay preview, execute, same-key retry, changed-payload conflict, receiver confirm/dispute, payer cancel, expiry, and reservation release; relaunch and recover pending pair and group requests through Activity.
- Pair netting with a partial active reservation; group netting only if enabled.
- Bundle draft/add/finalize plus creator, payment-history, duplicate-membership, and pending-participant rejection.
- Consolidation preview/create/reject/accept/expire only if enabled.
- Group archive read-only behavior, group leave guards, and account anonymization guards.
- English/Uzbek UI, light/dark appearance, empty/loading/error states, OTP/MyID/session expiration, APNs deep links, and optional realtime handshake on physical devices.
- Public HTTPS `/up` and `/privacy`, the published privacy contact, maintenance-bypass cutover, and post-maintenance health checks through the real DNS/TLS edge.

## Residual risk register

| Risk | Current treatment | Release impact |
|---|---|---|
| Laravel regressions have not run in this workspace and a successful remote pipeline is not yet evidenced | Blocking PHP 8.3/PostgreSQL GitLab job plus staging gate | Blocking |
| Production migrations have not been exercised against production-like data | Staging clone + backup + migration inspection | Blocking |
| Public DNS/TLS and fail-closed `/up` plus `/privacy` cutover have not run | Loopback services behind the TLS edge and blocking public smoke checks | Blocking |
| Privacy notice and data declarations need owner/legal and App Store review | Public policy/contact plus manifest and App Store Connect reconciliation | Blocking |
| A signed distribution archive has not passed App Store validation | Signed archive and validation gate | Blocking |
| Reverb endpoint failed on the supplied device | iOS feature disabled; REST remains authoritative | Non-blocking if realtime is not promised |
| OTP, MyID, and APNs depend on external credentials/providers | Explicit environment plus post-deployment physical-device smoke-test gates | Blocking for the affected feature |
| Direct non-cash payment providers are not integrated | Unsupported UI/code removed; server flag defaults off | Non-blocking for cash-only release |
| Group netting and consolidation need controlled operational rollout | Feature flags default to conservative values | Non-blocking while disabled |

## Final recommendation

Proceed to the blocking PHP 8.3/PostgreSQL pipeline, then a production-like staging deployment and full regression/smoke test. Do not release directly from the code review branch to production. The application is not release ready until the provider, physical-device, privacy/legal, public DNS/TLS, and signed-archive gates above are evidenced. If every gate passes, the remediated product is a defensible cash-confirmation debt/expense application with a professional native interface and materially stronger security and financial consistency than the supplied baseline.
