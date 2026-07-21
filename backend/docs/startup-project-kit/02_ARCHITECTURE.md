# Architecture

## Stack
- Laravel 13 (PHP 8.3+)
- PostgreSQL
- Redis (queue/cache)
- Sanctum token auth
- Laravel Reverb available for websocket broadcasting

## Code organization
- `app/Domain/*`: business modules (Debts, Expenses, Payments, Obligations, Notifications, Users)
- `app/Http/Controllers/Api/*`: request validation + transport layer
- `database/migrations/*`: schema
- `database/seeders/*`: seed data and scenario seeds

## Core pattern
1. Controller validates and normalizes request
2. Domain Action executes business logic in transactions where needed
3. Ledger (`obligations`, `allocations`) is source of truth
4. Aggregate totals are synchronized (`user_balance_totals`)
5. Scope updates are broadcast + optional push notifications

## Primary data flow
- Create debt/expense -> draft row + participants
- Finalize -> obligation creation (or bundle final net obligations)
- Pay -> payment + allocation rows -> obligation recalc -> source entity auto-settle

## Reliability principles
- Idempotency key support on payment allocation path
- Payment/push external integrations are best-effort where needed (do not break core settlement)
- Auto-settlement driven by open obligations count

## Important tables (high-level)
- `users`
- `pairs`, `groups`, `group_members`
- `debts`, `debt_participants`
- `expenses`, `expense_participants`, `expense_bundles`, `expense_bundle_items`
- `obligations`, `obligation_payments`, `obligation_payment_allocations`
- `user_balance_totals`
- `user_devices`
