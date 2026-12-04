# Architecture

One Rails process serves HTML pages. The browser keeps no application state:
every screen is rendered on the server, and Hotwire makes it feel like a
single-page app. A second, isolated set of controllers answers JSON for the
mobile app. Both sit on the same domain layer (models and services) and the
same authorization rules.

```
browser ──HTML/Turbo──▶ ApplicationController ─┐
   ▲  ◀── Turbo Streams over Action Cable ──┐  │
   │                                          │  ├──▶ models + services ──▶ PostgreSQL
mobile ──JSON + JWT──▶ Api::BaseController ───┘  │     (domain layer)       (app, queue, cache, cable,
                                                 │                            files, rich text)
                     Solid Queue (bin/jobs) ─────┘
```

## Layout

| Path | What lives there |
|---|---|
| `app/models` | The domain: users, roles and grants (`Role.grants_for`), sessions, tokens, 2FA, audit log, settings, announcements, notifications, webhooks, API keys. Errors are `AppError.define(status, CODE, message)` constants next to the code that raises them. |
| `app/services` | Multi-step operations shared by web and API: `SignIn` (password → optional 2FA challenge → session), `PasswordReset`, `Notifier` (insert + live broadcast + push), `PushClient` (FCM). |
| `app/jobs` | Idempotent jobs with retries: announcement fan-out (dedupe key per user), daily cleanup (advisory lock), mail delivery. |
| `app/controllers` | Web controllers, thin: load, authorize, call the model, render or redirect. `admin/` for administration, `account/` for self-service. |
| `app/controllers/concerns` | `Authentication` (session cookie → `Session` row → `Current`), `Authorization` (shared with the API), `Localization` (user's language → cookie → Accept-Language), `LoginThrottle`. |
| `app/views` | ERB templates and partials, one folder per controller. Every string goes through `t(".key")`. |
| `app/components` | ViewComponents for the design system (button, card, modal, badge, pagination, sort link, avatar, flash…). Previews in `spec/components/previews`, visible at `/rails/view_components`. |
| `app/helpers/app_form_builder.rb` | The default form builder: label, input, hint and error wired with `aria-invalid` / `aria-describedby` from one `f.field` call. |
| `app/javascript/controllers` | Seven small Stimulus controllers: `modal`, `dropdown`, `sidebar`, `toast`, `auto-submit`, `bulk-select`, `clipboard`. |
| `app/assets/tailwind` | Tailwind theme (brand colours) and a handful of component classes (`.input`, `.label`, `.table`, `.link`). |
| `config/locales/{id,en}.yml` | All UI copy, both languages, kept in step by `spec/i18n`. |
| `app/controllers/api`, `app/models/api`, `config/routes/api.rb`, `config/initializers/api.rb`, `config/openapi`, `spec/api` | The JSON API, and nothing else. See "The JSON API" below. |

## How a request flows

1. **Authentication.** A signed, HttpOnly `session_id` cookie points at a
   `sessions` row. `Session.resume` accepts it only while the row is not
   revoked, younger than 14 days and its user may still sign in. The row is
   put in `Current.session`, which fills `Current.user_id` / `role_id`.
   Revoking the row (Active sessions page, password change, role change)
   signs that browser out on its next request.
2. **Authorization.** A controller declares what it needs:
   `requires_permission "users.manage"`. The grant's scope (`all` or `self`)
   lands in `Current.scope`, and `scoped(relation, :actor_id)` narrows a query
   to the caller's own rows. Unknown permission names raise when the class
   loads. Views ask `can?("audit.view")` to hide what the role can't open.
3. **The action** calls the model, records an audit entry for anything
   sensitive, then redirects (303) or renders.
4. **Errors.** `AppError` subclasses carry a status and a code; the web shows
   `errors.codes.<CODE>` in the user's language: an error page for reads, a
   flash alert and a redirect back for form posts.

## Hotwire patterns used here

- **Turbo Drive** turns every link and form into a fetch plus a body swap,
  with `<meta name="turbo-refresh-method" content="morph">` so a redirect back
  to the same page morphs it in place (scroll and focus survive).
- **Turbo Frames** scope a region: the users table, audit log and role list
  each sit in a frame; the filter form targets it with
  `data-turbo-frame` + `data-turbo-action="advance"`, so typing filters the
  table and the URL stays shareable. Modals load into the `modal` frame in the
  layout (`ModalComponent` is a native `<dialog>`).
- **Turbo Streams** close the loop after a modal save: the controller answers
  `turbo_stream.refresh`, the page morphs, the dialog disappears, the flash
  shows. The same stream type is pushed over **Action Cable** (Solid Cable,
  in Postgres) to update the notification bell the moment a notification is
  created, rendered in the recipient's language.
- **Stimulus** only where the server can't help: opening a dialog, a
  dropdown, the mobile sidebar, debounced auto-submit, select-all
  checkboxes, copy to clipboard, dismissing toasts.
- **Forms that render instead of redirecting** (the CSV import preview) opt
  out of Drive with `data-turbo="false"`; Drive only follows redirects after
  a POST.

## Data and infrastructure

One PostgreSQL database holds the app tables and everything Rails 8 puts
behind the "Solid" adapters: Solid Queue (jobs and the recurring cleanup),
Solid Cache (rate-limit counters, role-grant cache), Solid Cable (WebSocket
fan-out), plus Active Storage and Action Text tables. There is no Redis.
Primary keys are UUIDv7 (time-ordered).

Files go through Active Storage: disk locally or in tests, S3 anywhere else
(MinIO in docker-compose). Uploaded images are validated by their sniffed
content type, never the browser's claim; SVG is refused.

## The JSON API

`/api/v1` serves the mobile app with the same contract as
railsvite-fullstack: the `{data, meta?, error?, status}` envelope,
camelCase fields, the same error codes, a 15-minute JWT access token and a
rotating refresh token (reuse of a spent token revokes the whole session).
It shares the domain layer, the `Authorization` concern and the `sessions`
table with the web, so a mobile sign-in shows up under Active sessions and can
be revoked there. JSON shapes live in `Api::Json`, not in the models, so the
web never depends on them. The README has the removal recipe, verified on a
scratch branch.

## Compared with the React version (railsvite / govite)

| Concern | React + Vite (railsvite-fullstack) | Hotwire (this app) |
|---|---|---|
| Where screens are built | In the browser: React components fetch JSON and render. | On the server: ERB + ViewComponents render HTML. |
| State | TanStack Query cache, router state, form state in the client. | None in the client; the database and the URL are the state. |
| Navigation | TanStack Router, client-side. | Turbo Drive: real URLs, server responses, body morphing. |
| Partial updates | Re-fetch a query, re-render the component. | Turbo Frame replaces one region; Turbo Stream patches named elements. |
| Real-time | The bell polls every 30 s (`refetchInterval`). | Pushed over Action Cable as Turbo Streams, instantly. |
| Auth on the web | JWT access token + refresh cookie, refresh logic in the client. | One signed session cookie; nothing to refresh, revocation is immediate. |
| Validation | Duplicated: zod in the client, rules on the server. | Once, in the model; the form re-renders with the model's errors. |
| Authorization in the UI | Client reads the grants from `/auth/me` and hides things. | `can?` in the view, from the same grants that guard the controller. |
| i18n | Message catalogues shipped to the browser. | Rails I18n on the server; the user's language is a column. |
| Build | Node, pnpm, Vite, TypeScript, a separate deploy for the SPA. | No JS build: importmap serves ES modules; Tailwind is a single binary. |
| Code size (admin UI) | ~7,900 lines of TSX in `fe/apps/admin`. | ~1,900 lines of views, components, helpers and JS, plus ~1,100 lines of web controllers. |
| Testing the UI | Vitest + Testing Library, mocked API. | RSpec request specs (HTML) and system specs in real Chrome against the real server. |
| Offline / rich interactivity | Easier: the client owns state. | Harder: each interaction is a round trip (fast, but needs the network). |

When to prefer which: Hotwire wins for admin tools and CRUD-heavy apps (less
code, one language, one deploy, instant real-time); a React client earns its
cost for highly interactive, offline-capable or design-tool-like screens, or
when several clients must share one JSON API anyway (which is why the API
is kept here for mobile).
