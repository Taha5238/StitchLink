"""Deadline risk scoring, alerts, escalation and extension requests."""

import time
import uuid
from dataclasses import dataclass
from datetime import date, datetime

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.database import SessionLocal, utcnow
from app.core.errors import Conflict, Invalid, NotFound
from app.modules.ai_measurements.models import AiFeature, AiRequest, AiResult
from app.modules.deadlines.models import (
    AlertStatus,
    AlertType,
    DeadlineAlert,
    ExtensionRequest,
    ExtensionStatus,
    RiskLevel,
)
from app.modules.notifications.service import notify, notify_admins
from app.modules.orders.models import Order, OrderStatus
from app.modules.orders.state import add_history
from app.modules.platform import audit, settings_service
from app.modules.users.models import User
from app.utils.dates import end_of_day, local_today

# Work still owed by the tailor; once ready the production deadline is met.
IN_PROGRESS = (
    OrderStatus.PLACED,
    OrderStatus.AWAITING_ACCEPTANCE,
    OrderStatus.ASSIGNED,
    OrderStatus.AT_WORKSHOP,
    OrderStatus.IN_PRODUCTION,
    OrderStatus.QUALITY_CHECK,
)
MODEL = "deadline-risk-v1"


@dataclass
class Risk:
    score: int
    level: RiskLevel
    hours_left: float
    delayed: bool
    reason: str


def assess(progress: int, created_at: datetime, due: date, now: datetime, assigned: bool = True) -> Risk:
    """Compare the work left with the time left. 50 means exactly on pace."""
    deadline = end_of_day(due)
    hours_left = (deadline - now).total_seconds() / 3600
    if hours_left <= 0:
        return Risk(100, RiskLevel.HIGH, hours_left, True, f"{-hours_left:.0f} hours past the due date")
    total_hours = max((deadline - created_at).total_seconds() / 3600, 1)
    work_left = max(0.0, 1 - progress / 100)
    time_left = min(1.0, hours_left / total_hours)
    score = 100 * work_left / (work_left + time_left) if work_left else 0
    reason = f"{progress}% done with {hours_left:.0f} hours left"
    if hours_left < 24 and progress < 80:
        score = max(score, 70 + (80 - progress) / 80 * 30)
    if not assigned and hours_left < 72:
        score, reason = max(score, 85.0), "No tailor has accepted the order yet"
    score = round(min(score, 99))
    level = RiskLevel.HIGH if score >= 80 else RiskLevel.MEDIUM if score >= 60 else RiskLevel.LOW
    return Risk(score, level, hours_left, False, reason)


def order_risk(order: Order, now: datetime | None = None) -> Risk:
    return assess(
        order.progress, order.created_at, order.due_date, now or utcnow(), assigned=order.accepted_at is not None
    )


def _wanted_alerts(risk: Risk, config: dict) -> set[AlertType]:
    toggles = config["alerts"]
    wanted = set()
    if risk.delayed:
        if toggles["delayed"]:
            wanted.add(AlertType.DELAYED)
    else:
        if toggles["reminder"] and risk.hours_left <= config["approaching_hours"]:
            wanted.add(AlertType.APPROACHING)
        if toggles["at_risk"] and risk.score >= config["at_risk_threshold"]:
            wanted.add(AlertType.AT_RISK)
    if toggles["escalation"] and risk.score >= config["escalation_threshold"]:
        wanted.add(AlertType.ESCALATION)
    return wanted


def _announce(db: Session, order: Order, kind: AlertType, risk: Risk) -> None:
    data = {"order_id": str(order.id)}
    tailor = order.workshop.tailor.user_id if order.workshop else None
    if kind == AlertType.APPROACHING and tailor:
        notify(db, tailor, "deadline.approaching", data, order_code=order.code, due_date=f"{order.due_date:%d %b}")
    elif kind == AlertType.DELAYED and tailor:
        notify(db, tailor, "deadline.delayed", data, order_code=order.code)
    if kind != AlertType.APPROACHING:
        permission = "deadlines:write" if kind == AlertType.ESCALATION else "deadlines:read"
        title = {"at_risk": "Order at risk", "delayed": "Order delayed", "escalation": "Escalation"}[kind.value]
        notify_admins(db, permission, title, f"Order #{order.code}: {risk.reason}", data)


def scan(db: Session | None = None) -> dict[str, int]:
    """Scheduler job: open, refresh and resolve alerts for every unfinished order."""
    if db is None:
        with SessionLocal() as own:
            return scan(own)
    started = time.perf_counter()
    config = settings_service.get(db, "deadlines")
    now = utcnow()
    orders = db.scalars(select(Order).where(Order.status.in_(IN_PROGRESS))).all()
    open_alerts: dict[tuple, DeadlineAlert] = {
        (a.order_id, a.alert_type): a
        for a in db.scalars(select(DeadlineAlert).where(DeadlineAlert.status != AlertStatus.RESOLVED))
    }
    counts = {"analyzed": len(orders), "created": 0, "resolved": 0, "high": 0, "medium": 0, "low": 0}
    wanted_keys = set()
    for order in orders:
        risk = order_risk(order, now)
        counts[risk.level.value] += 1
        for kind in _wanted_alerts(risk, config):
            key = (order.id, kind)
            wanted_keys.add(key)
            alert = open_alerts.get(key)
            if alert is None:
                db.add(
                    DeadlineAlert(
                        order_id=order.id,
                        alert_type=kind,
                        risk_level=risk.level,
                        risk_score=risk.score,
                        reason=risk.reason,
                    )
                )
                counts["created"] += 1
                _announce(db, order, kind, risk)
            else:
                alert.risk_level, alert.risk_score, alert.reason = risk.level, risk.score, risk.reason
    for key, alert in open_alerts.items():
        manual = key[1] == AlertType.ESCALATION and alert.escalated_to
        if key not in wanted_keys and not manual:
            alert.status, alert.resolved_at = AlertStatus.RESOLVED, now
            alert.resolution = alert.resolution or "No longer applies"
            counts["resolved"] += 1
    if orders:
        request = AiRequest(
            id=uuid.uuid4(),
            feature=AiFeature.RISK,
            provider="rule_engine",
            model=MODEL,
            success=True,
            latency_ms=int((time.perf_counter() - started) * 1000),
        )
        db.add(request)
        db.flush()
        db.add(AiResult(request_id=request.id, payload=counts))
    db.commit()
    return counts


def resolve_alert(db: Session, actor: User, alert_id: uuid.UUID, status: AlertStatus, note: str) -> DeadlineAlert:
    alert = db.get(DeadlineAlert, alert_id)
    if alert is None:
        raise NotFound("Alert was not found.")
    if alert.status == AlertStatus.RESOLVED:
        raise Conflict("This alert is already resolved.")
    if status == AlertStatus.OPEN:
        raise Invalid("Move the alert forward.")
    alert.status, alert.resolution = status, note
    if status == AlertStatus.RESOLVED:
        alert.resolved_at = utcnow()
    add_history(db, alert.order, "deadline_note", actor, note)
    audit.record(db, actor, "update", "deadlines", f"Alert on #{alert.order.code}: {note}", alert)
    db.commit()
    return alert


def escalate(db: Session, actor: User, order: Order, manager_id: uuid.UUID, note: str) -> DeadlineAlert:
    manager = db.get(User, manager_id)
    if manager is None or "deadlines:write" not in manager.permission_codes:
        raise Invalid("Choose a manager who handles deadlines.")
    risk = order_risk(order)
    alert = db.scalar(
        select(DeadlineAlert).where(
            DeadlineAlert.order_id == order.id,
            DeadlineAlert.alert_type == AlertType.ESCALATION,
            DeadlineAlert.status != AlertStatus.RESOLVED,
        )
    ) or DeadlineAlert(order_id=order.id, alert_type=AlertType.ESCALATION)
    alert.risk_level, alert.risk_score, alert.reason = risk.level, risk.score, note
    alert.escalated_to, alert.status = manager.id, AlertStatus.IN_RESOLUTION
    db.add(alert)
    notify(
        db,
        manager.id,
        "admin.alert",
        {"order_id": str(order.id)},
        title="Order escalated to you",
        message=f"Order #{order.code}: {note}",
    )
    add_history(db, order, "escalated", actor, note)
    audit.record(db, actor, "escalate", "deadlines", f"Escalated #{order.code}", order)
    db.commit()
    return alert


def request_extension(db: Session, order: Order, user: User, new_due: date, reason: str) -> ExtensionRequest:
    if order.status not in IN_PROGRESS:
        raise Conflict("This order does not need an extension.", code="invalid_order_state")
    if new_due <= order.due_date or new_due < local_today():
        raise Invalid("Choose a date after the current deadline.")
    if (new_due - order.due_date).days > 60:
        raise Invalid("Extensions are limited to 60 days.")
    pending = db.scalar(
        select(ExtensionRequest.id).where(
            ExtensionRequest.order_id == order.id, ExtensionRequest.status == ExtensionStatus.PENDING
        )
    )
    if pending:
        raise Conflict("An extension request is already waiting for review.")
    row = ExtensionRequest(
        order=order, requested_by=user.id, current_due=order.due_date, requested_due=new_due, reason=reason
    )
    db.add(row)
    add_history(db, order, "extension_requested", user, reason)
    if settings_service.get(db, "deadlines")["alerts"]["extension"]:
        notify_admins(
            db,
            "deadlines:write",
            "Deadline extension request",
            f"Order #{order.code}: {reason}",
            {"order_id": str(order.id)},
        )
    db.commit()
    return row


def review_extension(db: Session, actor: User, row_id: uuid.UUID, approve: bool, note: str | None):
    db.execute(select(ExtensionRequest.id).where(ExtensionRequest.id == row_id).with_for_update())
    row = db.get(ExtensionRequest, row_id, populate_existing=True)
    if row is None:
        raise NotFound("Request was not found.")
    if row.status != ExtensionStatus.PENDING:
        raise Conflict("This request was already reviewed.")
    if not approve and not note:
        raise Invalid("Give a reason for the rejection.")
    order = row.order
    row.status = ExtensionStatus.APPROVED if approve else ExtensionStatus.REJECTED
    row.reviewed_by, row.reviewed_at, row.review_note = actor.id, utcnow(), note
    if approve:
        order.due_date = row.requested_due
        add_history(db, order, "deadline_extended", actor, f"New date {row.requested_due:%d %b %Y}")
        notify(
            db,
            order.customer.user_id,
            "order.deadline_changed",
            {"order_id": str(order.id)},
            order_code=order.code,
            due_date=f"{order.due_date:%d %b %Y}",
        )
    if order.workshop:
        notify(
            db,
            order.workshop.tailor.user_id,
            "deadline.extension_reviewed",
            {"order_id": str(order.id)},
            order_code=order.code,
            result="approved" if approve else "declined",
            note=note or "",
        )
    audit.record(db, actor, "approve" if approve else "reject", "deadlines", f"Extension for #{order.code}", row)
    db.commit()
    return row
