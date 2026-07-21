# Troubleshooting Runbook

## "Route [login] not defined" on `/api/enums`
Cause:
- Request hits auth middleware without valid bearer token.

Fix:
1. Re-run the MyID auth flow
2. Send `Authorization: Bearer <token>`
3. Ensure API route group is using expected guard

## MyID auth returns 503
Cause:
- `MYID_DRIVER` is disabled, MyID credentials are incomplete, or the provider environment and base URL do not match.

Fix:
1. Set `MYID_DRIVER=myid`
2. Configure `MYID_CLIENT_ID`
3. Configure `MYID_CLIENT_SECRET`
4. Configure `MYID_CLIENT_HASH_ID`
5. Configure `MYID_CLIENT_HASH`
6. For local/dev, set `MYID_ENVIRONMENT=debug` and `MYID_BASE_URL=https://api.devmyid.uz`
7. For production, set `MYID_ENVIRONMENT=production` and `MYID_BASE_URL=https://api.myid.uz`

## Redis connection refused
Cause:
- Redis service not provisioned or env mismatch.

Fix:
1. Check Redis host/port env
2. Ensure Redis service is up
3. In Laravel Cloud, add Redis resource and bind env vars

## Docker/Sail unstable behavior
Fix:
1. Restart Docker Desktop
2. `./vendor/bin/sail down`
3. `./vendor/bin/sail up -d`
4. Re-run failing command

## Payment/push integration causes 500
Rule:
- Optional provider failures should not break core ledger operations.

Fix:
- Keep drivers/feature flags disabled until credentials are ready.

## Unexpected totals
Fix sequence:
1. Validate open obligations and allocations
2. Re-sync user totals via app flows
3. Check `user_balance_totals` rows by user/type/currency

## Quick health commands
- `./vendor/bin/sail artisan route:list`
- `./vendor/bin/sail artisan migrate:status`
- `./vendor/bin/sail artisan test`
- Run `postman/Qarz-Qurs_All_Flows.postman_collection.json`
