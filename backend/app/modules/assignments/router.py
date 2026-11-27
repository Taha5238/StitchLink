"""Tailor responses to requests, and the admin assignment desk."""

import uuid
from datetime import datetime
from decimal import Decimal

from fastapi import APIRouter, Depends
from pydantic import Field
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.database import get_db, utcnow
from app.core.dependencies import require_permission, verified_workshop
from app.core.http import Data, Message, Page, PageParams, Schema, get_or_404, like, paginate
from app.modules.assignments import engine
from app.modules.assignments.models import (
    AssigneeType,
    Assignment,
    AssignmentSource,
    AssignmentStatus,
)
from app.modules.logistics.models import OPEN_TASK, DeliveryTask, TaskKind, TaskStatus
from app.modules.orders import service as orders
from app.modules.orders.models import Order, OrderStatus
from app.modules.orders.schemas import OrderSummary
from app.modules.platform import audit, settings_service
from app.modules.tailors.models import Workshop
from app.modules.users.models import User
from app.utils.dates import sql_local_date

router = APIRouter(prefix="/assignments", tags=["Assignments"])
admin = APIRouter(prefix="/admin/assignments", tags=["Admin: Assignments"])
Read = Depends(require_permission("assignments:read"))
Write = Depends(require_permission("assignments:write"))


class ReasonIn(Schema):
    reason: str = Field(min_length=2, max_length=300)


class AssignTailorIn(Schema):
    order_id: uuid.UUID
    workshop_id: uuid.UUID
    reason: str | None = Field(None, max_length=300)


class AssignRiderIn(Schema):
    task_id: uuid.UUID
    rider_id: uuid.UUID
    reason: str | None = Field(None, max_length=300)


class RequestOut(OrderSummary):
    offered_at: datetime
    expires_at: datetime | None
    area: str | None


class CandidateOut(Schema):
    id: uuid.UUID
    name: str
    code: str
    rating: Decimal
    rating_count: int
    eligible: bool
    reasons: list[str]
    score: float
    breakdown: dict[str, float]
    distance_km: float | None
    workload: int
    utilization_percent: int
    on_time_percent: int | None


class AssignmentOut(Schema):
    id: uuid.UUID
    order_id: uuid.UUID
    order_code: str
    assignee_type: AssigneeType
    assignee_id: uuid.UUID
    assignee_name: str
    task_id: uuid.UUID | None
    status: AssignmentStatus
    source: AssignmentSource
    score: Decimal | None
    reason: str | None
    response_reason: str | None
    assigned_by_name: str
    created_at: datetime
    responded_at: datetime | None


class Dashboard(Schema):
    total: int
    auto: int
    manual: int
    customer_choice: int
    unassigned: int
    awaiting_acceptance: int
    reassigned: int
    rejected: int
    pending_rider_tasks: int
    average_response_minutes: float | None
    acceptance_percent: int
    trend: list[dict]


class UnassignedOut(OrderSummary):
    priority: str
    declined_by: int


def candidate_out(c: engine.Candidate) -> CandidateOut:
    subject = c.subject
    name = subject.name if isinstance(subject, Workshop) else subject.user.full_name
    code = subject.tailor.code if isinstance(subject, Workshop) else subject.code
    return CandidateOut(
        id=subject.id,
        name=name,
        code=code,
        rating=subject.rating_avg,
        rating_count=subject.rating_count,
        eligible=c.eligible,
        reasons=c.reasons,
        score=c.score,
        breakdown=c.breakdown,
        distance_km=c.distance_km,
        workload=c.workload,
        utilization_percent=c.utilization_percent,
        on_time_percent=c.on_time_percent,
    )


def priority_of(order: Order) -> str:
    days = (order.due_date - utcnow().date()).days
    if order.urgency == "express" or days <= 2:
        return "high"
    return "medium" if order.urgency == "fast" or days <= 4 else "low"


# ---------------------------------------------------------------- tailor


@router.get("/requests", response_model=Data[list[RequestOut]])
def requests(workshop: Workshop = Depends(verified_workshop), db: Session = Depends(get_db)):
    rows = db.execute(
        select(Assignment, Order)
        .join(Order, Order.id == Assignment.order_id)
        .where(
            Assignment.workshop_id == workshop.id,
            Assignment.status == AssignmentStatus.OFFERED,
            (Assignment.expires_at.is_(None)) | (Assignment.expires_at > utcnow()),
        )
        .order_by(Order.due_date)
    ).all()
    data = []
    for assignment, order in rows:
        from app.modules.customers.models import CustomerAddress

        address_id = order.pickup_address_id or order.delivery_address_id
        address = db.get(CustomerAddress, address_id) if address_id else None
        data.append(
            RequestOut(
                **orders.summary(order).model_dump(),
                offered_at=assignment.created_at,
                expires_at=assignment.expires_at,
                area=f"{address.area}, {address.city}" if address else None,
            )
        )
    return {"data": data}


@router.post("/orders/{order_id}/accept", response_model=Data[Message])
def accept(order_id: uuid.UUID, workshop: Workshop = Depends(verified_workshop), db: Session = Depends(get_db)):
    engine.accept_offer(db, workshop, order_id)
    return {"data": {"message": "Order accepted."}}


@router.post("/orders/{order_id}/reject", response_model=Data[Message])
def reject(
    order_id: uuid.UUID,
    body: ReasonIn,
    workshop: Workshop = Depends(verified_workshop),
    db: Session = Depends(get_db),
):
    engine.reject_offer(db, workshop, order_id, body.reason)
    return {"data": {"message": "Order rejected."}}


@router.post("/orders/{order_id}/withdraw", response_model=Data[Message])
def withdraw(
    order_id: uuid.UUID,
    body: ReasonIn,
    workshop: Workshop = Depends(verified_workshop),
    db: Session = Depends(get_db),
):
    engine.withdraw_accepted(db, workshop, order_id, body.reason)
    return {"data": {"message": "Order returned for reassignment."}}


# ---------------------------------------------------------------- admin


def _out(db: Session, row: Assignment) -> AssignmentOut:
    order = db.get(Order, row.order_id)
    is_tailor = row.assignee_type == AssigneeType.TAILOR
    actor = db.get(User, row.assigned_by) if row.assigned_by else None
    return AssignmentOut(
        id=row.id,
        order_id=row.order_id,
        order_code=order.code,
        assignee_type=row.assignee_type,
        assignee_id=row.workshop_id if is_tailor else row.rider_id,
        assignee_name=row.workshop.name if is_tailor else row.rider.user.full_name,
        task_id=row.task_id,
        status=row.status,
        source=row.source,
        score=row.score,
        reason=row.reason,
        response_reason=row.response_reason,
        assigned_by_name=actor.full_name
        if actor
        else ("Customer choice" if row.source == "customer" else "System"),
        created_at=row.created_at,
        responded_at=row.responded_at,
    )


@admin.get("/dashboard", response_model=Data[Dashboard])
def dashboard(days: int = 30, _: User = Read, db: Session = Depends(get_db)):
    since = func.now() - func.make_interval(0, 0, 0, max(1, min(days, 365)))
    base = (Assignment.assignee_type == AssigneeType.TAILOR, Assignment.created_at >= since)
    by_source = dict(
        db.execute(select(Assignment.source, func.count()).where(*base).group_by(Assignment.source)).all()
    )
    by_status = dict(
        db.execute(select(Assignment.status, func.count()).where(*base).group_by(Assignment.status)).all()
    )
    response = db.scalar(
        select(func.avg(func.extract("epoch", Assignment.responded_at - Assignment.created_at) / 60)).where(
            *base, Assignment.responded_at.is_not(None)
        )
    )
    day = sql_local_date(Assignment.created_at)
    trend = db.execute(
        select(day, Assignment.source, func.count()).where(*base).group_by(day, Assignment.source).order_by(day)
    ).all()
    accepted = by_status.get(AssignmentStatus.ACCEPTED, 0) + by_status.get(AssignmentStatus.COMPLETED, 0)
    answered = accepted + by_status.get(AssignmentStatus.REJECTED, 0) + by_status.get(AssignmentStatus.EXPIRED, 0)
    count = lambda *where: db.scalar(select(func.count()).select_from(Order).where(*where))  # noqa: E731
    return {
        "data": Dashboard(
            total=sum(by_source.values()),
            auto=by_source.get(AssignmentSource.AUTO, 0),
            manual=by_source.get(AssignmentSource.MANUAL, 0),
            customer_choice=by_source.get(AssignmentSource.CUSTOMER, 0),
            unassigned=count(Order.status == OrderStatus.PLACED),
            awaiting_acceptance=count(Order.status == OrderStatus.AWAITING_ACCEPTANCE),
            reassigned=by_status.get(AssignmentStatus.REASSIGNED, 0),
            rejected=by_status.get(AssignmentStatus.REJECTED, 0),
            pending_rider_tasks=db.scalar(
                select(func.count()).select_from(DeliveryTask).where(DeliveryTask.status == TaskStatus.PENDING)
            ),
            average_response_minutes=None if response is None else round(float(response), 1),
            acceptance_percent=round(accepted * 100 / answered) if answered else 0,
            trend=[{"date": d, "source": source, "count": n} for d, source, n in trend],
        )
    }


@admin.get("/unassigned", response_model=Page[UnassignedOut])
def unassigned(params: PageParams = Depends(), _: User = Read, db: Session = Depends(get_db)):
    stmt = select(Order).where(Order.status == OrderStatus.PLACED)
    if params.q:
        stmt = stmt.where(Order.code.ilike(like(params.q.lstrip("#"))))
    page = paginate(db, stmt, params, {"due_date": Order.due_date, "created_at": Order.created_at}, Order.due_date)
    data = []
    for order in page["data"]:
        declined = db.scalar(
            select(func.count())
            .select_from(Assignment)
            .where(Assignment.order_id == order.id, Assignment.assignee_type == AssigneeType.TAILOR)
        )
        data.append(
            UnassignedOut(**orders.summary(order).model_dump(), priority=priority_of(order), declined_by=declined)
        )
    page["data"] = data
    return page


@admin.get("/orders/{order_id}/recommendations", response_model=Data[list[CandidateOut]])
def recommendations(order_id: uuid.UUID, actor: User = Read, db: Session = Depends(get_db)):
    order = orders.get_order(db, order_id)
    return {"data": [candidate_out(c) for c in engine.recommend(db, order, actor)]}


@admin.post("/tailor", response_model=Data[AssignmentOut])
def assign_tailor(body: AssignTailorIn, actor: User = Write, db: Session = Depends(get_db)):
    row = engine.assign_manually(db, body.order_id, body.workshop_id, actor, body.reason)
    return {"data": _out(db, row)}


@admin.post("/orders/{order_id}/auto", response_model=Data[Message])
def run_auto(order_id: uuid.UUID, actor: User = Write, db: Session = Depends(get_db)):
    order = orders.get_order(db, order_id, lock=True)
    assignment = engine.auto_assign(db, order)
    audit.record(db, actor, "auto_assign", "assignments", f"Automatic assignment run for #{order.code}", order)
    db.commit()
    message = "Offered to a tailor." if assignment else "No eligible tailor, or the order is not waiting for one."
    return {"data": {"message": message}}


@admin.get("/rider-tasks/{task_id}/candidates", response_model=Data[list[CandidateOut]])
def candidates_for_task(task_id: uuid.UUID, _: User = Read, db: Session = Depends(get_db)):
    task = get_or_404(db, DeliveryTask, task_id, "Task")
    return {"data": [candidate_out(c) for c in engine.rider_candidates(db, task)]}


@admin.post("/rider", response_model=Data[AssignmentOut])
def assign_rider(body: AssignRiderIn, actor: User = Write, db: Session = Depends(get_db)):
    row = engine.assign_rider_manually(db, body.task_id, body.rider_id, actor, body.reason)
    return {"data": _out(db, row)}


@admin.get("/rider-queue", response_model=Data[dict])
def rider_queue(_: User = Read, db: Session = Depends(get_db)):
    counts = {}
    for kind in TaskKind:
        counts[f"pending_{kind.value}"] = db.scalar(
            select(func.count())
            .select_from(DeliveryTask)
            .where(DeliveryTask.kind == kind, DeliveryTask.status == TaskStatus.PENDING)
        )
    counts["assigned"] = db.scalar(
        select(func.count())
        .select_from(DeliveryTask)
        .where(DeliveryTask.status.in_(OPEN_TASK), DeliveryTask.status != TaskStatus.PENDING)
    )
    return {"data": counts}


@admin.get("/history", response_model=Page[AssignmentOut])
def history(
    assignee_type: AssigneeType | None = None,
    status: AssignmentStatus | None = None,
    order_id: uuid.UUID | None = None,
    params: PageParams = Depends(),
    _: User = Read,
    db: Session = Depends(get_db),
):
    stmt = select(Assignment).join(Order, Order.id == Assignment.order_id)
    if assignee_type:
        stmt = stmt.where(Assignment.assignee_type == assignee_type)
    if status:
        stmt = stmt.where(Assignment.status == status)
    if order_id:
        stmt = stmt.where(Assignment.order_id == order_id)
    if params.q:
        stmt = stmt.where(Order.code.ilike(like(params.q.lstrip("#"))))
    page = paginate(db, stmt, params, {"created_at": Assignment.created_at}, Assignment.created_at.desc())
    page["data"] = [_out(db, r) for r in page["data"]]
    return page


@admin.get("/config", response_model=Data[dict])
def config(_: User = Read, db: Session = Depends(get_db)):
    return {"data": settings_service.get(db, "assignment")}


@admin.put("/config", response_model=Data[dict])
def save_config(body: dict, actor: User = Write, db: Session = Depends(get_db)):
    value = settings_service.update(db, "assignment", body, actor.id)
    audit.record(db, actor, "update", "assignments", "Automatic assignment configuration changed", changes=body)
    db.commit()
    return {"data": value}
