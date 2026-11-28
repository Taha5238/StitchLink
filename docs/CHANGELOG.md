# Changelog

## Unreleased

### Added
- Tailor app (100 screens) and rider app (96 screens) with the shared `stitchlink_features` package.
- Customer app: all 150 screens, booking, measurements, AI studio, try-on, orders, tracking, chat and account.
- `stitchlink_mobile_kit` package and `scripts/scenario.py` for staged development data.
- `stitchlink_core` package shared by the apps.
- Admin dashboard (Flutter Web) with all 140 screens, shared design system package, realtime updates,
  unit / widget / live tests and a Flutter CI workflow.
- Backend 1.0: modular FastAPI application, PostgreSQL schema (initial migration), authentication and RBAC,
  catalogue, workshops, riders, measurements, orders, assignment engine, production, fittings, revisions,
  pickup/delivery, payments and wallets, notifications, chat and WebSocket, reviews, support, deadlines,
  AI measurement / consultation / try-on, analytics and exports, platform administration, workers, seed,
  tests, Docker and CI files, documentation.
