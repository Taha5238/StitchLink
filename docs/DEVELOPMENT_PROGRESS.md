# Development Progress

Statuses: Not Started · In Progress · Implemented · Tested · Verified · Blocked.

| Phase | Status |
|---|---|
| 00 Analysis & setup | Verified |
| 01 Backend | **Tested** (external providers blocked on credentials) |
| 02 Admin dashboard | **Tested** (visual review pending) |
| 03 Customer app | **Tested** (partly complete screens listed in the inventory) |
| 04 Tailor app | **Tested** (visual review pending) |
| 05 Rider app | **Tested** (visual review pending) |
| 06 Integration | In Progress (no device builds) |

## Design matching pass (2026-11-28)

### Done
Screenshots of sample screen groups from all four apps were compared with the collages by eye, and the shared
components and the screens that differed were changed (see `CHANGELOG.md`). Screen status is now 409 complete and
77 partly complete of 486.

### Still different from the designs
- Photographs (people, garments, shops, mannequins, rider artwork): the asset pack has no separate files, so
  drawings from the pack, uploaded pictures and initials are shown (G15).
- Street maps are route sketches (G11); some screens lack the extra elements listed as partly complete.
- Colours, spacing and font sizes were matched by eye, not measured pixel by pixel. Not every screen was
  screenshotted; screens that were not use the same shared components.

## Phases 04–06 handoff — tailor app, rider app, integration (2026-11-28)

### Delivered
`apps/tailor_app` (100 screens), `apps/rider_app` (96 screens), the shared `stitchlink_features` package
(sign-in, notifications, chat, support, settings, two-step verification, wallet) and CI jobs for them.

### Screen status (all four apps, 486 screens)
| App | Complete | Partly complete |
|---|---|---|
| Admin | 132 | 8 |
| Customer | 109 | 41 |
| Tailor | 89 | 11 |
| Rider | 79 | 17 |

Each partly complete screen states its reason in `SCREEN_INVENTORY.md`.

### Verified (against `scripts/dev.py --demo`)
- `flutter analyze` clean and `flutter test` passing in every app and package (110 offline tests).
- Backend: 72 tests pass, `ruff` clean.
- Live screen suites: tailor 127 routes at 390 px and 110 at 320 px with large text (the route list follows the
  data); rider 77 routes at both sizes. The tailor 390 px run reported four load errors for orders that were not
  yet accepted or completed; the screens were changed, and the later 320 px run passed.
- Live actions: tailor registration to submission, workshop settings, accepting a request, production to ready,
  measurements, payment method, review response; rider registration to submission, availability, bank account.
- Cross-role workflow: order → tailor acceptance → rider pickup (parcel code) → production → delivery (delivery
  code, cash) → rider earning → customer confirmation and review.

### Not verified
Android / iOS builds and any real device; camera scanning, GPS, dialler, share and push; background location;
pixel comparison with the design collages for most screens; Docker, GitHub Actions, Redis / Celery; real external
providers. Failure paths such as refunds and reassignment are covered by backend tests, not from the apps.

## Phase 03 handoff — customer app (2026-11-28)

### Delivered
All 150 inventory screens in `apps/customer_app` (see the inventory for the partly complete ones), the shared
`stitchlink_mobile_kit` package, Android / iOS permission texts, and `backend/scripts/scenario.py` to create
staged orders for testing.

### Verified (against `scripts/dev.py --demo`)
- `flutter analyze`: no issues. Offline: sign-in, booking rules, confirmations and failure states.
- `test/live` screens: 116 routes open without errors or layout overflow at 390x844 and at 320x640 with 1.3 text.
- `test/live` actions (each passed; not all in one run, because of the sign-in rate limit and test data):
  address book, stitching order and cancellation, alteration order with photos, measurement versions and
  deletion, search / filter / favourite, profile, preferences, theme, ticket, AI chat, try-on, chat, fitting
  cancellation, revision, issue, tracking, delivery confirmation and review.
- Found and fixed by these runs: overflow on narrow screens, back navigation on screens opened from a link,
  delivery address not preselected, own-garment try-on photo rejected by the server.

### Not verified
Android / iOS builds and devices, camera, location, dialler and share plugins on a device, pixel comparison with
the collages, online payment checkout, successful AI measurement with the real pose model.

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
