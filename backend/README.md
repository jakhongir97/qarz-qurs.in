# Qarz-Qurs Backend

Current project docs live here:
- Startup kit: `docs/startup-project-kit/00_START_HERE.md`
- Technical spec: `docs/TECHNICAL_SPECIFICATION.txt`
- Postman collection: `postman/Qarz-Qurs_All_Flows.postman_collection.json`

Current auth flow:
- `POST /api/auth/request-otp`
- `POST /api/auth/verify-otp` (fixed local/dev codes require `AUTH_OTP_FIXED_CODE` and an explicit phone allowlist; random/production codes require `AUTH_OTP_DELIVERY_URL`)
- `GET /api/legal/required?context=auth`
- `POST /api/auth/myid/session`
- `POST /api/auth/myid/verifications/{completion_capability}/complete`

API bearer tokens expire after `SANCTUM_TOKEN_EXPIRATION_MINUTES` (30 days by default). Every authenticated request also rechecks that the user is active; blocking or suspending a user revokes all of that user's tokens immediately. `API_AUTHENTICATED_REQUESTS_PER_MINUTE` applies a per-user safety limit to authenticated API traffic.

Archiving a group removes it from the active group list and makes membership plus debt, expense, and bundle creation/editing read-only. Existing records, participant decisions, and settlement/payment routes remain available so an archive cannot strand unresolved balances.

## Identity encryption deployment

Identity payloads, PINFL, birth date, middle name, gender, provider session IDs, and comparison values are encrypted with `APP_KEY`. Exact PINFL lookup and uniqueness use a separate HMAC key, `IDENTITY_LOOKUP_KEY`, which must contain at least 32 random bytes (a `base64:` value is supported). First/last name and normalized phone remain plaintext because they are operational display/search fields; routing and audit metadata also remain queryable.

PINFL lookup, including admin search, is exact-only. Substring PINFL search is intentionally unavailable because it would require a plaintext or brute-forceable search index.

Before running migrations in any environment with identity rows:

1. Back up the database and verify every app/worker instance has the same, non-empty `APP_KEY` and `IDENTITY_LOOKUP_KEY`.
2. Enter maintenance mode and stop queue workers. This migration is intentionally fail-closed and is not compatible with old and new writers running at the same time.
3. Deploy the code, clear/rebuild the config cache, run `php artisan migrate --force`, restart workers, and smoke-test MyID before leaving maintenance mode.

Losing `APP_KEY` makes encrypted identity data unrecoverable. `APP_PREVIOUS_KEYS` may keep old ciphertext readable during an `APP_KEY` rotation, but the values must be deliberately re-encrypted before removing old keys. Never rotate `IDENTITY_LOOKUP_KEY` in place: rebuild all `pinfl_hash` values under a coordinated migration first. Rolling this migration back decrypts identity fields to plaintext and therefore also requires maintenance mode and the correct encryption key.

## About Laravel

Laravel is a web application framework with expressive, elegant syntax. We believe development must be an enjoyable and creative experience to be truly fulfilling. Laravel takes the pain out of development by easing common tasks used in many web projects, such as:

- [Simple, fast routing engine](https://laravel.com/docs/routing).
- [Powerful dependency injection container](https://laravel.com/docs/container).
- Multiple back-ends for [session](https://laravel.com/docs/session) and [cache](https://laravel.com/docs/cache) storage.
- Expressive, intuitive [database ORM](https://laravel.com/docs/eloquent).
- Database agnostic [schema migrations](https://laravel.com/docs/migrations).
- [Robust background job processing](https://laravel.com/docs/queues).
- [Real-time event broadcasting](https://laravel.com/docs/broadcasting).

Laravel is accessible, powerful, and provides tools required for large, robust applications.

## Learning Laravel

Laravel has the most extensive and thorough [documentation](https://laravel.com/docs) and video tutorial library of all modern web application frameworks, making it a breeze to get started with the framework. You can also check out [Laravel Learn](https://laravel.com/learn), where you will be guided through building a modern Laravel application.

If you don't feel like reading, [Laracasts](https://laracasts.com) can help. Laracasts contains thousands of video tutorials on a range of topics including Laravel, modern PHP, unit testing, and JavaScript. Boost your skills by digging into our comprehensive video library.

## Laravel Sponsors

We would like to extend our thanks to the following sponsors for funding Laravel development. If you are interested in becoming a sponsor, please visit the [Laravel Partners program](https://partners.laravel.com).

### Premium Partners

- **[Vehikl](https://vehikl.com)**
- **[Tighten Co.](https://tighten.co)**
- **[Kirschbaum Development Group](https://kirschbaumdevelopment.com)**
- **[64 Robots](https://64robots.com)**
- **[Curotec](https://www.curotec.com/services/technologies/laravel)**
- **[DevSquad](https://devsquad.com/hire-laravel-developers)**
- **[Redberry](https://redberry.international/laravel-development)**
- **[Active Logic](https://activelogic.com)**

## Contributing

Thank you for considering contributing to the Laravel framework! The contribution guide can be found in the [Laravel documentation](https://laravel.com/docs/contributions).

## Code of Conduct

In order to ensure that the Laravel community is welcoming to all, please review and abide by the [Code of Conduct](https://laravel.com/docs/contributions#code-of-conduct).

## Security Vulnerabilities

If you discover a security vulnerability within Laravel, please send an e-mail to Taylor Otwell via [taylor@laravel.com](mailto:taylor@laravel.com). All security vulnerabilities will be promptly addressed.

## License

The Laravel framework is open-sourced software licensed under the [MIT license](https://opensource.org/licenses/MIT).
