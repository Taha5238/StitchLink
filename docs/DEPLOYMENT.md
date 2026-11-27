# Deployment

## Local without Docker
```powershell
cd backend
```
```powershell
uv sync --extra ai
```
```powershell
.venv\Scripts\python.exe scripts\dev.py --demo
```

## Local with Docker (not verified: Docker is not installed on the development machine)
Create `backend/.env` from `.env.example`, then in `backend/`: `docker compose up --build`.
MinIO signed URLs use the in-network host `minio`; for a phone or browser set `S3_ENDPOINT_URL` to an
address both can reach.

## Staging / production checklist
- [ ] `ENVIRONMENT=production` (the app refuses to start with unsafe settings)
- [ ] Unique `SECRET_KEY`, `ENCRYPTION_KEY` (keep it safe: losing it loses encrypted CNIC/bank data)
- [ ] Managed PostgreSQL with TLS; `alembic upgrade head`; `python scripts/seed.py` with real admin password
- [ ] Redis; run API, `celery worker` and exactly one `celery beat`
- [ ] Private S3 bucket with encryption and lifecycle rules
- [ ] SMS, email, push, payment, LLM, try-on credentials; download the pose model
- [ ] TLS reverse proxy forwarding WebSockets; uvicorn `--forwarded-allow-ips` set to the proxy
- [ ] `CORS_ORIGINS` = admin dashboard origin only
- [ ] Log shipping, uptime checks on `/health/ready`, disk and queue alerts

Environments differ only by environment variables.

## Backups
Nightly `pg_dump` by the scheduler (kept: 14), plus manual from the admin panel, written to `BACKUP_DIR`.
Copy them off the host. Back up the object storage bucket separately. Restore (into an empty database first):

```powershell
.venv\Scripts\python.exe scripts\restore_backup.py var\backups\<file>.dump --database-url <url>
```
The restore script has not been exercised yet; rehearse it before relying on it.
