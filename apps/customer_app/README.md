# StitchLink Customer App

Flutter app (Android, iOS; web used for development checks). All 150 designed screens are implemented; see
`docs/SCREEN_INVENTORY.md` for the ones that are only partly complete and why.

```powershell
flutter pub get
```
```powershell
dart run build_runner build
```
```powershell
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
```
```powershell
flutter test
```

`API_BASE_URL` defaults to `http://10.0.2.2:8000/api/v1` (Android emulator to the development machine).

## Layout

```
lib/domain/        entities, repository interfaces, customer_api.dart (the only place with endpoint paths)
lib/data/          repositories and device plugins (location, dialler, share)
lib/presentation/  view models and widgets shared by features
lib/features/      one folder per design area
```

Shared data plumbing and mobile widgets live in `packages/stitchlink_mobile_kit`.

## Live checks against a development backend

Start the backend (`backend/`: `scripts/dev.py --port 8010 --demo`), create staged orders with
`scripts/scenario.py`, then run with a demo customer from `backend/scripts/demo.py`:

```powershell
flutter test test/live --dart-define=LIVE_API=http://localhost:8010/api/v1 --dart-define=LIVE_PHONE=<phone> --dart-define=LIVE_PASSWORD=<password>
```

The server limits sign-ins to 20 per minute, so wait a moment between repeated runs. The suites create records
in the development database. Run one file at a time; the screen suite takes several minutes per size.

Not configured yet: app icons, signing, push notifications, Android / iOS builds (SDK licences not accepted on
the development machine).
