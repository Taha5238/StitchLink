"""Health checks, database backups and cross-entity search."""

import os
import subprocess
import time

import redis
from sqlalchemy import or_, select, text
from sqlalchemy.engine import make_url
from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.core.database import SessionLocal, utcnow
from app.core.errors import Conflict
from app.core.http import like
from app.modules.customers.models import Customer
from app.modules.orders.models import Order
from app.modules.platform import settings_service
from app.modules.platform.models import Backup, BackupKind, BackupStatus
from app.modules.riders.models import Rider
from app.modules.support.models import SupportTicket
from app.modules.tailors.models import Tailor, Workshop
from app.modules.users.models import User
from app.storage.base import get_storage

STARTED = time.time()


def _check(work) -> dict:
    start = time.perf_counter()
    try:
        work()
    except Exception as exc:  # a health probe reports failures instead of raising them
        return {"status": "down", "error": type(exc).__name__}
    return {"status": "operational", "latency_ms": round((time.perf_counter() - start) * 1000, 1)}


def health(db: Session) -> dict:
    settings = get_settings()
    services = {
        "database": _check(lambda: db.execute(text("SELECT 1"))),
        "storage": _check(lambda: get_storage().healthy()),
        "redis": _check(lambda: redis.Redis.from_url(settings.redis_url, socket_timeout=2).ping())
        if settings.redis_url
        else {"status": "not_configured"},
    }
    return services


def system_metrics() -> dict:
    import psutil

    memory = psutil.virtual_memory()
    disk = psutil.disk_usage(os.path.abspath(os.sep))
    return {
        "uptime_seconds": int(time.time() - STARTED),
        "cpu_percent": psutil.cpu_percent(interval=0.1),
        "memory_percent": memory.percent,
        "disk_percent": disk.percent,
    }


# ---------------------------------------------------------------- backups


def run_backup(db: Session | None = None, kind: BackupKind = BackupKind.AUTO, actor_id=None) -> Backup:
    """pg_dump in custom format. Restore with scripts/restore_backup.py (never over HTTP)."""
    if db is None:
        with SessionLocal() as own:
            return run_backup(own, kind, actor_id)
    settings = get_settings()
    if db.scalar(select(Backup.id).where(Backup.status == BackupStatus.RUNNING).limit(1)):
        raise Conflict("A backup is already running.")
    name = f"backup_{utcnow():%Y%m%d_%H%M%S_%f}.dump"
    row = Backup(name=name, kind=kind, created_by=actor_id)
    db.add(row)
    db.commit()
    settings.backup_dir.mkdir(parents=True, exist_ok=True)
    target = settings.backup_dir / name
    url = make_url(settings.database_url)
    env = os.environ | ({"PGPASSWORD": url.password} if url.password else {})
    command = [settings.pg_dump_path, "--format=custom", "--no-owner", f"--file={target}"]
    command += [f"--host={url.host}", f"--port={url.port or 5432}", f"--username={url.username}", url.database]
    try:
        subprocess.run(command, env=env, check=True, capture_output=True, timeout=1800)
    except (OSError, subprocess.SubprocessError) as exc:
        target.unlink(missing_ok=True)
        detail = getattr(exc, "stderr", b"") or str(exc).encode()
        row.status, row.error = BackupStatus.FAILED, detail.decode(errors="replace")[-500:]
    else:
        row.status, row.size_bytes = BackupStatus.COMPLETED, target.stat().st_size
        _prune(db)
    db.commit()
    return row


def _prune(db: Session) -> None:
    keep = max(1, settings_service.get(db, "backups")["keep"])
    old = db.scalars(
        select(Backup).where(Backup.kind == BackupKind.AUTO).order_by(Backup.created_at.desc()).offset(keep)
    )
    for row in old:
        (get_settings().backup_dir / row.name).unlink(missing_ok=True)
        db.delete(row)


def scheduled_backup() -> None:
    with SessionLocal() as db:
        if settings_service.get(db, "backups")["auto_enabled"]:
            run_backup(db)


# ---------------------------------------------------------------- global search


def search(db: Session, user: User, q: str, limit: int = 8) -> dict:
    """Only the sections the admin may read are searched."""
    term = like(q.lstrip("#"))
    allowed = user.permission_codes
    results: dict[str, list[dict]] = {}

    def person(model, section: str):
        return db.execute(
            select(model, User)
            .join(User, User.id == model.user_id)
            .where(
                User.deleted_at.is_(None),
                or_(
                    User.full_name.ilike(term),
                    User.phone.ilike(term),
                    User.email.ilike(term),
                    model.code.ilike(term),
                ),
            )
            .limit(limit)
        )

    if "orders:read" in allowed:
        results["orders"] = [
            {"id": o.id, "title": f"Order #{o.code}", "subtitle": o.customer.user.full_name, "status": o.status}
            for o in db.scalars(select(Order).where(Order.code.ilike(term)).limit(limit))
        ]
    for model, section in ((Customer, "customers"), (Tailor, "tailors"), (Rider, "riders")):
        if f"{section}:read" in allowed:
            results[section] = [
                {
                    "id": p.id,
                    "title": u.full_name,
                    "subtitle": f"{p.code} · {u.phone or u.email}",
                    "status": u.status,
                }
                for p, u in person(model, section)
            ]
    if "tailors:read" in allowed:
        seen = {r["id"] for r in results.get("tailors", [])}
        for w in db.scalars(select(Workshop).where(Workshop.name.ilike(term)).limit(limit)):
            if w.tailor_id not in seen:
                results["tailors"].append(
                    {
                        "id": w.tailor_id,
                        "title": w.name,
                        "subtitle": f"{w.area}, {w.city}",
                        "status": w.tailor.verification_status,
                    }
                )
    if "support:read" in allowed:
        results["tickets"] = [
            {"id": t.id, "title": f"#{t.code}", "subtitle": t.subject, "status": t.status}
            for t in db.scalars(
                select(SupportTicket)
                .where(or_(SupportTicket.code.ilike(term), SupportTicket.subject.ilike(term)))
                .limit(limit)
            )
        ]
    return results
