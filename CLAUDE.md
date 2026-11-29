# StitchLink — Agent Instructions

**Reply to the owner in Urdu (Roman Urdu). Never Hindi / Devanagari.** Code and docs stay English.

Full requirements (verbatim master prompt): @docs/MASTER_PROMPT.md

## How to resume work

1. Read `CHECKLIST.md`; continue at the first unticked item.
2. Phases run in order (Backend → Admin → Customer → Tailor → Rider → Integration). The owner said: **do not ask before moving to the next phase**; finish, test, tick, continue.
3. Tick an item only after it is verified by a test or a real run. Record what failed or was skipped in `docs/DEVELOPMENT_PROGRESS.md`.

## Overview

Tailoring platform: Customer, Tailor, Rider apps (Flutter), Admin dashboard (Flutter Web), one FastAPI backend, PostgreSQL, Redis/Celery, S3-compatible storage, AI measurement / consultation / virtual try-on behind provider adapters.

Not allowed: Node/Express backend, React admin, new frameworks without justification.

## Layout

```
backend/          FastAPI modular monolith (app/core, app/modules/<domain>, app/ai, app/workers)
apps/             admin_dashboard, customer_app, tailor_app, rider_app (independent Flutter projects)
packages/stitchlink_design_system/  tokens, theme, shared widgets
packages/stitchlink_core/           HTTP client, tokens, realtime, file saving (no business rules)
packages/stitchlink_mobile_kit/     Query/Command data layer, providers, mobile widgets
packages/stitchlink_features/       sign-in, notifications, chat, support, settings, wallet for tailor and rider
design/           Approved UI — visual source of truth (do not redesign)
tool/             Screenshot helpers for comparing screens with the designs (see docs/TESTING.md)
docs/             Documentation; SCREEN_INVENTORY.md lists all screens and design gaps
```

## Architecture rules

- Module layout: `models.py`, `schemas.py`, `service.py`, `router.py`; add `repository.py` / `dependencies.py` only when there is real content (no empty files).
- Routers: HTTP + permissions only. Services: business rules, own the transaction commit. Models: persistence.
- Money is `Decimal` / `NUMERIC(12,2)`. Never float.
- Timestamps are timezone-aware UTC. Primary keys are UUID.
- Sync SQLAlchemy 2.x sessions (FastAPI runs sync endpoints in a thread pool; same code serves Celery). WebSocket handlers call the DB via `run_in_threadpool`.
- External providers (LLM, try-on, SMS, email, push, payments, storage, pose) sit behind an interface with a `console`/`mock` implementation; production config refuses mock payment providers.
- Responses: success `{"data": ...}` or `{"data": [...], "meta": {...}}`; errors `{"error": {"code","message","details"}}`.
- Flutter: MVVM + clean architecture, Riverpod, GoRouter, Dio, Freezed. Widgets never call APIs.

## Flutter commands (from `apps/<app>/`)

```powershell
dart run build_runner build
```
```powershell
flutter analyze
```
```powershell
flutter test
```

Live checks against a dev backend: see `apps/admin_dashboard/README.md`. `.claude/launch.json` serves the
built admin dashboard on port 5000. Endpoint paths live only in each app's `domain/` layer
(requests common to tailor and rider are in `stitchlink_features` `shared_api.dart` / `wallet_pages.dart`).

Live checks for the customer app: see `apps/customer_app/README.md`. `backend/scripts/scenario.py` drives demo
orders to "in production" and "delivered" through the public API.

## Design system rules

- Tokens: `design/Assets/StitchLink_UI_Assets/design_system/design_tokens.json` (primary `#7A0D2C`, background `#FFF8F4`, Poppins, 4pt spacing).
- No hardcoded colours in screens. SVG icons from `design/Assets/.../icons/svg`.
- Mobile confirmations are bottom sheets. Do not use collage images as screen backgrounds.

## Commands (PowerShell, from `backend/`)

```powershell
uv sync --extra ai
```
```powershell
.venv\Scripts\python.exe -m pytest
```
```powershell
.venv\Scripts\python.exe -m ruff check app tests scripts
```
```powershell
.venv\Scripts\python.exe scripts\dev.py
```

`scripts/dev.py` starts an embedded PostgreSQL (pgserver), migrates, seeds and serves the API when no `DATABASE_URL` is set. Docker Compose is provided but Docker is not installed on the current dev machine.

## Environment facts (dev machine, 2026-11-28)

Windows 11, Python 3.12 (also 3.13/3.14), Flutter 3.44.7 / Dart 3.12.2, Chrome and Visual Studio OK, Android licenses not accepted, no Docker / PostgreSQL / Redis installed. `uv` is not on PATH (install with `py -3.12 -m pip install uv` or use a throwaway venv).

## Coding standards

SOLID, KISS, YAGNI. Small focused functions. Typed. Conventional commits (`feat(orders): ...`). Never commit `.env` or secrets.

## Important decisions

See `docs/SYSTEM_ARCHITECTURE.md` (Decisions) and `docs/SCREEN_INVENTORY.md` (design gaps G1–G9).
