"""Rider task flow, customer tracking / rescheduling and the admin operations desk."""

import uuid
from datetime import date, datetime, time
from decimal import Decimal
from typing import Literal

from fastapi import APIRouter, Depends
from pydantic import Field
from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.core.dependencies import current_rider, current_user, require_permission, verified_rider
from app.core.errors import Conflict, NotFound
from app.core.http import Data, Message, Page, PageParams, Schema, like, paginate
from app.modules.logistics import service
from app.modules.logistics.models import OPEN_TASK, DeliveryTask, TaskEvent, TaskKind, TaskStatus
from app.modules.orders import service as orders
from app.modules.orders.models import Order, OrderStatus
from app.modules.platform import audit
from app.modules.riders.models import Rider, RiderLocation
from app.modules.users.models import AccountType, User
from app.utils.dates import local_today, sql_local_date
from app.utils.geo import eta_minutes, haversine_km, road_km

tasks = APIRouter(prefix="/deliveries", tags=["Rider Tasks"])
tracking = APIRouter(prefix="/tracking", tags=["Tracking"])
admin = APIRouter(prefix="/admin/operations", tags=["Admin: Operations"])


class Stop(Schema):
    name: str
    phone: str | None
    address: str
    latitude: Decimal | None
    longitude: Decimal | None


class TaskOut(Schema):
    id: uuid.UUID
    code: str
    order_id: uuid.UUID
    order_code: str
    order_type: str
    title: str
    item_count: int
    kind: TaskKind
    status: TaskStatus
    scheduled_date: date
    slot_start: time | None
    slot_end: time | None
    notes: str | None
    origin: Stop
    destination: Stop
    distance_km: Decimal | None
    eta_minutes: int | None
    base_fee: Decimal
    distance_bonus: Decimal
    incentive: Decimal
    earning: Decimal
    cash_to_collect: Decimal
    currency: str
    attempt: int
    accepted_at: datetime | None
    picked_up_at: datetime | None
    completed_at: datetime | None
    failure_reason: str | None
    failure_note: str | None
    rider_id: uuid.UUID | None
    rider_name: str | None
    image_file_id: uuid.UUID | None


class RiderInfo(Schema):
    id: uuid.UUID
    user_id: uuid.UUID
    name: str
    phone: str | None
    avatar_file_id: uuid.UUID | None
    rating: Decimal
    completed_tasks: int
    vehicle: str | None
    vehicle_number: str | None


class EventOut(Schema):
    status: TaskStatus
    note: str | None
    created_at: datetime


class TrackingLeg(Schema):
    task: TaskOut
    rider: RiderInfo | None
    events: list[EventOut]
    latitude: Decimal | None
    longitude: Decimal | None
    location_at: datetime | None
    remaining_km: float | None
    eta_minutes: int | None
    path: list[list[float]]


class RespondIn(Schema):
    accept: bool
    reason: str | None = Field(None, max_length=60)


class StepIn(Schema):
    action: Literal["start", "arrive_origin", "head_to_destination", "arrive_destination"]
    latitude: Decimal | None = Field(None, ge=-90, le=90)
    longitude: Decimal | None = Field(None, ge=-180, le=180)


class CollectIn(Schema):
    qr_code: str = Field(min_length=4, max_length=64)


class CompleteIn(Schema):
    otp: str | None = Field(None, max_length=8)
    proof_file_id: uuid.UUID | None = None
    cash_collected: bool = False


class FailIn(Schema):
    reason: str = Field(min_length=2, max_length=60)
    note: str | None = Field(None, max_length=300)


class ReasonIn(Schema):
    reason: str = Field(min_length=2, max_length=60)


class RescheduleIn(Schema):
    scheduled_date: date
    slot_start: time | None = None
    slot_end: time | None = None
    address_id: uuid.UUID | None = None


class TodaySummary(Schema):
    total: int
    pickups: int
    deliveries: int
    new_requests: int
    active: int


def task_out(task: DeliveryTask, viewer: AccountType) -> TaskOut:
    order = task.order
    # Contact details are withheld until the rider accepts the request.
    private = viewer == AccountType.RIDER and task.status == TaskStatus.ASSIGNED

    def stop(prefix: str) -> Stop:
        return Stop(
            name=getattr(task, f"{prefix}_name"),
            phone=None if private else getattr(task, f"{prefix}_phone"),
            address=getattr(task, f"{prefix}_address"),
            latitude=getattr(task, f"{prefix}_latitude"),
            longitude=getattr(task, f"{prefix}_longitude"),
        )

    cash = Decimal("0")
    if task.kind == TaskKind.DELIVERY and order.payment_method == "cash_on_delivery":
        if order.payment_status != "paid" and order.status != OrderStatus.CANCELLED:
            cash = order.total
    images = [i.file_id for i in order.images if i.kind.value.startswith("garment")]
    return TaskOut(
        **{
            k: getattr(task, k)
            for k in (
                "id",
                "code",
                "order_id",
                "kind",
                "status",
                "scheduled_date",
                "slot_start",
                "slot_end",
                "notes",
                "distance_km",
                "base_fee",
                "distance_bonus",
                "incentive",
                "attempt",
                "accepted_at",
                "picked_up_at",
                "completed_at",
                "failure_reason",
                "failure_note",
                "rider_id",
            )
        },
        order_code=order.code,
        order_type=order.order_type,
        title=order.items[0].title if order.items else "Order",
        item_count=sum(i.quantity for i in order.items),
        origin=stop("origin"),
        destination=stop("destination"),
        eta_minutes=eta_minutes(task.distance_km),
        earning=task.base_fee + task.distance_bonus + task.incentive,
        cash_to_collect=cash,
        currency=order.currency,
        rider_name=task.rider.user.full_name if task.rider else None,
        image_file_id=images[0] if images else None,
    )


def _out(task: DeliveryTask) -> dict:
    return {"data": task_out(task, AccountType.RIDER)}


# ---------------------------------------------------------------- rider


@tasks.get("/summary", response_model=Data[TodaySummary])
def summary(rider: Rider = Depends(current_rider), db: Session = Depends(get_db)):
    rows = db.scalars(
        select(DeliveryTask).where(
            DeliveryTask.rider_id == rider.id,
            or_(DeliveryTask.scheduled_date == local_today(), DeliveryTask.status.in_(OPEN_TASK)),
            DeliveryTask.status != TaskStatus.CANCELLED,
        )
    ).all()
    today = [t for t in rows if t.status != TaskStatus.ASSIGNED]
    return {
        "data": TodaySummary(
            total=len(today),
            pickups=sum(t.kind == TaskKind.PICKUP for t in today),
            deliveries=sum(t.kind == TaskKind.DELIVERY for t in today),
            new_requests=sum(t.status == TaskStatus.ASSIGNED for t in rows),
            active=sum(t.status in OPEN_TASK and t.status != TaskStatus.ASSIGNED for t in rows),
        )
    }


@tasks.get("/tasks", response_model=Page[TaskOut])
def my_tasks(
    scope: Literal["requests", "active", "today", "history"] = "active",
    kind: TaskKind | None = None,
    params: PageParams = Depends(),
    rider: Rider = Depends(current_rider),
    db: Session = Depends(get_db),
):
    stmt = select(DeliveryTask).where(DeliveryTask.rider_id == rider.id)
    if scope == "requests":
        stmt = stmt.where(DeliveryTask.status == TaskStatus.ASSIGNED)
    elif scope == "active":
        stmt = stmt.where(DeliveryTask.status.in_(OPEN_TASK), DeliveryTask.status != TaskStatus.ASSIGNED)
    elif scope == "today":
        stmt = stmt.where(
            DeliveryTask.scheduled_date == local_today(), DeliveryTask.status != TaskStatus.CANCELLED
        )
    else:
        stmt = stmt.where(DeliveryTask.status.in_((TaskStatus.COMPLETED, TaskStatus.FAILED)))
    if kind:
        stmt = stmt.where(DeliveryTask.kind == kind)
    order = DeliveryTask.created_at.desc() if scope == "history" else DeliveryTask.scheduled_date
    page = paginate(db, stmt, params, {"scheduled_date": DeliveryTask.scheduled_date}, order)
    page["data"] = [task_out(t, AccountType.RIDER) for t in page["data"]]
    return page


@tasks.get("/tasks/{task_id}", response_model=Data[TaskOut])
def my_task(task_id: uuid.UUID, rider: Rider = Depends(current_rider), db: Session = Depends(get_db)):
    task = db.get(DeliveryTask, task_id)
    if task is None or task.rider_id != rider.id:
        raise NotFound("This task is no longer assigned to you.")
    return _out(task)


@tasks.post("/tasks/{task_id}/respond", response_model=Data[Message])
def respond(
    task_id: uuid.UUID, body: RespondIn, rider: Rider = Depends(verified_rider), db: Session = Depends(get_db)
):
    service.respond(db, rider, task_id, body.accept, body.reason)
    return {"data": {"message": "Request accepted." if body.accept else "Request rejected."}}


@tasks.post("/tasks/{task_id}/step", response_model=Data[TaskOut])
def step(task_id: uuid.UUID, body: StepIn, rider: Rider = Depends(verified_rider), db: Session = Depends(get_db)):
    return _out(service.advance(db, rider, task_id, body.action, body.latitude, body.longitude))


@tasks.post("/tasks/{task_id}/collect", response_model=Data[TaskOut])
def collect(
    task_id: uuid.UUID, body: CollectIn, rider: Rider = Depends(verified_rider), db: Session = Depends(get_db)
):
    return _out(service.collect(db, rider, task_id, body.qr_code))


@tasks.post("/tasks/{task_id}/complete", response_model=Data[TaskOut])
def complete(
    task_id: uuid.UUID, body: CompleteIn, rider: Rider = Depends(verified_rider), db: Session = Depends(get_db)
):
    return _out(
        service.complete(
            db,
            rider,
            task_id,
            otp=body.otp,
            proof_file_id=body.proof_file_id,
            cash_collected=body.cash_collected,
        )
    )


@tasks.post("/tasks/{task_id}/fail", response_model=Data[TaskOut])
def fail(task_id: uuid.UUID, body: FailIn, rider: Rider = Depends(verified_rider), db: Session = Depends(get_db)):
    return _out(service.fail(db, rider, task_id, body.reason, body.note))


@tasks.post("/tasks/{task_id}/cancel", response_model=Data[Message])
def cancel(
    task_id: uuid.UUID, body: ReasonIn, rider: Rider = Depends(verified_rider), db: Session = Depends(get_db)
):
    service.rider_cancel(db, rider, task_id, body.reason)
    return {"data": {"message": "Task cancelled."}}


# ---------------------------------------------------------------- tracking


def leg(db: Session, task: DeliveryTask, viewer: AccountType) -> TrackingLeg:
    rider = task.rider
    live = (
        rider is not None
        and task.status in OPEN_TASK
        and task.status
        not in (
            TaskStatus.PENDING,
            TaskStatus.ASSIGNED,
        )
    )
    info = None
    if rider and task.status not in (TaskStatus.PENDING, TaskStatus.ASSIGNED):
        completed = db.scalar(
            select(func.count())
            .select_from(DeliveryTask)
            .where(DeliveryTask.rider_id == rider.id, DeliveryTask.status == TaskStatus.COMPLETED)
        )
        vehicle = rider.vehicle
        info = RiderInfo(
            id=rider.id,
            user_id=rider.user_id,
            name=rider.user.full_name,
            phone=rider.user.phone if live else None,
            avatar_file_id=rider.user.avatar_file_id,
            rating=rider.rating_avg,
            completed_tasks=completed,
            vehicle=f"{vehicle.brand} {vehicle.model}" if vehicle else None,
            vehicle_number=vehicle.registration_number if vehicle else None,
        )
    remaining = None
    path: list[list[float]] = []
    if live:
        before = task.status in service.BEFORE_PICKUP
        target = (
            (task.origin_latitude, task.origin_longitude)
            if before
            else (task.destination_latitude, task.destination_longitude)
        )
        distance = road_km(rider.latitude, rider.longitude, *target)
        remaining = None if distance is None else float(distance)
        path = [
            [float(lat), float(lng)]
            for lat, lng in db.execute(
                select(RiderLocation.latitude, RiderLocation.longitude)
                .where(RiderLocation.task_id == task.id)
                .order_by(RiderLocation.recorded_at.desc())
                .limit(200)
            )
        ][::-1]
    events = db.scalars(select(TaskEvent).where(TaskEvent.task_id == task.id).order_by(TaskEvent.created_at))
    return TrackingLeg(
        task=task_out(task, viewer),
        rider=info,
        events=[EventOut.model_validate(e) for e in events],
        latitude=rider.latitude if live else None,
        longitude=rider.longitude if live else None,
        location_at=rider.location_at if live else None,
        remaining_km=remaining,
        eta_minutes=eta_minutes(remaining),
        path=path,
    )


@tracking.get("/orders/{order_id}", response_model=Data[list[TrackingLeg]])
def track(order_id: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)):
    order = orders.get_order(db, order_id)
    orders.require_view(db, order, user)
    rows = db.scalars(
        select(DeliveryTask).where(DeliveryTask.order_id == order.id).order_by(DeliveryTask.created_at)
    )
    return {"data": [leg(db, t, user.account_type) for t in rows]}


@tracking.post("/tasks/{task_id}/reschedule", response_model=Data[TaskOut])
def reschedule(
    task_id: uuid.UUID, body: RescheduleIn, user: User = Depends(current_user), db: Session = Depends(get_db)
):
    task = service.get_task(db, task_id, lock=True)
    if user.account_type == AccountType.CUSTOMER:
        if task.order.customer.user_id != user.id:
            raise NotFound("Task was not found.")
    elif user.account_type != AccountType.ADMIN or "operations:write" not in user.permission_codes:
        raise NotFound("Task was not found.")
    new = service.reschedule(db, task, user, body.scheduled_date, body.slot_start, body.slot_end, body.address_id)
    return {"data": task_out(new, user.account_type)}


# ---------------------------------------------------------------- admin operations


@admin.get("/dashboard", response_model=Data[dict])
def dashboard(
    days: int = 30, _: User = Depends(require_permission("operations:read")), db: Session = Depends(get_db)
):
    since = func.now() - func.make_interval(0, 0, 0, max(1, min(days, 365)))
    rows = db.execute(
        select(DeliveryTask.kind, DeliveryTask.status, func.count())
        .where(DeliveryTask.created_at >= since)
        .group_by(DeliveryTask.kind, DeliveryTask.status)
    ).all()
    summary = {}
    for kind in TaskKind:
        counts = {status: n for k, status, n in rows if k == kind}
        in_progress = sum(
            n for s, n in counts.items() if s in OPEN_TASK and s not in (TaskStatus.PENDING, TaskStatus.ASSIGNED)
        )
        summary[kind.value] = {
            "total": sum(counts.values()),
            "pending": counts.get(TaskStatus.PENDING, 0),
            "assigned": counts.get(TaskStatus.ASSIGNED, 0),
            "in_progress": in_progress,
            "completed": counts.get(TaskStatus.COMPLETED, 0),
            "failed": counts.get(TaskStatus.FAILED, 0),
        }
    day = sql_local_date(DeliveryTask.created_at)
    summary["trend"] = [
        {"date": d, "kind": kind, "count": n}
        for d, kind, n in db.execute(
            select(day, DeliveryTask.kind, func.count())
            .where(DeliveryTask.created_at >= since)
            .group_by(day, DeliveryTask.kind)
            .order_by(day)
        )
    ]
    summary["orders"] = db.scalar(select(func.count()).select_from(Order).where(Order.created_at >= since))
    return {"data": summary}


@admin.get("/tasks", response_model=Page[TaskOut])
def all_tasks(
    kind: TaskKind | None = None,
    status: TaskStatus | None = None,
    rider_id: uuid.UUID | None = None,
    open_only: bool = False,
    params: PageParams = Depends(),
    _: User = Depends(require_permission("operations:read")),
    db: Session = Depends(get_db),
):
    stmt = select(DeliveryTask).join(Order, Order.id == DeliveryTask.order_id)
    if kind:
        stmt = stmt.where(DeliveryTask.kind == kind)
    if status:
        stmt = stmt.where(DeliveryTask.status == status)
    if open_only:
        stmt = stmt.where(DeliveryTask.status.in_(OPEN_TASK))
    if rider_id:
        stmt = stmt.where(DeliveryTask.rider_id == rider_id)
    if params.q:
        term = like(params.q.lstrip("#"))
        stmt = stmt.where(
            or_(
                Order.code.ilike(term),
                DeliveryTask.origin_name.ilike(term),
                DeliveryTask.destination_name.ilike(term),
                DeliveryTask.destination_address.ilike(term),
            )
        )
    page = paginate(
        db,
        stmt,
        params,
        {"scheduled_date": DeliveryTask.scheduled_date, "created_at": DeliveryTask.created_at},
        DeliveryTask.created_at.desc(),
    )
    page["data"] = [task_out(t, AccountType.ADMIN) for t in page["data"]]
    return page


@admin.get("/tasks/{task_id}", response_model=Data[TrackingLeg])
def task_detail(
    task_id: uuid.UUID, _: User = Depends(require_permission("operations:read")), db: Session = Depends(get_db)
):
    return {"data": leg(db, service.get_task(db, task_id), AccountType.ADMIN)}


@admin.post("/tasks/{task_id}/cancel", response_model=Data[Message])
def admin_cancel(
    task_id: uuid.UUID,
    body: ReasonIn,
    actor: User = Depends(require_permission("operations:write")),
    db: Session = Depends(get_db),
):
    task = service.get_task(db, task_id, lock=True)
    if task.status not in OPEN_TASK:
        raise Conflict("This task is already closed.")
    if task.status not in service.BEFORE_PICKUP:
        raise Conflict("The rider holds the parcel. Mark the trip as failed from the rider app.")
    service.cancel_task(db, task, actor, body.reason)
    audit.record(
        db,
        actor,
        "cancel",
        "operations",
        f"Cancelled {task.kind.value} {task.code}",
        task,
        {"reason": body.reason},
    )
    db.commit()
    return {"data": {"message": "Task cancelled. Use reschedule to create a new attempt."}}


class IncentiveIn(Schema):
    amount: Decimal = Field(ge=0, le=100000, decimal_places=2)


@admin.post("/tasks/{task_id}/incentive", response_model=Data[Message])
def incentive(
    task_id: uuid.UUID,
    body: IncentiveIn,
    actor: User = Depends(require_permission("finance:write")),
    db: Session = Depends(get_db),
):
    task = service.get_task(db, task_id, lock=True)
    if task.status not in OPEN_TASK:
        raise Conflict("This task is already closed.")
    task.incentive = body.amount
    audit.record(db, actor, "update", "operations", f"Incentive on {task.code}", task, {"amount": body.amount})
    db.commit()
    return {"data": {"message": "Incentive saved."}}


@admin.post("/orders/{order_id}/delivery", response_model=Data[TaskOut])
def create_missing_leg(
    order_id: uuid.UUID,
    kind: TaskKind,
    actor: User = Depends(require_permission("operations:write")),
    db: Session = Depends(get_db),
):
    """Re-open a leg after staff cancelled it."""
    order = orders.get_order(db, order_id, lock=True)
    allowed = (OrderStatus.ASSIGNED,) if kind == TaskKind.PICKUP else (OrderStatus.READY, OrderStatus.CANCELLED)
    existing = db.scalar(
        select(DeliveryTask.id).where(
            DeliveryTask.order_id == order.id, DeliveryTask.kind == kind, DeliveryTask.status.in_(OPEN_TASK)
        )
    )
    if order.status not in allowed or existing:
        raise Conflict("A new trip is not needed for this order.")
    task = service.create_task(db, order, kind, local_today())
    audit.record(db, actor, "create", "operations", f"Created {kind.value} for #{order.code}", task)
    db.commit()
    return {"data": task_out(task, AccountType.ADMIN)}


@admin.get("/live", response_model=Data[list[dict]])
def live(_: User = Depends(require_permission("operations:read")), db: Session = Depends(get_db)):
    """Positions of riders on a trip, for the live map."""
    rows = db.scalars(
        select(DeliveryTask).where(
            DeliveryTask.status.in_(OPEN_TASK),
            DeliveryTask.status.not_in((TaskStatus.PENDING, TaskStatus.ASSIGNED)),
        )
    )
    data = []
    for task in rows:
        rider = task.rider
        distance = haversine_km(
            rider.latitude, rider.longitude, task.destination_latitude, task.destination_longitude
        )
        data.append(
            {
                "task_id": task.id,
                "order_id": task.order_id,
                "order_code": task.order.code,
                "kind": task.kind,
                "status": task.status,
                "rider_id": rider.id,
                "rider_name": rider.user.full_name,
                "latitude": rider.latitude,
                "longitude": rider.longitude,
                "location_at": rider.location_at,
                "remaining_km": None if distance is None else round(distance, 2),
                "origin": [task.origin_latitude, task.origin_longitude],
                "destination": [task.destination_latitude, task.destination_longitude],
            }
        )
    return {"data": data}
