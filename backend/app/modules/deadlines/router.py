import uuid
from datetime import date, datetime
from typing import Literal

from fastapi import APIRouter, Depends, Query
from pydantic import Field
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.core.dependencies import require_permission, verified_workshop
from app.core.errors import Forbidden
from app.core.http import Data, Page, PageParams, Schema, paginate
from app.modules.deadlines import service
from app.modules.deadlines.models import (
    AlertStatus,
    AlertType,
    DeadlineAlert,
    ExtensionRequest,
    ExtensionStatus,
    RiskLevel,
)
from app.modules.orders import service as orders
from app.modules.orders.models import Order, OrderStatus
from app.modules.orders.schemas import OrderSummary
from app.modules.platform import audit, settings_service
from app.modules.tailors import service as tailors
from app.modules.tailors.models import Workshop
from app.modules.users.models import User
from app.utils.dates import sql_local_date

tailor = APIRouter(prefix="/deadlines", tags=["Deadlines"])
admin = APIRouter(prefix="/admin/deadlines", tags=["Admin: Deadlines & SLA"])
Read = Depends(require_permission("deadlines:read"))
Write = Depends(require_permission("deadlines:write"))


class ExtensionIn(Schema):
    order_id: uuid.UUID
    requested_due: date
    reason: str = Field(min_length=3, max_length=300)


class ExtensionOut(Schema):
    id: uuid.UUID
    order_id: uuid.UUID
    order_code: str
    customer_name: str
    workshop_name: str | None
    current_due: date
    requested_due: date
    reason: str
    status: ExtensionStatus
    review_note: str | None
    created_at: datetime
    reviewed_at: datetime | None


class ReviewIn(Schema):
    approve: bool
    note: str | None = Field(None, max_length=300)


class RiskOut(OrderSummary):
    risk_score: int
    risk_level: RiskLevel
    hours_left: float
    delayed: bool
    risk_reason: str


class AlertOut(Schema):
    id: uuid.UUID
    order_id: uuid.UUID
    order_code: str
    customer_name: str
    workshop_name: str | None
    alert_type: AlertType
    risk_level: RiskLevel
    risk_score: int
    reason: str
    status: AlertStatus
    resolution: str | None
    escalated_to: uuid.UUID | None
    due_date: date
    created_at: datetime


class AlertActionIn(Schema):
    status: AlertStatus
    note: str = Field(min_length=2, max_length=300)


class EscalateIn(Schema):
    manager_id: uuid.UUID
    note: str = Field(min_length=3, max_length=300)


class WorkloadOut(Schema):
    workshop_id: uuid.UUID
    name: str
    code: str
    current_orders: int
    weekly_capacity: int
    utilization_percent: int
    status: Literal["overloaded", "active", "available"]


def _extension_out(row: ExtensionRequest) -> ExtensionOut:
    order = row.order
    return ExtensionOut(
        **{
            k: getattr(row, k)
            for k in (
                "id",
                "order_id",
                "current_due",
                "requested_due",
                "reason",
                "status",
                "review_note",
                "created_at",
                "reviewed_at",
            )
        },
        order_code=order.code,
        customer_name=order.customer.user.full_name,
        workshop_name=order.workshop.name if order.workshop else None,
    )


def _alert_out(row: DeadlineAlert) -> AlertOut:
    order = row.order
    return AlertOut(
        **{
            k: getattr(row, k)
            for k in (
                "id",
                "order_id",
                "alert_type",
                "risk_level",
                "risk_score",
                "reason",
                "status",
                "resolution",
                "escalated_to",
                "created_at",
            )
        },
        order_code=order.code,
        customer_name=order.customer.user.full_name,
        workshop_name=order.workshop.name if order.workshop else None,
        due_date=order.due_date,
    )


def risk_out(order: Order) -> RiskOut:
    risk = service.order_risk(order)
    return RiskOut(
        **orders.summary(order).model_dump(),
        risk_score=risk.score,
        risk_level=risk.level,
        hours_left=round(risk.hours_left, 1),
        delayed=risk.delayed,
        risk_reason=risk.reason,
    )


# ---------------------------------------------------------------- tailor


@tailor.post("/extensions", status_code=201, response_model=Data[ExtensionOut])
def request_extension(
    body: ExtensionIn, workshop: Workshop = Depends(verified_workshop), db: Session = Depends(get_db)
):
    order = orders.get_order(db, body.order_id, lock=True)
    if order.workshop_id != workshop.id or order.status == OrderStatus.AWAITING_ACCEPTANCE:
        raise Forbidden("This order is not assigned to your workshop.")
    row = service.request_extension(db, order, workshop.tailor.user, body.requested_due, body.reason)
    return {"data": _extension_out(row)}


@tailor.get("/extensions", response_model=Data[list[ExtensionOut]])
def my_extensions(workshop: Workshop = Depends(verified_workshop), db: Session = Depends(get_db)):
    rows = db.scalars(
        select(ExtensionRequest)
        .join(Order, Order.id == ExtensionRequest.order_id)
        .where(Order.workshop_id == workshop.id)
        .order_by(ExtensionRequest.created_at.desc())
        .limit(100)
    )
    return {"data": [_extension_out(r) for r in rows]}


# ---------------------------------------------------------------- admin


@admin.get("/dashboard", response_model=Data[dict])
def dashboard(days: int = 30, _: User = Read, db: Session = Depends(get_db)):
    since = func.now() - func.make_interval(0, 0, 0, max(1, min(days, 365)))
    ready_day = sql_local_date(Order.ready_at)
    finished, on_time = db.execute(
        select(func.count(), func.count().filter(ready_day <= Order.due_date)).where(
            Order.ready_at.is_not(None), Order.ready_at >= since
        )
    ).one()
    active = db.scalars(select(Order).where(Order.status.in_(service.IN_PROGRESS))).all()
    risks = [service.order_risk(o) for o in active]
    threshold = settings_service.get(db, "deadlines")["at_risk_threshold"]
    trend = db.execute(
        select(ready_day, func.count(), func.count().filter(ready_day <= Order.due_date))
        .where(Order.ready_at.is_not(None), Order.ready_at >= since)
        .group_by(ready_day)
        .order_by(ready_day)
    ).all()
    return {
        "data": {
            "total_orders": db.scalar(select(func.count()).select_from(Order).where(Order.created_at >= since)),
            "on_time": on_time,
            "late_finished": finished - on_time,
            "sla_percent": round(on_time * 100 / finished) if finished else None,
            "active": len(active),
            "at_risk": sum(not r.delayed and r.score >= threshold for r in risks),
            "delayed": sum(r.delayed for r in risks),
            "risk_levels": {level.value: sum(r.level == level for r in risks) for level in RiskLevel},
            "trend": [{"date": d, "on_time": ok, "late": total - ok} for d, total, ok in trend],
        }
    }


@admin.get("/orders", response_model=Data[list[RiskOut]])
def risk_orders(
    view: Literal["approaching", "at_risk", "delayed", "urgent"] = "at_risk",
    hours: int = Query(48, ge=1, le=720),
    level: RiskLevel | None = None,
    _: User = Read,
    db: Session = Depends(get_db),
):
    config = settings_service.get(db, "deadlines")
    rows = [risk_out(o) for o in db.scalars(select(Order).where(Order.status.in_(service.IN_PROGRESS)))]
    filters = {
        "approaching": lambda r: not r.delayed and r.hours_left <= hours,
        "at_risk": lambda r: not r.delayed and r.risk_score >= min(config["at_risk_threshold"], 60),
        "delayed": lambda r: r.delayed,
        "urgent": lambda r: r.risk_score >= config["escalation_threshold"],
    }
    rows = [r for r in rows if filters[view](r) and (level is None or r.risk_level == level)]
    rows.sort(key=lambda r: (r.hours_left, -r.risk_score))
    return {"data": rows[:500]}


@admin.get("/orders/{order_id}", response_model=Data[RiskOut])
def risk_detail(order_id: uuid.UUID, _: User = Read, db: Session = Depends(get_db)):
    return {"data": risk_out(orders.get_order(db, order_id))}


@admin.post("/orders/{order_id}/escalate", response_model=Data[AlertOut])
def escalate(order_id: uuid.UUID, body: EscalateIn, actor: User = Write, db: Session = Depends(get_db)):
    order = orders.get_order(db, order_id, lock=True)
    return {"data": _alert_out(service.escalate(db, actor, order, body.manager_id, body.note))}


@admin.get("/alerts", response_model=Page[AlertOut])
def alerts(
    alert_type: AlertType | None = None,
    status: AlertStatus | None = None,
    params: PageParams = Depends(),
    _: User = Read,
    db: Session = Depends(get_db),
):
    stmt = select(DeadlineAlert)
    if alert_type:
        stmt = stmt.where(DeadlineAlert.alert_type == alert_type)
    if status:
        stmt = stmt.where(DeadlineAlert.status == status)
    page = paginate(
        db,
        stmt,
        params,
        {"risk_score": DeadlineAlert.risk_score, "created_at": DeadlineAlert.created_at},
        DeadlineAlert.risk_score.desc(),
    )
    page["data"] = [_alert_out(a) for a in page["data"]]
    return page


@admin.post("/alerts/{alert_id}", response_model=Data[AlertOut])
def act(alert_id: uuid.UUID, body: AlertActionIn, actor: User = Write, db: Session = Depends(get_db)):
    return {"data": _alert_out(service.resolve_alert(db, actor, alert_id, body.status, body.note))}


@admin.get("/extensions", response_model=Page[ExtensionOut])
def extensions(
    status: ExtensionStatus | None = None,
    params: PageParams = Depends(),
    _: User = Read,
    db: Session = Depends(get_db),
):
    stmt = select(ExtensionRequest)
    if status:
        stmt = stmt.where(ExtensionRequest.status == status)
    page = paginate(db, stmt, params, default_sort=ExtensionRequest.created_at.desc())
    page["data"] = [_extension_out(r) for r in page["data"]]
    return page


@admin.post("/extensions/{request_id}", response_model=Data[ExtensionOut])
def review(request_id: uuid.UUID, body: ReviewIn, actor: User = Write, db: Session = Depends(get_db)):
    row = service.review_extension(db, actor, request_id, body.approve, body.note)
    return {"data": _extension_out(row)}


@admin.get("/workload", response_model=Data[list[WorkloadOut]])
def workload(_: User = Read, db: Session = Depends(get_db)):
    rows = []
    for workshop in db.scalars(tailors.public_query()).unique():
        current = tailors.workload(db, workshop.id)
        used = round(current * 100 / workshop.weekly_capacity)
        rows.append(
            WorkloadOut(
                workshop_id=workshop.id,
                name=workshop.name,
                code=workshop.tailor.code,
                current_orders=current,
                weekly_capacity=workshop.weekly_capacity,
                utilization_percent=used,
                status="overloaded" if used >= 85 else "active" if used >= 40 else "available",
            )
        )
    rows.sort(key=lambda r: -r.utilization_percent)
    return {"data": rows}


@admin.post("/scan", response_model=Data[dict])
def run_scan(actor: User = Write, db: Session = Depends(get_db)):
    audit.record(db, actor, "scan", "deadlines", "Deadline scan run manually")
    return {"data": service.scan(db)}


@admin.get("/config", response_model=Data[dict])
def config(_: User = Read, db: Session = Depends(get_db)):
    return {"data": settings_service.get(db, "deadlines")}


@admin.put("/config", response_model=Data[dict])
def save_config(body: dict, actor: User = Write, db: Session = Depends(get_db)):
    value = settings_service.update(db, "deadlines", body, actor.id)
    audit.record(db, actor, "update", "deadlines", "Deadline alert configuration changed", changes=body)
    db.commit()
    return {"data": value}
