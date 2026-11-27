"""Platform dashboards and tabular reports (one definition per report drives screen and export)."""

from collections.abc import Callable
from dataclasses import dataclass
from datetime import date, timedelta
from decimal import Decimal

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.errors import Invalid
from app.modules.customers.models import Customer
from app.modules.logistics.models import DeliveryTask, TaskKind, TaskStatus
from app.modules.orders.models import Order, OrderItem, OrderStatus
from app.modules.payments.models import (
    ChargeStatus,
    Commission,
    LedgerEntry,
    LedgerType,
    Payment,
    Refund,
    RefundStatus,
    Withdrawal,
    WithdrawalStatus,
)
from app.modules.platform import settings_service
from app.modules.reviews.models import Review
from app.modules.riders.models import Rider
from app.modules.tailors.models import Tailor, VerificationStatus, Workshop
from app.modules.users.models import AccountType, User, UserStatus
from app.utils.dates import BUSINESS_TZ, day_bounds, local_today, sql_local_date

ZERO = Decimal("0.00")


@dataclass(frozen=True)
class Period:
    start: date
    end: date

    def __post_init__(self):
        if self.end < self.start or (self.end - self.start).days > 731:
            raise Invalid("Choose a date range of up to two years.")

    @property
    def previous(self) -> "Period":
        length = (self.end - self.start).days + 1
        return Period(self.start - timedelta(days=length), self.start - timedelta(days=1))

    def covers(self, column):
        return (column >= day_bounds(self.start)[0]) & (column < day_bounds(self.end)[1])

    def days(self) -> list[date]:
        return [self.start + timedelta(days=i) for i in range((self.end - self.start).days + 1)]


def last_days(days: int) -> Period:
    today = local_today()
    return Period(today - timedelta(days=max(1, min(days, 730)) - 1), today)


def _local_day(column):
    return sql_local_date(column)


def change(current, previous) -> float | None:
    return None if not previous else round(float((current - previous) / previous * 100), 1)


def _count(db: Session, model, *where) -> int:
    return db.scalar(select(func.count()).select_from(model).where(*where))


def _total(db: Session, column, *where) -> Decimal:
    return Decimal(db.scalar(select(func.coalesce(func.sum(column), 0)).where(*where)))


def revenue(db: Session, period: Period) -> Decimal:
    """Money received minus money refunded in the period."""
    received = _total(db, Payment.amount, Payment.status == ChargeStatus.PAID, period.covers(Payment.paid_at))
    refunded = _total(
        db, Refund.amount, Refund.status == RefundStatus.PROCESSED, period.covers(Refund.processed_at)
    )
    return received - refunded


def finance_summary(db: Session, start: date, end: date) -> dict:
    period = Period(start, end)
    commission = _total(db, Commission.commission_amount, period.covers(Commission.created_at))
    fees = _total(
        db,
        Order.pickup_fee + Order.delivery_fee,
        Order.status == OrderStatus.COMPLETED,
        period.covers(Order.completed_at),
    )
    discounts = _total(
        db, Order.discount, Order.status == OrderStatus.COMPLETED, period.covers(Order.completed_at)
    )
    riders = _total(
        db,
        LedgerEntry.amount,
        LedgerEntry.entry_type.in_((LedgerType.TASK_EARNING, LedgerType.INCENTIVE)),
        period.covers(LedgerEntry.created_at),
    )
    return {
        "currency": settings_service.get(db, "business")["currency"],
        "revenue": revenue(db, period),
        "refunds": _total(
            db, Refund.amount, Refund.status == RefundStatus.PROCESSED, period.covers(Refund.processed_at)
        ),
        "commission": commission,
        "service_fees": fees,
        "platform_earnings": commission + fees - discounts - riders,
        "tailor_earnings": _total(db, Commission.tailor_amount, period.covers(Commission.created_at)),
        "rider_earnings": riders,
        "payouts_paid": _total(
            db, Withdrawal.amount, Withdrawal.status == WithdrawalStatus.PAID, period.covers(Withdrawal.paid_at)
        ),
        "payouts_pending": _total(
            db,
            Withdrawal.amount,
            Withdrawal.status.in_((WithdrawalStatus.PENDING, WithdrawalStatus.APPROVED)),
        ),
    }


def _order_trend(db: Session, period: Period) -> list[dict]:
    created = dict(
        db.execute(
            select(_local_day(Order.created_at), func.count())
            .where(period.covers(Order.created_at))
            .group_by(_local_day(Order.created_at))
        ).all()
    )
    completed = dict(
        db.execute(
            select(_local_day(Order.completed_at), func.count())
            .where(period.covers(Order.completed_at))
            .group_by(_local_day(Order.completed_at))
        ).all()
    )
    money = dict(
        db.execute(
            select(_local_day(Payment.paid_at), func.sum(Payment.amount))
            .where(Payment.status == ChargeStatus.PAID, period.covers(Payment.paid_at))
            .group_by(_local_day(Payment.paid_at))
        ).all()
    )
    return [
        {"date": d, "orders": created.get(d, 0), "completed": completed.get(d, 0), "revenue": money.get(d, ZERO)}
        for d in period.days()
    ]


def dashboard(db: Session, days: int = 30) -> dict:
    from app.modules.deadlines import service as deadlines

    period = last_days(days)
    previous = period.previous

    def metric(current, before) -> dict:
        return {"value": current, "change_percent": change(current, before)}

    in_period = period.covers(Order.created_at)
    before = previous.covers(Order.created_at)
    done = Order.status.in_((OrderStatus.COMPLETED, OrderStatus.DELIVERED))
    active = db.scalars(select(Order).where(Order.status.in_(deadlines.IN_PROGRESS))).all()
    threshold = settings_service.get(db, "deadlines")["at_risk_threshold"]
    by_status = dict(db.execute(select(Order.status, func.count()).where(in_period).group_by(Order.status)).all())
    by_type = dict(
        db.execute(select(Order.order_type, func.count()).where(in_period).group_by(Order.order_type)).all()
    )
    today = Period(local_today(), local_today())
    return {
        "currency": settings_service.get(db, "business")["currency"],
        "total_orders": metric(_count(db, Order, in_period), _count(db, Order, before)),
        "completed": metric(_count(db, Order, in_period, done), _count(db, Order, before, done)),
        "in_progress": {"value": len(active), "change_percent": None},
        "at_risk": {
            "value": sum(deadlines.order_risk(o).score >= threshold for o in active),
            "change_percent": None,
        },
        "revenue": metric(revenue(db, period), revenue(db, previous)),
        "customers": _count(db, User, User.account_type == AccountType.CUSTOMER, User.status == UserStatus.ACTIVE),
        "active_tailors": _count(db, Tailor, Tailor.verification_status == VerificationStatus.APPROVED),
        "active_riders": _count(db, Rider, Rider.verification_status == VerificationStatus.APPROVED),
        "pending_tailors": _count(db, Tailor, Tailor.verification_status == VerificationStatus.SUBMITTED),
        "pending_riders": _count(db, Rider, Rider.verification_status == VerificationStatus.SUBMITTED),
        "today": {
            "orders": _count(db, Order, today.covers(Order.created_at)),
            "pickups": _count(
                db,
                DeliveryTask,
                DeliveryTask.kind == TaskKind.PICKUP,
                DeliveryTask.scheduled_date == local_today(),
            ),
            "deliveries": _count(
                db,
                DeliveryTask,
                DeliveryTask.kind == TaskKind.DELIVERY,
                DeliveryTask.scheduled_date == local_today(),
            ),
        },
        "orders_by_status": {status.value: n for status, n in by_status.items()},
        "orders_by_type": {kind.value: n for kind, n in by_type.items()},
        "trend": _order_trend(db, period),
    }


# ---------------------------------------------------------------- tabular reports


@dataclass(frozen=True)
class Report:
    title: str
    columns: tuple[tuple[str, str], ...]  # (key, label)
    rows: Callable[[Session, Period, dict], list[dict]]


def _order_filters(stmt, filters: dict):
    if filters.get("order_type"):
        stmt = stmt.where(Order.order_type == filters["order_type"])
    if filters.get("status"):
        stmt = stmt.where(Order.status == filters["status"])
    if filters.get("workshop_id"):
        stmt = stmt.where(Order.workshop_id == filters["workshop_id"])
    if filters.get("city"):
        stmt = stmt.where(
            Order.workshop_id.in_(select(Workshop.id).where(func.lower(Workshop.city) == filters["city"].lower()))
        )
    return stmt


def _orders_rows(db, period, filters):
    stmt = _order_filters(select(Order).where(period.covers(Order.created_at)), filters)
    return [
        {
            "date": o.created_at.astimezone(BUSINESS_TZ).date(),
            "order": o.code,
            "customer": o.customer.user.full_name,
            "tailor": o.workshop.name if o.workshop else "",
            "type": o.order_type.value,
            "status": o.status.value,
            "payment": o.payment_status.value,
            "total": o.total,
        }
        for o in db.scalars(stmt.order_by(Order.created_at).limit(20_000))
    ]


def _service_rows(db, period, filters):
    stmt = _order_filters(
        select(OrderItem.title, func.sum(OrderItem.quantity), func.sum(OrderItem.line_total))
        .join(Order, Order.id == OrderItem.order_id)
        .where(period.covers(Order.created_at), Order.status != OrderStatus.CANCELLED),
        filters,
    )
    rows = db.execute(stmt.group_by(OrderItem.title).order_by(func.sum(OrderItem.line_total).desc()))
    return [{"service": name, "quantity": qty, "amount": amount} for name, qty, amount in rows]


def _customer_rows(db, period, filters):
    stmt = _order_filters(
        select(Order.customer_id, func.count(), func.sum(Order.total), func.max(Order.created_at)).where(
            period.covers(Order.created_at), Order.status != OrderStatus.CANCELLED
        ),
        filters,
    )
    rows = []
    for customer_id, count, spent, latest in db.execute(
        stmt.group_by(Order.customer_id).order_by(func.sum(Order.total).desc()).limit(5000)
    ):
        customer = db.get(Customer, customer_id)
        rows.append(
            {
                "customer": customer.user.full_name,
                "code": customer.code,
                "orders": count,
                "spent": spent,
                "last_order": latest.astimezone(BUSINESS_TZ).date(),
            }
        )
    return rows


def _tailor_rows(db, period, filters):
    ready_day = _local_day(Order.ready_at)
    stmt = (
        select(
            Order.workshop_id,
            func.count(),
            func.count().filter(Order.status == OrderStatus.COMPLETED),
            func.count().filter(Order.ready_at.is_not(None)),
            func.count().filter(Order.ready_at.is_not(None), ready_day <= Order.due_date),
        )
        .where(period.covers(Order.created_at), Order.workshop_id.is_not(None))
        .group_by(Order.workshop_id)
    )
    rows = []
    for workshop_id, total, completed, finished, on_time in db.execute(_order_filters(stmt, filters)):
        workshop = db.get(Workshop, workshop_id)
        earned = _total(
            db,
            Commission.tailor_amount,
            Commission.workshop_id == workshop_id,
            period.covers(Commission.created_at),
        )
        rows.append(
            {
                "tailor": workshop.name,
                "orders": total,
                "completion_percent": round(completed * 100 / total) if total else 0,
                "on_time_percent": round(on_time * 100 / finished) if finished else 0,
                "rating": workshop.rating_avg,
                "earnings": earned,
            }
        )
    return sorted(rows, key=lambda r: -r["orders"])


def _rider_rows(db, period, filters):
    stmt = (
        select(
            DeliveryTask.rider_id,
            func.count().filter(DeliveryTask.kind == TaskKind.PICKUP),
            func.count().filter(DeliveryTask.kind == TaskKind.DELIVERY),
            func.count().filter(DeliveryTask.status == TaskStatus.COMPLETED),
            func.count().filter(DeliveryTask.status == TaskStatus.FAILED),
        )
        .where(
            period.covers(DeliveryTask.created_at),
            DeliveryTask.rider_id.is_not(None),
            DeliveryTask.status.in_((TaskStatus.COMPLETED, TaskStatus.FAILED)),
        )
        .group_by(DeliveryTask.rider_id)
    )
    if filters.get("rider_id"):
        stmt = stmt.where(DeliveryTask.rider_id == filters["rider_id"])
    rows = []
    for rider_id, pickups, deliveries, done, failed in db.execute(stmt):
        rider = db.get(Rider, rider_id)
        rows.append(
            {
                "rider": rider.user.full_name,
                "code": rider.code,
                "pickups": pickups,
                "deliveries": deliveries,
                "success_percent": round(done * 100 / (done + failed)),
                "rating": rider.rating_avg,
            }
        )
    return sorted(rows, key=lambda r: -(r["pickups"] + r["deliveries"]))


def _logistics_rows(db, period, filters):
    stmt = select(DeliveryTask).where(period.covers(DeliveryTask.created_at))
    return [
        {
            "date": t.scheduled_date,
            "task": t.code,
            "order": t.order.code,
            "kind": t.kind.value,
            "status": t.status.value,
            "rider": t.rider.user.full_name if t.rider else "",
            "distance_km": t.distance_km,
            "failure": t.failure_reason or "",
        }
        for t in db.scalars(stmt.order_by(DeliveryTask.created_at).limit(20_000))
    ]


def _transaction_rows(db, period, filters):
    rows = []
    payments = db.execute(
        select(Payment, Order.code)
        .join(Order, Order.id == Payment.order_id)
        .where(Payment.status == ChargeStatus.PAID, period.covers(Payment.paid_at))
    )
    for payment, code in payments:
        rows.append(
            {
                "date": payment.paid_at,
                "type": "Customer payment",
                "order": code,
                "amount": payment.amount,
                "status": payment.status.value,
            }
        )
    refunds = db.execute(
        select(Refund, Order.code).join(Order, Order.id == Refund.order_id).where(period.covers(Refund.created_at))
    )
    for refund, code in refunds:
        rows.append(
            {
                "date": refund.created_at,
                "type": "Refund",
                "order": code,
                "amount": -refund.amount,
                "status": refund.status.value,
            }
        )
    for row in db.scalars(select(Withdrawal).where(period.covers(Withdrawal.created_at))):
        rows.append(
            {
                "date": row.created_at,
                "type": "Payout",
                "order": row.code,
                "amount": -row.amount,
                "status": row.status.value,
            }
        )
    rows.sort(key=lambda r: r["date"], reverse=True)
    for row in rows:
        row["date"] = row["date"].astimezone(BUSINESS_TZ).date()
    return rows


def _commission_rows(db, period, filters):
    result = db.execute(
        select(Commission, Order.code, Order.order_type, Workshop.name)
        .join(Order, Order.id == Commission.order_id)
        .join(Workshop, Workshop.id == Commission.workshop_id)
        .where(period.covers(Commission.created_at))
        .order_by(Commission.created_at)
    )
    return [
        {
            "date": c.created_at.astimezone(BUSINESS_TZ).date(),
            "order": code,
            "type": kind.value,
            "tailor": name,
            "base": c.base_amount,
            "commission": c.commission_amount,
            "tailor_amount": c.tailor_amount,
        }
        for c, code, kind, name in result
    ]


def _review_rows(db, period, filters):
    return [
        {
            "date": r.created_at.astimezone(BUSINESS_TZ).date(),
            "target": r.target.value,
            "rating": r.rating,
            "author": r.author.full_name,
            "comment": r.comment or "",
        }
        for r in db.scalars(select(Review).where(period.covers(Review.created_at)))
    ]


def _cols(*keys: str) -> tuple[tuple[str, str], ...]:
    return tuple((k, k.replace("_", " ").title()) for k in keys)


REPORTS: dict[str, Report] = {
    "orders": Report(
        "Orders & Revenue Report",
        _cols("date", "order", "customer", "tailor", "type", "status", "payment", "total"),
        _orders_rows,
    ),
    "services": Report("Revenue by Service", _cols("service", "quantity", "amount"), _service_rows),
    "customers": Report(
        "Customer Report", _cols("customer", "code", "orders", "spent", "last_order"), _customer_rows
    ),
    "tailors": Report(
        "Tailor Performance Report",
        _cols("tailor", "orders", "completion_percent", "on_time_percent", "rating", "earnings"),
        _tailor_rows,
    ),
    "riders": Report(
        "Rider Performance Report",
        _cols("rider", "code", "pickups", "deliveries", "success_percent", "rating"),
        _rider_rows,
    ),
    "operations": Report(
        "Pickup & Delivery Report",
        _cols("date", "task", "order", "kind", "status", "rider", "distance_km", "failure"),
        _logistics_rows,
    ),
    "financial": Report(
        "Financial & Payment Report", _cols("date", "type", "order", "amount", "status"), _transaction_rows
    ),
    "commission": Report(
        "Commission Report",
        _cols("date", "order", "type", "tailor", "base", "commission", "tailor_amount"),
        _commission_rows,
    ),
    "reviews": Report("Ratings Report", _cols("date", "target", "rating", "author", "comment"), _review_rows),
}


def run_report(db: Session, key: str, period: Period, filters: dict) -> tuple[Report, list[dict]]:
    report = REPORTS.get(key)
    if report is None:
        raise Invalid("Unknown report.", details=sorted(REPORTS))
    return report, report.rows(db, period, filters)
