# Testing

```powershell
cd backend
```
```powershell
.venv\Scripts\python.exe -m pytest
```

Tests run against a **real PostgreSQL**: an embedded server (`pgserver`) by default, or
`TEST_DATABASE_URL` (CI). Each API test starts from a truncated and re-seeded database.

| Folder | Covers |
|---|---|
| `tests/unit` | commission, deadline risk, scoring, state machine, units, templates, measurement geometry |
| `tests/api` | auth, sessions, RBAC, ownership, uploads, assignment rules, payments, chat, WebSocket, every GET endpoint, every report export |
| `tests/integration` | AI measurement / try-on / consultation, webhooks, backups, scheduled jobs, migrations |
| `tests/end_to_end` | order → payment → tailor → pickup → production → delivery → settlement → review; cash, rejection, reassignment, failed delivery, cancellation, refund |

Providers are mocked (SMS, email, push, payments, LLM, try-on) and poses are synthetic. Not covered: real
third-party services, the real MediaPipe model, Redis/Celery brokers, S3, load testing.

## Flutter

From each app or package folder: `flutter analyze` and `flutter test`. Offline tests use in-memory data and cover
view models, routing guards, forms, confirmations and failure states.

Each app also has `test/live`, which starts the real app against a running development backend (skipped unless
`--dart-define=LIVE_API=...` is given):

| Suite | What it does |
|---|---|
| `live_screens_test` | opens every screen; reports load errors, exceptions and layout overflow (two phone sizes, or three widths for admin) |
| `live_actions_test` | performs the main tasks through the UI and checks the result through the API |

`apps/rider_app/test/live/live_actions_test.dart` includes the cross-role workflow: a customer order is accepted by
a tailor, collected by the rider (parcel code), produced, delivered (delivery code and cash), paid out to the rider
and reviewed. The rider's steps run in the rider app; the customer's and tailor's steps use the public API (they are
exercised through their own apps in those apps' suites).

Live suites create records in the development database, sign-ins are limited to 20 per minute, and
`backend/scripts/scenario.py` prepares orders in later stages. They are not run in CI. No test runs on an Android or
iOS device: camera, location, dialler, share and scanning plugins are replaced by stand-ins.
