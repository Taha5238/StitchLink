# StitchLink Admin Dashboard

Flutter Web client of the StitchLink API.

## Run

```powershell
flutter pub get
```
```powershell
dart run build_runner build
```
```powershell
flutter run -d chrome --web-port 5000 --dart-define=API_BASE_URL=http://localhost:8000/api/v1
```

`API_BASE_URL` defaults to `http://localhost:8000/api/v1`. The API must allow the dashboard origin in
`CORS_ORIGINS`.

## Build

```powershell
flutter build web --release --dart-define=API_BASE_URL=https://your-api.example.com/api/v1
```

## Test

```powershell
flutter analyze
```
```powershell
flutter test
```

`test/live` drives the real app against a running **development** backend: every screen at 1440, 820 and
390 px, plus the forms (it writes records). It is skipped unless the server and an admin account are given:

```powershell
flutter test test/live --concurrency=1 --dart-define=LIVE_API=http://localhost:8000/api/v1 --dart-define=LIVE_EMAIL=<admin email> --dart-define=LIVE_PASSWORD=<admin password>
```

Some detail screens are only opened when demo data exists (`scripts/dev.py --demo`, with at least one
accepted order and one support ticket).

## Layout

```
lib/app/            app widget, router and access guard, sidebar shell
lib/core/           HTTP client, token store, realtime socket, file download
lib/domain/         entities, repository interfaces, every API query and command
lib/data/           repository implementations
lib/presentation/   view models (Riverpod) and shared widgets (tables, forms, charts, map)
lib/features/       screens grouped by module
```

Access tokens stay in memory; only the refresh token is stored, and only with "Remember me".
