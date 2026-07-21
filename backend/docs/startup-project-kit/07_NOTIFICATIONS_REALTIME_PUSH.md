# Notifications, Realtime, Push

## Realtime updates
- Scope update events are broadcast after key actions:
  - debt/expense/bundle create/finalize
  - payment execute
  - group member changes
- Laravel Reverb is available for websocket transport.

## Push notifications (iOS)
- Device tokens saved via:
  - `POST /api/me/devices/register`
  - `POST /api/me/devices/unregister`
- APNS gateway sends user-targeted push notifications

## Required APNS config
- `APNS_TOPIC`
- `APNS_TEAM_ID`
- `APNS_KEY_ID`
- `APNS_PRIVATE_KEY`
- plus `PUSH_DRIVER=apns`

## Queue requirement
Push/events should run with queue workers in production:
- Example: `php artisan queue:work redis --sleep=1 --timeout=60 --tries=3`

## Failure behavior
- If push provider is not configured or fails, core business flow should not break.
- Settlement and API response should still complete.
