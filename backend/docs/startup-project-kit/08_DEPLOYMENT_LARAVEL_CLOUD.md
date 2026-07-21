# Deployment (Laravel Cloud)

## Recommended resources
- App cluster
- Postgres database
- Redis cache/queue
- Optional websocket cluster (Reverb) for realtime

## Required background process
Create at least one queue worker process:
- `php artisan queue:work redis --sleep=1 --timeout=60 --tries=3`

Without this, queued notifications/webhooks/push processing may stall.

## Deployment steps
1. Ensure env vars are set (DB, Redis, payment flags, currency, push, MyID, identity keys, trusted proxies)
2. Deploy app
3. Run migrations
4. Ensure queue worker is running
5. Run smoke checks (below)

Prefer Laravel Cloud's explicit proxy IP/CIDR ranges in `TRUSTED_PROXIES`. Use `TRUSTED_PROXIES=*` only if the application origin is unreachable outside Laravel Cloud and the platform strips or replaces client-supplied forwarded headers; otherwise IP-based abuse limits can be bypassed.

## Smoke checks after deploy
- `GET /api/enums`
- auth MyID session + successful completion
- create + finalize pair expense
- preview + execute payment
- verify pair/group due values and status transitions

## Production safety mode
If APNS keys are not ready:
- Keep push driver disabled
- Internal ledger payments remain operational

## Websocket note
- Reverb websocket cluster is for realtime UX.
- It is separate from APNS push; push still requires APNS credentials.
