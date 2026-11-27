"""Admin management of customers, tailors and riders (the three account directories)."""

import uuid
from datetime import datetime, timedelta
from decimal import Decimal

from fastapi import APIRouter, Depends
from pydantic import EmailStr, Field, field_validator
from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session

from app.core.database import get_db, utcnow
from app.core.dependencies import require_permission
from app.core.errors import Conflict, Invalid, NotFound
from app.core.http import Data, Page, PageParams, Schema, get_or_404, like, paginate
from app.core.security import decrypt, hash_password, mask, new_token
from app.modules.analytics import performance
from app.modules.analytics.service import last_days
from app.modules.authentication.schemas import UserOut, normalize_phone
from app.modules.authentication.service import find_user, revoke_sessions
from app.modules.customers.models import Customer, CustomerAddress
from app.modules.customers.router import AddressOut
from app.modules.logistics.models import DeliveryTask, TaskStatus
from app.modules.measurements.models import MeasurementProfile
from app.modules.measurements.router import ProfileDetail, profile_out
from app.modules.orders.models import Order, OrderStatus, OrderStatusHistory
from app.modules.platform import audit
from app.modules.reviews.models import Review
from app.modules.reviews.service import summary as review_summary
from app.modules.riders import service as riders_service
from app.modules.riders.models import Rider
from app.modules.riders.schemas import RiderDetailsIn, RiderOut
from app.modules.tailors import service as tailors_service
from app.modules.tailors import verification
from app.modules.tailors.models import (
    PortfolioItem,
    Specialization,
    Tailor,
    VerificationDocument,
    VerificationStatus,
    Workshop,
    WorkshopSpecialization,
)
from app.modules.tailors.schemas import DocumentOut, PortfolioOut, TailorOut, WorkshopServiceIn
from app.modules.users import service as users
from app.modules.users.models import AccountType, User, UserStatus
from app.utils.dates import sql_local_date

customers = APIRouter(prefix="/admin/customers", tags=["Admin: Customers"])
tailors = APIRouter(prefix="/admin/tailors", tags=["Admin: Tailors"])
riders = APIRouter(prefix="/admin/riders", tags=["Admin: Riders"])


def P(code: str):
    return Depends(require_permission(code))


class AccountIn(Schema):
    full_name: str = Field(min_length=2, max_length=120)
    phone: str
    email: EmailStr | None = None

    _phone = field_validator("phone")(lambda cls, v: normalize_phone(v))


class AccountPatch(Schema):
    full_name: str | None = Field(None, min_length=2, max_length=120)
    phone: str | None = None
    email: EmailStr | None = None

    _phone = field_validator("phone")(lambda cls, v: normalize_phone(v) if v else None)


class StatusIn(Schema):
    status: UserStatus
    reason: str | None = Field(None, max_length=300)
    days: int | None = Field(None, ge=1, le=365)


class ReviewIn(Schema):
    approve: bool
    reason: str | None = Field(None, max_length=300)


class DocumentReviewIn(Schema):
    verified: bool
    note: str | None = Field(None, max_length=300)


class AccountRow(Schema):
    id: uuid.UUID
    user_id: uuid.UUID
    code: str
    full_name: str
    phone: str | None
    email: str | None
    status: UserStatus
    avatar_file_id: uuid.UUID | None
    joined_at: datetime


class CustomerRow(AccountRow):
    total_orders: int
    total_spent: Decimal


class TailorRow(AccountRow):
    verification_status: VerificationStatus
    workshop_id: uuid.UUID | None
    workshop_name: str | None
    area: str | None
    specializations: list[Specialization]
    orders: int
    active_orders: int
    weekly_capacity: int | None
    rating: Decimal
    submitted_at: datetime | None


class RiderRow(AccountRow):
    verification_status: VerificationStatus
    vehicle: str | None
    vehicle_number: str | None
    is_online: bool
    current_task: str | None
    completed_tasks: int
    rating: Decimal
    submitted_at: datetime | None


def _account(profile, user: User) -> dict:
    return {
        "id": profile.id,
        "user_id": user.id,
        "code": profile.code,
        "full_name": user.full_name,
        "phone": user.phone,
        "email": user.email,
        "status": user.status,
        "avatar_file_id": user.avatar_file_id,
        "joined_at": user.created_at,
    }


def _search(stmt, model, q: str | None, *extra):
    if q:
        term = like(q)
        stmt = stmt.where(
            or_(
                User.full_name.ilike(term),
                User.phone.ilike(term),
                User.email.ilike(term),
                model.code.ilike(term),
                *[column.ilike(term) for column in extra],
            )
        )
    return stmt


def _directory(db: Session, model, stmt, params: PageParams, build) -> dict:
    page = paginate(
        db,
        stmt,
        params,
        {"name": User.full_name, "joined_at": User.created_at, "code": model.code},
        User.created_at.desc(),
    )
    page["data"] = [build(db, row) for row in page["data"]]
    return page


def _stats(db: Session, model, account_type: AccountType, days: int) -> dict:
    period = last_days(days)
    base = (User.account_type == account_type, User.status != UserStatus.DELETED)

    def count(*where) -> int:
        return db.scalar(select(func.count()).select_from(User).where(*base, *where))

    day = sql_local_date(User.created_at)
    trend = db.execute(
        select(day, func.count()).where(*base, period.covers(User.created_at)).group_by(day).order_by(day)
    ).all()
    stats = {
        "total": count(),
        "new": count(period.covers(User.created_at)),
        "active": count(User.status == UserStatus.ACTIVE),
        "inactive": count(User.status.in_((UserStatus.PENDING, UserStatus.DEACTIVATED))),
        "suspended": count(User.status == UserStatus.SUSPENDED),
        "trend": [{"date": d, "count": n} for d, n in trend],
    }
    if model is not Customer:
        verification_counts = dict(
            db.execute(select(model.verification_status, func.count()).group_by(model.verification_status)).all()
        )
        stats["verification"] = {s.value: verification_counts.get(s, 0) for s in VerificationStatus}
    return stats


def _create_account(db: Session, actor: User, kind: AccountType, body: AccountIn, module: str) -> User:
    if find_user(db, kind, body.phone) or (body.email and find_user(db, kind, body.email.lower())):
        raise Conflict("An account with this phone or email already exists.")
    # The owner sets a password through "Forgot password" using this phone number.
    user = User(
        account_type=kind,
        status=UserStatus.ACTIVE,
        full_name=body.full_name,
        phone=body.phone,
        email=body.email.lower() if body.email else None,
        password_hash=hash_password(new_token(32)),
    )
    db.add(user)
    db.flush()
    users.create_profile(db, user)
    audit.record(db, actor, "create", module, f"Created {kind.value} {user.full_name}", user)
    db.commit()
    return user


def _edit_account(db: Session, actor: User, user: User, body: AccountPatch, module: str) -> None:
    changes = body.model_dump(exclude_unset=True)
    if "full_name" in changes and not changes["full_name"]:
        raise Invalid("The name cannot be empty.")
    if changes.get("email"):
        changes["email"] = changes["email"].lower()
    phone = changes.get("phone", user.phone)
    email = changes.get("email", user.email)
    if not phone and not email:
        raise Invalid("Keep a phone number or an email address.")
    for field_name in ("phone", "email"):
        value = changes.get(field_name)
        if value and value != getattr(user, field_name):
            other = find_user(db, user.account_type, value)
            if other and other.id != user.id:
                raise Conflict(f"Another account already uses this {field_name}.")
            setattr(user, f"{field_name}_verified_at", None)
            revoke_sessions(db, user.id)
    for key, value in changes.items():
        setattr(user, key, value)
    audit.record(db, actor, "update", module, f"Edited {user.full_name}", user, changes)
    db.commit()


def _change_status(db: Session, actor: User, user: User, body: StatusIn, module: str) -> None:
    until = utcnow() + timedelta(days=body.days) if body.days and body.status == UserStatus.SUSPENDED else None
    users.set_status(db, actor, user, body.status, body.reason, until, module)
    db.commit()


# ---------------------------------------------------------------- customers


def _customer_row(db: Session, customer: Customer) -> CustomerRow:
    total, spent = db.execute(
        select(func.count(), func.coalesce(func.sum(Order.total), 0)).where(
            Order.customer_id == customer.id, Order.status != OrderStatus.CANCELLED
        )
    ).one()
    return CustomerRow(**_account(customer, customer.user), total_orders=total, total_spent=spent)


def _customer(db: Session, customer_id: uuid.UUID) -> Customer:
    return get_or_404(db, Customer, customer_id, "Customer")


@customers.get("/stats", response_model=Data[dict])
def customer_stats(days: int = 30, _: User = P("customers:read"), db: Session = Depends(get_db)):
    stats = _stats(db, Customer, AccountType.CUSTOMER, days)
    average, count = db.execute(select(func.avg(Review.rating), func.count()).where(~Review.is_hidden)).one()
    stats["average_rating"] = None if average is None else round(float(average), 1)
    stats["review_count"] = count
    return {"data": stats}


@customers.get("", response_model=Page[CustomerRow])
def list_customers(
    status: UserStatus | None = None,
    params: PageParams = Depends(),
    _: User = P("customers:read"),
    db: Session = Depends(get_db),
):
    stmt = select(Customer).join(User, User.id == Customer.user_id).where(User.status != UserStatus.DELETED)
    if status:
        stmt = stmt.where(User.status == status)
    return _directory(db, Customer, _search(stmt, Customer, params.q), params, _customer_row)


@customers.post("", status_code=201, response_model=Data[CustomerRow])
def create_customer(body: AccountIn, actor: User = P("customers:write"), db: Session = Depends(get_db)):
    user = _create_account(db, actor, AccountType.CUSTOMER, body, "customers")
    return {"data": _customer_row(db, db.query(Customer).filter_by(user_id=user.id).one())}


@customers.get("/{customer_id}", response_model=Data[dict])
def customer_detail(customer_id: uuid.UUID, _: User = P("customers:read"), db: Session = Depends(get_db)):
    customer = _customer(db, customer_id)
    addresses = db.scalars(
        select(CustomerAddress).where(
            CustomerAddress.customer_id == customer.id, CustomerAddress.deleted_at.is_(None)
        )
    )
    average = db.scalar(select(func.avg(Review.rating)).where(Review.author_id == customer.user_id))
    return {
        "data": {
            "customer": _customer_row(db, customer),
            "user": UserOut.of(customer.user),
            "preferred_fit": customer.preferred_fit,
            "suspended_reason": customer.user.suspended_reason,
            "average_rating": None if average is None else round(float(average), 1),
            "addresses": [AddressOut.model_validate(a) for a in addresses],
        }
    }


@customers.patch("/{customer_id}", response_model=Data[CustomerRow])
def edit_customer(
    customer_id: uuid.UUID,
    body: AccountPatch,
    actor: User = P("customers:write"),
    db: Session = Depends(get_db),
):
    customer = _customer(db, customer_id)
    _edit_account(db, actor, customer.user, body, "customers")
    return {"data": _customer_row(db, customer)}


@customers.post("/{customer_id}/status", response_model=Data[CustomerRow])
def customer_status(
    customer_id: uuid.UUID, body: StatusIn, actor: User = P("customers:write"), db: Session = Depends(get_db)
):
    customer = _customer(db, customer_id)
    _change_status(db, actor, customer.user, body, "customers")
    return {"data": _customer_row(db, customer)}


@customers.get("/{customer_id}/measurements", response_model=Data[list[ProfileDetail]])
def customer_measurements(
    customer_id: uuid.UUID, actor: User = P("customers:read"), db: Session = Depends(get_db)
):
    customer = _customer(db, customer_id)
    rows = db.scalars(
        select(MeasurementProfile).where(
            MeasurementProfile.customer_id == customer.id, MeasurementProfile.deleted_at.is_(None)
        )
    )
    audit.record(db, actor, "view", "customers", f"Viewed measurements of {customer.code}", customer)
    data = [profile_out(p, detail=True) for p in rows]
    db.commit()
    return {"data": data}


@customers.get("/{customer_id}/activity", response_model=Data[list[dict]])
def customer_activity(customer_id: uuid.UUID, _: User = P("customers:read"), db: Session = Depends(get_db)):
    customer = _customer(db, customer_id)
    rows = db.execute(
        select(OrderStatusHistory, Order.code)
        .join(Order, Order.id == OrderStatusHistory.order_id)
        .where(Order.customer_id == customer.id)
        .order_by(OrderStatusHistory.created_at.desc())
        .limit(100)
    ).all()
    events = [
        {"event": h.event, "order_id": h.order_id, "order_code": code, "note": h.note, "at": h.created_at}
        for h, code in rows
    ]
    events.append(
        {
            "event": "account_created",
            "order_id": None,
            "order_code": None,
            "note": None,
            "at": customer.user.created_at,
        }
    )
    return {"data": events}


# ---------------------------------------------------------------- tailors


def _tailor_row(db: Session, tailor: Tailor) -> TailorRow:
    w = tailor.workshop
    orders = active = 0
    if w:
        orders = db.scalar(
            select(func.count())
            .select_from(Order)
            .where(Order.workshop_id == w.id, Order.status != OrderStatus.CANCELLED)
        )
        active = tailors_service.workload(db, w.id)
    return TailorRow(
        **_account(tailor, tailor.user),
        verification_status=tailor.verification_status,
        workshop_id=w.id if w else None,
        workshop_name=w.name if w else None,
        area=f"{w.area}, {w.city}" if w and w.area else None,
        specializations=[x.specialization for x in w.specializations] if w else [],
        orders=orders,
        active_orders=active,
        weekly_capacity=w.weekly_capacity if w else None,
        rating=w.rating_avg if w else Decimal("0"),
        submitted_at=tailor.submitted_at,
    )


def _tailor(db: Session, tailor_id: uuid.UUID) -> Tailor:
    return get_or_404(db, Tailor, tailor_id, "Tailor")


def _tailor_workshop(db: Session, tailor_id: uuid.UUID) -> Workshop:
    tailor = _tailor(db, tailor_id)
    if tailor.workshop is None:
        raise NotFound("This tailor has not set up a workshop.")
    return tailor.workshop


@tailors.get("/stats", response_model=Data[dict])
def tailor_stats(days: int = 30, _: User = P("tailors:read"), db: Session = Depends(get_db)):
    stats = _stats(db, Tailor, AccountType.TAILOR, days)
    rows = db.execute(
        select(WorkshopSpecialization.specialization, func.count())
        .group_by(WorkshopSpecialization.specialization)
        .order_by(func.count().desc())
    ).all()
    stats["by_specialization"] = {s.value: n for s, n in rows}
    return {"data": stats}


@tailors.get("", response_model=Page[TailorRow])
def list_tailors(
    status: UserStatus | None = None,
    verification_status: VerificationStatus | None = None,
    specialization: Specialization | None = None,
    params: PageParams = Depends(),
    _: User = P("tailors:read"),
    db: Session = Depends(get_db),
):
    stmt = (
        select(Tailor)
        .join(User, User.id == Tailor.user_id)
        .outerjoin(Workshop, Workshop.tailor_id == Tailor.id)
        .where(User.status != UserStatus.DELETED)
    )
    if status:
        stmt = stmt.where(User.status == status)
    if verification_status:
        stmt = stmt.where(Tailor.verification_status == verification_status)
    if specialization:
        stmt = stmt.where(
            Workshop.id.in_(
                select(WorkshopSpecialization.workshop_id).where(
                    WorkshopSpecialization.specialization == specialization
                )
            )
        )
    stmt = _search(stmt, Tailor, params.q, Workshop.name, Workshop.area)
    return _directory(db, Tailor, stmt, params, _tailor_row)


@tailors.post("", status_code=201, response_model=Data[TailorRow])
def create_tailor(body: AccountIn, actor: User = P("tailors:write"), db: Session = Depends(get_db)):
    user = _create_account(db, actor, AccountType.TAILOR, body, "tailors")
    return {"data": _tailor_row(db, db.query(Tailor).filter_by(user_id=user.id).one())}


@tailors.get("/{tailor_id}", response_model=Data[TailorOut])
def tailor_detail(tailor_id: uuid.UUID, _: User = P("tailors:read"), db: Session = Depends(get_db)):
    return {"data": tailors_service.tailor_out(db, _tailor(db, tailor_id))}


@tailors.patch("/{tailor_id}", response_model=Data[TailorRow])
def edit_tailor(
    tailor_id: uuid.UUID, body: AccountPatch, actor: User = P("tailors:write"), db: Session = Depends(get_db)
):
    tailor = _tailor(db, tailor_id)
    _edit_account(db, actor, tailor.user, body, "tailors")
    return {"data": _tailor_row(db, tailor)}


@tailors.post("/{tailor_id}/status", response_model=Data[TailorRow])
def tailor_status(
    tailor_id: uuid.UUID, body: StatusIn, actor: User = P("tailors:write"), db: Session = Depends(get_db)
):
    tailor = _tailor(db, tailor_id)
    _change_status(db, actor, tailor.user, body, "tailors")
    return {"data": _tailor_row(db, tailor)}


@tailors.post("/{tailor_id}/review", response_model=Data[TailorOut])
def review_tailor(
    tailor_id: uuid.UUID, body: ReviewIn, actor: User = P("tailors:write"), db: Session = Depends(get_db)
):
    tailor = _tailor(db, tailor_id)
    verification.review(db, actor, tailor, body.approve, body.reason)
    return {"data": tailors_service.tailor_out(db, tailor)}


@tailors.put("/{tailor_id}/specializations", response_model=Data[TailorOut])
def tailor_specializations(
    tailor_id: uuid.UUID,
    body: list[Specialization],
    actor: User = P("tailors:write"),
    db: Session = Depends(get_db),
):
    workshop = _tailor_workshop(db, tailor_id)
    audit.record(
        db, actor, "update", "tailors", f"Specializations of {workshop.name}", workshop, {"specializations": body}
    )
    tailors_service.set_specializations(db, workshop, body)
    return {"data": tailors_service.tailor_out(db, workshop.tailor)}


@tailors.put("/{tailor_id}/services", response_model=Data[TailorOut])
def tailor_services(
    tailor_id: uuid.UUID,
    body: list[WorkshopServiceIn],
    actor: User = P("tailors:write"),
    db: Session = Depends(get_db),
):
    workshop = _tailor_workshop(db, tailor_id)
    audit.record(db, actor, "update", "tailors", f"Services of {workshop.name}", workshop)
    tailors_service.set_services(db, workshop, body)
    return {"data": tailors_service.tailor_out(db, workshop.tailor)}


@tailors.get("/{tailor_id}/portfolio", response_model=Data[list[PortfolioOut]])
def tailor_portfolio(tailor_id: uuid.UUID, _: User = P("tailors:read"), db: Session = Depends(get_db)):
    return {"data": tailors_service.portfolio(db, _tailor_workshop(db, tailor_id).id)}


@tailors.delete("/{tailor_id}/portfolio/{item_id}", response_model=Data[dict])
def remove_portfolio(
    tailor_id: uuid.UUID,
    item_id: uuid.UUID,
    actor: User = P("tailors:write"),
    db: Session = Depends(get_db),
):
    workshop = _tailor_workshop(db, tailor_id)
    item = db.get(PortfolioItem, item_id)
    if item is None or item.workshop_id != workshop.id or item.deleted_at:
        raise NotFound("Photo was not found.")
    item.deleted_at = utcnow()
    audit.record(db, actor, "delete", "tailors", f"Removed portfolio photo of {workshop.name}", item)
    db.commit()
    return {"data": {"message": "Removed."}}


@tailors.get("/{tailor_id}/performance", response_model=Data[dict])
def tailor_performance(
    tailor_id: uuid.UUID, days: int = 0, _: User = P("tailors:read"), db: Session = Depends(get_db)
):
    return {"data": performance.workshop_performance(db, _tailor_workshop(db, tailor_id), days)}


@tailors.post("/documents/{document_id}/review", response_model=Data[DocumentOut])
def review_tailor_document(
    document_id: uuid.UUID,
    body: DocumentReviewIn,
    actor: User = P("tailors:write"),
    db: Session = Depends(get_db),
):
    return {"data": _review_document(db, actor, document_id, body, AccountType.TAILOR)}


def _review_document(db, actor, document_id, body, kind: AccountType) -> VerificationDocument:
    doc = get_or_404(db, VerificationDocument, document_id, "Document")
    if db.get(User, doc.user_id).account_type != kind:
        raise NotFound("Document was not found.")
    verification.review_document(db, actor, doc, body.verified, body.note)
    return doc


# ---------------------------------------------------------------- riders


def _rider_row(db: Session, rider: Rider) -> RiderRow:
    open_task = db.scalar(
        select(DeliveryTask)
        .where(
            DeliveryTask.rider_id == rider.id,
            DeliveryTask.status.not_in(
                (TaskStatus.PENDING, TaskStatus.COMPLETED, TaskStatus.FAILED, TaskStatus.CANCELLED)
            ),
        )
        .order_by(DeliveryTask.created_at)
        .limit(1)
    )
    done = db.scalar(
        select(func.count())
        .select_from(DeliveryTask)
        .where(DeliveryTask.rider_id == rider.id, DeliveryTask.status == TaskStatus.COMPLETED)
    )
    v = rider.vehicle
    return RiderRow(
        **_account(rider, rider.user),
        verification_status=rider.verification_status,
        vehicle=f"{v.brand} {v.model}" if v else None,
        vehicle_number=v.registration_number if v else None,
        is_online=rider.is_online,
        current_task=open_task.kind.value if open_task else None,
        completed_tasks=done,
        rating=rider.rating_avg,
        submitted_at=rider.submitted_at,
    )


def _rider(db: Session, rider_id: uuid.UUID) -> Rider:
    return get_or_404(db, Rider, rider_id, "Rider")


@riders.get("/stats", response_model=Data[dict])
def rider_stats(days: int = 30, _: User = P("riders:read"), db: Session = Depends(get_db)):
    stats = _stats(db, Rider, AccountType.RIDER, days)
    stats["online"] = db.scalar(select(func.count()).select_from(Rider).where(Rider.is_online))
    return {"data": stats}


@riders.get("", response_model=Page[RiderRow])
def list_riders(
    status: UserStatus | None = None,
    verification_status: VerificationStatus | None = None,
    online: bool | None = None,
    params: PageParams = Depends(),
    _: User = P("riders:read"),
    db: Session = Depends(get_db),
):
    from app.modules.riders.models import RiderVehicle

    stmt = (
        select(Rider)
        .join(User, User.id == Rider.user_id)
        .outerjoin(RiderVehicle, RiderVehicle.rider_id == Rider.id)
        .where(User.status != UserStatus.DELETED)
    )
    if status:
        stmt = stmt.where(User.status == status)
    if verification_status:
        stmt = stmt.where(Rider.verification_status == verification_status)
    if online is not None:
        stmt = stmt.where(Rider.is_online == online)
    stmt = _search(stmt, Rider, params.q, RiderVehicle.registration_number)
    return _directory(db, Rider, stmt, params, _rider_row)


@riders.post("", status_code=201, response_model=Data[RiderRow])
def create_rider(body: AccountIn, actor: User = P("riders:write"), db: Session = Depends(get_db)):
    user = _create_account(db, actor, AccountType.RIDER, body, "riders")
    return {"data": _rider_row(db, db.query(Rider).filter_by(user_id=user.id).one())}


@riders.get("/{rider_id}", response_model=Data[RiderOut])
def rider_detail(rider_id: uuid.UUID, _: User = P("riders:read"), db: Session = Depends(get_db)):
    return {"data": riders_service.rider_out(db, _rider(db, rider_id))}


@riders.get("/{rider_id}/identity", response_model=Data[dict])
def rider_identity(rider_id: uuid.UUID, actor: User = P("riders:write"), db: Session = Depends(get_db)):
    """Full CNIC for verification; each view is audited."""
    rider = _rider(db, rider_id)
    cnic = decrypt(rider.cnic_encrypted) if rider.cnic_encrypted else None
    audit.record(db, actor, "view", "riders", f"Viewed CNIC of {rider.code}", rider)
    db.commit()
    return {"data": {"cnic": cnic, "masked": mask(cnic) if cnic else None, "expiry": rider.cnic_expiry}}


@riders.patch("/{rider_id}", response_model=Data[RiderRow])
def edit_rider(
    rider_id: uuid.UUID, body: AccountPatch, actor: User = P("riders:write"), db: Session = Depends(get_db)
):
    rider = _rider(db, rider_id)
    _edit_account(db, actor, rider.user, body, "riders")
    return {"data": _rider_row(db, rider)}


@riders.patch("/{rider_id}/details", response_model=Data[RiderOut])
def edit_rider_details(
    rider_id: uuid.UUID, body: RiderDetailsIn, actor: User = P("riders:write"), db: Session = Depends(get_db)
):
    rider = _rider(db, rider_id)
    if body.cnic_number is not None:
        raise Invalid("The CNIC is submitted by the rider.")
    audit.record(
        db,
        actor,
        "update",
        "riders",
        f"Details of {rider.code}",
        rider,
        body.model_dump(exclude_unset=True, mode="json"),
    )
    riders_service.save_details(db, rider, body)
    return {"data": riders_service.rider_out(db, rider)}


@riders.post("/{rider_id}/status", response_model=Data[RiderRow])
def rider_status(
    rider_id: uuid.UUID, body: StatusIn, actor: User = P("riders:write"), db: Session = Depends(get_db)
):
    rider = _rider(db, rider_id)
    _change_status(db, actor, rider.user, body, "riders")
    return {"data": _rider_row(db, rider)}


@riders.post("/{rider_id}/review", response_model=Data[RiderOut])
def review_rider(
    rider_id: uuid.UUID, body: ReviewIn, actor: User = P("riders:write"), db: Session = Depends(get_db)
):
    rider = _rider(db, rider_id)
    verification.review(db, actor, rider, body.approve, body.reason)
    return {"data": riders_service.rider_out(db, rider)}


@riders.get("/{rider_id}/performance", response_model=Data[dict])
def rider_performance(rider_id: uuid.UUID, _: User = P("riders:read"), db: Session = Depends(get_db)):
    rider = _rider(db, rider_id)
    return {
        "data": performance.rider_performance(db, rider)
        | {"reviews": review_summary(db, Review.rider_id == rider.id)}
    }


@riders.post("/documents/{document_id}/review", response_model=Data[DocumentOut])
def review_rider_document(
    document_id: uuid.UUID,
    body: DocumentReviewIn,
    actor: User = P("riders:write"),
    db: Session = Depends(get_db),
):
    return {"data": _review_document(db, actor, document_id, body, AccountType.RIDER)}
