# Release Checklist

## Before merge
- [ ] Local migrations run clean (`migrate:fresh --seed`)
- [ ] Unit/feature tests pass
- [ ] Blocking `backend_tests` CI job passes with PHP 8.3+ and PostgreSQL using `composer.lock`
- [ ] Deploy key preflight passes (`bash scripts/deploy-env-preflight.sh --self-test`)
- [ ] Postman collection in `postman/Qarz-Qurs_All_Flows.postman_collection.json` passes
- [ ] Pair netting scenarios verified
- [ ] No money format regressions (`12.00`, `12.55` style)

## Before deploy
- [ ] Production env vars reviewed
- [ ] `APP_KEY` and `IDENTITY_LOOKUP_KEY` match the currently deployed key material
- [ ] Production preflight passes with `bash scripts/deploy-env-preflight.sh --production --public-url "$PROD_PUBLIC_URL" .env.ci .env`
- [ ] Production auth/provider/session values are fail-closed: fixed OTP fields empty, MyID production HTTPS, OTP delivery HTTPS, encrypted secure sessions, and explicit trusted proxy CIDRs
- [ ] `PRIVACY_CONTACT_EMAIL` is a monitored, non-placeholder production address
- [ ] `DEV_PUBLIC_URL` / `PROD_PUBLIC_URL` is the real public HTTPS origin and matches that environment's `APP_URL`
- [ ] `DEV_KNOWN_HOSTS` / `PROD_KNOWN_HOSTS` contains the independently verified, pinned SSH host key
- [ ] The TLS edge forwards only to the loopback-bound HTTP/Reverb ports; those ports are not exposed directly
- [ ] Payment method flags set for current readiness
- [ ] Push driver and APNS keys set or explicitly disabled
- [ ] Redis and queue worker available
- [ ] Deployment host Docker Compose supports `up --wait`

## GitLab deployment safety

The deploy job is blocked by the PHP/PostgreSQL regression job. It validates and builds with `.env.ci` while the current stack remains online, rejects unsafe production configuration plus routine `APP_KEY` or `IDENTITY_LOOKUP_KEY` drift, then puts an existing app into maintenance mode and stops the app, queue, scheduler, and Reverb before installing the candidate environment or running migrations. Migrations run in a one-off container from the newly built image. The candidate app and web healthchecks must pass, and public HTTPS `/up` plus `/privacy` are checked through a one-time maintenance bypass before maintenance clears and again without the bypass afterward. Only then do queue, scheduler, and Reverb writers start and the cutover complete.

If a command fails after maintenance mode begins, the job re-enters maintenance mode and stops the candidate app, web, and writers. Inspect the failed migration, database state, container health, and public TLS route before recovery; do not resume the old application against a partially migrated schema. Key rotation remains a separate coordinated procedure and must not be performed through a routine deploy secret-file change.

## After deploy
- [ ] Migrations applied
- [ ] App and web containers report healthy
- [ ] Public HTTPS `/up` and `/privacy` succeed with certificate validation
- [ ] Queue worker running
- [ ] Smoke tests pass (auth, enums, create/finalize/pay flow)
- [ ] Realtime/push checked on at least one iOS device

## Rollback readiness
- [ ] DB backup snapshot exists
- [ ] Last stable commit hash noted
- [ ] Rollback procedure owner assigned
