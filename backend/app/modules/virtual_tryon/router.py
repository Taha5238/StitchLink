import uuid
from datetime import datetime

from fastapi import APIRouter, Depends
from pydantic import Field
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.crud import register_crud
from app.core.database import get_db
from app.core.dependencies import current_customer, current_user
from app.core.http import Data, Message, Page, PageParams, Schema, get_or_404, paginate
from app.core.ratelimit import rate_limit
from app.modules.ai_measurements.models import JobStatus
from app.modules.customers.models import Customer
from app.modules.virtual_tryon import service
from app.modules.virtual_tryon.models import TryOnJob, TryOnOutfit
from app.workers.celery_app import enqueue

router = APIRouter(prefix="/ai/tryon", tags=["Virtual Try-On"])
admin = APIRouter(prefix="/admin/ai", tags=["Admin: AI"])


class OutfitIn(Schema):
    name: str = Field(min_length=2, max_length=120)
    category: str = Field(pattern=r"^[a-z_]+$", max_length=30)
    image_file_id: uuid.UUID
    fabric: str = Field("", max_length=80)
    colors: str = Field("", max_length=120)
    work: str = Field("", max_length=80)
    style: str = Field("", max_length=120)
    is_active: bool = True


class OutfitOut(OutfitIn):
    id: uuid.UUID


class JobIn(Schema):
    person_file_id: uuid.UUID
    outfit_id: uuid.UUID | None = None
    garment_file_id: uuid.UUID | None = None
    consent: bool


class JobOut(Schema):
    id: uuid.UUID
    status: JobStatus
    progress: int
    person_file_id: uuid.UUID | None
    garment_file_id: uuid.UUID
    outfit_id: uuid.UUID | None
    result_file_id: uuid.UUID | None
    error: str | None
    is_saved: bool
    is_demo: bool = False
    created_at: datetime
    completed_at: datetime | None


class SaveIn(Schema):
    saved: bool


def _out(job: TryOnJob) -> JobOut:
    out = JobOut.model_validate(job)
    out.is_demo = job.provider == "mock"
    return out


@router.get("/outfits", response_model=Page[OutfitOut])
def outfits(
    category: str | None = None,
    params: PageParams = Depends(),
    _=Depends(current_user),
    db: Session = Depends(get_db),
):
    stmt = select(TryOnOutfit).where(TryOnOutfit.is_active)
    if category:
        stmt = stmt.where(TryOnOutfit.category == category)
    return paginate(db, stmt, params, default_sort=TryOnOutfit.created_at.desc())


@router.get("/outfits/{outfit_id}", response_model=Data[OutfitOut])
def outfit(outfit_id: uuid.UUID, _=Depends(current_user), db: Session = Depends(get_db)):
    return {"data": get_or_404(db, TryOnOutfit, outfit_id, "Outfit")}


@router.post("/jobs", status_code=202, response_model=Data[JobOut], dependencies=[rate_limit("tryon", 10, 600)])
def create(body: JobIn, customer: Customer = Depends(current_customer), db: Session = Depends(get_db)):
    job = service.create_job(db, customer, body.person_file_id, body.outfit_id, body.garment_file_id, body.consent)
    enqueue("process_tryon", str(job.id))
    db.refresh(job)
    return {"data": _out(job)}


@router.get("/jobs", response_model=Page[JobOut])
def jobs(
    saved: bool | None = None,
    params: PageParams = Depends(),
    customer: Customer = Depends(current_customer),
    db: Session = Depends(get_db),
):
    stmt = select(TryOnJob).where(TryOnJob.customer_id == customer.id, TryOnJob.deleted_at.is_(None))
    if saved is not None:
        stmt = stmt.where(TryOnJob.is_saved == saved)
    page = paginate(db, stmt, params, default_sort=TryOnJob.created_at.desc())
    page["data"] = [_out(j) for j in page["data"]]
    return page


@router.get("/jobs/{job_id}", response_model=Data[JobOut])
def job(job_id: uuid.UUID, customer: Customer = Depends(current_customer), db: Session = Depends(get_db)):
    return {"data": _out(service.get_job(db, customer, job_id))}


@router.post("/jobs/{job_id}/retry", response_model=Data[JobOut])
def retry(job_id: uuid.UUID, customer: Customer = Depends(current_customer), db: Session = Depends(get_db)):
    row = service.get_job(db, customer, job_id)
    service.retry(db, row)
    enqueue("process_tryon", str(row.id))
    db.refresh(row)
    return {"data": _out(row)}


@router.put("/jobs/{job_id}/saved", response_model=Data[JobOut])
def save(
    job_id: uuid.UUID,
    body: SaveIn,
    customer: Customer = Depends(current_customer),
    db: Session = Depends(get_db),
):
    row = service.get_job(db, customer, job_id)
    row.is_saved = body.saved
    db.commit()
    return {"data": _out(row)}


@router.delete("/jobs/{job_id}", response_model=Data[Message])
def delete(job_id: uuid.UUID, customer: Customer = Depends(current_customer), db: Session = Depends(get_db)):
    service.delete_job(db, service.get_job(db, customer, job_id))
    return {"data": {"message": "Try-on deleted."}}


register_crud(
    admin,
    "/tryon-outfits",
    TryOnOutfit,
    OutfitIn,
    OutfitOut,
    "ai",
    search=(TryOnOutfit.name,),
    filters=("category",),
)
