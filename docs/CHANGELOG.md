# Changelog

## Unreleased

### Changed
- Screens brought closer to the design collages: line icons from the design pack everywhere (`SlGlyph`),
  illustrations from the asset pack, bottom bar, single-line filter chips, dashboard banners and headline cards,
  order cards, detail rows, stacked statistic cards, coloured transaction icons, green switches in the tailor and
  rider apps, and meaningful donut colours in the admin dashboard.
- Tailor working hours are set per day.

### Fixed
- Selected filter chips showed dark text on the dark background (tailor working days, rider schedule, admin forms).
- The rider's WhatsApp button broke its label onto two lines.

### Added
- `test/design` screenshot suites in the four apps, with `tool/flutter_shots.dart` and `tool/contact_sheet.py`.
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
