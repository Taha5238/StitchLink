"""Metrics over the AI request log, and threshold alerts."""

from datetime import timedelta
from decimal import Decimal

from sqlalchemy import Integer, func, select
from sqlalchemy.orm import Session

from app.core.database import SessionLocal, utcnow
from app.modules.ai_measurements.models import AiAlertRule, AiFeature, AiRequest, AiResult
from app.modules.assignments.models import AssigneeType, Assignment, AssignmentSource, AssignmentStatus
from app.modules.deadlines.models import AlertType, DeadlineAlert
from app.modules.notifications.service import notify_admins
from app.modules.platform import settings_service
from app.utils.dates import BUSINESS_TZ, sql_local_date

ALERT_TYPES = {
    "failure_rate": "Failed requests (%) in the window",
    "latency": "Average response time (ms) in the window",
    "error_spike": "Number of errors in the window",
    "usage": "Cost this month as % of the monthly limit",
}


def _since(days: int):
    return func.now() - func.make_interval(0, 0, 0, max(1, min(days, 365)))


def overview(db: Session, days: int, feature: AiFeature | None = None) -> dict:
    where = [AiRequest.created_at >= _since(days)]
    if feature:
        where.append(AiRequest.feature == feature)
    total, ok, latency, tokens_in, tokens_out, cost = db.execute(
        select(
            func.count(),
            func.coalesce(func.sum(AiRequest.success.cast(Integer)), 0),
            func.avg(AiRequest.latency_ms),
            func.coalesce(func.sum(AiRequest.input_tokens), 0),
            func.coalesce(func.sum(AiRequest.output_tokens), 0),
            func.coalesce(func.sum(AiRequest.cost), 0),
        ).where(*where)
    ).one()
    day = sql_local_date(AiRequest.created_at)
    trend = db.execute(
        select(day, func.count(), func.sum(AiRequest.success.cast(Integer)), func.avg(AiRequest.latency_ms))
        .where(*where)
        .group_by(day)
        .order_by(day)
    ).all()
    by_feature = db.execute(
        select(AiRequest.feature, func.count()).where(*where).group_by(AiRequest.feature)
    ).all()
    by_model = db.execute(
        select(
            AiRequest.provider,
            AiRequest.model,
            func.count(),
            func.sum(AiRequest.input_tokens + AiRequest.output_tokens),
            func.avg(AiRequest.latency_ms),
            func.sum(AiRequest.cost),
        )
        .where(*where)
        .group_by(AiRequest.provider, AiRequest.model)
        .order_by(func.count().desc())
    ).all()
    errors = db.execute(
        select(AiRequest.error_type, func.count(), func.max(AiRequest.created_at))
        .where(*where, AiRequest.success.is_(False))
        .group_by(AiRequest.error_type)
        .order_by(func.count().desc())
    ).all()
    failed = total - ok
    return {
        "total": total,
        "succeeded": ok,
        "failed": failed,
        "success_percent": round(ok * 100 / total, 1) if total else None,
        "average_latency_ms": None if latency is None else round(float(latency)),
        "input_tokens": tokens_in,
        "output_tokens": tokens_out,
        "cost": cost,
        "trend": [
            {"date": d, "requests": n, "succeeded": s, "average_latency_ms": round(float(a))}
            for d, n, s, a in trend
        ],
        "by_feature": {f.value: n for f, n in by_feature},
        "by_model": [
            {
                "provider": p,
                "model": m,
                "requests": n,
                "tokens": t,
                "average_latency_ms": round(float(a)),
                "cost": c,
            }
            for p, m, n, t, a, c in by_model
        ],
        "errors": [
            {"error_type": e, "count": n, "percent": round(n * 100 / failed, 1), "last_at": last}
            for e, n, last in errors
        ],
    }


def recommendation_analytics(db: Session, days: int) -> dict:
    """How well rule-engine suggestions match real decisions."""
    rows = db.execute(
        select(Assignment.source, Assignment.status, Assignment.score, Assignment.score_breakdown).where(
            Assignment.assignee_type == AssigneeType.TAILOR, Assignment.created_at >= _since(days)
        )
    ).all()
    good = (AssignmentStatus.ACCEPTED, AssignmentStatus.COMPLETED)
    auto = [r for r in rows if r.source == AssignmentSource.AUTO]
    answered = [r for r in auto if r.status in (*good, AssignmentStatus.REJECTED, AssignmentStatus.EXPIRED)]
    factors: dict[str, list[float]] = {}
    for row in rows:
        for key, value in (row.score_breakdown or {}).items():
            factors.setdefault(key, []).append(value)
    weights = settings_service.get(db, "assignment")["tailor_weights"]
    total_weight = sum(weights.values())
    scores = [r.score for r in rows if r.score is not None]
    recommendations = db.scalar(
        select(func.count())
        .select_from(AiResult)
        .join(AiRequest, AiRequest.id == AiResult.request_id)
        .where(AiRequest.feature == AiFeature.RECOMMENDATION, AiRequest.created_at >= _since(days))
    )
    return {
        "recommendations": recommendations,
        "assignments": len(rows),
        "auto_assignments": len(auto),
        "manual_overrides": sum(r.source == AssignmentSource.MANUAL for r in rows),
        "manual_override_percent": round(
            sum(r.source == AssignmentSource.MANUAL for r in rows) * 100 / len(rows), 1
        )
        if rows
        else None,
        "auto_acceptance_percent": round(sum(r.status in good for r in answered) * 100 / len(answered), 1)
        if answered
        else None,
        "average_match_score": round(float(sum(scores) / len(scores)), 1) if scores else None,
        "outcomes": {s.value: sum(r.status == s for r in rows) for s in AssignmentStatus},
        "factors": [
            {
                "factor": key,
                "weight_percent": round(weights.get(key, 0) * 100 / total_weight, 1),
                "average_score": round(sum(values) / len(values), 3),
            }
            for key, values in sorted(factors.items(), key=lambda kv: -weights.get(kv[0], 0))
        ],
    }


def risk_analytics(db: Session, days: int) -> dict:
    """Of the orders flagged at risk, how many were actually late?"""
    from app.modules.orders.models import Order, OrderStatus

    since = _since(days)
    flagged = db.execute(
        select(Order.ready_at, Order.due_date, Order.status)
        .join(DeadlineAlert, DeadlineAlert.order_id == Order.id)
        .where(DeadlineAlert.alert_type == AlertType.AT_RISK, DeadlineAlert.created_at >= since)
    ).all()
    finished = [r for r in flagged if r.ready_at is not None and r.status != OrderStatus.CANCELLED]
    late = sum(r.ready_at.astimezone(BUSINESS_TZ).date() > r.due_date for r in finished)
    scans = db.execute(
        select(AiRequest.created_at, AiResult.payload)
        .join(AiResult, AiResult.request_id == AiRequest.id)
        .where(AiRequest.feature == AiFeature.RISK, AiRequest.created_at >= since)
        .order_by(AiRequest.created_at.desc())
        .limit(500)
    ).all()
    daily = {}
    for created, payload in reversed(scans):
        daily[created.astimezone(BUSINESS_TZ).date()] = payload
    latest = scans[0].payload if scans else {}
    return {
        "flagged": len(flagged),
        "finished": len(finished),
        "late": late,
        "prevented": len(finished) - late,
        "precision_percent": round(late * 100 / len(finished), 1) if finished else None,
        "current": {k: latest.get(k, 0) for k in ("analyzed", "high", "medium", "low")},
        "trend": [
            {"date": d, "high": p.get("high", 0), "medium": p.get("medium", 0), "low": p.get("low", 0)}
            for d, p in daily.items()
        ],
    }


def evaluate_alerts(db: Session | None = None) -> int:
    """Scheduler job: raise an admin alert when a rule is breached (at most once per window)."""
    if db is None:
        with SessionLocal() as own:
            return evaluate_alerts(own)
    now = utcnow()
    raised = 0
    for rule in db.scalars(select(AiAlertRule).where(AiAlertRule.enabled)):
        window = timedelta(minutes=rule.window_minutes)
        if rule.last_triggered_at and now - rule.last_triggered_at < window:
            continue
        total, errors, latency = db.execute(
            select(
                func.count(),
                func.count().filter(AiRequest.success.is_(False)),
                func.avg(AiRequest.latency_ms),
            ).where(AiRequest.created_at >= now - window)
        ).one()
        value: Decimal | None = None
        if rule.alert_type == "failure_rate" and total >= 5:
            value = Decimal(errors * 100) / total
        elif rule.alert_type == "latency" and total:
            value = Decimal(latency)
        elif rule.alert_type == "error_spike":
            value = Decimal(errors)
        elif rule.alert_type == "usage":
            limit = Decimal(settings_service.get(db, "ai")["monthly_cost_limit"])
            if limit > 0:
                month = now.astimezone(BUSINESS_TZ).replace(day=1, hour=0, minute=0, second=0, microsecond=0)
                spent = db.scalar(
                    select(func.coalesce(func.sum(AiRequest.cost), 0)).where(AiRequest.created_at >= month)
                )
                value = spent * 100 / limit
        if value is not None and value >= rule.threshold:
            rule.last_triggered_at = now
            notify_admins(
                db,
                "ai:write",
                "AI monitoring alert",
                f"{ALERT_TYPES.get(rule.alert_type, rule.alert_type)}: {value:.1f} (limit {rule.threshold}).",
            )
            raised += 1
    db.commit()
    return raised
