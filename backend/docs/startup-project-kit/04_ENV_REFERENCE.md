# Environment Variables Reference

Use `.env.example` as baseline.

## Core
- `APP_ENV`, `APP_DEBUG`, `APP_URL`
- `DB_*`
- `REDIS_*`
- `QUEUE_CONNECTION`
- `CACHE_STORE`
- `TRUSTED_PROXIES` (empty by default; accepts comma-separated proxy IPs/CIDRs, or explicit `*` only when the origin cannot be reached directly and the edge strips/replaces client-supplied forwarded headers)

## Identity / MyID
- `APP_KEY` (required and stable; encrypts identity data at rest)
- `IDENTITY_LOOKUP_KEY` (required independent 32+ byte secret, preferably `base64:` encoded; drives exact PINFL lookup hashes and must not be rotated without a coordinated hash rebuild)
- `MYID_DRIVER=myid|null`
- `MYID_ENVIRONMENT=debug|production` (`debug` is the local/dev default; production deployments must use `production`)
- `MYID_BASE_URL=https://api.devmyid.uz|https://api.myid.uz` (must exactly match the selected environment)
- `MYID_CLIENT_ID`
- `MYID_CLIENT_SECRET`
- `MYID_CLIENT_HASH_ID`
- `MYID_CLIENT_HASH`
- `MYID_TIMEOUT_SECONDS`
- `MYID_LOG_RESPONSES=true|false` logs only upstream MyID request/status metadata. Payloads and bodies are never logged. Defaults to `false`.
- `MYID_SESSION_IP_PER_MINUTE` (defaults to `10`)
- `MYID_SESSION_PHONE_PER_HOUR` (defaults to `5`; the normalized phone is hashed in the limiter key)
- `MYID_COMPLETE_IP_PER_MINUTE` (defaults to `20`)
- `MYID_COMPLETE_VERIFICATION_PER_MINUTE` (defaults to `5`; the public verification ID is hashed in the limiter key)
- `LEGAL_QARZ_QURS_TERMS_VERSION`
- `PRIVACY_CONTACT_EMAIL` (required in production; shown on the public privacy notice)

Public auth starts with phone confirmation and then MyID. If `MYID_DRIVER=null`, auth session creation returns a 503.
Mobile must verify the phone first with `POST /api/auth/request-otp` and `POST /api/auth/verify-otp`. Fixed local/dev codes are disabled by default; enabling one requires `AUTH_OTP_FIXED_CODE` and the normalized phone in `AUTH_OTP_FIXED_CODE_PHONES`. Then mobile must fetch `GET /api/legal/required?context=auth`, display the current terms/oferta, and send `pass_data`, `birth_date`, `phone_number`, `phone_confirmation_token`, and the accepted document code/version/hash to `POST /api/auth/myid/session`.
MyID session creation and completion are independently throttled by client IP and resource identity. Throttled responses intentionally use the same generic `request.rate_limited` error and do not disclose whether a phone or verification exists.

## Phone OTP security
- `AUTH_OTP_FIXED_CODE` (optional six-digit local/dev code; ignored in production)
- `AUTH_OTP_FIXED_CODE_PHONES` (comma-separated normalized phone allowlist required for the fixed code)
- `AUTH_OTP_DELIVERY_URL` (required for random and production codes; HTTPS webhook accepting `phone`, `code`, `sender`, and `purpose` JSON fields)
- `AUTH_OTP_DELIVERY_TOKEN` (optional bearer token for the delivery webhook)
- `AUTH_OTP_DELIVERY_SENDER` (sender label, defaults to `Qarz-Qurs`)
- `AUTH_OTP_DELIVERY_TIMEOUT_SECONDS` (delivery timeout, defaults to 10 seconds)
- `AUTH_OTP_EXPIRES_MINUTES`
- `AUTH_OTP_RESEND_COOLDOWN_SECONDS`
- `AUTH_OTP_MAX_ATTEMPTS`
- `AUTH_OTP_REQUEST_IP_PER_MINUTE`
- `AUTH_OTP_REQUEST_PHONE_PER_HOUR`
- `AUTH_OTP_VERIFY_IP_PER_MINUTE`
- `AUTH_OTP_VERIFY_PHONE_PER_MINUTE`

## Contact invitations
- `CONTACT_INVITE_EXPIRES_DAYS` (defaults to `7`)
- `CONTACT_INVITE_RETENTION_DAYS` (defaults to `30`; expired invite records older than this are pruned daily)

Invite tokens are random, stored only as SHA-256 hashes, bound to the invited phone number, and accepted only by an authenticated account with that phone. Acceptance creates reciprocal contact links and the direct pair. Both create and accept endpoints are throttled.

## Currency
- `CURRENCY_DEFAULT_CODE=UZS`
- `CURRENCY_FX_PROVIDER=cbu|static`
- `CURRENCY_CBU_JSON_URL`
- `CURRENCY_FX_TIMEOUT_SECONDS`
- `CURRENCY_FX_CACHE_TTL_SECONDS`
- `CURRENCY_FX_CACHE_KEY_RATES_TO_UZS`
- `CURRENCY_RATE_USD_TO_UZS` (fallback)

## Payments feature flags
- `PAYMENTS_DIRECT_ENABLED=true|false` (default `false`; enable only after the cash settlement flow is operationally approved)
- `PAYMENTS_CASH_REQUEST_EXPIRES_MINUTES=1440` (pending cash reservation lifetime; the scheduler expires stale requests every five minutes)
- `PAYMENTS_REVIEW_TTL_SECONDS=300` (short-lived server review proof required before a payment can execute)

## Obligation feature flags
- `OBLIGATION_CONSOLIDATION_ENABLED=true|false` (default `false`)
- `OBLIGATION_CONSOLIDATION_PENDING_TIMEOUT_HOURS=72` (pending proposal lifetime; stale proposals are released every fifteen minutes)
- `OBLIGATIONS_PAIR_LEGALIZATION_REQUIRED=true|false` (default `false`)

Obligation consolidation is pair-only in the current phase. When enabled, a debtor can request to replace selected/all open pair obligations owed to the other user with one consolidated obligation. The creditor must accept or reject the proposal.

Pair debt/expense legalization defaults to optional. When `OBLIGATIONS_PAIR_LEGALIZATION_REQUIRED=true`, pair create endpoints store `legalization_requested=true` and reject explicit `false`; group debt/expense creation still stores legal evidence mode as enabled.

These environment values are defaults. After migrations, the admin dashboard stores runtime feature state in `feature_flags`; DB values override the env defaults.

## Admin and audit
- `ACTIVITY_LOGGER_ENABLED=true|false` (default `true`)
- `LOG_VIEWER_ENABLED=true|false` (default `true`; keep protected by admin auth/permissions)

Admin roles/permissions are managed by Spatie Permission. Run `php artisan admin:grant {phone} {role}` after the target user exists; role defaults to `super_admin`.
Set the web dashboard password with `php artisan admin:password {phone}`. Admin login is served at `/admin/login`; the dashboard is served at `/admin`. The read-only app log viewer is served at `/log-viewer` for admins with `admin.logs.view`.

## Borrow requests
- `BORROW_REQUEST_CASH_HANDOVER_TIMEOUT_HOURS=24`
- Stale cash handovers older than this window can be moved to disputed by `php artisan borrow-requests:expire-stale-cash-handovers`.

## Push notifications (APNS)
- `PUSH_DRIVER=apns|null`
- `APNS_TOPIC`
- `APNS_TEAM_ID`
- `APNS_KEY_ID`
- `APNS_PRIVATE_KEY`
- `APNS_HOST`
- `APNS_SANDBOX_HOST`

## Safe testing mode in prod/preprod
If payment/push keys are not ready:
- Keep push drivers disabled (`null`).
- Core debt/expense/bundle flows still work via internal ledger payment path.

If MyID credentials are not ready:
- Keep `MYID_DRIVER=null` outside environments where auth is expected to work.
- Do not run auth smoke tests until `MYID_CLIENT_ID`, `MYID_CLIENT_SECRET`, `MYID_CLIENT_HASH_ID`, and `MYID_CLIENT_HASH` are configured.
