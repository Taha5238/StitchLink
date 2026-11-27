import uuid
from datetime import date, datetime
from decimal import Decimal
from typing import Literal

from fastapi import APIRouter, Depends, Response
from pydantic import Field
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.crud import register_crud
from app.core.database import get_db
from app.core.dependencies import require_permission, verified_workshop
from app.core.errors import Invalid
from app.core.http import Data, Page, PageParams, Schema, get_or_404, like, paginate
from app.modules.ai_measurements.models import AiAlertRule, AiFeature, AiRequest, AiResult
from app.modules.analytics import ai_monitoring, export, performance, service
from app.modules.notifications.models import Channel
from app.modules.platform import audit, settings_service
from app.modules.tailors import service as tailors
from app.modules.tailors.models import Workshop
from app.modules.users.models import User

tailor = APIRouter(prefix="/analytics", tags=["Analytics"])
admin = APIRouter(prefix="/admin", tags=["Admin: Analytics & Reports"])
ai = APIRouter(prefix="/admin/ai", tags=["Admin: AI"])
Reports = Depends(require_permission("reports:read"))
AiRead = Depends(require_permission("ai:read"))


# ---------------------------------------------------------------- tailor


@tailor.get("/tailor/dashboard", response_model=Data[dict])
def tailor_dashboard(workshop: Workshop = Depends(verified_workshop), db: Session = Depends(get_db)):
    from sqlalchemy import func

    from app.modules.assignments.models import Assignment, AssignmentStatus
    from app.modules.orders.models import Order
    from app.modules.payments.service import earnings_overview
    from app.utils.dates import local_today

    new = db.scalar(
        select(func.count())
        .select_from(Assignment)
        .where(Assignment.workshop_id == workshop.id, Assignment.status == AssignmentStatus.OFFERED)
    )
    due_today = db.scalar(
        select(func.count())
        .select_from(Order)
        .where(
            Order.workshop_id == workshop.id,
            Order.status.in_(tailors.ACTIVE_WORK),
            Order.due_date <= local_today(),
        )
    )
    earnings = earnings_overview(db, workshop.tailor.user_id)
    capacity = tailors.capacity(db, workshop)
    return {
        "data": {
            "active_orders": capacity.active_orders - new,
            "new_requests": new,
            "due_today": due_today,
            "capacity": capacity.model_dump(),
            "rating": workshop.rating_avg,
            "rating_count": workshop.rating_count,
            "earnings": earnings.model_dump(),
        }
    }


@tailor.get("/tailor/performance", response_model=Data[dict])
def tailor_performance(
    days: int = 30, workshop: Workshop = Depends(verified_workshop), db: Session = Depends(get_db)
):
    return {"data": performance.workshop_performance(db, workshop, max(0, min(days, 3650)))}


@tailor.get("/tailor/retention", response_model=Data[dict])
def retention(months: int = 6, workshop: Workshop = Depends(verified_workshop), db: Session = Depends(get_db)):
    return {"data": performance.customer_retention(db, workshop, max(1, min(months, 24)))}


@tailor.get("/tailor/insights", response_model=Data[list[dict]])
def insights(workshop: Workshop = Depends(verified_workshop), db: Session = Depends(get_db)):
    return {"data": performance.growth_insights(db, workshop)}


# ---------------------------------------------------------------- admin analytics & reports


@admin.get("/analytics/dashboard", response_model=Data[dict])
def dashboard(
    days: int = 30, _: User = Depends(require_permission("dashboard:read")), db: Session = Depends(get_db)
):
    return {"data": service.dashboard(db, days)}


@admin.get("/reports", response_model=Data[list[dict]])
def catalogue(_: User = Reports):
    return {
        "data": [
            {"key": key, "title": r.title, "columns": [{"key": k, "label": label} for k, label in r.columns]}
            for key, r in service.REPORTS.items()
        ]
    }


def _filters(order_type, status, workshop_id, rider_id, city) -> dict:
    return {
        "order_type": order_type,
        "status": status,
        "workshop_id": workshop_id,
        "rider_id": rider_id,
        "city": city,
    }


def _valid(order_type: str | None, status: str | None) -> None:
    from app.modules.catalog.models import OrderType
    from app.modules.orders.models import OrderStatus

    if order_type and order_type not in set(OrderType):
        raise Invalid("Unknown order type.")
    if status and status not in set(OrderStatus):
        raise Invalid("Unknown order status.")


@admin.get("/reports/{key}", response_model=Data[dict])
def report(
    key: str,
    start: date,
    end: date,
    order_type: str | None = None,
    status: str | None = None,
    workshop_id: uuid.UUID | None = None,
    rider_id: uuid.UUID | None = None,
    city: str | None = None,
    page: int = 1,
    page_size: int = 50,
    _: User = Reports,
    db: Session = Depends(get_db),
):
    _valid(order_type, status)
    period = service.Period(start, end)
    definition, rows = service.run_report(
        db, key, period, _filters(order_type, status, workshop_id, rider_id, city)
    )
    page, page_size = max(page, 1), max(1, min(page_size, 500))
    totals = {
        column: sum((r[column] for r in rows if r[column] is not None), Decimal("0"))
        for column, _label in definition.columns
        if column in ("total", "amount", "spent", "earnings", "base", "commission", "tailor_amount")
    }
    return {
        "data": {
            "title": definition.title,
            "columns": [{"key": k, "label": label} for k, label in definition.columns],
            "rows": rows[(page - 1) * page_size : page * page_size],
            "row_count": len(rows),
            "totals": totals,
        }
    }


@admin.get("/reports/{key}/export", response_class=Response)
def export_report(
    key: str,
    start: date,
    end: date,
    format: Literal["pdf", "xlsx", "csv"] = "pdf",
    order_type: str | None = None,
    status: str | None = None,
    workshop_id: uuid.UUID | None = None,
    rider_id: uuid.UUID | None = None,
    city: str | None = None,
    actor: User = Reports,
    db: Session = Depends(get_db),
):
    _valid(order_type, status)
    period = service.Period(start, end)
    definition, rows = service.run_report(
        db, key, period, _filters(order_type, status, workshop_id, rider_id, city)
    )
    body = export.RENDERERS[format](definition, rows, period)
    audit.record(db, actor, "export", "reports", f"Exported {definition.title} ({format})")
    db.commit()
    return Response(
        body,
        media_type=export.CONTENT_TYPES[format],
        headers={"Content-Disposition": f'attachment; filename="{key}-{start}-{end}.{format}"'},
    )


# ---------------------------------------------------------------- AI monitoring


class RequestOut(Schema):
    id: uuid.UUID
    feature: AiFeature
    provider: str
    model: str
    order_id: uuid.UUID | None
    user_id: uuid.UUID | None
    success: bool
    latency_ms: int
    input_tokens: int
    output_tokens: int
    cost: Decimal
    error_type: str | None
    error_message: str | None
    created_at: datetime


class RuleIn(Schema):
    alert_type: str = Field(pattern=r"^(failure_rate|latency|error_spike|usage)$")
    threshold: Decimal = Field(gt=0)
    window_minutes: int = Field(30, ge=5, le=44640)
    channels: list[Channel] = [Channel.IN_APP, Channel.EMAIL]
    enabled: bool = True


class RuleOut(RuleIn):
    id: uuid.UUID
    last_triggered_at: datetime | None


@ai.get("/overview", response_model=Data[dict])
def ai_overview(days: int = 30, feature: AiFeature | None = None, _: User = AiRead, db: Session = Depends(get_db)):
    return {"data": ai_monitoring.overview(db, days, feature)}


@ai.get("/recommendations", response_model=Data[dict])
def ai_recommendations(days: int = 30, _: User = AiRead, db: Session = Depends(get_db)):
    return {"data": ai_monitoring.recommendation_analytics(db, days)}


@ai.get("/risk", response_model=Data[dict])
def ai_risk(days: int = 30, _: User = AiRead, db: Session = Depends(get_db)):
    return {"data": ai_monitoring.risk_analytics(db, days)}


@ai.get("/requests", response_model=Page[RequestOut])
def ai_requests(
    feature: AiFeature | None = None,
    success: bool | None = None,
    params: PageParams = Depends(),
    _: User = AiRead,
    db: Session = Depends(get_db),
):
    stmt = select(AiRequest)
    if feature:
        stmt = stmt.where(AiRequest.feature == feature)
    if success is not None:
        stmt = stmt.where(AiRequest.success == success)
    if params.q:
        term = like(params.q)
        stmt = stmt.where(AiRequest.model.ilike(term) | AiRequest.error_type.ilike(term))
    return paginate(
        db,
        stmt,
        params,
        {"latency_ms": AiRequest.latency_ms, "created_at": AiRequest.created_at},
        AiRequest.created_at.desc(),
    )


@ai.get("/requests/{request_id}", response_model=Data[dict])
def ai_request(request_id: uuid.UUID, _: User = AiRead, db: Session = Depends(get_db)):
    row = get_or_404(db, AiRequest, request_id, "Request")
    result = db.scalar(select(AiResult).where(AiResult.request_id == row.id))
    return {
        "data": {
            "request": RequestOut.model_validate(row).model_dump(),
            "result": None if result is None else {"confidence": result.confidence, "payload": result.payload},
        }
    }


@ai.get("/config", response_model=Data[dict])
def ai_config(_: User = AiRead, db: Session = Depends(get_db)):
    from app.core.config import get_settings

    settings = get_settings()
    providers = {
        "llm": settings.llm_provider,
        "tryon": settings.tryon_provider,
        "pose": settings.pose_provider,
        "pose_model_installed": settings.pose_model_path.is_file(),
    }
    return {"data": {"settings": settings_service.get(db, "ai"), "providers": providers}}


@ai.put("/config", response_model=Data[dict])
def save_ai_config(
    body: dict, actor: User = Depends(require_permission("ai:write")), db: Session = Depends(get_db)
):
    value = settings_service.update(db, "ai", body, actor.id)
    audit.record(db, actor, "update", "ai", "AI configuration changed", changes=body)
    db.commit()
    return {"data": value}


register_crud(ai, "/alert-rules", AiAlertRule, RuleIn, RuleOut, "ai")
