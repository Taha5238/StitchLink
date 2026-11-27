import uuid
from datetime import datetime
from decimal import Decimal

from fastapi import APIRouter, Depends
from pydantic import Field
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.database import get_db, utcnow
from app.core.dependencies import current_customer, verified_workshop
from app.core.errors import Conflict, Invalid, NotFound
from app.core.http import Data, Message, Schema
from app.modules.customers.models import Customer
from app.modules.measurements import service
from app.modules.measurements.models import (
    MeasurementProfile,
    MeasurementSource,
    MeasurementVersion,
    Unit,
)
from app.modules.orders.models import Order, OrderItem, OrderMeasurement
from app.modules.tailors.models import Workshop

router = APIRouter(prefix="/measurements", tags=["Measurements"])
Values = Field(min_length=1, max_length=40)


class VersionIn(Schema):
    values: dict[str, Decimal] = Values
    unit: Unit = Unit.INCH
    notes: str | None = Field(None, max_length=500)


class ProfileIn(Schema):
    name: str = Field(min_length=1, max_length=80)
    garment_type_id: uuid.UUID
    unit: Unit = Unit.INCH
    is_default: bool = False
    values: dict[str, Decimal] | None = Field(None, max_length=40)
    notes: str | None = Field(None, max_length=500)


class ProfilePatch(Schema):
    name: str | None = Field(None, min_length=1, max_length=80)
    unit: Unit | None = None
    is_default: bool | None = None


class ValueOut(Schema):
    code: str
    label: str
    section: str
    value: Decimal


class VersionOut(Schema):
    id: uuid.UUID
    number: int
    source: MeasurementSource
    notes: str | None
    approved: bool
    tailor_confirmed_at: datetime | None
    created_at: datetime
    unit: Unit
    values: list[ValueOut]
    changed: list[str] = []


class ProfileOut(Schema):
    id: uuid.UUID
    name: str
    garment_type_id: uuid.UUID
    garment_name: str
    unit: Unit
    is_default: bool
    updated_at: datetime
    current: VersionOut | None


class ProfileDetail(ProfileOut):
    versions: list[VersionOut]


class UsedIn(Schema):
    order_id: uuid.UUID
    code: str
    status: str
    created_at: datetime


def version_out(version: MeasurementVersion, unit: Unit, previous: MeasurementVersion | None = None) -> VersionOut:
    rows = sorted(version.values, key=lambda v: v.field.sort_order)
    changed = []
    if previous:
        old = {v.field_id: v.value_cm for v in previous.values}
        changed = [v.field.label for v in rows if old.get(v.field_id) != v.value_cm]
    return VersionOut(
        id=version.id,
        number=version.number,
        source=version.source,
        notes=version.notes,
        approved=version.approved_at is not None,
        tailor_confirmed_at=version.tailor_confirmed_at,
        created_at=version.created_at,
        unit=unit,
        values=[
            ValueOut(
                code=v.field.code,
                label=v.field.label,
                section=v.field.section,
                value=service.from_cm(v.value_cm, unit),
            )
            for v in rows
        ],
        changed=changed,
    )


def profile_out(profile: MeasurementProfile, unit: Unit | None = None, detail: bool = False):
    unit = unit or profile.unit
    current = service.latest(profile)
    data = dict(
        id=profile.id,
        name=profile.name,
        garment_type_id=profile.garment_type_id,
        garment_name=profile.garment_type.name,
        unit=unit,
        is_default=profile.is_default,
        updated_at=profile.updated_at,
        current=version_out(current, unit) if current else None,
    )
    if not detail:
        return ProfileOut(**data)
    ordered = sorted(profile.versions, key=lambda v: v.number, reverse=True)
    versions = [
        version_out(v, unit, ordered[i + 1] if i + 1 < len(ordered) else None) for i, v in enumerate(ordered)
    ]
    return ProfileDetail(**data, versions=versions)


@router.get("/profiles", response_model=Data[list[ProfileOut]])
def profiles(
    garment_type_id: uuid.UUID | None = None,
    customer: Customer = Depends(current_customer),
    db: Session = Depends(get_db),
):
    stmt = select(MeasurementProfile).where(
        MeasurementProfile.customer_id == customer.id, MeasurementProfile.deleted_at.is_(None)
    )
    if garment_type_id:
        stmt = stmt.where(MeasurementProfile.garment_type_id == garment_type_id)
    rows = db.scalars(stmt.order_by(MeasurementProfile.updated_at.desc()))
    return {"data": [profile_out(p) for p in rows]}


@router.post("/profiles", status_code=201, response_model=Data[ProfileDetail])
def create(body: ProfileIn, customer: Customer = Depends(current_customer), db: Session = Depends(get_db)):
    profile = service.create_profile(db, customer, body.name, body.garment_type_id, body.unit, body.is_default)
    if body.values:
        service.add_version(
            db, profile, body.values, body.unit, MeasurementSource.MANUAL, customer.user_id, notes=body.notes
        )
    db.commit()
    return {"data": profile_out(profile, detail=True)}


@router.get("/profiles/{profile_id}", response_model=Data[ProfileDetail])
def read(
    profile_id: uuid.UUID,
    unit: Unit | None = None,
    customer: Customer = Depends(current_customer),
    db: Session = Depends(get_db),
):
    return {"data": profile_out(service.get_profile(db, customer.id, profile_id), unit, detail=True)}


@router.patch("/profiles/{profile_id}", response_model=Data[ProfileOut])
def edit(
    profile_id: uuid.UUID,
    body: ProfilePatch,
    customer: Customer = Depends(current_customer),
    db: Session = Depends(get_db),
):
    profile = service.get_profile(db, customer.id, profile_id)
    profile.name = body.name or profile.name
    profile.unit = body.unit or profile.unit
    if body.is_default:
        service.make_default(db, profile)
    db.commit()
    return {"data": profile_out(profile)}


@router.delete("/profiles/{profile_id}", response_model=Data[Message])
def delete(profile_id: uuid.UUID, customer: Customer = Depends(current_customer), db: Session = Depends(get_db)):
    profile = service.get_profile(db, customer.id, profile_id)
    # Soft delete: orders keep their measurement snapshot.
    profile.deleted_at, profile.is_default = utcnow(), False
    db.commit()
    return {"data": {"message": "Measurement profile deleted."}}


@router.post("/profiles/{profile_id}/versions", status_code=201, response_model=Data[ProfileDetail])
def new_version(
    profile_id: uuid.UUID,
    body: VersionIn,
    customer: Customer = Depends(current_customer),
    db: Session = Depends(get_db),
):
    profile = service.get_profile(db, customer.id, profile_id)
    service.add_version(
        db, profile, body.values, body.unit, MeasurementSource.MANUAL, customer.user_id, notes=body.notes
    )
    db.commit()
    return {"data": profile_out(profile, detail=True)}


@router.post("/profiles/{profile_id}/versions/{number}/approve", response_model=Data[ProfileDetail])
def approve(
    profile_id: uuid.UUID,
    number: int,
    customer: Customer = Depends(current_customer),
    db: Session = Depends(get_db),
):
    """Accept a version proposed by a tailor."""
    profile = service.get_profile(db, customer.id, profile_id)
    version = next((v for v in profile.versions if v.number == number), None)
    if version is None:
        raise NotFound("Version was not found.")
    if version.approved_at:
        raise Conflict("This version is already approved.")
    version.approved_at = utcnow()
    db.commit()
    return {"data": profile_out(profile, detail=True)}


@router.get("/profiles/{profile_id}/compare", response_model=Data[list[dict]])
def compare(
    profile_id: uuid.UUID,
    first: int,
    second: int,
    unit: Unit | None = None,
    customer: Customer = Depends(current_customer),
    db: Session = Depends(get_db),
):
    profile = service.get_profile(db, customer.id, profile_id)
    return {"data": service.compare(profile, first, second, unit or profile.unit)}


@router.get("/profiles/{profile_id}/orders", response_model=Data[list[UsedIn]])
def used_in(profile_id: uuid.UUID, customer: Customer = Depends(current_customer), db: Session = Depends(get_db)):
    profile = service.get_profile(db, customer.id, profile_id)
    return {
        "data": [
            UsedIn(order_id=o.id, code=o.code, status=o.status, created_at=o.created_at)
            for o in service.orders_using(db, profile)
        ]
    }


# ---------------------------------------------------------------- tailor


class TailorStats(Schema):
    customers: int
    profiles: int
    versions: int
    recent_updates: int


class TailorProfileOut(ProfileDetail):
    customer_id: uuid.UUID
    customer_name: str
    preferred_fit: str
    customer_notes: str | None


def _workshop_profile_ids(workshop_id: uuid.UUID):
    return (
        select(MeasurementVersion.profile_id)
        .join(OrderMeasurement, OrderMeasurement.version_id == MeasurementVersion.id)
        .join(OrderItem, OrderItem.id == OrderMeasurement.item_id)
        .join(Order, Order.id == OrderItem.order_id)
        .where(Order.workshop_id == workshop_id)
    )


def _tailor_view(db: Session, profile: MeasurementProfile, unit: Unit | None) -> TailorProfileOut:
    customer = db.get(Customer, profile.customer_id)
    return TailorProfileOut(
        **profile_out(profile, unit, detail=True).model_dump(),
        customer_id=customer.id,
        customer_name=customer.user.full_name,
        preferred_fit=customer.preferred_fit,
        customer_notes=customer.notes,
    )


@router.get("/workshop/stats", response_model=Data[TailorStats])
def workshop_stats(workshop: Workshop = Depends(verified_workshop), db: Session = Depends(get_db)):
    ids = _workshop_profile_ids(workshop.id)
    customers = db.scalar(select(func.count(Order.customer_id.distinct())).where(Order.workshop_id == workshop.id))
    profiles_count = db.scalar(
        select(func.count()).select_from(MeasurementProfile).where(MeasurementProfile.id.in_(ids))
    )
    versions = db.scalar(
        select(func.count()).select_from(MeasurementVersion).where(MeasurementVersion.profile_id.in_(ids))
    )
    recent = db.scalar(
        select(func.count())
        .select_from(MeasurementVersion)
        .where(
            MeasurementVersion.profile_id.in_(ids),
            MeasurementVersion.created_at >= func.now() - func.make_interval(0, 0, 0, 30),
        )
    )
    return {
        "data": TailorStats(customers=customers, profiles=profiles_count, versions=versions, recent_updates=recent)
    }


@router.get("/workshop/profiles", response_model=Data[list[TailorProfileOut]])
def workshop_profiles(
    customer_id: uuid.UUID | None = None,
    workshop: Workshop = Depends(verified_workshop),
    db: Session = Depends(get_db),
):
    stmt = select(MeasurementProfile).where(MeasurementProfile.id.in_(_workshop_profile_ids(workshop.id)))
    if customer_id:
        stmt = stmt.where(MeasurementProfile.customer_id == customer_id)
    rows = db.scalars(stmt.order_by(MeasurementProfile.updated_at.desc()).limit(100))
    return {"data": [_tailor_view(db, p, None) for p in rows]}


@router.get("/workshop/profiles/{profile_id}", response_model=Data[TailorProfileOut])
def workshop_profile(
    profile_id: uuid.UUID,
    unit: Unit | None = None,
    workshop: Workshop = Depends(verified_workshop),
    db: Session = Depends(get_db),
):
    return {"data": _tailor_view(db, service.require_tailor_access(db, workshop.id, profile_id), unit)}


@router.post("/workshop/profiles/{profile_id}/versions", status_code=201, response_model=Data[TailorProfileOut])
def tailor_version(
    profile_id: uuid.UUID,
    body: VersionIn,
    workshop: Workshop = Depends(verified_workshop),
    db: Session = Depends(get_db),
):
    """A tailor's correction is a proposal until the customer approves it."""
    profile = service.require_tailor_access(db, workshop.id, profile_id)
    version = service.add_version(
        db,
        profile,
        body.values,
        body.unit,
        MeasurementSource.TAILOR,
        workshop.tailor.user_id,
        notes=body.notes,
        approved=False,
    )
    version.tailor_confirmed_at, version.tailor_confirmed_by = utcnow(), workshop.tailor.user_id
    db.commit()
    return {"data": _tailor_view(db, profile, body.unit)}


@router.post("/workshop/versions/{version_id}/confirm", response_model=Data[Message])
def confirm(version_id: uuid.UUID, workshop: Workshop = Depends(verified_workshop), db: Session = Depends(get_db)):
    version = db.get(MeasurementVersion, version_id)
    if version is None:
        raise NotFound("Version was not found.")
    service.require_tailor_access(db, workshop.id, version.profile_id)
    if not version.approved_at:
        raise Invalid("The customer has not approved this version yet.")
    version.tailor_confirmed_at, version.tailor_confirmed_by = utcnow(), workshop.tailor.user_id
    db.commit()
    return {"data": {"message": "Measurements confirmed."}}
