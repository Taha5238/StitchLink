"""Measurement profiles: versioned, validated, stored in centimetres."""

import uuid
from decimal import ROUND_HALF_UP, Decimal

from sqlalchemy import func, select, update
from sqlalchemy.orm import Session

from app.core.database import utcnow
from app.core.errors import Forbidden, Invalid, NotFound
from app.modules.catalog.models import GarmentType
from app.modules.customers.models import Customer
from app.modules.measurements.models import (
    MeasurementProfile,
    MeasurementSource,
    MeasurementValue,
    MeasurementVersion,
    Unit,
)
from app.modules.orders.models import Order, OrderItem, OrderMeasurement, OrderStatus

CM_PER_INCH = Decimal("2.54")
CENT = Decimal("0.01")
MAX_PROFILES = 50


def to_cm(value: Decimal, unit: Unit) -> Decimal:
    return (value * CM_PER_INCH if unit == Unit.INCH else value).quantize(CENT, ROUND_HALF_UP)


def from_cm(value: Decimal, unit: Unit) -> Decimal:
    if unit == Unit.INCH:
        return (value / CM_PER_INCH).quantize(Decimal("0.1"), ROUND_HALF_UP)
    return value.quantize(Decimal("0.1"), ROUND_HALF_UP)


def validate_values(
    garment: GarmentType, values: dict[str, Decimal], unit: Unit, *, partial: bool = False
) -> list[tuple[uuid.UUID, Decimal]]:
    """Check codes, required fields and plausible ranges; returns (field_id, centimetres)."""
    fields = {link.field.code: link for link in garment.fields}
    errors = [{"field": c, "message": "Not a measurement of this garment."} for c in values if c not in fields]
    result = []
    for code, link in fields.items():
        if code not in values:
            if link.required and not partial:
                errors.append({"field": code, "message": f"{link.field.label} is required."})
            continue
        cm = to_cm(values[code], unit)
        low, high = link.field.min_cm, link.field.max_cm
        if not low <= cm <= high:
            errors.append(
                {
                    "field": code,
                    "message": f"{link.field.label} should be between {from_cm(low, unit)} and "
                    f"{from_cm(high, unit)} {unit.value}.",
                }
            )
        result.append((link.field_id, cm))
    if errors:
        raise Invalid("Please check your measurements.", code="invalid_measurements", details=errors)
    if not result:
        raise Invalid("Enter at least one measurement.")
    return result


def get_profile(db: Session, customer_id: uuid.UUID, profile_id: uuid.UUID) -> MeasurementProfile:
    profile = db.get(MeasurementProfile, profile_id)
    if profile is None or profile.deleted_at or profile.customer_id != customer_id:
        raise NotFound("Measurement profile was not found.")
    return profile


def latest(profile: MeasurementProfile, *, approved: bool = True) -> MeasurementVersion | None:
    return next((v for v in profile.versions if v.approved_at or not approved), None)


def add_version(
    db: Session,
    profile: MeasurementProfile,
    values: dict[str, Decimal],
    unit: Unit,
    source: MeasurementSource,
    created_by: uuid.UUID,
    *,
    notes: str | None = None,
    approved: bool = True,
    ai_job_id: uuid.UUID | None = None,
) -> MeasurementVersion:
    """Create the next immutable version. The caller commits."""
    pairs = validate_values(profile.garment_type, values, unit)
    db.execute(select(MeasurementProfile.id).where(MeasurementProfile.id == profile.id).with_for_update())
    number = db.scalar(
        select(func.coalesce(func.max(MeasurementVersion.number), 0)).where(
            MeasurementVersion.profile_id == profile.id
        )
    )
    version = MeasurementVersion(
        profile=profile,
        number=number + 1,
        source=source,
        notes=notes,
        created_by=created_by,
        ai_job_id=ai_job_id,
        approved_at=utcnow() if approved else None,
        values=[MeasurementValue(field_id=field_id, value_cm=cm) for field_id, cm in pairs],
    )
    db.add(version)
    profile.updated_at = utcnow()
    db.flush()
    db.expire(profile, ["versions"])
    return version


def create_profile(
    db: Session,
    customer: Customer,
    name: str,
    garment_type_id: uuid.UUID,
    unit: Unit,
    is_default: bool,
) -> MeasurementProfile:
    garment = db.get(GarmentType, garment_type_id)
    if garment is None or not garment.is_active:
        raise Invalid("Choose a garment category.")
    count = db.scalar(
        select(func.count())
        .select_from(MeasurementProfile)
        .where(MeasurementProfile.customer_id == customer.id, MeasurementProfile.deleted_at.is_(None))
    )
    if count >= MAX_PROFILES:
        raise Invalid(f"You can keep up to {MAX_PROFILES} measurement profiles.")
    profile = MeasurementProfile(
        customer_id=customer.id, garment_type=garment, name=name, unit=unit, is_default=False
    )
    db.add(profile)
    db.flush()
    if is_default or count == 0:
        make_default(db, profile)
    return profile


def make_default(db: Session, profile: MeasurementProfile) -> None:
    db.execute(
        update(MeasurementProfile)
        .where(MeasurementProfile.customer_id == profile.customer_id, MeasurementProfile.id != profile.id)
        .values(is_default=False)
    )
    profile.is_default = True


def compare(profile: MeasurementProfile, first: int, second: int, unit: Unit) -> list[dict]:
    versions = {v.number: v for v in profile.versions}
    if first not in versions or second not in versions:
        raise NotFound("Version was not found.")
    a = {v.field.code: v for v in versions[first].values}
    b = {v.field.code: v for v in versions[second].values}
    rows = []
    for code in sorted(a | b, key=lambda c: (a.get(c) or b[c]).field.sort_order):
        old = from_cm(a[code].value_cm, unit) if code in a else None
        new = from_cm(b[code].value_cm, unit) if code in b else None
        rows.append(
            {
                "code": code,
                "label": (a.get(code) or b[code]).field.label,
                "first": old,
                "second": new,
                "difference": None if old is None or new is None else new - old,
            }
        )
    return rows


def orders_using(db: Session, profile: MeasurementProfile) -> list[Order]:
    return list(
        db.scalars(
            select(Order)
            .join(OrderItem, OrderItem.order_id == Order.id)
            .join(OrderMeasurement, OrderMeasurement.item_id == OrderItem.id)
            .join(MeasurementVersion, MeasurementVersion.id == OrderMeasurement.version_id)
            .where(MeasurementVersion.profile_id == profile.id, Order.status != OrderStatus.CANCELLED)
            .order_by(Order.created_at.desc())
        ).unique()
    )


def tailor_may_view(db: Session, workshop_id: uuid.UUID, profile: MeasurementProfile) -> bool:
    """A tailor sees a profile only while it is attached to an order assigned to the workshop."""
    return any(o.workshop_id == workshop_id for o in orders_using(db, profile))


def require_tailor_access(db: Session, workshop_id: uuid.UUID, profile_id: uuid.UUID) -> MeasurementProfile:
    profile = db.get(MeasurementProfile, profile_id)
    if profile is None or not tailor_may_view(db, workshop_id, profile):
        raise Forbidden("This measurement profile is not part of your orders.")
    return profile
