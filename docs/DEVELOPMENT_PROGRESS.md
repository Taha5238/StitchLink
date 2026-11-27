# Development Progress

Statuses: Not Started · In Progress · Implemented · Tested · Verified · Blocked.

| Phase | Status |
|---|---|
| 00 Analysis & setup | Verified |
| 01 Backend | **Tested** (external providers blocked on credentials) |
| 02 Admin dashboard | **Tested** (visual review pending) |
| 03 Customer app | In Progress (screens 01–10 of 150) |
| 04 Tailor app | Not Started |
| 05 Rider app | Not Started |
| 06 Integration | Not Started |

## Phase 03 — customer app, in progress (2026-11-28)

Done: app project, session view model, routing guard, screens 01–10 and legal pages; shared `stitchlink_core`
package (HTTP, tokens, realtime, auth endpoints). `flutter analyze` clean, 8 tests pass, and a demo customer
signed in against the development backend from the web build.

Not done: screens 11–150. After sign-in the app shows a **temporary placeholder**
(`lib/app/home_placeholder.dart`) that must be removed when screen 15 is built. Registration, OTP and password
reset are tested with a fake repository only. No Android / iOS build.

## Phase 02 handoff — admin dashboard (2026-11-28)

### Delivered
`apps/admin_dashboard` (Flutter Web, MVVM: Riverpod, GoRouter, Dio, Freezed) and
`packages/stitchlink_design_system`: sign-in with 2FA and token rotation, permission-gated routes and sidebar,
all 140 inventory screens, forms, tables, charts, report export, realtime updates, responsive layouts, CI workflow.

### Verified (against `scripts/dev.py --demo`)
- `flutter analyze`: no issues. `flutter test`: 33 unit, repository, view-model, widget and navigation tests.
- `test/live`: 129 routes load without errors or layout overflow at 1440, 820 and 390 px.
- `test/live`: settings forms, catalogue / template / FAQ / webhook / API key / holiday / area create-edit-delete,
  account creation and suspension, admin users and roles, ticket reply, broadcast, profile and preferences,
  risk scan and the WebSocket handshake are accepted by the server.
- `flutter build web --release`; login, dashboard, order list, live map and deadlines viewed in a browser.

### Not verified
Pixel comparison of most screens with the collages, dark theme, other browsers, real devices, file picking and
downloads in the browser, GitHub Actions run. Not exercised from the UI (covered by backend tests only):
manual tailor / rider assignment, cancellation and refund approval, withdrawal payout, extension approval,
application approval and document rejection.

### Gaps
G10–G15 in `SCREEN_INVENTORY.md`.

## Phase 01 handoff — backend (2026-11-28)

### Delivered
~430 API operations + WebSocket, 98 tables with Alembic migration, assignment engine, AI measurement
pipeline, workers, seed + demo data, generated schema / API docs, Dockerfile, compose, CI workflow.

### Verified
- `pytest`: 72 passed on embedded PostgreSQL 16, 85 % line coverage; `ruff` clean.
- Migration upgrade, downgrade and model agreement.
- `scripts/dev.py --demo` served requests: readiness, admin login, dashboard, health.
- Backup created with `pg_dump` and downloaded.

### Not verified
Docker / compose, GitHub Actions run, Redis + Celery, S3, real SMS / email / push / LLM / try-on providers,
Google sign-in, the real MediaPipe model, backup restore script, load testing, external security review.

### Blocked on the owner
| Need | Where |
|---|---|
| Pose model download (~9 MB, Google storage) | `scripts/download_models.py` |
| Payment merchant account + API docs (JazzCash / Easypaisa / card) | new adapter in `app/integrations/payments.py` |
| Twilio, SMTP, FCM | `.env` |
| LLM key, try-on vendor | `.env` |
| S3 bucket, Google OAuth client IDs | `.env` |

### Known limitations
1. AI measurement accuracy is uncalibrated (see `MEASUREMENT_ENGINE.md`).
2. Distances and ETAs are straight-line estimates; no maps API.
3. AI design suggestions have no generated images.
4. FCM access token is not auto-refreshed.
5. Partner API keys can be issued but no partner endpoint consumes them yet.
6. Tailor and report listings rank / aggregate in application memory; fine for a city-scale launch.
7. Data export returns JSON, not a downloadable archive; body photos are not included.
8. Legal pages are drafts that need legal review.

### Run it
```powershell
cd backend
```
```powershell
.venv\Scripts\python.exe scripts\dev.py --demo
```
Admin credentials: `SEED_ADMIN_*` in `backend/.env.example`.
