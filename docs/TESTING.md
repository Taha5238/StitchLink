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
