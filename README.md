# StitchLink

Tailoring platform: one FastAPI backend, a Flutter Web admin dashboard and Flutter apps for customers, tailors
and riders.

| Part | Folder | State |
|---|---|---|
| Backend | `backend/` | Built and tested; external providers need credentials |
| Admin dashboard | `apps/admin_dashboard/` | 140 screens built and tested against the dev backend; visual review pending |
| Customer app | `apps/customer_app/` | 150 screens (some partly, see the inventory); no device build yet |
| Tailor app | `apps/tailor_app/` | 100 screens (some partly); no device build yet |
| Rider app | `apps/rider_app/` | 96 screens (some partly); no device build yet |
| Shared packages | `packages/` | Design system and infrastructure |

## Start the backend with demo data (from `backend/`)

```powershell
uv sync --extra ai
```
```powershell
.venv\Scripts\python.exe scripts\dev.py --demo
```

Status details: [CHECKLIST.md](CHECKLIST.md) and [docs/DEVELOPMENT_PROGRESS.md](docs/DEVELOPMENT_PROGRESS.md).
Each app has its own README.
