"""Customer self service: profile, address book, favourites and saved designs."""

import uuid
from datetime import datetime
from decimal import Decimal

from fastapi import APIRouter, Depends
from pydantic import Field, field_validator
from sqlalchemy import func, select, update
from sqlalchemy.orm import Session

from app.core.database import get_db, utcnow
from app.core.dependencies import current_customer
from app.core.errors import Conflict, Invalid, NotFound
from app.core.http import Data, Message, Schema, apply_changes
from app.modules.ai_consultation.models import AiDesign
from app.modules.authentication.schemas import normalize_phone
from app.modules.customers.models import (
    AddressLabel,
    Customer,
    CustomerAddress,
    FavoriteWorkshop,
    FitPreference,
    SavedDesign,
)
from app.modules.orders.models import Order, OrderStatus
from app.modules.production.models import Fitting, Revision
from app.modules.tailors import service as tailors
from app.modules.tailors.schemas import WorkshopCard
from app.modules.virtual_tryon.models import TryOnJob

router = APIRouter(prefix="/customers/me", tags=["Customers"])
MAX_ADDRESSES = 20


class CustomerOut(Schema):
    id: uuid.UUID
    code: str
    full_name: str
    preferred_fit: FitPreference
    notes: str | None
    orders: int
    fittings: int
    revisions: int
    addresses: int


class CustomerPatch(Schema):
    preferred_fit: FitPreference | None = None
    notes: str | None = Field(None, max_length=500)


class AddressIn(Schema):
    label: AddressLabel = AddressLabel.HOME
    title: str = Field(min_length=1, max_length=60)
    recipient_name: str = Field(min_length=2, max_length=120)
    phone: str
    line1: str = Field(min_length=3, max_length=200)
    area: str = Field(min_length=2, max_length=100)
    city: str = Field(min_length=2, max_length=80)
    landmark: str | None = Field(None, max_length=120)
    instructions: str | None = Field(None, max_length=200)
    latitude: Decimal | None = Field(None, ge=-90, le=90, decimal_places=6)
    longitude: Decimal | None = Field(None, ge=-180, le=180, decimal_places=6)
    is_default: bool = False

    _phone = field_validator("phone")(lambda cls, v: normalize_phone(v))


class AddressOut(AddressIn):
    id: uuid.UUID


class SavedIn(Schema):
    title: str = Field(min_length=1, max_length=120)
    ai_design_id: uuid.UUID | None = None
    tryon_job_id: uuid.UUID | None = None


class SavedOut(Schema):
    id: uuid.UUID
    title: str
    image_file_id: uuid.UUID | None
    ai_design_id: uuid.UUID | None
    tryon_job_id: uuid.UUID | None
    created_at: datetime


@router.get("", response_model=Data[CustomerOut])
def me(customer: Customer = Depends(current_customer), db: Session = Depends(get_db)):
    def count(model, *where) -> int:
        return db.scalar(select(func.count()).select_from(model).where(*where))

    own_orders = select(Order.id).where(Order.customer_id == customer.id)
    return {
        "data": CustomerOut(
            id=customer.id,
            code=customer.code,
            full_name=customer.user.full_name,
            preferred_fit=customer.preferred_fit,
            notes=customer.notes,
            orders=count(Order, Order.customer_id == customer.id, Order.status != OrderStatus.CANCELLED),
            fittings=count(Fitting, Fitting.order_id.in_(own_orders)),
            revisions=count(Revision, Revision.order_id.in_(own_orders)),
            addresses=count(
                CustomerAddress, CustomerAddress.customer_id == customer.id, CustomerAddress.deleted_at.is_(None)
            ),
        )
    }


@router.patch("", response_model=Data[CustomerOut])
def update_me(body: CustomerPatch, customer: Customer = Depends(current_customer), db: Session = Depends(get_db)):
    if "preferred_fit" in body.model_fields_set and body.preferred_fit is None:
        raise Invalid("Preferred fit cannot be empty.")
    apply_changes(customer, body)
    db.commit()
    return me(customer, db)


# ---------------------------------------------------------------- addresses


def _addresses(db: Session, customer: Customer) -> list[CustomerAddress]:
    return list(
        db.scalars(
            select(CustomerAddress)
            .where(CustomerAddress.customer_id == customer.id, CustomerAddress.deleted_at.is_(None))
            .order_by(CustomerAddress.is_default.desc(), CustomerAddress.created_at)
        )
    )


def _address(db: Session, customer: Customer, address_id: uuid.UUID) -> CustomerAddress:
    row = db.get(CustomerAddress, address_id)
    if row is None or row.customer_id != customer.id or row.deleted_at:
        raise NotFound("Address was not found.")
    return row


def _make_default(db: Session, row: CustomerAddress) -> None:
    db.execute(
        update(CustomerAddress)
        .where(CustomerAddress.customer_id == row.customer_id, CustomerAddress.id != row.id)
        .values(is_default=False)
    )
    row.is_default = True


@router.get("/addresses", response_model=Data[list[AddressOut]])
def addresses(customer: Customer = Depends(current_customer), db: Session = Depends(get_db)):
    return {"data": _addresses(db, customer)}


@router.post("/addresses", status_code=201, response_model=Data[AddressOut])
def add_address(body: AddressIn, customer: Customer = Depends(current_customer), db: Session = Depends(get_db)):
    existing = _addresses(db, customer)
    if len(existing) >= MAX_ADDRESSES:
        raise Conflict(f"You can save up to {MAX_ADDRESSES} addresses.")
    row = CustomerAddress(customer_id=customer.id, **body.model_dump(exclude={"is_default"}), is_default=False)
    db.add(row)
    db.flush()
    if body.is_default or not existing:
        _make_default(db, row)
    db.commit()
    return {"data": row}


@router.put("/addresses/{address_id}", response_model=Data[AddressOut])
def edit_address(
    address_id: uuid.UUID,
    body: AddressIn,
    customer: Customer = Depends(current_customer),
    db: Session = Depends(get_db),
):
    row = _address(db, customer, address_id)
    in_use = db.scalar(
        select(Order.id)
        .where(
            Order.status.not_in((OrderStatus.COMPLETED, OrderStatus.CANCELLED)),
            (Order.pickup_address_id == row.id) | (Order.delivery_address_id == row.id),
        )
        .limit(1)
    )
    moved = (row.line1, row.area, row.city) != (body.line1, body.area, body.city)
    if in_use and moved:
        raise Conflict(
            "An active order uses this address. Add a new address and reschedule that order instead.",
            code="address_in_use",
        )
    for key, value in body.model_dump(exclude={"is_default"}).items():
        setattr(row, key, value)
    if body.is_default:
        _make_default(db, row)
    db.commit()
    return {"data": row}


@router.post("/addresses/{address_id}/default", response_model=Data[Message])
def default_address(
    address_id: uuid.UUID, customer: Customer = Depends(current_customer), db: Session = Depends(get_db)
):
    _make_default(db, _address(db, customer, address_id))
    db.commit()
    return {"data": {"message": "Default address updated."}}


@router.delete("/addresses/{address_id}", response_model=Data[Message])
def delete_address(
    address_id: uuid.UUID, customer: Customer = Depends(current_customer), db: Session = Depends(get_db)
):
    row = _address(db, customer, address_id)
    was_default = row.is_default
    # Soft delete: existing orders keep their route.
    row.deleted_at, row.is_default = utcnow(), False
    db.flush()
    remaining = _addresses(db, customer)
    if was_default and remaining:
        _make_default(db, remaining[0])
    db.commit()
    return {"data": {"message": "Address deleted."}}


# ---------------------------------------------------------------- favourites & designs


@router.get("/favorites", response_model=Data[list[WorkshopCard]])
def favorites(
    lat: float | None = None,
    lng: float | None = None,
    customer: Customer = Depends(current_customer),
    db: Session = Depends(get_db),
):
    ids = tailors.favorites_of(db, customer.id)
    stmt = tailors.public_query().where(tailors.Workshop.id.in_(ids))
    return {"data": [tailors.card(w, ids, lat, lng) for w in db.scalars(stmt).unique()]}


@router.put("/favorites/{workshop_id}", response_model=Data[Message])
def add_favorite(
    workshop_id: uuid.UUID, customer: Customer = Depends(current_customer), db: Session = Depends(get_db)
):
    tailors.public_workshop(db, workshop_id)
    if workshop_id not in tailors.favorites_of(db, customer.id):
        db.add(FavoriteWorkshop(customer_id=customer.id, workshop_id=workshop_id))
        db.commit()
    return {"data": {"message": "Added to favourites."}}


@router.delete("/favorites/{workshop_id}", response_model=Data[Message])
def remove_favorite(
    workshop_id: uuid.UUID, customer: Customer = Depends(current_customer), db: Session = Depends(get_db)
):
    row = db.scalar(
        select(FavoriteWorkshop).where(
            FavoriteWorkshop.customer_id == customer.id, FavoriteWorkshop.workshop_id == workshop_id
        )
    )
    if row:
        db.delete(row)
        db.commit()
    return {"data": {"message": "Removed from favourites."}}


@router.get("/designs", response_model=Data[list[SavedOut]])
def saved_designs(customer: Customer = Depends(current_customer), db: Session = Depends(get_db)):
    stmt = select(SavedDesign).where(SavedDesign.customer_id == customer.id)
    return {"data": list(db.scalars(stmt.order_by(SavedDesign.created_at.desc())))}


@router.post("/designs", status_code=201, response_model=Data[SavedOut])
def save_design(body: SavedIn, customer: Customer = Depends(current_customer), db: Session = Depends(get_db)):
    if bool(body.ai_design_id) == bool(body.tryon_job_id):
        raise Invalid("Save either an AI design or a try-on look.")
    if body.ai_design_id:
        source = db.get(AiDesign, body.ai_design_id)
        image = source.image_file_id if source else None
    else:
        source = db.get(TryOnJob, body.tryon_job_id)
        if source and (source.deleted_at or not source.result_file_id):
            source = None
        image = source.result_file_id if source else None
    if source is None or source.customer_id != customer.id:
        raise NotFound("Design was not found.")
    existing = db.scalar(
        select(SavedDesign).where(
            SavedDesign.customer_id == customer.id,
            SavedDesign.ai_design_id == body.ai_design_id,
            SavedDesign.tryon_job_id == body.tryon_job_id,
        )
    )
    row = existing or SavedDesign(customer_id=customer.id, **body.model_dump(), image_file_id=image)
    db.add(row)
    if body.tryon_job_id:
        source.is_saved = True
    db.commit()
    return {"data": row}


@router.delete("/designs/{design_id}", response_model=Data[Message])
def delete_design(
    design_id: uuid.UUID, customer: Customer = Depends(current_customer), db: Session = Depends(get_db)
):
    row = db.get(SavedDesign, design_id)
    if row is None or row.customer_id != customer.id:
        raise NotFound("Design was not found.")
    if row.tryon_job_id:
        job = db.get(TryOnJob, row.tryon_job_id)
        job.is_saved = False
    db.delete(row)
    db.commit()
    return {"data": {"message": "Removed."}}
