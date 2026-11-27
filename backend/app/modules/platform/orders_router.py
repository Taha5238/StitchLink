"""Admin order desk: listing, details, cancellations / refunds and disputes."""

import uuid
from datetime import date

from fastapi import APIRouter, Depends
from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.core.dependencies import require_permission
from app.core.http import Data, Page, PageParams, Schema, get_or_404, like, paginate
from app.modules.analytics import service as analytics
from app.modules.catalog.models import OrderType
from app.modules.customers.models import Customer
from app.modules.orders import schemas as s
from app.modules.orders import service
from app.modules.orders.models import (
    CancellationStatus,
    IssueStatus,
    Order,
    OrderCancellation,
    OrderIssue,
    OrderStatus,
    PaymentStatus,
)
from app.modules.platform import audit
from app.modules.tailors.models import Workshop
from app.modules.users.models import User

router = APIRouter(prefix="/admin/orders", tags=["Admin: Orders"])
Read = Depends(require_permission("orders:read"))
Write = Depends(require_permission("orders:write"))


class CancellationRow(s.CancellationOut):
    order_code: str = ""
    customer_name: str = ""
    order_total: str = ""


class IssueRow(s.IssueOut):
    order_code: str = ""
    customer_name: str = ""


class AdminCancelIn(Schema):
    reason: str


@router.get("/stats", response_model=Data[dict])
def stats(days: int = 30, _: User = Read, db: Session = Depends(get_db)):
    data = analytics.dashboard(db, days)
    keys = ("total_orders", "completed", "in_progress", "orders_by_status", "orders_by_type", "trend", "currency")
    result = {k: data[k] for k in keys}
    period = analytics.last_days(days)
    result["cancelled"] = db.scalar(
        select(func.count())
        .select_from(Order)
        .where(period.covers(Order.created_at), Order.status == OrderStatus.CANCELLED)
    )
    return {"data": result}


@router.get("", response_model=Page[s.OrderSummary])
def list_orders(
    status: OrderStatus | None = None,
    order_type: OrderType | None = None,
    payment_status: PaymentStatus | None = None,
    customer_id: uuid.UUID | None = None,
    workshop_id: uuid.UUID | None = None,
    start: date | None = None,
    end: date | None = None,
    params: PageParams = Depends(),
    _: User = Read,
    db: Session = Depends(get_db),
):
    stmt = select(Order)
    for column, value in (
        (Order.status, status),
        (Order.order_type, order_type),
        (Order.payment_status, payment_status),
        (Order.customer_id, customer_id),
        (Order.workshop_id, workshop_id),
    ):
        if value:
            stmt = stmt.where(column == value)
    if start or end:
        stmt = stmt.where(
            analytics.Period(start or date(2020, 1, 1), end or date.today()).covers(Order.created_at)
        )
    if params.q:
        term = like(params.q.lstrip("#"))
        people = (
            select(Customer.id)
            .join(User, User.id == Customer.user_id)
            .where(or_(User.full_name.ilike(term), User.phone.ilike(term)))
        )
        stmt = stmt.where(
            or_(
                Order.code.ilike(term),
                Order.customer_id.in_(people),
                Order.workshop_id.in_(select(Workshop.id).where(Workshop.name.ilike(term))),
            )
        )
    page = paginate(
        db,
        stmt,
        params,
        {"created_at": Order.created_at, "due_date": Order.due_date, "total": Order.total},
        Order.created_at.desc(),
    )
    page["data"] = [service.summary(o) for o in page["data"]]
    return page


def _cancellation(db: Session, row: OrderCancellation) -> CancellationRow:
    order = db.get(Order, row.order_id)
    out = CancellationRow.model_validate(row)
    out.order_code, out.customer_name = order.code, order.customer.user.full_name
    out.order_total = f"{order.currency} {order.total}"
    return out


@router.get("/cancellations", response_model=Page[CancellationRow])
def cancellations(
    status: CancellationStatus | None = None,
    params: PageParams = Depends(),
    _: User = Read,
    db: Session = Depends(get_db),
):
    stmt = select(OrderCancellation)
    if status:
        stmt = stmt.where(OrderCancellation.status == status)
    page = paginate(db, stmt, params, default_sort=OrderCancellation.created_at.desc())
    page["data"] = [_cancellation(db, r) for r in page["data"]]
    return page


@router.post("/cancellations/{cancellation_id}", response_model=Data[CancellationRow])
def review_cancellation(
    cancellation_id: uuid.UUID,
    body: s.CancellationReviewIn,
    actor: User = Write,
    db: Session = Depends(get_db),
):
    row = get_or_404(db, OrderCancellation, cancellation_id, "Request")
    service.review_cancellation(db, actor, row, body)
    return {"data": _cancellation(db, row)}


def _issue(db: Session, row: OrderIssue) -> IssueRow:
    order = db.get(Order, row.order_id)
    return IssueRow(
        **service.issue_out(db, row).model_dump(),
        order_code=order.code,
        customer_name=order.customer.user.full_name,
    )


@router.get("/issues", response_model=Page[IssueRow])
def issues(
    status: IssueStatus | None = None,
    order_id: uuid.UUID | None = None,
    params: PageParams = Depends(),
    _: User = Read,
    db: Session = Depends(get_db),
):
    stmt = select(OrderIssue)
    if status:
        stmt = stmt.where(OrderIssue.status == status)
    if order_id:
        stmt = stmt.where(OrderIssue.order_id == order_id)
    page = paginate(db, stmt, params, default_sort=OrderIssue.created_at.desc())
    page["data"] = [_issue(db, r) for r in page["data"]]
    return page


@router.post("/issues/{issue_id}", response_model=Data[IssueRow])
def act_on_issue(issue_id: uuid.UUID, body: s.IssueActionIn, actor: User = Write, db: Session = Depends(get_db)):
    row = get_or_404(db, OrderIssue, issue_id, "Issue")
    service.act_on_issue(db, actor, row, body)
    return {"data": _issue(db, row)}


@router.get("/{order_id}", response_model=Data[s.OrderOut])
def order_detail(order_id: uuid.UUID, actor: User = Read, db: Session = Depends(get_db)):
    return {"data": service.detail(db, service.get_order(db, order_id), actor)}


@router.post("/{order_id}/cancel", response_model=Data[s.OrderOut])
def admin_cancel(
    order_id: uuid.UUID, body: s.CancellationReviewIn, actor: User = Write, db: Session = Depends(get_db)
):
    """Staff cancellation with an optional partial refund (`approve` must be true)."""
    from app.core.errors import Conflict, Invalid

    if not body.approve:
        raise Invalid("Set approve to true to cancel the order.")
    order = service.get_order(db, order_id, lock=True)
    if not service.can_cancel(order):
        raise Conflict("This order can no longer be cancelled.", code="invalid_order_state")
    pending = service.pending_cancellation(db, order.id)
    if pending:
        service.review_cancellation(db, actor, pending, body)
    else:
        refunded = service.cancel_order(db, order, actor, body.note, body.refund_amount)
        db.add(
            OrderCancellation(
                order_id=order.id,
                requested_by=actor.id,
                reason="Cancelled by StitchLink",
                details=body.note,
                status=CancellationStatus.APPROVED,
                refund_amount=refunded,
                reviewed_by=actor.id,
                reviewed_at=order.cancelled_at,
            )
        )
        audit.record(db, actor, "cancel", "orders", f"Cancelled #{order.code}", order, {"refund": str(refunded)})
        db.commit()
    return {"data": service.detail(db, order, actor)}
