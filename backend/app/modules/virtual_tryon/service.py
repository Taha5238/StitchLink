"""Asynchronous virtual try-on jobs with retries and cost tracking."""

import logging
import uuid
from datetime import timedelta
from decimal import Decimal

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.ai.providers.tryon import TryOnError, get_tryon_provider
from app.core.database import SessionLocal, utcnow
from app.core.errors import AppError, Conflict, Forbidden, Invalid, NotFound, TooManyRequests
from app.modules.ai_measurements import requests as ai_log
from app.modules.ai_measurements.models import AiFeature, JobStatus
from app.modules.customers.models import Customer
from app.modules.files import service as files
from app.modules.files.models import FilePurpose, StoredFile
from app.modules.platform import settings_service
from app.modules.virtual_tryon.models import TryOnJob, TryOnOutfit
from app.utils.dates import day_bounds, local_today
from app.websocket.events import emit

log = logging.getLogger(__name__)
MAX_ATTEMPTS = 3
MIN_SIDE = 384


def _check_quota(db: Session, customer: Customer, config: dict) -> None:
    if not config["features"]["tryon"]:
        raise Forbidden("Virtual try-on is currently unavailable.")
    start = day_bounds(local_today())[0]
    used = db.scalar(
        select(func.count())
        .select_from(TryOnJob)
        .where(TryOnJob.customer_id == customer.id, TryOnJob.created_at >= start)
    )
    if used >= config["daily_tryon_limit"]:
        raise TooManyRequests("You have reached today's try-on limit.")
    limit = Decimal(config["monthly_cost_limit"])
    if limit > 0:
        month = day_bounds(local_today().replace(day=1))[0]
        spent = db.scalar(select(func.coalesce(func.sum(TryOnJob.cost), 0)).where(TryOnJob.created_at >= month))
        if spent >= limit:
            raise Forbidden("Virtual try-on is paused for this month.", code="ai_budget_reached")


def _check_image(record: StoredFile) -> None:
    import io

    from PIL import Image

    with Image.open(io.BytesIO(files.read_bytes(record))) as image:
        if min(image.size) < MIN_SIDE:
            raise Invalid(f"Use a clearer photo (at least {MIN_SIDE} pixels on each side).", code="bad_photo")


def create_job(
    db: Session,
    customer: Customer,
    person_file_id: uuid.UUID,
    outfit_id: uuid.UUID | None,
    garment_file_id: uuid.UUID | None,
    consent: bool,
) -> TryOnJob:
    config = settings_service.get(db, "ai")
    _check_quota(db, customer, config)
    if not consent:
        raise Invalid("Your consent is needed to process your photo.", code="consent_required")
    person = files.claim_file(db, person_file_id, customer.user, FilePurpose.TRYON)
    _check_image(person)
    if bool(outfit_id) == bool(garment_file_id):
        raise Invalid("Choose an outfit or upload one garment image.")
    if outfit_id:
        outfit = db.get(TryOnOutfit, outfit_id)
        if outfit is None or not outfit.is_active:
            raise Invalid("This outfit is not available.")
        garment_file_id = outfit.image_file_id
    else:
        garment = files.claim_file(db, garment_file_id, customer.user, FilePurpose.REFERENCE, FilePurpose.GARMENT)
        _check_image(garment)
    job = TryOnJob(
        customer_id=customer.id,
        person_file_id=person.id,
        garment_file_id=garment_file_id,
        outfit_id=outfit_id,
        provider=get_tryon_provider().name,
        consent_at=utcnow(),
    )
    db.add(job)
    db.commit()
    return job


def get_job(db: Session, customer: Customer, job_id: uuid.UUID) -> TryOnJob:
    job = db.get(TryOnJob, job_id)
    if job is None or job.deleted_at or job.customer_id != customer.id:
        raise NotFound("Try-on was not found.")
    return job


def _notify_progress(db: Session, job: TryOnJob) -> None:
    customer = db.get(Customer, job.customer_id)
    emit(
        db,
        "ai.tryon",
        {"job_id": job.id, "status": job.status, "progress": job.progress},
        users=[customer.user_id],
    )


def process_job(db: Session, job_id: uuid.UUID) -> None:
    job = db.scalar(select(TryOnJob).where(TryOnJob.id == job_id).with_for_update(skip_locked=True))
    if job is None or job.status != JobStatus.PENDING or job.deleted_at:
        return
    if job.next_attempt_at and job.next_attempt_at > utcnow():
        return
    job.status, job.progress = JobStatus.PROCESSING, 20
    job.attempts += 1
    _notify_progress(db, job)
    db.commit()
    config = settings_service.get(db, "ai")
    customer = db.get(Customer, job.customer_id)
    timer = ai_log.Timer()
    provider = get_tryon_provider()
    try:
        person, garment = db.get(StoredFile, job.person_file_id), db.get(StoredFile, job.garment_file_id)
        if person is None or person.deleted_at or garment is None or garment.deleted_at:
            raise TryOnError("missing_input", "The photo is no longer available.", retryable=False)
        image = provider.generate(files.read_bytes(person), files.read_bytes(garment))
        try:
            result = files.store(db, customer.user_id, FilePurpose.TRYON, "tryon-result.jpg", image)
        except AppError as exc:
            raise TryOnError("invalid_response", "The service returned an unreadable image.") from exc
    except Exception as exc:
        known = exc if isinstance(exc, TryOnError) else TryOnError("internal_error", "Processing failed.")
        if not isinstance(exc, TryOnError):
            log.exception("try-on job %s failed", job_id)
        retry = known.retryable and job.attempts < MAX_ATTEMPTS
        job.status = JobStatus.PENDING if retry else JobStatus.FAILED
        job.progress = 0
        job.next_attempt_at = utcnow() + timedelta(seconds=30 * 2**job.attempts) if retry else None
        job.error = str(known)[:300]
        ai_log.log(
            db,
            AiFeature.TRYON,
            provider.name,
            timer.ms,
            user_id=customer.user_id,
            error_type=known.kind,
            error_message=str(known),
        )
    else:
        cost = Decimal(config["tryon_cost_per_job"])
        job.status, job.progress, job.result_file_id = JobStatus.SUCCEEDED, 100, result.id
        job.cost, job.error, job.completed_at = cost, None, utcnow()
        ai_log.log(db, AiFeature.TRYON, provider.name, timer.ms, user_id=customer.user_id, cost=cost)
    _notify_progress(db, job)
    db.commit()


def process_pending(db: Session | None = None) -> int:
    if db is None:
        with SessionLocal() as own:
            return process_pending(own)
    ids = db.scalars(
        select(TryOnJob.id)
        .where(
            TryOnJob.status == JobStatus.PENDING,
            (TryOnJob.next_attempt_at.is_(None)) | (TryOnJob.next_attempt_at <= utcnow()),
        )
        .limit(20)
    ).all()
    for job_id in ids:
        process_job(db, job_id)
    return len(ids)


def retry(db: Session, job: TryOnJob) -> None:
    if job.status != JobStatus.FAILED:
        raise Conflict("Only a failed try-on can be retried.")
    job.status, job.attempts, job.next_attempt_at, job.error = JobStatus.PENDING, 0, None, None
    db.commit()


def delete_job(db: Session, job: TryOnJob) -> None:
    """Remove the look and the private photos behind it."""
    for file_id in (job.person_file_id, job.result_file_id):
        record = db.get(StoredFile, file_id) if file_id else None
        shared = record and db.scalar(
            select(TryOnJob.id)
            .where(TryOnJob.person_file_id == record.id, TryOnJob.id != job.id, TryOnJob.deleted_at.is_(None))
            .limit(1)
        )
        if record and not record.deleted_at and not shared:
            files.remove(db, record)
    job.deleted_at, job.is_saved = utcnow(), False
    db.commit()
