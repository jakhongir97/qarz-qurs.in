# OpenCloud Dev Environment Runbook

This runbook is for a non-production Qarz-Qurs server hosted on OpenCloud. Keep credentials out of Git and chat; store them only in OpenCloud secret fields, server `.env`, or a password manager.

## Goal
- Create a stable backend dev URL for iOS/frontend testing.
- Keep production credentials and data isolated.
- Run the same core services the app expects: Laravel app, PostgreSQL, Redis, queue worker, and optionally Reverb.

## Recommended OpenCloud Resources
- One Ubuntu LTS VM for the application.
- One PostgreSQL database, managed if available; otherwise Postgres on the VM for dev only.
- One Redis instance, managed if available; otherwise Redis on the VM for dev only.
- One public elastic IP.
- One DNS record such as `dev-api.qarz-qurs.example`.
- One TLS certificate for the dev API domain.
- Optional object storage bucket if file uploads move off local storage.

## VM Baseline
- OS: Ubuntu LTS.
- Size: start with 2 vCPU, 4 GB RAM, 40 GB SSD. Increase if queues, Reverb, or test data grows.
- SSH: key-based login only.
- Firewall/security group inbound:
  - `22/tcp` from trusted admin IPs only.
  - `80/tcp` and `443/tcp` from the internet.
  - `8080/tcp` only if Reverb is exposed directly; prefer proxying it through TLS.
- Firewall/security group outbound:
  - Allow HTTPS for Composer/npm, MyID, CBU currency API, APNS, and package updates.

## Environment Shape
Use a dedicated dev `.env` based on `.env.example`.

Minimum dev defaults:

```dotenv
APP_NAME=Qarz-Qurs
APP_ENV=dev
APP_DEBUG=false
APP_URL=https://dev-api.qarz-qurs.example
APP_KEY=<generated-app-key-from-secret-store>
IDENTITY_LOOKUP_KEY=<independent-32-byte-key-from-secret-store>
# Set only when an OpenCloud load balancer/proxy sits in front of the app.
TRUSTED_PROXIES=

DB_CONNECTION=pgsql
DB_HOST=<dev-db-host>
DB_PORT=5432
DB_DATABASE=qarz_qurs_dev
DB_USERNAME=<dev-db-user>
DB_PASSWORD=<dev-db-password>

CACHE_STORE=redis
QUEUE_CONNECTION=redis
REDIS_HOST=<dev-redis-host>
REDIS_PASSWORD=<dev-redis-password-or-null>
REDIS_PORT=6379

SESSION_DRIVER=database
BROADCAST_CONNECTION=log
FILESYSTEM_DISK=local

MYID_DRIVER=null
PUSH_DRIVER=null
```

Leave `TRUSTED_PROXIES` empty when PHP receives the real client address directly. Behind a load balancer, set the balancer's explicit IP/CIDR list. Use `*` only when firewall rules make the origin unreachable directly and the edge strips or replaces every client-supplied forwarded header.

Enable MyID only when its sandbox credentials are ready; keep this dev backend and its identity data access restricted:

```dotenv
MYID_DRIVER=myid
MYID_ENVIRONMENT=debug
MYID_BASE_URL=https://api.devmyid.uz
MYID_CLIENT_ID=<from-secret-store>
MYID_CLIENT_SECRET=<from-secret-store>
MYID_CLIENT_HASH_ID=<from-secret-store>
MYID_CLIENT_HASH=<from-secret-store>

BROADCAST_CONNECTION=reverb
REVERB_APP_ID=<dev-reverb-id>
REVERB_APP_KEY=<dev-reverb-key>
REVERB_APP_SECRET=<dev-reverb-secret>
REVERB_HOST=dev-api.qarz-qurs.example
REVERB_PORT=443
REVERB_SCHEME=https
```

## Deployment Process
1. Create/import the SSH key pair in OpenCloud.
2. Create a VPC/network and security group for the dev environment.
3. Create the VM and attach an elastic/public IP.
4. Point the dev DNS record to the public IP.
5. Install the runtime: Nginx, PHP 8.3 or newer, Composer, Node.js, PostgreSQL client, Redis client, Supervisor, and Certbot or OpenCloud certificate integration.
6. Clone the repository to `/var/www/qarz-qurs`.
7. Install dependencies:

```bash
composer install --no-dev --optimize-autoloader
npm ci
npm run build
```

8. Create the server `.env`, then run:

```bash
php artisan key:generate
php artisan migrate --force
php artisan config:cache
php artisan route:cache
php artisan view:cache
```

9. Configure Nginx to serve `public/index.php`.
10. Configure Supervisor processes:

```bash
php artisan queue:work redis --sleep=1 --timeout=60 --tries=3
```

11. Optional realtime process if Reverb is enabled:

```bash
php artisan reverb:start --host=0.0.0.0 --port=8080
```

12. Add a cron entry for Laravel scheduler if scheduled jobs are introduced:

```cron
* * * * * cd /var/www/qarz-qurs && php artisan schedule:run >> /dev/null 2>&1
```

## Smoke Checks
After each deploy:

```bash
curl -fsS https://dev-api.qarz-qurs.example/api/enums
php artisan migrate:status
php artisan queue:failed
```

Then run the maintained API regression collection:

```text
postman/Qarz-Qurs_All_Flows.postman_collection.json
```

Core manual checks:
- Create a MyID auth session if MyID dev credentials are enabled.
- Create and finalize a pair expense.
- Preview and execute a payment using the internal/direct path.
- Verify pair/group due values and balance totals.
- Confirm queue worker logs are clean.

## Backups And Safety
- Enable VM snapshot backups before changing server packages.
- Enable database backups before running destructive migrations.
- Keep this dev environment separate from production OpenCloud projects, VPCs, credentials, and database users.
- Rotate any credential that was pasted into chat, committed, or shared outside the password manager.

## OpenCloud Console Checklist
- Compute: create VM, choose image/instance type, attach/import key pair.
- VPC: create isolated network, route table, internet gateway, and security group rules.
- Certificates/load balancing: terminate TLS for the dev API domain if using OpenCloud load balancer/certificate services.
- Identity/access: create least-privilege users for team members; avoid shared admin credentials.
