# Local Setup And Runbook

## Prerequisites
- Docker Desktop running
- PHP/Composer installed (or use Sail wrapper commands)
- Node.js (if frontend assets needed)

## Setup from scratch
1. `cp .env.example .env`
2. `./vendor/bin/sail up -d`
3. `./vendor/bin/sail artisan key:generate`
4. `./vendor/bin/sail artisan migrate:fresh --seed`
5. `./vendor/bin/sail artisan test`

## Daily commands
- Start: `./vendor/bin/sail up -d`
- Stop: `./vendor/bin/sail down`
- Logs: `./vendor/bin/sail logs -f`
- Routes: `./vendor/bin/sail artisan route:list`
- Tinker: `./vendor/bin/sail artisan tinker`

## API auth (local)
1. `POST /api/auth/request-otp` with `phone`
2. `POST /api/auth/verify-otp` with `phone` and `code`; fixed local/dev codes must be explicitly configured and phone-allowlisted
3. `GET /api/legal/required?context=auth`
4. `POST /api/auth/myid/session` with `pass_data`, `birth_date`, `phone_number`, `phone_confirmation_token`, and accepted legal document code/version/hash
5. `POST /api/auth/myid/verifications/{completion_capability}/complete`
6. On success, use the returned bearer token
7. Completion sends the one-time MyID SDK `code`; backend fetches the verified profile directly from MyID

For the current MyID SDK flow, `pass_data` is the combined passport series and number, for example `AD1234567`. Do not send `passport_series` and `passport_number` as separate fields.

## Seed assumptions used in E2E
- Main users:
  - `998909999999`
  - `998901371500`
  - `998970010509`
- On first MyID auth, the backend links an existing user by `pinfl`, or by `phone` if the seeded user has not been linked to MyID yet.

## Full regression command
- Import and run `postman/Qarz-Qurs_All_Flows.postman_collection.json`
- Optional local helper scripts under `/tmp` are convenience-only and are not the maintained source of truth

## When changing migrations heavily
- `./vendor/bin/sail artisan migrate:fresh --seed`
- Re-run E2E to validate flows end-to-end
