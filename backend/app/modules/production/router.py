import uuid
from datetime import date, datetime
from typing import Literal

from fastapi import APIRouter, Depends
from pydantic import Field
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.core.dependencies import current_customer, current_user, verified_workshop
from app.core.errors import Forbidden, NotFound
from app.core.http import Data, Message, Schema
from app.modules.customers.models import Customer
from app.modules.orders import service as orders
from app.modules.orders.models import Order, OrderStatus, ProductionStage
from app.modules.orders.schemas import OrderSummary
from app.modules.production import service
from app.modules.production.models import (
    FitSatisfaction,
    Fitting,
    FittingLocation,
    FittingStatus,
    ProductionUpdate,
    Revision,
    RevisionStatus,
)
from app.modules.tailors.models import Workshop
from app.modules.users.models import AccountType, User
from app.utils.dates import local_today

production = APIRouter(prefix="/production", tags=["Production"])
fittings = APIRouter(prefix="/orders/{order_id}/fittings", tags=["Fittings"])
revisions = APIRouter(prefix="/orders/{order_id}/revisions", tags=["Revisions"])


class UpdateIn(Schema):
    stage: ProductionStage
    note: str | None = Field(None, max_length=300)
    photo_ids: list[uuid.UUID] = Field(default_factory=list, max_length=5)


class QualityIn(Schema):
    items: dict[str, bool]
    note: str | None = Field(None, max_length=300)


class UpdateOut(Schema):
    id: uuid.UUID
    stage: ProductionStage
    note: str | None
    created_at: datetime
    photo_ids: list[uuid.UUID]


class QualityItemOut(Schema):
    code: str
    label: str
    passed: bool


class ProductionOut(Schema):
    stage: ProductionStage | None
    progress: int
    updates: list[UpdateOut]
    checklist: list[QualityItemOut]
    quality_passed: bool | None


class ProductionDashboard(Schema):
    in_production: int
    ready: int
    due_today: int
    today: list[OrderSummary]


class BookIn(Schema):
    starts_at: datetime
    location: FittingLocation = FittingLocation.SHOP


class RescheduleIn(Schema):
    starts_at: datetime


class CancelIn(Schema):
    reason: str | None = Field(None, max_length=200)


class FeedbackIn(Schema):
    rating: int = Field(ge=1, le=5)
    feedback: str | None = Field(None, max_length=300)
    satisfaction: FitSatisfaction | None = None


class FittingOut(Schema):
    id: uuid.UUID
    order_id: uuid.UUID
    status: FittingStatus
    location: FittingLocation
    starts_at: datetime
    ends_at: datetime
    rating: int | None
    feedback: str | None
    satisfaction: FitSatisfaction | None


class RevisionIn(Schema):
    changes: list[str] = Field(min_length=1, max_length=5)
    details: str = Field(min_length=3, max_length=300)
    photo_ids: list[uuid.UUID] = Field(default_factory=list, max_length=5)


class RevisionAction(Schema):
    action: Literal["approve", "reject", "start", "ready", "complete"]
    note: str | None = Field(None, max_length=300)


class RevisionOut(Schema):
    id: uuid.UUID
    order_id: uuid.UUID
    status: RevisionStatus
    changes: list[str]
    details: str
    response_note: str | None
    completion_notes: str | None
    completed_at: datetime | None
    created_at: datetime
    photo_ids: list[uuid.UUID]


def _update_out(row: ProductionUpdate) -> UpdateOut:
    return UpdateOut(
        id=row.id,
        stage=row.stage,
        note=row.note,
        created_at=row.created_at,
        photo_ids=[p.file_id for p in row.photos],
    )


def _revision_out(row: Revision) -> RevisionOut:
    return RevisionOut(
        **{k: getattr(row, k) for k in RevisionOut.model_fields if k != "photo_ids"},
        photo_ids=[p.file_id for p in row.photos],
    )


def _assigned(db: Session, workshop: Workshop, order_id: uuid.UUID) -> Order:
    order = orders.get_order(db, order_id, lock=True)
    if order.workshop_id != workshop.id:
        raise Forbidden("This order is not assigned to your workshop.")
    if order.status == OrderStatus.AWAITING_ACCEPTANCE:
        raise Forbidden("Accept the order first.")
    return order


def _party(db: Session, user: User, order_id: uuid.UUID) -> Order:
    """The order's customer or its accepted tailor."""
    order = orders.get_order(db, order_id, lock=True)
    if user.account_type == AccountType.CUSTOMER and order.customer.user_id == user.id:
        return order
    if (
        user.account_type == AccountType.TAILOR
        and order.workshop
        and order.workshop.tailor.user_id == user.id
        and order.status != OrderStatus.AWAITING_ACCEPTANCE
    ):
        return order
    raise NotFound("Order was not found.")


# ---------------------------------------------------------------- production


@production.get("/dashboard", response_model=Data[ProductionDashboard])
def dashboard(workshop: Workshop = Depends(verified_workshop), db: Session = Depends(get_db)):
    working = (OrderStatus.AT_WORKSHOP, OrderStatus.IN_PRODUCTION, OrderStatus.QUALITY_CHECK)

    def count(*where) -> int:
        return db.scalar(select(func.count()).select_from(Order).where(Order.workshop_id == workshop.id, *where))

    today: date = local_today()
    rows = db.scalars(
        select(Order)
        .where(Order.workshop_id == workshop.id, Order.status.in_(working))
        .order_by(Order.due_date)
        .limit(20)
    )
    return {
        "data": ProductionDashboard(
            in_production=count(Order.status.in_((OrderStatus.IN_PRODUCTION, OrderStatus.QUALITY_CHECK))),
            ready=count(Order.status == OrderStatus.READY),
            due_today=count(Order.status.in_(working), Order.due_date <= today),
            today=[orders.summary(o) for o in rows],
        )
    }


@production.get("/checklist", response_model=Data[list[dict]])
def checklist(_: User = Depends(current_user)):
    return {"data": [{"code": c, "label": label} for c, label in service.QUALITY_ITEMS.items()]}


@production.get("/orders/{order_id}", response_model=Data[ProductionOut])
def progress(order_id: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)):
    order = orders.get_order(db, order_id)
    orders.require_view(db, order, user)
    if user.account_type == AccountType.RIDER:
        raise Forbidden("Not available.")
    updates = db.scalars(
        select(ProductionUpdate).where(ProductionUpdate.order_id == order.id).order_by(ProductionUpdate.created_at)
    )
    check = service.latest_check(db, order.id)
    passed = {i.code: i.passed for i in check.items} if check else {}
    return {
        "data": ProductionOut(
            stage=order.stage,
            progress=order.progress,
            updates=[_update_out(u) for u in updates],
            checklist=[
                QualityItemOut(code=c, label=label, passed=passed.get(c, False))
                for c, label in service.QUALITY_ITEMS.items()
            ],
            quality_passed=check.passed if check else None,
        )
    }


@production.post("/orders/{order_id}/start", response_model=Data[Message])
def start(order_id: uuid.UUID, workshop: Workshop = Depends(verified_workshop), db: Session = Depends(get_db)):
    service.start_work(db, _assigned(db, workshop, order_id), workshop.tailor.user)
    return {"data": {"message": "Work started."}}


@production.post("/orders/{order_id}/updates", status_code=201, response_model=Data[UpdateOut])
def add_update(
    order_id: uuid.UUID,
    body: UpdateIn,
    workshop: Workshop = Depends(verified_workshop),
    db: Session = Depends(get_db),
):
    order = _assigned(db, workshop, order_id)
    row = service.add_update(db, order, workshop.tailor.user, body.stage, body.note, body.photo_ids)
    return {"data": _update_out(row)}


@production.post("/orders/{order_id}/quality-check", response_model=Data[Message])
def quality(
    order_id: uuid.UUID,
    body: QualityIn,
    workshop: Workshop = Depends(verified_workshop),
    db: Session = Depends(get_db),
):
    order = _assigned(db, workshop, order_id)
    check = service.quality_check(db, order, workshop.tailor.user, body.items, body.note)
    message = "Quality approved." if check.passed else "Recorded. Fix the failed items and check again."
    return {"data": {"message": message}}


@production.post("/orders/{order_id}/ready", response_model=Data[Message])
def ready(order_id: uuid.UUID, workshop: Workshop = Depends(verified_workshop), db: Session = Depends(get_db)):
    service.mark_ready(db, _assigned(db, workshop, order_id), workshop.tailor.user)
    return {"data": {"message": "Order marked ready."}}


# ---------------------------------------------------------------- fittings


@fittings.get("", response_model=Data[list[FittingOut]])
def list_fittings(order_id: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)):
    order = _party(db, user, order_id)
    rows = db.scalars(select(Fitting).where(Fitting.order_id == order.id).order_by(Fitting.starts_at.desc()))
    return {"data": list(rows)}


@fittings.post("", status_code=201, response_model=Data[FittingOut])
def book(
    order_id: uuid.UUID,
    body: BookIn,
    customer: Customer = Depends(current_customer),
    db: Session = Depends(get_db),
):
    order = orders.customer_order(db, customer, order_id, lock=True)
    return {"data": service.book_fitting(db, order, body.starts_at, body.location)}


@fittings.put("/{fitting_id}", response_model=Data[FittingOut])
def reschedule(
    order_id: uuid.UUID,
    fitting_id: uuid.UUID,
    body: RescheduleIn,
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    order = _party(db, user, order_id)
    fitting = service.get_fitting(db, order, fitting_id)
    return {"data": service.reschedule_fitting(db, order, fitting, body.starts_at)}


@fittings.post("/{fitting_id}/cancel", response_model=Data[Message])
def cancel(
    order_id: uuid.UUID,
    fitting_id: uuid.UUID,
    body: CancelIn,
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    order = _party(db, user, order_id)
    service.cancel_fitting(db, order, service.get_fitting(db, order, fitting_id), user, body.reason)
    return {"data": {"message": "Fitting cancelled."}}


@fittings.post("/{fitting_id}/complete", response_model=Data[Message])
def complete(
    order_id: uuid.UUID,
    fitting_id: uuid.UUID,
    workshop: Workshop = Depends(verified_workshop),
    db: Session = Depends(get_db),
):
    order = _assigned(db, workshop, order_id)
    service.complete_fitting(db, order, service.get_fitting(db, order, fitting_id), workshop.tailor.user)
    return {"data": {"message": "Fitting completed."}}


@fittings.post("/{fitting_id}/feedback", response_model=Data[FittingOut])
def feedback(
    order_id: uuid.UUID,
    fitting_id: uuid.UUID,
    body: FeedbackIn,
    customer: Customer = Depends(current_customer),
    db: Session = Depends(get_db),
):
    order = orders.customer_order(db, customer, order_id)
    fitting = service.get_fitting(db, order, fitting_id)
    return {"data": service.fitting_feedback(db, fitting, body.rating, body.feedback, body.satisfaction)}


# ---------------------------------------------------------------- revisions


@revisions.get("", response_model=Data[list[RevisionOut]])
def list_revisions(order_id: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)):
    order = _party(db, user, order_id)
    rows = db.scalars(select(Revision).where(Revision.order_id == order.id).order_by(Revision.created_at.desc()))
    return {"data": [_revision_out(r) for r in rows]}


@revisions.post("", status_code=201, response_model=Data[RevisionOut])
def request_revision(
    order_id: uuid.UUID,
    body: RevisionIn,
    customer: Customer = Depends(current_customer),
    db: Session = Depends(get_db),
):
    order = orders.customer_order(db, customer, order_id, lock=True)
    row = service.request_revision(db, order, customer.user, body.changes, body.details, body.photo_ids)
    return {"data": _revision_out(row)}


@revisions.post("/{revision_id}", response_model=Data[RevisionOut])
def revision_action(
    order_id: uuid.UUID,
    revision_id: uuid.UUID,
    body: RevisionAction,
    workshop: Workshop = Depends(verified_workshop),
    db: Session = Depends(get_db),
):
    order = _assigned(db, workshop, order_id)
    revision = db.get(Revision, revision_id)
    if revision is None or revision.order_id != order.id:
        raise NotFound("Revision was not found.")
    row = service.advance_revision(db, order, revision, workshop.tailor.user, body.action, body.note)
    return {"data": _revision_out(row)}
