import uuid

from fastapi import APIRouter, Depends, Header, Response
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.core.dependencies import current_customer, current_user, current_workshop, verified_workshop
from app.core.errors import Forbidden, Invalid
from app.core.http import Data, Message, Page, PageParams, Schema, like, paginate
from app.modules.catalog.models import OrderType
from app.modules.customers.models import Customer
from app.modules.orders import schemas as s
from app.modules.orders import service
from app.modules.orders.models import (
    ClarificationRequest,
    Order,
    OrderIssue,
    OrderStatus,
    OrderStatusHistory,
)
from app.modules.orders.pricing import price_order
from app.modules.orders.receipt import build_receipt
from app.modules.tailors import service as tailors
from app.modules.tailors.models import Tailor, Workshop
from app.modules.users.models import AccountType, User

router = APIRouter(prefix="/orders", tags=["Orders"])

STATUS_GROUPS = {
    "active": [x for x in OrderStatus if x not in (OrderStatus.COMPLETED, OrderStatus.CANCELLED)],
    "in_progress": [OrderStatus.AT_WORKSHOP, OrderStatus.IN_PRODUCTION],
    "in_review": [OrderStatus.QUALITY_CHECK],
    "completed": [OrderStatus.DELIVERED, OrderStatus.COMPLETED],
    "cancelled": [OrderStatus.CANCELLED],
}


@router.post("/quote", response_model=Data[s.Quote])
def quote(body: s.QuoteIn, customer: Customer = Depends(current_customer), db: Session = Depends(get_db)):
    workshop = tailors.public_workshop(db, body.workshop_id) if body.workshop_id else None
    return {"data": price_order(db, body, customer.id, workshop).quote}


@router.post("", status_code=201, response_model=Data[s.OrderOut])
def create(
    body: s.OrderIn,
    idempotency_key: str | None = Header(None, max_length=80),
    customer: Customer = Depends(current_customer),
    db: Session = Depends(get_db),
):
    order = service.create_order(db, customer, body, idempotency_key)
    return {"data": service.detail(db, order, customer.user)}


@router.get("", response_model=Page[s.OrderSummary])
def list_orders(
    status: OrderStatus | None = None,
    group: str | None = None,
    order_type: OrderType | None = None,
    params: PageParams = Depends(),
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    """Customers see their orders, tailors the orders assigned to their workshop."""
    stmt = select(Order)
    if user.account_type == AccountType.CUSTOMER:
        stmt = stmt.join(Customer, Customer.id == Order.customer_id).where(Customer.user_id == user.id)
    elif user.account_type == AccountType.TAILOR:
        workshop = current_workshop(db.query(Tailor).filter_by(user_id=user.id).one())
        stmt = stmt.where(Order.workshop_id == workshop.id)
    else:
        raise Forbidden("Use the admin order list.")
    if status:
        stmt = stmt.where(Order.status == status)
    if group:
        if group not in STATUS_GROUPS:
            raise Invalid("Unknown order group.", details=sorted(STATUS_GROUPS))
        stmt = stmt.where(Order.status.in_(STATUS_GROUPS[group]))
    if order_type:
        stmt = stmt.where(Order.order_type == order_type)
    if params.q:
        stmt = stmt.where(Order.code.ilike(like(params.q.lstrip("#"))))
    page = paginate(
        db,
        stmt,
        params,
        {"due_date": Order.due_date, "created_at": Order.created_at, "total": Order.total},
        Order.created_at.desc(),
    )
    page["data"] = [service.summary(o) for o in page["data"]]
    return page


@router.get("/{order_id}", response_model=Data[s.OrderOut])
def read(order_id: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)):
    order = service.get_order(db, order_id)
    service.require_view(db, order, user)
    if user.account_type == AccountType.RIDER:
        raise Forbidden("Riders see order information through their tasks.")
    return {"data": service.detail(db, order, user)}


@router.get("/{order_id}/timeline", response_model=Data[list[s.HistoryOut]])
def timeline(order_id: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)):
    order = service.get_order(db, order_id)
    service.require_view(db, order, user)
    rows = db.scalars(
        select(OrderStatusHistory)
        .where(OrderStatusHistory.order_id == order.id)
        .order_by(OrderStatusHistory.created_at, OrderStatusHistory.id)
    )
    return {"data": list(rows)}


@router.get("/{order_id}/receipt", response_class=Response)
def receipt(order_id: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)):
    order = service.get_order(db, order_id)
    service.require_view(db, order, user)
    if user.account_type not in (AccountType.CUSTOMER, AccountType.ADMIN):
        raise Forbidden("The receipt belongs to the customer.")
    return Response(
        build_receipt(db, order),
        media_type="application/pdf",
        headers={"Content-Disposition": f'attachment; filename="StitchLink-{order.code}.pdf"'},
    )


# ---------------------------------------------------------------- customer actions


@router.post("/{order_id}/cancel", response_model=Data[s.CancellationOut])
def cancel(
    order_id: uuid.UUID,
    body: s.CancelIn,
    customer: Customer = Depends(current_customer),
    db: Session = Depends(get_db),
):
    order = service.customer_order(db, customer, order_id, lock=True)
    return {"data": service.request_cancellation(db, order, customer.user, body)}


@router.post("/{order_id}/confirm-delivery", response_model=Data[s.OrderOut])
def confirm_delivery(
    order_id: uuid.UUID, customer: Customer = Depends(current_customer), db: Session = Depends(get_db)
):
    order = service.customer_order(db, customer, order_id, lock=True)
    service.confirm_delivery(db, order, customer.user)
    return {"data": service.detail(db, order, customer.user)}


@router.post("/{order_id}/issues", status_code=201, response_model=Data[s.IssueOut])
def report_issue(
    order_id: uuid.UUID,
    body: s.IssueIn,
    customer: Customer = Depends(current_customer),
    db: Session = Depends(get_db),
):
    order = service.customer_order(db, customer, order_id)
    return {"data": service.issue_out(db, service.report_issue(db, order, customer.user, body))}


@router.get("/{order_id}/issues", response_model=Data[list[s.IssueOut]])
def issues(order_id: uuid.UUID, customer: Customer = Depends(current_customer), db: Session = Depends(get_db)):
    order = service.customer_order(db, customer, order_id)
    rows = db.scalars(select(OrderIssue).where(OrderIssue.order_id == order.id).order_by(OrderIssue.created_at))
    return {"data": [service.issue_out(db, r) for r in rows]}


@router.get("/{order_id}/clarifications", response_model=Data[list[s.ClarificationOut]])
def clarifications(order_id: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)):
    order = service.get_order(db, order_id)
    service.require_view(db, order, user)
    if user.account_type == AccountType.RIDER:
        raise Forbidden("Not available.")
    rows = db.scalars(
        select(ClarificationRequest)
        .where(ClarificationRequest.order_id == order.id)
        .order_by(ClarificationRequest.created_at)
    )
    return {"data": list(rows)}


@router.post("/{order_id}/clarifications/{request_id}/reply", response_model=Data[s.ClarificationOut])
def reply(
    order_id: uuid.UUID,
    request_id: uuid.UUID,
    body: s.ClarificationReplyIn,
    customer: Customer = Depends(current_customer),
    db: Session = Depends(get_db),
):
    order = service.customer_order(db, customer, order_id)
    return {"data": service.answer_clarification(db, order, customer.user, request_id, body.response)}


# ---------------------------------------------------------------- tailor actions


class HandOverIn(Schema):
    cash_received: bool = False


def _assigned(db: Session, workshop: Workshop, order_id: uuid.UUID) -> Order:
    order = service.get_order(db, order_id, lock=True)
    if order.workshop_id != workshop.id:
        raise Forbidden("This order is not assigned to your workshop.")
    return order


@router.post("/{order_id}/clarifications", status_code=201, response_model=Data[s.ClarificationOut])
def ask(
    order_id: uuid.UUID,
    body: s.ClarificationIn,
    workshop: Workshop = Depends(verified_workshop),
    db: Session = Depends(get_db),
):
    order = _assigned(db, workshop, order_id)
    return {"data": service.ask_clarification(db, order, workshop.tailor.user, body)}


@router.post("/{order_id}/received", response_model=Data[Message])
def received(order_id: uuid.UUID, workshop: Workshop = Depends(verified_workshop), db: Session = Depends(get_db)):
    service.confirm_received(db, _assigned(db, workshop, order_id), workshop.tailor.user)
    return {"data": {"message": "Garment received."}}


@router.post("/{order_id}/hand-over", response_model=Data[Message])
def hand_over(
    order_id: uuid.UUID,
    body: HandOverIn,
    workshop: Workshop = Depends(verified_workshop),
    db: Session = Depends(get_db),
):
    service.hand_over(db, _assigned(db, workshop, order_id), workshop.tailor.user, body.cash_received)
    return {"data": {"message": "Order handed over."}}
