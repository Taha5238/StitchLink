# StitchLink — Checklist

`[x]` = done **and verified** (test or real run). `[ ]` = not done. `[~]` = partly done (see note).
Screen-level checklist: `docs/SCREEN_INVENTORY.md`.

## Phase 00 — Analysis & setup
- [x] Repository and `design/` inspected (486 planned screens)
- [x] Master prompt saved (`docs/MASTER_PROMPT.md`), `CLAUDE.md` created
- [x] Screen inventory and design gaps (`docs/SCREEN_INVENTORY.md`)
- [x] Python 3.12 environment, dependencies locked (`backend/uv.lock`)

## Phase 01 — Backend (verified 2026-11-28: 72 tests pass, 85% coverage, live server check)
- [x] Architecture + ER diagram + table specification docs
- [x] Core: config, database, security, errors, logging, permissions
- [x] Authentication: register, login, OTP, password reset, JWT rotation, sessions, 2FA, rate limit
- [~] Google sign-in (implemented; needs OAuth client IDs, not tested)
- [x] Users, roles, permissions (RBAC), suspension, deactivation, deletion, data export
- [x] Customers: profile, addresses, preferences, favorites, saved designs
- [x] Tailors & workshops: registration, verification, services, hours, holidays, capacity, portfolio
- [x] Riders: profile, vehicle, documents, availability, location
- [x] Services & garment catalog, pricing, coupons
- [x] Files: upload validation, private storage, signed URLs
- [~] S3-compatible storage (adapter written; only local storage tested)
- [x] Measurements: profiles, versions, approval, validation
- [~] AI measurement engine (tested with synthetic poses; real MediaPipe model not downloaded / not calibrated)
- [x] Orders: quote, create, status machine, cancel, history, receipt PDF
- [x] Assignment engine (tailor + rider, weights, override)
- [x] Production stages, WIP photos, quality checklist
- [x] Fittings and revisions
- [x] Pickup & delivery: QR, OTP, failure, reschedule, tracking
- [x] Deadlines & SLA, extensions, escalation
- [~] Payments: flow, webhooks, idempotency, refunds tested with mock gateway; real gateway adapters pending
- [x] Commissions, wallet ledger, withdrawals / payouts
- [~] Notifications: templates, preferences, campaigns, retries (console providers; Twilio/SMTP/FCM untested)
- [x] Messaging (chat) + WebSockets
- [x] Reviews and ratings
- [x] Support tickets and FAQ
- [~] AI design consultation (mock tested; real LLM untested; design image generation not implemented)
- [~] Virtual try-on jobs (mock tested; real provider untested)
- [x] Analytics and reports (CSV / XLSX / PDF)
- [x] Admin: platform settings, audit logs, sessions, API keys, webhooks, health, backups, search
- [~] Partner API keys (issued and stored; no partner endpoint accepts them yet)
- [~] Background workers (jobs run and tested in-process; Celery + Redis not run)
- [x] Alembic migrations verified on PostgreSQL (upgrade + downgrade)
- [x] Seed script and demo data
- [x] Unit + integration + end-to-end tests pass
- [x] API documentation (OpenAPI export)
- [x] Backend handoff report (`docs/DEVELOPMENT_PROGRESS.md`)

## Phase 02 — Admin Dashboard (Flutter Web, 140 screens)
- [x] Project, design system package, API client, routing, auth guard
- [~] 001–010 Auth & access (no Google button on login)
- [x] 011–020 Customers
- [x] 021–030 Tailors
- [x] 031–040 Riders
- [x] 041–050 Orders
- [x] 051–060 Assignment
- [~] 061–070 Operations (live maps have no street tiles)
- [x] 071–080 Deadlines & SLA
- [~] 081–090 Reports (browser file download not exercised)
- [x] 091–100 AI monitoring
- [x] 101–110 Platform settings
- [x] 111–120 Notifications
- [~] 121–130 Security & system (no restore button, no resource history)
- [~] 131–140 Profile & global (English only, dark theme not reviewed)
- [x] Responsive (desktop / tablet / mobile), realtime updates, tests, web build
- [ ] Owner visual review of every screen against `design/Admin App UI/`

## Phase 03 — Customer App (150 screens; see `docs/SCREEN_INVENTORY.md` for each one)
- [x] Project, architecture, routing, shared mobile package (`packages/stitchlink_mobile_kit`)
- [~] 01–20 Onboarding, auth, home, discovery (photographs and Google sign-in missing)
- [~] 21–38 Measurements + AI measurement (AI success path only with fake data: pose model not downloaded)
- [~] 39–68 Stitching + alteration (artwork missing; no 360° preview)
- [~] 69–84 AI studio + try-on (no cropping or comparison slider; outfit catalogue empty in dev)
- [~] 85–104 Orders, fitting, revision (tracking has no street map)
- [~] 105–120 Addresses, tracking, notifications (device push needs FCM)
- [~] 121–150 Account, support, global states (English only; legal pages are plain text)
- [x] Offline tests, live tests against the dev backend, analyze
- [ ] Android / iOS build and a run on a real device
- [ ] Owner visual review of every screen against `design/Customer APP UI/`

## Phase 04 — Tailor App (100 screens; see `docs/SCREEN_INVENTORY.md`)
- [x] Project, architecture, routing, shared provider screens (`packages/stitchlink_features`)
- [~] 01–20 Auth + registration (screens 01–10 had no design, see G1)
- [~] 21–40 Orders + production (no nearby filter, no garment illustration)
- [~] 41–60 Measurements, chat, workshop (chat attachments are photos only)
- [~] 61–80 Earnings + growth
- [x] 81–100 Support, settings, states (no design, see G1)
- [x] Offline tests, live tests against the dev backend, analyze
- [ ] Android / iOS build and a run on a real device
- [ ] Owner visual review against `design/tailor app/`

## Phase 05 — Rider App (96 screens)
- [x] Project, architecture, routing
- [~] 01–20 Auth + setup (no rider artwork)
- [~] 21–40 Pickup + delivery (camera scanning not run on a device; no street map)
- [~] 41–60 Earnings + schedule (summary shared as text, no PDF)
- [~] 61–80 Notifications, support, settings (device push needs FCM; English only)
- [~] 81–96 States
- [x] Offline tests, live tests against the dev backend, analyze
- [ ] Background location while the app is closed
- [ ] Android / iOS build and a run on a real device
- [ ] Owner visual review against `design/Rider App UI/`

## Phase 06 — Integration & handoff
- [x] All four apps run against the real backend (widget-level live suites, not device builds)
- [x] Cross-role workflow: order → pickup → production → delivery (code + cash) → earnings → review
- [~] Failure paths: cancel, reject, reschedule from the apps; refund and reassignment covered by backend tests only
- [~] Docker Compose, CI workflows, deployment & backup docs (written; Docker and GitHub Actions never run)
- [x] README, progress report, changelog

## Design match
- [~] Screens compared with the collages by screenshot and adjusted (sample groups of all four apps; photographs
  and street maps still differ)
- [ ] Original photographs / artwork files from the owner

## Waiting on the owner (credentials / approvals)
- [ ] MediaPipe pose model file download (`backend/scripts/download_models.py`)
- [ ] LLM, virtual try-on, SMS, email, push, payment gateway, maps and S3 credentials
- [ ] Google Sign-In OAuth client IDs
