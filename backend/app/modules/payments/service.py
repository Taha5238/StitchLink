"""Charges, webhooks, refunds, commission settlement, wallet ledger and withdrawals."""

import uuid
from datetime import date, timedelta
from decimal import ROUND_HALF_UP, Decimal

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.database import utcnow
from app.core.errors import Conflict, Invalid, NotFound
from app.core.security import encrypt
from app.integrations.payments import get_gateway
from app.modules.assignments import engine as assignments
from app.modules.logistics.models import DeliveryTask, TaskStatus
from app.modules.notifications.service import notify, notify_admins
from app.modules.orders.models import Order, OrderStatus, PaymentMethod, PaymentStatus
from app.modules.orders.state import add_history
from app.modules.payments import schemas as s
from app.modules.payments.models import (
    ChargeStatus,
    Commission,
    CommissionModel,
    LedgerEntry,
    LedgerType,
    Payment,
    PaymentTransaction,
    PayoutMethod,
    PayoutMethodType,
    Refund,
    RefundStatus,
    TransactionType,
    Withdrawal,
    WithdrawalStatus,
    withdrawal_code_seq,
)
from app.modules.platform import audit, settings_service
from app.modules.users.models import User
from app.utils.dates import day_bounds, local_today

ZERO = Decimal("0.00")
CENT = Decimal("0.01")
CASH_PROVIDER = "cash"


def money(value: Decimal) -> Decimal:
    return value.quantize(CENT, ROUND_HALF_UP)


# ---------------------------------------------------------------- charges


def paid_payment(db: Session, order_id: uuid.UUID) -> Payment | None:
    return db.scalar(select(Payment).where(Payment.order_id == order_id, Payment.status == ChargeStatus.PAID))


def start_payment(db: Session, order: Order, key: str, method: PaymentMethod | None = None) -> Payment | None:
    """Open a checkout. Repeating the same idempotency key returns the same payment.

    Choosing cash on delivery creates no payment yet (returns None).
    """
    db.execute(select(Order.id).where(Order.id == order.id).with_for_update())
    db.refresh(order)
    existing = db.scalar(select(Payment).where(Payment.order_id == order.id, Payment.idempotency_key == key))
    if existing:
        return existing
    if order.status == OrderStatus.CANCELLED:
        raise Conflict("This order was cancelled.")
    if order.payment_status in (PaymentStatus.PAID, PaymentStatus.REFUNDED, PaymentStatus.PARTIALLY_REFUNDED):
        raise Conflict("This order is already paid.", code="already_paid")
    method = method or order.payment_method
    if not settings_service.get(db, "payment_methods").get(method.value):
        raise Invalid("This payment method is not available.")
    if method == PaymentMethod.COD:
        order.payment_method, order.payment_status = method, PaymentStatus.UNPAID
        assignments.auto_assign(db, order)
        db.commit()
        return None
    gateway = get_gateway()
    charge = gateway.create_charge(order.total, order.currency, order.code, method.value)
    payment = Payment(
        order_id=order.id,
        customer_id=order.customer_id,
        method=method,
        provider=gateway.name,
        amount=order.total,
        currency=order.currency,
        provider_reference=charge.reference,
        checkout_url=charge.checkout_url,
        idempotency_key=key,
        transactions=[PaymentTransaction(type=TransactionType.CHARGE, status="created", amount=order.total)],
    )
    db.add(payment)
    order.payment_method, order.payment_status = method, PaymentStatus.PENDING
    db.commit()
    return payment


def handle_webhook(db: Session, body: bytes, signature: str) -> str:
    event = get_gateway().parse_webhook(body, signature)
    order_id = db.scalar(select(Payment.order_id).where(Payment.provider_reference == event.reference))
    if order_id is None:
        raise NotFound("Unknown payment reference.")
    db.execute(select(Order.id).where(Order.id == order_id).with_for_update())
    payment = db.scalar(select(Payment).where(Payment.provider_reference == event.reference).with_for_update())
    if db.scalar(select(PaymentTransaction.id).where(PaymentTransaction.provider_event_id == event.event_id)):
        return "duplicate"
    order = db.get(Order, order_id, populate_existing=True)
    matches = event.amount == payment.amount
    payment.transactions.append(
        PaymentTransaction(
            type=TransactionType.WEBHOOK,
            status="succeeded"
            if event.succeeded and matches
            else "amount_mismatch"
            if event.succeeded
            else "failed",
            amount=event.amount,
            provider_event_id=event.event_id,
            raw=event.raw,
        )
    )
    if payment.status == ChargeStatus.PAID:
        db.commit()
        return "ignored"
    if not event.succeeded or not matches:
        if event.succeeded:
            notify_admins(
                db, "finance:write", "Payment amount mismatch", f"Order #{order.code}: check {event.reference}."
            )
        payment.status = ChargeStatus.FAILED
        if order.payment_status == PaymentStatus.PENDING:
            order.payment_status = PaymentStatus.FAILED
            notify(
                db, order.customer.user_id, "payment.failed", {"order_id": str(order.id)}, order_code=order.code
            )
        db.commit()
        return "failed"
    if paid_payment(db, order.id):
        # A second checkout also succeeded: give that money straight back.
        payment.status = ChargeStatus.FAILED
        reference = get_gateway().refund(event.reference, event.amount)
        payment.transactions.append(
            PaymentTransaction(
                type=TransactionType.REFUND,
                status="processed",
                amount=event.amount,
                raw={"reference": reference, "reason": "duplicate payment"},
            )
        )
        db.commit()
        return "refunded_duplicate"
    _mark_paid(db, order, payment)
    if order.status == OrderStatus.CANCELLED:
        db.flush()
        refund(db, order, payment.amount, "Paid after cancellation", None)
    elif order.status == OrderStatus.PLACED:
        assignments.auto_assign(db, order)
    elif order.status == OrderStatus.COMPLETED:
        db.flush()
        settle_order(db, order)
    db.commit()
    return "paid"


def _mark_paid(db: Session, order: Order, payment: Payment) -> None:
    payment.status, payment.paid_at = ChargeStatus.PAID, utcnow()
    order.payment_status = PaymentStatus.PAID
    add_history(db, order, "payment_received", None, f"{order.currency} {payment.amount}")
    notify(
        db,
        order.customer.user_id,
        "payment.received",
        {"order_id": str(order.id)},
        order_code=order.code,
        amount=f"{order.currency} {payment.amount}",
    )


def collect_cash(db: Session, order: Order, collector: User, task: DeliveryTask | None = None) -> None:
    """Cash on delivery: the collector now owes the platform that amount (negative ledger entry)."""
    if paid_payment(db, order.id):
        return
    payment = Payment(
        order_id=order.id,
        customer_id=order.customer_id,
        method=PaymentMethod.COD,
        provider=CASH_PROVIDER,
        amount=order.total,
        currency=order.currency,
        idempotency_key=f"cash-{uuid.uuid4().hex}",
        transactions=[
            PaymentTransaction(
                type=TransactionType.CHARGE,
                status="collected",
                amount=order.total,
                raw={"collected_by": str(collector.id)},
            )
        ],
    )
    db.add(payment)
    _mark_paid(db, order, payment)
    db.add(
        LedgerEntry(
            user_id=collector.id,
            entry_type=LedgerType.ADJUSTMENT,
            amount=-order.total,
            currency=order.currency,
            order_id=order.id,
            task_id=task.id if task else None,
            description=f"Cash collected for #{order.code}",
        )
    )
    db.flush()


# ---------------------------------------------------------------- refunds


def refundable(db: Session, order_id: uuid.UUID) -> Decimal:
    payment = paid_payment(db, order_id)
    return ZERO if payment is None else payment.amount - payment.refunded_amount


def refund(db: Session, order: Order, amount: Decimal, reason: str, actor: User | None) -> Refund:
    """Refund through the original gateway (cash is returned manually and recorded). Caller commits."""
    db.execute(select(Order.id).where(Order.id == order.id).with_for_update())
    payment = paid_payment(db, order.id)
    if payment is None:
        raise Conflict("This order has no payment to refund.")
    amount = money(amount)
    if not ZERO < amount <= payment.amount - payment.refunded_amount:
        raise Invalid(f"You can refund up to {payment.currency} {payment.amount - payment.refunded_amount}.")
    reference = None
    if payment.provider != CASH_PROVIDER:
        reference = get_gateway().refund(payment.provider_reference, amount)
    row = Refund(
        order_id=order.id,
        payment_id=payment.id,
        amount=amount,
        reason=reason[:300],
        status=RefundStatus.PROCESSED,
        requested_by=actor.id if actor else None,
        processed_by=actor.id if actor else None,
        processed_at=utcnow(),
        provider_reference=reference,
    )
    db.add(row)
    payment.refunded_amount += amount
    payment.transactions.append(
        PaymentTransaction(
            type=TransactionType.REFUND, status="processed", amount=amount, raw={"reference": reference}
        )
    )
    # The payment row stays "paid" for history; the order shows the refund state.
    full = payment.refunded_amount == payment.amount
    order.payment_status = PaymentStatus.REFUNDED if full else PaymentStatus.PARTIALLY_REFUNDED
    db.flush()
    _claw_back(db, order, amount)
    add_history(db, order, "refunded", actor, f"{order.currency} {amount}: {reason}")
    notify(
        db,
        order.customer.user_id,
        "payment.refunded",
        {"order_id": str(order.id)},
        order_code=order.code,
        amount=f"{order.currency} {amount}",
    )
    return row


def _claw_back(db: Session, order: Order, amount: Decimal) -> None:
    """A refund after settlement reduces the tailor's wallet by their share."""
    commission = db.scalar(select(Commission).where(Commission.order_id == order.id))
    if commission is None or not commission.base_amount:
        return
    share = money(min(amount, commission.base_amount) * commission.tailor_amount / commission.base_amount)
    if share <= 0:
        return
    workshop = order.workshop
    db.add(
        LedgerEntry(
            user_id=workshop.tailor.user_id,
            entry_type=LedgerType.ADJUSTMENT,
            amount=-share,
            currency=order.currency,
            order_id=order.id,
            description=f"Refund adjustment for #{order.code}",
        )
    )


def refund_on_cancel(
    db: Session, order: Order, actor: User | None, reason: str, amount: Decimal | None = None
) -> Decimal:
    for payment in db.scalars(
        select(Payment).where(Payment.order_id == order.id, Payment.status == ChargeStatus.PENDING)
    ):
        payment.status = ChargeStatus.CANCELLED
    available = refundable(db, order.id)
    amount = available if amount is None else amount
    if amount > available:
        raise Invalid(f"You can refund up to {order.currency} {available}.")
    if amount <= 0:
        if order.payment_status == PaymentStatus.PENDING:
            order.payment_status = PaymentStatus.UNPAID
        return ZERO
    refund(db, order, amount, reason, actor)
    return amount


# ---------------------------------------------------------------- settlement


def compute_commission(config: dict, base: Decimal) -> tuple[CommissionModel, Decimal, Decimal]:
    """(model, rate, commission). Commission never exceeds the base."""
    model = CommissionModel(config["model"])
    if model == CommissionModel.FIXED:
        rate = Decimal(config["fixed_amount"])
        amount = rate
    elif model == CommissionModel.TIERED:
        tier = next(t for t in config["tiers"] if t["up_to"] is None or base <= Decimal(str(t["up_to"])))
        rate = Decimal(str(tier["rate"]))
        amount = base * rate / 100
    else:
        rate = Decimal(config["percentage"])
        amount = base * rate / 100
    return model, rate, money(min(amount, base))


def settle_order(db: Session, order: Order) -> Commission | None:
    """Credit the tailor for a completed, paid order. Safe to call repeatedly."""
    db.flush()
    if order.status != OrderStatus.COMPLETED or order.workshop is None:
        return None
    existing = db.scalar(select(Commission).where(Commission.order_id == order.id))
    if existing:
        return existing
    payment = paid_payment(db, order.id)
    if payment is None:
        return None
    base = money(max(ZERO, order.subtotal + order.urgency_fee - payment.refunded_amount))
    model, rate, amount = compute_commission(settings_service.get(db, "commission"), base)
    row = Commission(
        order_id=order.id,
        workshop_id=order.workshop.id,
        model=model,
        rate=rate,
        base_amount=base,
        commission_amount=amount,
        tailor_amount=base - amount,
    )
    db.add(row)
    user_id = order.workshop.tailor.user_id
    for kind, value, label in (
        (LedgerType.ORDER_EARNING, base, f"Order earnings #{order.code}"),
        (LedgerType.COMMISSION, -amount, f"Platform commission #{order.code}"),
    ):
        db.add(
            LedgerEntry(
                user_id=user_id,
                entry_type=kind,
                amount=value,
                currency=order.currency,
                order_id=order.id,
                description=label,
            )
        )
    notify(
        db,
        user_id,
        "earning.credited",
        {"order_id": str(order.id)},
        order_code=order.code,
        amount=f"{order.currency} {base - amount}",
    )
    db.flush()
    return row


def credit_task(db: Session, task: DeliveryTask) -> None:
    """Pay the rider for a completed trip."""
    if task.status != TaskStatus.COMPLETED:
        return
    currency = task.order.currency
    entries = (
        (LedgerType.TASK_EARNING, task.base_fee + task.distance_bonus, f"{task.kind.value.title()} earnings"),
        (LedgerType.INCENTIVE, task.incentive, "Incentive bonus"),
    )
    for kind, value, label in entries:
        if value > 0:
            db.add(
                LedgerEntry(
                    user_id=task.rider.user_id,
                    entry_type=kind,
                    amount=value,
                    currency=currency,
                    order_id=task.order_id,
                    task_id=task.id,
                    description=f"{label} #{task.order.code}",
                )
            )
    total = sum((v for _, v, _ in entries), ZERO)
    notify(
        db,
        task.rider.user_id,
        "earning.credited",
        {"task_id": str(task.id)},
        amount=f"{currency} {total}",
        order_code=task.order.code,
    )


# ---------------------------------------------------------------- wallet & reports


def wallet_balance(db: Session, user_id: uuid.UUID) -> Decimal:
    return db.scalar(select(func.coalesce(func.sum(LedgerEntry.amount), 0)).where(LedgerEntry.user_id == user_id))


EARNING_TYPES = (LedgerType.ORDER_EARNING, LedgerType.COMMISSION, LedgerType.TASK_EARNING, LedgerType.INCENTIVE)


def _sum(db: Session, user_id: uuid.UUID, types, start: date | None = None, end: date | None = None) -> Decimal:
    stmt = select(func.coalesce(func.sum(LedgerEntry.amount), 0)).where(
        LedgerEntry.user_id == user_id, LedgerEntry.entry_type.in_(types)
    )
    if start:
        stmt = stmt.where(LedgerEntry.created_at >= day_bounds(start)[0])
    if end:
        stmt = stmt.where(LedgerEntry.created_at < day_bounds(end)[1])
    return money(Decimal(db.scalar(stmt)))


def earnings_overview(db: Session, user_id: uuid.UUID) -> s.Overview:
    today = local_today()
    week = today - timedelta(days=today.weekday())
    withdrawn = -_sum(db, user_id, (LedgerType.WITHDRAWAL, LedgerType.WITHDRAWAL_REVERSAL))
    return s.Overview(
        currency=settings_service.get(db, "business")["currency"],
        available=money(wallet_balance(db, user_id)),
        today=_sum(db, user_id, EARNING_TYPES, today, today),
        this_week=_sum(db, user_id, EARNING_TYPES, week, today),
        this_month=_sum(db, user_id, EARNING_TYPES, today.replace(day=1), today),
        all_time=_sum(db, user_id, EARNING_TYPES),
        total_withdrawn=withdrawn,
    )


def earnings_report(db: Session, user_id: uuid.UUID, start: date, end: date) -> s.Report:
    if end < start or (end - start).days > 366:
        raise Invalid("Choose a range of up to one year.")
    entries = db.scalars(
        select(LedgerEntry).where(
            LedgerEntry.user_id == user_id,
            LedgerEntry.entry_type.in_(EARNING_TYPES),
            LedgerEntry.created_at >= day_bounds(start)[0],
            LedgerEntry.created_at < day_bounds(end)[1],
        )
    ).all()
    from app.utils.dates import BUSINESS_TZ

    daily = {start + timedelta(days=i): ZERO for i in range((end - start).days + 1)}
    totals = {kind: ZERO for kind in EARNING_TYPES}
    orders, pickups, deliveries = set(), 0, 0
    for entry in entries:
        daily[entry.created_at.astimezone(BUSINESS_TZ).date()] += entry.amount
        totals[entry.entry_type] += entry.amount
        if entry.order_id:
            orders.add(entry.order_id)
        if entry.entry_type == LedgerType.TASK_EARNING:
            kind = db.get(DeliveryTask, entry.task_id).kind
            pickups += kind == "pickup"
            deliveries += kind == "delivery"
    net = sum(totals.values(), ZERO)
    length = (end - start).days + 1
    previous = _sum(db, user_id, EARNING_TYPES, start - timedelta(days=length), start - timedelta(days=1))
    return s.Report(
        start=start,
        end=end,
        net=net,
        gross=totals[LedgerType.ORDER_EARNING] + totals[LedgerType.TASK_EARNING] + totals[LedgerType.INCENTIVE],
        commission=-totals[LedgerType.COMMISSION],
        task_earnings=totals[LedgerType.TASK_EARNING],
        incentives=totals[LedgerType.INCENTIVE],
        order_count=len(orders),
        pickups=pickups,
        deliveries=deliveries,
        average_per_order=money(net / len(orders)) if orders else ZERO,
        previous_net=previous,
        change_percent=None if previous <= 0 else round(float((net - previous) / previous * 100), 1),
        series=[s.Point(date=d, amount=a) for d, a in daily.items()],
    )


# ---------------------------------------------------------------- payout methods & withdrawals


def save_payout_method(db: Session, user: User, data: s.PayoutMethodIn, row: PayoutMethod | None = None):
    digits = data.account_number.replace(" ", "").replace("-", "")
    if not digits.isalnum() or len(digits) < 6:
        raise Invalid("Enter a valid account number.")
    if data.type == PayoutMethodType.BANK and not data.bank_name:
        raise Invalid("Enter the bank name.")
    others = active_methods(db, user.id)
    row = row or PayoutMethod(user_id=user.id)
    make_primary = data.is_primary or not [m for m in others if m.id != row.id]
    if make_primary:
        for method in others:
            method.is_primary = False
        db.flush()
    row.type, row.bank_name, row.account_title = data.type, data.bank_name, data.account_title
    row.account_number_encrypted, row.account_last4 = encrypt(digits), digits[-4:]
    row.iban_encrypted = encrypt(data.iban.replace(" ", "").upper()) if data.iban else None
    row.is_primary = make_primary
    db.add(row)
    audit.record(db, user, "update", "finance", "Payout method saved", changes={"type": data.type})
    db.commit()
    return row


def active_methods(db: Session, user_id: uuid.UUID) -> list[PayoutMethod]:
    return list(
        db.scalars(
            select(PayoutMethod)
            .where(PayoutMethod.user_id == user_id, PayoutMethod.deleted_at.is_(None))
            .order_by(PayoutMethod.is_primary.desc(), PayoutMethod.created_at)
        )
    )


def get_method(db: Session, user_id: uuid.UUID, method_id: uuid.UUID) -> PayoutMethod:
    row = db.get(PayoutMethod, method_id)
    if row is None or row.user_id != user_id or row.deleted_at:
        raise NotFound("Payment method was not found.")
    return row


def request_withdrawal(db: Session, user: User, amount: Decimal, method_id: uuid.UUID) -> Withdrawal:
    """The wallet is debited immediately, so the same money cannot be requested twice."""
    db.execute(select(User.id).where(User.id == user.id).with_for_update())
    method = get_method(db, user.id, method_id)
    minimum = settings_service.money(db, "payouts", "min_withdrawal")
    if amount < minimum:
        raise Invalid(f"The minimum withdrawal is {minimum}.")
    balance = money(wallet_balance(db, user.id))
    if amount > balance:
        raise Invalid(f"Your available balance is {balance}.", code="insufficient_balance")
    currency = settings_service.get(db, "business")["currency"]
    row = Withdrawal(
        code=f"TRX-{db.scalar(select(withdrawal_code_seq.next_value()))}",
        user_id=user.id,
        method=method,
        amount=money(amount),
        currency=currency,
    )
    db.add(row)
    db.flush()
    db.add(
        LedgerEntry(
            user_id=user.id,
            entry_type=LedgerType.WITHDRAWAL,
            amount=-row.amount,
            currency=currency,
            withdrawal_id=row.id,
            description=f"Withdrawal {row.code}",
        )
    )
    notify_admins(db, "finance:write", "Withdrawal request", f"{user.full_name}: {currency} {row.amount}")
    db.commit()
    return row


def review_withdrawal(
    db: Session, actor: User, row_id: uuid.UUID, action: str, reference: str | None, note: str | None
) -> Withdrawal:
    db.execute(select(Withdrawal.id).where(Withdrawal.id == row_id).with_for_update())
    row = db.get(Withdrawal, row_id, populate_existing=True)
    if row is None:
        raise NotFound("Withdrawal was not found.")
    allowed = {
        "approve": (WithdrawalStatus.PENDING,),
        "pay": (WithdrawalStatus.PENDING, WithdrawalStatus.APPROVED),
        "reject": (WithdrawalStatus.PENDING, WithdrawalStatus.APPROVED),
    }
    if row.status not in allowed[action]:
        raise Conflict(f"This withdrawal is already {row.status.value}.")
    if action == "pay":
        if not reference:
            raise Invalid("Enter the bank or wallet transaction reference.")
        row.status, row.reference, row.paid_at = WithdrawalStatus.PAID, reference, utcnow()
    elif action == "approve":
        row.status = WithdrawalStatus.APPROVED
    else:
        if not note:
            raise Invalid("Give a reason for the rejection.")
        row.status = WithdrawalStatus.REJECTED
        db.add(
            LedgerEntry(
                user_id=row.user_id,
                entry_type=LedgerType.WITHDRAWAL_REVERSAL,
                amount=row.amount,
                currency=row.currency,
                withdrawal_id=row.id,
                description=f"Reversal of {row.code}",
            )
        )
    row.note, row.reviewed_by, row.reviewed_at = note, actor.id, utcnow()
    notify(db, row.user_id, "withdrawal.updated", status=row.status.value, amount=f"{row.currency} {row.amount}")
    audit.record(
        db,
        actor,
        action,
        "finance",
        f"Withdrawal {row.code} {row.status.value}",
        row,
        {"amount": row.amount, "note": note},
    )
    db.commit()
    return row
