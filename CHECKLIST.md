# StitchLink — Checklist

`[x]` = done **and verified** (test or real run). `[ ]` = not done. `[~]` = partly done (see note).
Screen-level checklist: `docs/SCREEN_INVENTORY.md`.

## Phase 00 — Analysis & setup
- [x] Repository and `design/` inspected (486 planned screens)
- [x] Master prompt saved (`docs/MASTER_PROMPT.md`), `CLAUDE.md` created
- [x] Screen inventory and design gaps (`docs/SCREEN_INVENTORY.md`)
- [x] Python 3.12 environment, dependencies locked (`backend/uv.lock`)

## Phase 01 — Backend
- [ ] Architecture + ER diagram + table specification docs
- [ ] Core: config, database, security, errors, logging, permissions
- [ ] Authentication: register, login, OTP, password reset, JWT rotation, sessions, 2FA, rate limit
- [ ] Users, roles, permissions (RBAC), suspension
- [ ] Customers: profile, addresses, preferences, favorites
- [ ] Tailors & workshops: registration, verification, services, hours, holidays, capacity, portfolio
- [ ] Riders: profile, vehicle, documents, availability, location
- [ ] Services & garment catalog, pricing
- [ ] Files: upload validation, private storage, signed URLs
- [ ] Measurements: profiles, versions, approval, validation
- [ ] AI measurement engine (pose adapter, geometry, calibration, validation)
- [ ] Orders: quote, create, status machine, cancel, history
- [ ] Assignment engine (tailor + rider, weights, override)
- [ ] Production stages, WIP photos, quality checklist
- [ ] Fittings and revisions
- [ ] Pickup & delivery: QR, OTP, failure, reschedule, tracking
- [ ] Deadlines & SLA, extensions, escalation
- [ ] Payments, webhooks, idempotency, refunds
- [ ] Commissions, wallet ledger, payouts, withdrawals
- [ ] Notifications: templates, preferences, channels, campaigns, retries
- [ ] Messaging (chat) + WebSockets
- [ ] Reviews and ratings
- [ ] Support tickets and FAQ
- [ ] AI design consultation
- [ ] Virtual try-on jobs
- [ ] Analytics and reports (CSV / XLSX / PDF)
- [ ] Admin: platform settings, audit logs, sessions, API keys, webhooks, health, backups, search
- [ ] Background workers (Celery) and scheduler
- [ ] Alembic migrations verified on PostgreSQL (upgrade + downgrade)
- [ ] Seed script
- [ ] Unit + integration + end-to-end tests pass
- [ ] API documentation (OpenAPI export)
- [ ] Backend handoff report

## Phase 02 — Admin Dashboard (Flutter Web, 140 screens)
- [ ] Project, design system package, API client, routing, auth guard
- [ ] 001–010 Auth & access
- [ ] 011–020 Customers
- [ ] 021–030 Tailors
- [ ] 031–040 Riders
- [ ] 041–050 Orders
- [ ] 051–060 Assignment
- [ ] 061–070 Operations
- [ ] 071–080 Deadlines & SLA
- [ ] 081–090 Reports
- [ ] 091–100 AI monitoring
- [ ] 101–110 Platform settings
- [ ] 111–120 Notifications
- [ ] 121–130 Security & system
- [ ] 131–140 Profile & global
- [ ] Responsive (desktop / tablet / mobile), tests, web build

## Phase 03 — Customer App (150 screens)
- [ ] Project, architecture, routing
- [ ] 01–20 Onboarding, auth, home, discovery
- [ ] 21–38 Measurements + AI measurement
- [ ] 39–68 Stitching + alteration
- [ ] 69–84 AI studio + try-on
- [ ] 85–104 Orders, fitting, revision
- [ ] 105–120 Addresses, tracking, notifications
- [ ] 121–150 Account, support, global states
- [ ] Tests and build

## Phase 04 — Tailor App (100 screens)
- [ ] Project, architecture, routing
- [ ] 01–20 Auth + registration
- [ ] 21–40 Orders + production
- [ ] 41–60 Measurements, chat, workshop
- [ ] 61–80 Earnings + growth
- [ ] 81–100 Support, settings, states
- [ ] Tests and build

## Phase 05 — Rider App (96 screens)
- [ ] Project, architecture, routing
- [ ] 01–20 Auth + setup
- [ ] 21–40 Pickup + delivery
- [ ] 41–60 Earnings + schedule
- [ ] 61–80 Notifications, support, settings
- [ ] 81–96 States
- [ ] Tests and build

## Phase 06 — Integration & handoff
- [ ] All apps against the real backend
- [ ] Cross-app end-to-end workflow (order → delivery → settlement → review)
- [ ] Failure paths: cancel, reassign, refund, reschedule
- [ ] Docker Compose, CI workflows, deployment & backup docs
- [ ] README, progress report, changelog

## Waiting on the owner (credentials / approvals)
- [ ] MediaPipe pose model file download (`backend/scripts/download_models.py`)
- [ ] LLM, virtual try-on, SMS, email, push, payment gateway, maps and S3 credentials
- [ ] Google Sign-In OAuth client IDs
