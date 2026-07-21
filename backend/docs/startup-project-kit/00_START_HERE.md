# Qarz-Qurs Startup Documentation Kit

This folder is the onboarding + operations kit for the project.

## Who should read what
- Founder/PM: `01_PRODUCT_AND_DOMAIN.md`, `09_QA_E2E_CHECKLIST.md`, `11_RELEASE_CHECKLIST.md`
- Backend: `02_ARCHITECTURE.md`, `03_LOCAL_SETUP_AND_RUNBOOK.md`, `04_ENV_REFERENCE.md`
- iOS/Frontend: `12_MOBILE_INTEGRATION_HANDOFF.md`, `05_API_FLOWS_AND_ORDER.md`, `06_CURRENCY_AND_PAIR_NETTING.md`, `07_NOTIFICATIONS_REALTIME_PUSH.md`
- DevOps: `08_DEPLOYMENT_LARAVEL_CLOUD.md`, `10_TROUBLESHOOTING_RUNBOOK.md`, `13_OPENCLOUD_DEV_ENV.md`

## Fast start (local)
1. `cp .env.example .env`
2. Start Docker Desktop
3. `./vendor/bin/sail up -d`
4. `./vendor/bin/sail artisan migrate:fresh --seed`
5. `./vendor/bin/sail artisan test`
6. API flow regression: import and run `postman/Qarz-Qurs_All_Flows.postman_collection.json`
7. Optional local helper scripts under `/tmp` can be used if your machine already has them, but the repo Postman collection is the maintained source of truth.

## Core references
- Technical deep spec: `docs/TECHNICAL_SPECIFICATION.txt`
- Postman collection path:
  - `postman/Qarz-Qurs_All_Flows.postman_collection.json`

## Notes
- Auth now uses the public MyID flow:
  - `POST /api/auth/request-otp`
  - `POST /api/auth/verify-otp` (fixed local/dev codes require `AUTH_OTP_FIXED_CODE` and an explicit phone allowlist)
  - `GET /api/legal/required?context=auth`
  - `POST /api/auth/myid/session`
  - `POST /api/auth/myid/verifications/{completion_capability}/complete`
- MyID completion sends the one-time SDK `code`; backend fetches the verified profile directly from MyID.
- Amount API contract is decimal string with 2 digits (e.g. `"12.00"`).
- Source-of-truth debt/expense/bundle state is obligation + allocation ledger.
