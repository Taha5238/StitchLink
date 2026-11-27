"""AI measurement jobs: consent, capture validation, estimation, review and save."""

import io
import logging
import uuid
from decimal import Decimal

from PIL import Image
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.ai.measurement_engine.engine import MeasurementError, measure
from app.ai.pose_estimation.base import PoseUnavailable
from app.ai.pose_estimation.factory import get_estimator
from app.ai.validation import capture
from app.core.database import SessionLocal, utcnow
from app.core.errors import Conflict, Forbidden, Invalid, NotFound
from app.modules.ai_measurements import requests as ai_log
from app.modules.ai_measurements.models import AiFeature, AiMeasurementJob, JobStatus
from app.modules.catalog.models import GarmentType
from app.modules.customers.models import Customer
from app.modules.files.models import FilePurpose, StoredFile
from app.modules.files.service import claim_file, read_bytes, remove
from app.modules.measurements import service as measurements
from app.modules.measurements.models import MeasurementSource, Unit
from app.modules.platform import settings_service
from app.websocket.events import emit

log = logging.getLogger(__name__)
HEIGHT_RANGE = (Decimal("90"), Decimal("230"))
MAX_ANALYSIS_SIDE = 1280


def create_job(
    db: Session,
    customer: Customer,
    garment_type_id: uuid.UUID,
    height: Decimal,
    unit: str,
    front_id: uuid.UUID,
    side_id: uuid.UUID,
    consent: bool,
) -> AiMeasurementJob:
    if not settings_service.get(db, "ai")["features"]["measurement"]:
        raise Forbidden("AI measurement is currently unavailable. Please enter measurements manually.")
    if not consent:
        raise Invalid("Your consent is needed to analyse body photos.", code="consent_required")
    garment = db.get(GarmentType, garment_type_id)
    if garment is None or not garment.is_active:
        raise Invalid("Choose a garment category.")
    height_cm = (height * measurements.CM_PER_INCH * 12 if unit == "ft" else height).quantize(Decimal("0.1"))
    if not HEIGHT_RANGE[0] <= height_cm <= HEIGHT_RANGE[1]:
        raise Invalid("Enter your height between 90 and 230 cm.")
    if front_id == side_id:
        raise Invalid("Take a separate front and side photo.")
    for file_id in (front_id, side_id):
        claim_file(db, file_id, customer.user, FilePurpose.BODY_PHOTO)
    job = AiMeasurementJob(
        customer_id=customer.id,
        garment_type_id=garment.id,
        height_cm=height_cm,
        front_file_id=front_id,
        side_file_id=side_id,
        consent_at=utcnow(),
    )
    db.add(job)
    db.commit()
    return job


def _load(db: Session, file_id: uuid.UUID | None):
    import numpy as np

    record = db.get(StoredFile, file_id) if file_id else None
    if record is None or record.deleted_at:
        raise MeasurementError("The photo is no longer available. Please capture it again.")
    image = Image.open(io.BytesIO(read_bytes(record))).convert("RGB")
    image.thumbnail((MAX_ANALYSIS_SIDE, MAX_ANALYSIS_SIDE))
    return np.asarray(image)


def _analyse(db: Session, job: AiMeasurementJob, estimator) -> tuple[dict, list[str], float]:
    images = {"front": _load(db, job.front_file_id), "side": _load(db, job.side_file_id)}
    problems = [f"{view.title()} photo: {p}" for view, img in images.items() for p in capture.image_quality(img)]
    if problems:
        raise MeasurementError("\n".join(problems))
    poses = {view: estimator.estimate(img) for view, img in images.items()}
    problems = [p for view, pose in poses.items() for p in capture.pose_problems(pose, view)]
    if problems:
        raise MeasurementError("\n".join(problems))
    result = measure(poses["front"], poses["side"], float(job.height_cm))
    result.warnings = capture.arm_warnings(poses["front"]) + result.warnings
    garment = db.get(GarmentType, job.garment_type_id)
    wanted = [link.field.code for link in garment.fields]
    estimates = {
        code: {"value_cm": e.value_cm, "confidence": e.confidence}
        for code, e in result.estimates.items()
        if code in wanted
    }
    minimum = settings_service.get(db, "ai")["measurement_min_confidence"]
    low = [c for c, e in estimates.items() if e["confidence"] < minimum]
    if low:
        result.warnings.append("Please double check: " + ", ".join(c.replace("_", " ") for c in low) + ".")
    if missing := [c.replace("_", " ") for c in wanted if c not in estimates]:
        result.warnings.append("Add these by tape measure: " + ", ".join(missing) + ".")
    if not estimates:
        raise MeasurementError(
            "No reliable measurements could be taken. Retake the photos or enter them manually."
        )
    confidence = round(sum(e["confidence"] for e in estimates.values()) / len(estimates), 1)
    return estimates, result.warnings, confidence


def process_job(db: Session, job_id: uuid.UUID) -> None:
    job = db.scalar(
        select(AiMeasurementJob).where(AiMeasurementJob.id == job_id).with_for_update(skip_locked=True)
    )
    if job is None or job.status != JobStatus.PENDING:
        return
    job.status = JobStatus.PROCESSING
    db.commit()
    timer = ai_log.Timer()
    provider, error_type, message = "unavailable", None, None
    try:
        estimator = get_estimator()
        provider = estimator.name
        job.estimates, job.warnings, confidence = _analyse(db, job, estimator)
        job.confidence = Decimal(str(confidence))
        job.status = JobStatus.SUCCEEDED
    except MeasurementError as exc:
        error_type, message = "capture_rejected", str(exc)
        job.status, job.failure_reasons = JobStatus.FAILED, [line[:200] for line in str(exc).split("\n")]
    except PoseUnavailable as exc:
        error_type, message = "model_unavailable", str(exc)
        job.status = JobStatus.FAILED
        job.failure_reasons = ["AI measurement is not available right now. Please enter measurements manually."]
    except Exception as exc:  # a broken photo or model fault must not leave the job stuck
        log.exception("measurement job %s failed", job_id)
        error_type, message = "internal_error", type(exc).__name__
        job.status = JobStatus.FAILED
        job.failure_reasons = ["We could not analyse these photos. Please try again."]
    job.completed_at = utcnow()
    customer = db.get(Customer, job.customer_id)
    ai_log.log(
        db,
        AiFeature.MEASUREMENT,
        provider,
        timer.ms,
        model=provider,
        user_id=customer.user_id,
        error_type=error_type,
        error_message=message,
        confidence=float(job.confidence) if job.confidence else None,
        payload={"job_id": str(job.id), "fields": sorted(job.estimates or {})},
    )
    emit(db, "ai.measurement", {"job_id": job.id, "status": job.status}, users=[customer.user_id])
    db.commit()


def process_pending(db: Session | None = None) -> int:
    if db is None:
        with SessionLocal() as own:
            return process_pending(own)
    ids = db.scalars(
        select(AiMeasurementJob.id).where(AiMeasurementJob.status == JobStatus.PENDING).limit(20)
    ).all()
    for job_id in ids:
        process_job(db, job_id)
    return len(ids)


def get_job(db: Session, customer: Customer, job_id: uuid.UUID) -> AiMeasurementJob:
    job = db.get(AiMeasurementJob, job_id)
    if job is None or job.customer_id != customer.id:
        raise NotFound("Measurement session was not found.")
    return job


def save_result(
    db: Session,
    customer: Customer,
    job: AiMeasurementJob,
    *,
    values: dict[str, Decimal],
    unit: Unit,
    name: str | None,
    profile_id: uuid.UUID | None,
    notes: str | None,
):
    """The customer reviewed (and possibly corrected) the estimates."""
    if job.status != JobStatus.SUCCEEDED:
        raise Conflict("This measurement session has no results to save.")
    if profile_id:
        profile = measurements.get_profile(db, customer.id, profile_id)
        if profile.garment_type_id != job.garment_type_id:
            raise Invalid("That profile is for a different garment.")
    elif name:
        profile = measurements.create_profile(db, customer, name, job.garment_type_id, unit, False)
    else:
        raise Invalid("Name the new profile or choose an existing one.")
    merged = {
        code: measurements.from_cm(Decimal(str(e["value_cm"])), unit) for code, e in (job.estimates or {}).items()
    } | values
    measurements.add_version(
        db, profile, merged, unit, MeasurementSource.AI, customer.user_id, notes=notes, ai_job_id=job.id
    )
    db.commit()
    return profile


def delete_photos(db: Session, job: AiMeasurementJob) -> None:
    if job.status in (JobStatus.PENDING, JobStatus.PROCESSING):
        raise Conflict("Wait for the analysis to finish.")
    for file_id in (job.front_file_id, job.side_file_id):
        record = db.get(StoredFile, file_id) if file_id else None
        if record and not record.deleted_at:
            remove(db, record)
    job.front_file_id = job.side_file_id = None
    db.commit()
