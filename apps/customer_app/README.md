# StitchLink Customer App

Flutter app (Android, iOS; web used for development checks). **In progress:** screens 01–10 only.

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

Not configured yet: release HTTP policy, app icons, signing, Android build (SDK licences not accepted on the
development machine).
