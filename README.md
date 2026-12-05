# rails-hotwire-fullstack

A production-ready Rails 8.1 monolith with Hotwire: the same features as
`govite-fullstack` / `railsvite-fullstack` (auth with 2FA, users, roles and
permissions, audit log, settings and branding, announcements, live
notifications, API keys, webhooks, system status), built the Rails way:
server-rendered HTML, Turbo for navigation and live updates, a little
Stimulus for behaviour. A JSON API for the mobile app lives beside it,
isolated so it can be deleted.

Read [ARCHITECTURE.md](ARCHITECTURE.md) for how the code is laid out and how
it compares with the React (Vite) version.

| | |
|---|---|
| Ruby / Rails | 4.0.10 / 8.1 |
| Database | PostgreSQL (app tables, Solid Queue, Solid Cache, Solid Cable, Active Storage, Action Text: one database, no Redis) |
| Frontend | Turbo (Drive, Frames, Streams), Stimulus, Tailwind (tailwindcss-rails), importmap, ViewComponent |
| Jobs / cache / WebSockets | Solid Queue (+ Mission Control at `/admin/jobs`), Solid Cache, Solid Cable |
| Files | Active Storage on disk or S3 (MinIO locally) |
| i18n | Indonesian (default) and English; every UI string is in `config/locales`; each user picks a language |
| Tests | RSpec: request, system (Cuprite / headless Chrome), component, API, model, job, i18n |
| Deploy | Kamal 2 + Thruster, separate job container, migrations on boot |

## Run it locally

Needs Ruby 4.0.10, Docker (any engine; this was built with Kiri) and Chrome
(or Chrome Dev) for system specs.

```sh
docker compose up -d          # postgres, postgres_test, mailpit, minio
bin/setup                     # gems, .env, database + seeds, MinIO bucket, starts bin/dev
```

Then open http://localhost:3020 and sign in as `admin@example.com` /
`ChangeMe123!` (from `.env`; change them before any real use).

### Using this as a template

A fresh clone needs no `config/master.key` and no `.env`: the repo commits
no encrypted credentials. In development and test Rails generates its own
`secret_key_base` into `tmp/local_secret.txt`; `bin/setup` copies
`.env.example` to `.env`. So the first run is just:

```sh
git clone <your-new-repo> my-app && cd my-app
docker compose up -d
bin/setup
```

Then make it yours: rename the compose project / database names if you like,
fill in `config/deploy.yml`, and pick where production secrets live (next
section). Production only needs `SECRET_KEY_BASE` (`bin/rails secret`) and
`DATABASE_URL` to boot.

### Ports

Host ports are offset so this stack runs next to the other Rekanara
templates (nara-shop uses the defaults). Nothing here stops or reuses their
containers; the compose project is named `rails-hotwire-fullstack`.

| Service | Host port | Notes |
|---|---|---|
| Rails (Puma via `bin/dev`) | 3020 | `PORT` in `.env` |
| PostgreSQL (development) | 5444 | `DATABASE_URL` |
| PostgreSQL (test, tmpfs) | 5446 | `TEST_DATABASE_URL` |
| Mailpit SMTP / UI | 1035 / 8035 | every email lands at http://localhost:8035 |
| MinIO API / console | 9110 / 9111 | `minio` / `minio12345` |

### Useful URLs (development)

- `/admin/jobs`: Mission Control (needs the `settings.manage` permission)
- `/rails/view_components`: component previews
- `/api/docs`: Swagger UI for the JSON API (not routed in production)
- `/up`: health check

## Configuration

Every setting is read by `lib/app_config.rb`: first from the encrypted
credentials (lower-case key, e.g. `smtp_password:`), then from the
environment (`SMTP_PASSWORD`). Credentials win, so production secrets can
live in either place. `.env.example` lists every key; dotenv loads `.env` in
development and test only.

ENV alone is the default (nothing to decrypt, works on a fresh clone). To
keep secrets in encrypted credentials instead:

1. `bin/rails credentials:edit` creates `config/credentials.yml.enc` (commit
   it) and `config/master.key` (gitignored: store it in your password
   manager, never commit it).
2. In `.kamal/secrets`, uncomment `RAILS_MASTER_KEY`; add it to
   `env.secret` in `config/deploy.yml`.
3. A `secret_key_base:` in credentials is used only when `SECRET_KEY_BASE` is
   unset.

Derived secrets need no setup: token peppers, Active Record encryption keys
(2FA secrets) and the API's JWT signing key all come from `secret_key_base`
through `Rails.application.key_generator`. Put explicit
`active_record_encryption` keys in credentials if you prefer to manage them.

Optional integrations switch on when configured: Midtrans
(`MIDTRANS_SERVER_KEY`, webhook at `POST /webhooks/midtrans`), push via FCM
(`FIREBASE_SERVICE_ACCOUNT_PATH`), Sentry (`SENTRY_DSN`), CORS for browser
clients of the API (`CORS_ORIGIN`).

## Tests and checks

```sh
bundle exec rspec             # everything (system specs need Chrome; set BROWSER_PATH to pick one)
bin/ci                        # what CI runs: rubocop, zeitwerk, bundler-audit, importmap audit, brakeman, CSS build, rspec
HEADFUL=1 bundle exec rspec spec/system   # watch the browser
```

Guards that fail a full run:

- every web route and every API action must be hit by a spec (`spec/support/route_coverage.rb`, `spec/api/support/api_route_coverage.rb`)
- the OpenAPI document and the API routes must match (`spec/api/openapi_spec.rb`)
- Indonesian and English locale files must have the same keys and placeholders (`spec/i18n`)
- an N+1 query raises in tests (`strict_loading` on app models)
- a missing translation raises in development and test

Screenshots of failing system specs land in `tmp/capybara` (CI uploads them).

## Deploy (Kamal 2)

The production image (`Dockerfile`) runs Puma behind Thruster (asset
caching, compression, X-Sendfile). `config/deploy.yml` has two roles: `web`
(runs `bin/rails db:prepare` on boot, so migrations apply on every deploy)
and `job` (`bin/jobs`: Solid Queue workers, the recurring daily cleanup,
mail). kamal-proxy terminates TLS and health-checks `/up`.

1. Replace the `<PLACEHOLDERS>` in `config/deploy.yml` (hosts, domain, registry, S3, SMTP).
2. Export the secrets listed in `.kamal/secrets` (or wire a password-manager adapter):

   | Variable | Needed | What |
   |---|---|---|
   | `KAMAL_REGISTRY_PASSWORD` | yes | registry token for `registry.username` in `deploy.yml` |
   | `SECRET_KEY_BASE` | yes | `bin/rails secret`, once. It keys sessions, tokens, the API JWT and 2FA encryption: changing it signs everyone out and makes stored 2FA secrets unreadable |
   | `DATABASE_URL` | yes | e.g. `postgres://app:<pw>@rails-hotwire-fullstack-db:5432/app` |
   | `POSTGRES_PASSWORD` | with the `db` accessory | the password in `DATABASE_URL` |
   | `S3_ACCESS_KEY`, `S3_SECRET_KEY` | yes (`STORAGE_SERVICE: s3`) | uploads bucket |
   | `SMTP_USERNAME`, `SMTP_PASSWORD` | for email | invites, resets, verification |
   | `SENTRY_DSN`, `MIDTRANS_SERVER_KEY` | optional | leave unset to switch off |
   | `RAILS_MASTER_KEY` | only with credentials | see Configuration |
3. Create the database: a managed Postgres (set `DATABASE_URL`), or the `db` accessory in `deploy.yml`.
4. `bin/kamal setup` the first time, `bin/kamal deploy` after that.
5. Create the first admin: `bin/kamal app exec "bin/rails db:seed"` with `SUPER_ADMIN_EMAIL` / `SUPER_ADMIN_PASSWORD` set.

Useful aliases: `bin/kamal console`, `bin/kamal logs`, `bin/kamal dbc`.
Logs are one JSON line per request (lograge) with `request_id` and `user_id`.

## Security notes

- Session cookie: signed, HttpOnly, SameSite=Lax, Secure under `force_ssl`; sessions are rows you can revoke (Account → Active sessions) and expire after 14 days.
- Rate limits (Rails 8 `rate_limit`): a global per-IP ceiling, a tighter bucket for anything that checks a password or code, and a separate one for webhooks.
- CSP with nonces for scripts, `frame-ancestors 'none'`; CSRF protection on every form; strong parameters; Brakeman clean.
- Sensitive actions are audited (sign-in, password/2FA changes, user/role/settings changes, exports, cleanup); secrets are stripped from audit payloads.
- The daily cleanup takes a Postgres advisory lock, so only one worker runs it.

## Removing the JSON API

The mobile JSON API (`/api/v1`, JWT + rotating refresh tokens, same contract
as railsvite-fullstack) is isolated: nothing outside these paths depends on
it. To drop it:

```sh
git rm -r app/controllers/api app/models/api spec/api config/openapi \
          config/routes/api.rb config/initializers/api.rb
sed -i '' '/draw :api/d' config/routes.rb   # GNU sed: sed -i
sed -i '' '/rack-cors/d' Gemfile && bundle install
bin/rails db:migrate   # nothing to migrate; the refresh_tokens table may stay or be dropped
bundle exec rspec      # the web suite passes on its own
```

This recipe was run on a scratch branch: the remaining web suite passed
(72 examples at the time), RuboCop and Brakeman stayed clean.

Optional clean-up: drop the `refresh_tokens` table with a migration
(`drop_table :refresh_tokens`), remove `CORS_ORIGIN` from `.env.example`, and
the two comments that mention `Api::` (`app/models/session.rb`,
`app/controllers/application_controller.rb`). The `jwt` gem stays: push
notifications use it to sign the FCM service-account grant.

### API differences from railsvite-fullstack

Same paths, envelope, error codes and auth flow. Storage moved to Active
Storage, which changes a few values, not shapes:

- image and avatar URLs are app URLs (`/rails/active_storage/blobs/redirect/…`) that redirect to storage; attachment URLs are signed and expire after an hour.
- `PUT /settings` accepts `logoUrl` / `bannerUrl` only as a URL returned by `POST /settings/image` (or `null` to remove); external branding URLs are refused.
- announcement `content` is HTML (Action Text); plain text is accepted on write.
- password-reset and invitation links in emails open this app's pages (`/passwords/:token/edit`, `/invitations/:token`).
