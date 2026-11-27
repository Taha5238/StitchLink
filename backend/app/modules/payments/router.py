import uuid
from datetime import date

from fastapi import APIRouter, Depends, Header, Request
from sqlalchemy import select
from sqlalchemy.orm import Session
from starlette.concurrency import run_in_threadpool

from app.core.database import get_db
from app.core.dependencies import current_customer, require_account, require_permission
from app.core.errors import Invalid, NotFound
from app.core.http import Data, Message, Page, PageParams, get_or_404, like, paginate
from app.modules.customers.models import Customer
from app.modules.logistics.models import DeliveryTask, TaskStatus
from app.modules.orders import service as orders
from app.modules.orders.models import Order
from app.modules.payments import schemas as s
from app.modules.payments import service
from app.modules.payments.models import (
    ChargeStatus,
    Commission,
    LedgerEntry,
    LedgerType,
    Payment,
    PayoutMethod,
    Refund,
    Withdrawal,
    WithdrawalStatus,
)
from app.modules.platform import audit
from app.modules.tailors.models import Workshop
from app.modules.users.models import AccountType, User
from app.utils.dates import day_bounds

payments = APIRouter(prefix="/payments", tags=["Payments"])
wallet = APIRouter(prefix="/wallet", tags=["Wallet & Payouts"])
admin = APIRouter(prefix="/admin/finance", tags=["Admin: Finance"])
Earner = Depends(require_account(AccountType.TAILOR, AccountType.RIDER))
Read = Depends(require_permission("finance:read"))
Write = Depends(require_permission("finance:write"))


def _payment_out(db: Session, payment: Payment) -> s.PaymentOut:
    out = s.PaymentOut.model_validate(payment)
    out.order_code = db.get(Order, payment.order_id).code
    return out


@payments.post("/orders/{order_id}/pay", response_model=Data[s.PaymentOut | None])
def pay(
    order_id: uuid.UUID,
    body: s.PayIn,
    idempotency_key: str = Header(..., min_length=8, max_length=80),
    customer: Customer = Depends(current_customer),
    db: Session = Depends(get_db),
):
    order = orders.customer_order(db, customer, order_id)
    payment = service.start_payment(db, order, idempotency_key, body.method)
    return {"data": _payment_out(db, payment) if payment else None}


@payments.get("/orders/{order_id}", response_model=Data[list[s.PaymentOut]])
def order_payments(
    order_id: uuid.UUID, customer: Customer = Depends(current_customer), db: Session = Depends(get_db)
):
    order = orders.customer_order(db, customer, order_id)
    rows = db.scalars(select(Payment).where(Payment.order_id == order.id).order_by(Payment.created_at.desc()))
    return {"data": [_payment_out(db, p) for p in rows]}


@payments.get("/history", response_model=Page[s.PaymentOut])
def history(
    params: PageParams = Depends(),
    customer: Customer = Depends(current_customer),
    db: Session = Depends(get_db),
):
    stmt = select(Payment).where(Payment.customer_id == customer.id)
    page = paginate(db, stmt, params, default_sort=Payment.created_at.desc())
    page["data"] = [_payment_out(db, p) for p in page["data"]]
    return page


@payments.post("/webhook", response_model=Data[Message])
async def webhook(
    request: Request,
    x_signature: str = Header(""),
    db: Session = Depends(get_db),
):
    """Called by the payment provider. Authenticated by the HMAC signature of the raw body."""
    body = await request.body()
    if len(body) > 64_000:
        raise Invalid("Payload too large.")
    result = await run_in_threadpool(service.handle_webhook, db, body, x_signature)
    return {"data": {"message": result}}


# ---------------------------------------------------------------- tailor & rider wallet


@wallet.get("/overview", response_model=Data[s.Overview])
def overview(user: User = Earner, db: Session = Depends(get_db)):
    return {"data": service.earnings_overview(db, user.id)}


@wallet.get("/report", response_model=Data[s.Report])
def report(start: date, end: date, user: User = Earner, db: Session = Depends(get_db)):
    return {"data": service.earnings_report(db, user.id, start, end)}


@wallet.get("/transactions", response_model=Page[s.LedgerOut])
def transactions(
    kind: str | None = None,
    start: date | None = None,
    end: date | None = None,
    params: PageParams = Depends(),
    user: User = Earner,
    db: Session = Depends(get_db),
):
    stmt = select(LedgerEntry).where(LedgerEntry.user_id == user.id)
    groups = {
        "earnings": (LedgerType.ORDER_EARNING, LedgerType.TASK_EARNING, LedgerType.INCENTIVE),
        "payouts": (LedgerType.WITHDRAWAL, LedgerType.WITHDRAWAL_REVERSAL),
        "deductions": (LedgerType.COMMISSION, LedgerType.ADJUSTMENT),
    }
    if kind:
        if kind not in groups:
            raise Invalid("Unknown transaction group.", details=sorted(groups))
        stmt = stmt.where(LedgerEntry.entry_type.in_(groups[kind]))
    if start:
        stmt = stmt.where(LedgerEntry.created_at >= day_bounds(start)[0])
    if end:
        stmt = stmt.where(LedgerEntry.created_at < day_bounds(end)[1])
    return paginate(db, stmt, params, default_sort=LedgerEntry.created_at.desc())


@wallet.get("/orders/{order_id}", response_model=Data[s.OrderEarning])
def order_earning(order_id: uuid.UUID, user: User = Earner, db: Session = Depends(get_db)):
    order = db.get(Order, order_id)
    entries = db.scalars(
        select(LedgerEntry).where(
            LedgerEntry.user_id == user.id, LedgerEntry.order_id == order_id, LedgerEntry.task_id.is_(None)
        )
    ).all()
    if order is None or not entries:
        raise NotFound("No earnings recorded for this order.")
    totals = {kind: sum(e.amount for e in entries if e.entry_type == kind) for kind in LedgerType}
    amount = totals[LedgerType.ORDER_EARNING] or 0
    commission = -(totals[LedgerType.COMMISSION] or 0)
    other = -(totals[LedgerType.ADJUSTMENT] or 0)
    return {
        "data": s.OrderEarning(
            order_id=order.id,
            order_code=order.code,
            order_amount=amount,
            commission=commission,
            other_deductions=other,
            net=amount - commission - other,
            currency=order.currency,
            completed_at=order.completed_at,
        )
    }


@wallet.get("/tasks/{task_id}", response_model=Data[s.TaskEarning])
def task_earning(task_id: uuid.UUID, user: User = Earner, db: Session = Depends(get_db)):
    task = db.get(DeliveryTask, task_id)
    if task is None or task.status != TaskStatus.COMPLETED or task.rider is None or task.rider.user_id != user.id:
        raise NotFound("No earnings recorded for this task.")
    return {
        "data": s.TaskEarning(
            task_id=task.id,
            order_code=task.order.code,
            base_fee=task.base_fee,
            distance_bonus=task.distance_bonus,
            incentive=task.incentive,
            total=task.base_fee + task.distance_bonus + task.incentive,
            distance_km=task.distance_km,
            completed_at=task.completed_at,
            destination_address=task.destination_address,
            currency=task.order.currency,
        )
    }


@wallet.get("/methods", response_model=Data[list[s.PayoutMethodOut]])
def methods(user: User = Earner, db: Session = Depends(get_db)):
    return {"data": service.active_methods(db, user.id)}


@wallet.post("/methods", status_code=201, response_model=Data[s.PayoutMethodOut])
def add_method(body: s.PayoutMethodIn, user: User = Earner, db: Session = Depends(get_db)):
    return {"data": service.save_payout_method(db, user, body)}


@wallet.put("/methods/{method_id}", response_model=Data[s.PayoutMethodOut])
def edit_method(method_id: uuid.UUID, body: s.PayoutMethodIn, user: User = Earner, db: Session = Depends(get_db)):
    row = service.get_method(db, user.id, method_id)
    return {"data": service.save_payout_method(db, user, body, row)}


@wallet.delete("/methods/{method_id}", response_model=Data[Message])
def delete_method(method_id: uuid.UUID, user: User = Earner, db: Session = Depends(get_db)):
    from app.core.database import utcnow

    row = service.get_method(db, user.id, method_id)
    row.deleted_at, was_primary, row.is_primary = utcnow(), row.is_primary, False
    db.flush()
    remaining = service.active_methods(db, user.id)
    if was_primary and remaining:
        remaining[0].is_primary = True
    db.commit()
    return {"data": {"message": "Payment method removed."}}


def _withdrawal_out(db: Session, row: Withdrawal) -> s.WithdrawalOut:
    out = s.WithdrawalOut.model_validate(row)
    user = db.get(User, row.user_id)
    out.user_name, out.account_type = user.full_name, user.account_type.value
    return out


@wallet.get("/withdrawals", response_model=Page[s.WithdrawalOut])
def my_withdrawals(params: PageParams = Depends(), user: User = Earner, db: Session = Depends(get_db)):
    stmt = select(Withdrawal).where(Withdrawal.user_id == user.id)
    page = paginate(db, stmt, params, default_sort=Withdrawal.created_at.desc())
    page["data"] = [_withdrawal_out(db, w) for w in page["data"]]
    return page


@wallet.post("/withdrawals", status_code=201, response_model=Data[s.WithdrawalOut])
def withdraw(body: s.WithdrawalIn, user: User = Earner, db: Session = Depends(get_db)):
    row = service.request_withdrawal(db, user, body.amount, body.payout_method_id)
    return {"data": _withdrawal_out(db, row)}


# ---------------------------------------------------------------- admin finance


@admin.get("/summary", response_model=Data[s.FinanceSummary])
def finance_summary(start: date, end: date, _: User = Read, db: Session = Depends(get_db)):
    from app.modules.analytics.service import finance_summary as build

    return {"data": build(db, start, end)}


@admin.get("/payments", response_model=Page[s.PaymentOut])
def all_payments(
    status: ChargeStatus | None = None,
    customer_id: uuid.UUID | None = None,
    params: PageParams = Depends(),
    _: User = Read,
    db: Session = Depends(get_db),
):
    stmt = select(Payment).join(Order, Order.id == Payment.order_id)
    if status:
        stmt = stmt.where(Payment.status == status)
    if customer_id:
        stmt = stmt.where(Payment.customer_id == customer_id)
    if params.q:
        term = like(params.q.lstrip("#"))
        stmt = stmt.where(Order.code.ilike(term) | Payment.provider_reference.ilike(term))
    page = paginate(
        db, stmt, params, {"amount": Payment.amount, "created_at": Payment.created_at}, Payment.created_at.desc()
    )
    page["data"] = [_payment_out(db, p) for p in page["data"]]
    return page


def _refund_out(db: Session, row: Refund) -> s.RefundOut:
    out = s.RefundOut.model_validate(row)
    out.order_code = db.get(Order, row.order_id).code
    return out


@admin.get("/refunds", response_model=Page[s.RefundOut])
def refunds(params: PageParams = Depends(), _: User = Read, db: Session = Depends(get_db)):
    page = paginate(db, select(Refund), params, default_sort=Refund.created_at.desc())
    page["data"] = [_refund_out(db, r) for r in page["data"]]
    return page


@admin.post("/refunds", status_code=201, response_model=Data[s.RefundOut])
def create_refund(body: s.RefundIn, actor: User = Write, db: Session = Depends(get_db)):
    order = orders.get_order(db, body.order_id, lock=True)
    row = service.refund(db, order, body.amount, body.reason, actor)
    audit.record(db, actor, "refund", "finance", f"Refund on #{order.code}", row, {"amount": body.amount})
    db.commit()
    return {"data": _refund_out(db, row)}


@admin.get("/commissions", response_model=Page[s.CommissionOut])
def commissions(
    workshop_id: uuid.UUID | None = None,
    params: PageParams = Depends(),
    _: User = Read,
    db: Session = Depends(get_db),
):
    stmt = select(Commission)
    if workshop_id:
        stmt = stmt.where(Commission.workshop_id == workshop_id)
    page = paginate(db, stmt, params, default_sort=Commission.created_at.desc())
    data = []
    for row in page["data"]:
        out = s.CommissionOut.model_validate(row)
        out.order_code = db.get(Order, row.order_id).code
        out.workshop_name = db.get(Workshop, row.workshop_id).name
        data.append(out)
    page["data"] = data
    return page


@admin.get("/withdrawals", response_model=Page[s.WithdrawalOut])
def withdrawals(
    status: WithdrawalStatus | None = None,
    user_id: uuid.UUID | None = None,
    params: PageParams = Depends(),
    _: User = Read,
    db: Session = Depends(get_db),
):
    stmt = select(Withdrawal)
    if status:
        stmt = stmt.where(Withdrawal.status == status)
    if user_id:
        stmt = stmt.where(Withdrawal.user_id == user_id)
    page = paginate(db, stmt, params, default_sort=Withdrawal.created_at.desc())
    page["data"] = [_withdrawal_out(db, w) for w in page["data"]]
    return page


@admin.get("/withdrawals/{withdrawal_id}/account", response_model=Data[dict])
def payout_account(withdrawal_id: uuid.UUID, actor: User = Write, db: Session = Depends(get_db)):
    """Full account details are needed to make the transfer; every access is audited."""
    from app.core.security import decrypt

    row = get_or_404(db, Withdrawal, withdrawal_id, "Withdrawal")
    method = db.get(PayoutMethod, row.payout_method_id)
    audit.record(db, actor, "view", "finance", f"Viewed payout account for {row.code}", row)
    db.commit()
    return {
        "data": {
            "type": method.type,
            "bank_name": method.bank_name,
            "account_title": method.account_title,
            "account_number": decrypt(method.account_number_encrypted),
            "iban": decrypt(method.iban_encrypted) if method.iban_encrypted else None,
        }
    }


@admin.post("/withdrawals/{withdrawal_id}/review", response_model=Data[s.WithdrawalOut])
def review(withdrawal_id: uuid.UUID, body: s.WithdrawalReview, actor: User = Write, db: Session = Depends(get_db)):
    row = service.review_withdrawal(db, actor, withdrawal_id, body.action, body.reference, body.note)
    return {"data": _withdrawal_out(db, row)}


@admin.get("/wallets/{user_id}", response_model=Data[s.Overview])
def wallet_of(user_id: uuid.UUID, _: User = Read, db: Session = Depends(get_db)):
    get_or_404(db, User, user_id, "User")
    return {"data": service.earnings_overview(db, user_id)}


@admin.get("/wallets/{user_id}/transactions", response_model=Page[s.LedgerOut])
def wallet_transactions(
    user_id: uuid.UUID, params: PageParams = Depends(), _: User = Read, db: Session = Depends(get_db)
):
    stmt = select(LedgerEntry).where(LedgerEntry.user_id == user_id)
    return paginate(db, stmt, params, default_sort=LedgerEntry.created_at.desc())
