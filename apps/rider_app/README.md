# StitchLink Rider App

Flutter app (Android, iOS). The 96 inventory screens are implemented; see `docs/SCREEN_INVENTORY.md` for the
ones that are only partly complete and why. Parcel codes are scanned with the camera (`mobile_scanner`) or typed. Location is shared only while the app is open and the rider is online.

```powershell
flutter pub get
```
```powershell
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
```
```powershell
flutter test
```

Sign-in, notifications, chat, support, settings and the wallet come from `packages/stitchlink_features`; data
plumbing and mobile widgets from `packages/stitchlink_mobile_kit`. Role specific requests are in `lib/domain/`.

## Live checks against a development backend

Start the backend (`backend/`: `scripts/dev.py --port 8010 --demo`), then run with a demo rider from
`backend/scripts/demo.py`. `LIVE_LOG` is the server's log file, from which the registration test reads the
one-time code that a development server prints instead of sending.

```powershell
flutter test test/live/live_actions_test.dart --dart-define=LIVE_API=http://localhost:8010/api/v1 --dart-define=LIVE_PHONE=<phone> --dart-define=LIVE_PASSWORD=<password> --dart-define=LIVE_LOG=<server log>
```

Run one file at a time. The suites create records in the development database. The server limits sign-ins to
20 per minute.

Not configured yet: app icons, signing, push notifications, Android / iOS builds (SDK licences not accepted on
the development machine).
