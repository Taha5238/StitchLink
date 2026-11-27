import uuid
from datetime import datetime
from decimal import Decimal
from typing import Literal

from fastapi import APIRouter, Depends
from pydantic import Field
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.core.dependencies import current_customer
from app.core.http import Data, Message, Schema
from app.core.ratelimit import rate_limit
from app.modules.ai_measurements import service
from app.modules.ai_measurements.models import AiMeasurementJob, JobStatus
from app.modules.catalog.models import MeasurementField
from app.modules.customers.models import Customer
from app.modules.measurements.models import Unit
from app.modules.measurements.router import ProfileDetail, profile_out
from app.modules.measurements.service import from_cm
from app.workers.celery_app import enqueue

router = APIRouter(prefix="/ai/measurements", tags=["AI Measurement"])
DISCLAIMER = "These are AI estimates. Review them and let your tailor confirm before cutting."


class JobIn(Schema):
    garment_type_id: uuid.UUID
    height: Decimal = Field(gt=0, le=300)
    height_unit: Literal["cm", "ft"] = "cm"
    front_file_id: uuid.UUID
    side_file_id: uuid.UUID
    consent: bool


class SaveIn(Schema):
    name: str | None = Field(None, min_length=1, max_length=80)
    profile_id: uuid.UUID | None = None
    unit: Unit = Unit.INCH
    values: dict[str, Decimal] = Field(default_factory=dict, max_length=40)
    notes: str | None = Field(None, max_length=500)


class EstimateOut(Schema):
    code: str
    label: str
    value: Decimal
    confidence: float


class JobOut(Schema):
    id: uuid.UUID
    status: JobStatus
    garment_type_id: uuid.UUID
    height_cm: Decimal
    unit: Unit
    confidence: Decimal | None
    estimates: list[EstimateOut]
    warnings: list[str]
    failure_reasons: list[str]
    disclaimer: str
    created_at: datetime
    completed_at: datetime | None


def job_out(db: Session, job: AiMeasurementJob, unit: Unit) -> JobOut:
    fields = {f.code: f for f in db.scalars(select(MeasurementField))}
    estimates = sorted((job.estimates or {}).items(), key=lambda kv: fields[kv[0]].sort_order)
    return JobOut(
        id=job.id,
        status=job.status,
        garment_type_id=job.garment_type_id,
        height_cm=job.height_cm,
        unit=unit,
        confidence=job.confidence,
        warnings=job.warnings or [],
        failure_reasons=job.failure_reasons or [],
        disclaimer=DISCLAIMER,
        created_at=job.created_at,
        completed_at=job.completed_at,
        estimates=[
            EstimateOut(
                code=code,
                label=fields[code].label,
                value=from_cm(Decimal(str(e["value_cm"])), unit),
                confidence=e["confidence"],
            )
            for code, e in estimates
        ],
    )


@router.post("", status_code=202, response_model=Data[JobOut], dependencies=[rate_limit("ai-measure", 10, 600)])
def create(body: JobIn, customer: Customer = Depends(current_customer), db: Session = Depends(get_db)):
    job = service.create_job(
        db,
        customer,
        body.garment_type_id,
        body.height,
        body.height_unit,
        body.front_file_id,
        body.side_file_id,
        body.consent,
    )
    enqueue("process_measurement", str(job.id))
    db.refresh(job)
    return {"data": job_out(db, job, Unit.INCH)}


@router.get("/{job_id}", response_model=Data[JobOut])
def read(
    job_id: uuid.UUID,
    unit: Unit = Unit.INCH,
    customer: Customer = Depends(current_customer),
    db: Session = Depends(get_db),
):
    return {"data": job_out(db, service.get_job(db, customer, job_id), unit)}


@router.post("/{job_id}/save", status_code=201, response_model=Data[ProfileDetail])
def save(
    job_id: uuid.UUID,
    body: SaveIn,
    customer: Customer = Depends(current_customer),
    db: Session = Depends(get_db),
):
    job = service.get_job(db, customer, job_id)
    profile = service.save_result(
        db,
        customer,
        job,
        values=body.values,
        unit=body.unit,
        name=body.name,
        profile_id=body.profile_id,
        notes=body.notes,
    )
    return {"data": profile_out(profile, body.unit, detail=True)}


@router.delete("/{job_id}/photos", response_model=Data[Message])
def delete_photos(
    job_id: uuid.UUID, customer: Customer = Depends(current_customer), db: Session = Depends(get_db)
):
    service.delete_photos(db, service.get_job(db, customer, job_id))
    return {"data": {"message": "Your body photos were deleted."}}
