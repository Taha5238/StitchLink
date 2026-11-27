# System Architecture

```mermaid
flowchart LR
  C[Customer App] --> API
  T[Tailor App] --> API
  R[Rider App] --> API
  A[Admin Web] --> API
  API[FastAPI /api/v1 + WebSocket] --> PG[(PostgreSQL)]
  API --> RD[(Redis: broker, pub/sub, rate limit)]
  API --> S3[(S3-compatible storage)]
  RD --> W[Celery worker + beat]
  W --> PG
  W --> EXT[SMS / Email / Push / Payments / LLM / Try-On]
  API --> AI[Pose estimation + measurement engine]
```

## Backend: modular monolith

```
backend/app/
  core/        config, database, security, errors, http (envelope + paging), permissions, deps, ratelimit
  modules/     one folder per domain: models.py, schemas.py, service.py, router.py
  ai/          pose_estimation/, measurement_engine, geometry, validation, providers/ (LLM, try-on)
  integrations/ outbound adapters: sms, email, push, payments
  storage/     local and S3 storage adapters
  websocket/   realtime hub (in-memory or Redis pub/sub)
  workers/     Celery app and scheduled jobs
```

Dependency direction: `router -> service -> models`. Services never import routers. Cross-module work goes through the other module's service. External systems are reached only through `integrations/`, `storage/` and `ai/providers/`.

## Request lifecycle

Router validates with Pydantic, resolves the current user and permission, calls one service function, the service commits, queued realtime events and notification deliveries are published after commit.

## Decisions

| # | Decision | Reason |
|---|---|---|
| D1 | Modules from the brief that share one aggregate are merged: `workshops`+`availability` into `tailors`; `services`+`garments` into `catalog`; `pickups`+`deliveries`+`tracking` into `logistics`; `commissions`+`payouts` into `payments`; `reports` into `analytics`; `audit_logs`+`platform_settings`+`integrations admin` into `platform` | Fewer circular dependencies, no empty folders |
| D2 | `repository.py` / `dependencies.py` / per-module `exceptions.py` only where there is real content; errors are shared in `core/errors.py` | Brief rule 17 (no unnecessary files) |
| D3 | Synchronous SQLAlchemy 2 + psycopg 3 | One code path for API and Celery; simpler transactions |
| D4 | One `delivery_tasks` table with `kind = pickup / delivery` instead of two request tables | Identical lifecycle (assign, QR, OTP, fail, reschedule) |
| D5 | One `verification_documents` table for tailors and riders | Same review workflow |
| D6 | Withdrawals carry payout reference and `paid` status; wallet balance is derived from an append-only `ledger_entries` table | No drifting balance column; idempotent settlement |
| D7 | Measurements stored canonically in centimetres; API accepts and returns `in` or `cm` | Single source of truth |
| D8 | Hard eligibility checks (approval, availability, capacity, service, deadline) apply to automatic **and** manual assignment; admins override the *ranking*, with a reason | Brief section 5H |
| D9 | Commission base = service amount (items + urgency). Pickup, delivery and tax are platform revenue/liability; discounts are borne by the platform | Matches tailor payment screens (G8) |
| D10 | Order moves `delivered -> completed` on customer confirmation, or automatically after `orders.auto_complete_hours`; settlement runs on `completed` | Gives a window to report problems |
| D11 | Database restore is a CLI script, not an HTTP endpoint | Destructive operation must not be reachable from a browser session |
| D12 | Without `REDIS_URL` the realtime hub, rate limiter and Celery run in-process (development and tests only) | Dev machine has no Redis |
