"""Jobs that need their own session wrapper."""

import uuid

from app.core.database import SessionLocal
from app.modules.ai_measurements import service as ai_measurements
from app.modules.files import service as files
from app.modules.notifications import service as notifications
from app.modules.virtual_tryon import service as tryon


def process_measurement(job_id: str) -> None:
    with SessionLocal() as db:
        ai_measurements.process_job(db, uuid.UUID(job_id))


def process_tryon(job_id: str) -> None:
    with SessionLocal() as db:
        tryon.process_job(db, uuid.UUID(job_id))


def send_campaigns() -> int:
    with SessionLocal() as db:
        return notifications.send_due_campaigns(db)


def cleanup_files() -> int:
    with SessionLocal() as db:
        return files.cleanup_expired(db)
