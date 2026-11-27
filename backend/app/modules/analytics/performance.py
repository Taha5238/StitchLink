"""Performance metrics for tailors and riders."""

from datetime import timedelta
from decimal import Decimal

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.modules.assignments.models import AssigneeType, Assignment, AssignmentStatus
from app.modules.logistics.models import DeliveryTask, TaskStatus
from app.modules.orders.models import Order, OrderStatus
from app.modules.production.models import Revision, RevisionStatus
from app.modules.reviews.models import Review
from app.modules.reviews.service import summary as review_summary
from app.modules.riders.models import Rider
from app.modules.tailors.models import PortfolioItem, Workshop
from app.utils.dates import BUSINESS_TZ, local_today, sql_local_date


def percent(part: int, whole: int, empty: int = 0) -> int:
    return round(part * 100 / whole) if whole else empty


def rider_performance(db: Session, rider: Rider) -> dict:
    rows = db.scalars(
        select(DeliveryTask).where(
            DeliveryTask.rider_id == rider.id,
            DeliveryTask.status.in_((TaskStatus.COMPLETED, TaskStatus.FAILED)),
        )
    ).all()
    done = [t for t in rows if t.status == TaskStatus.COMPLETED]

    def on_time(task: DeliveryTask) -> bool:
        local = task.completed_at.astimezone(BUSINESS_TZ)
        if local.date() != task.scheduled_date:
            return local.date() < task.scheduled_date
        return task.slot_end is None or local.time() <= task.slot_end

    distances = [t.distance_km for t in done if t.distance_km is not None]
    return {
        "rating": rider.rating_avg,
        "rating_count": rider.rating_count,
        "total_tasks": len(rows),
        "completed_tasks": len(done),
        "completion_percent": percent(len(done), len(rows)),
        "on_time_percent": percent(sum(map(on_time, done)), len(done)),
        "average_distance_km": (sum(distances, Decimal("0")) / len(distances)).quantize(Decimal("0.1"))
        if distances
        else Decimal("0"),
    }


def workshop_performance(db: Session, workshop: Workshop, days: int | None = 30) -> dict:
    since = None if not days else func.now() - func.make_interval(0, 0, 0, days)

    def orders(*where):
        stmt = select(func.count()).select_from(Order).where(Order.workshop_id == workshop.id, *where)
        if since is not None:
            stmt = stmt.where(Order.created_at >= since)
        return db.scalar(stmt)

    total = orders()
    completed = orders(Order.status.in_((OrderStatus.COMPLETED, OrderStatus.DELIVERED)))
    cancelled = orders(Order.status == OrderStatus.CANCELLED)
    ready_day = sql_local_date(Order.ready_at)
    finished = orders(Order.ready_at.is_not(None))
    on_time = orders(Order.ready_at.is_not(None), ready_day <= Order.due_date)
    reworked = db.scalar(
        select(func.count(Revision.order_id.distinct()))
        .join(Order, Order.id == Revision.order_id)
        .where(
            Order.workshop_id == workshop.id,
            Revision.status != RevisionStatus.REJECTED,
            *([] if since is None else [Order.created_at >= since]),
        )
    )
    offers = db.execute(
        select(Assignment.status, func.count())
        .where(
            Assignment.workshop_id == workshop.id,
            Assignment.assignee_type == AssigneeType.TAILOR,
            *([] if since is None else [Assignment.created_at >= since]),
        )
        .group_by(Assignment.status)
    ).all()
    counts = dict(offers)
    accepted = counts.get(AssignmentStatus.ACCEPTED, 0) + counts.get(AssignmentStatus.COMPLETED, 0)
    answered = accepted + counts.get(AssignmentStatus.REJECTED, 0) + counts.get(AssignmentStatus.EXPIRED, 0)
    reviews = review_summary(db, Review.workshop_id == workshop.id)
    today = local_today()
    week_start = today - timedelta(days=today.weekday())
    trend = []
    for back in range(3, -1, -1):
        start = week_start - timedelta(weeks=back)
        average = db.scalar(
            select(func.avg(Review.rating)).where(
                Review.workshop_id == workshop.id,
                ~Review.is_hidden,
                sql_local_date(Review.created_at).between(start, start + timedelta(days=6)),
            )
        )
        trend.append({"week_start": start, "rating": None if average is None else round(float(average), 2)})
    return {
        "rating": workshop.rating_avg,
        "rating_count": workshop.rating_count,
        "satisfaction_percent": reviews["satisfaction_percent"],
        "rating_distribution": reviews["distribution"],
        "aspects_percent": reviews["aspects_percent"],
        "total_orders": total,
        "completed_orders": completed,
        "in_progress_orders": total - completed - cancelled,
        "completion_percent": percent(completed, total - cancelled),
        "on_time_percent": percent(on_time, finished),
        "rework_percent": percent(reworked, completed),
        "acceptance_percent": percent(accepted, answered),
        "trend": trend,
    }


def customer_retention(db: Session, workshop: Workshop, months: int = 6) -> dict:
    rows = db.execute(
        select(Order.customer_id, sql_local_date(Order.created_at))
        .where(Order.workshop_id == workshop.id, Order.status != OrderStatus.CANCELLED)
        .order_by(Order.created_at)
    ).all()
    today = local_today()
    starts = []
    year, month = today.year, today.month
    for _ in range(months):
        starts.append((year, month))
        month -= 1
        if month == 0:
            year, month = year - 1, 12
    series = []
    for year, month in reversed(starts):
        seen: dict = {}
        for customer_id, day in rows:
            if (day.year, day.month) <= (year, month):
                seen[customer_id] = seen.get(customer_id, 0) + 1
        series.append(
            {
                "month": f"{year}-{month:02d}",
                "repeat_percent": percent(sum(n > 1 for n in seen.values()), len(seen)),
            }
        )
    totals: dict = {}
    for customer_id, _ in rows:
        totals[customer_id] = totals.get(customer_id, 0) + 1
    repeat = sum(n > 1 for n in totals.values())
    return {
        "total_customers": len(totals),
        "repeat_customers": repeat,
        "repeat_percent": percent(repeat, len(totals)),
        "series": series,
    }


def growth_insights(db: Session, workshop: Workshop) -> list[dict]:
    """Rule based suggestions derived from the workshop's own numbers."""
    stats = workshop_performance(db, workshop, 90)
    photos = db.scalar(
        select(func.count())
        .select_from(PortfolioItem)
        .where(PortfolioItem.workshop_id == workshop.id, PortfolioItem.deleted_at.is_(None))
    )
    tips = []
    if stats["total_orders"] and stats["acceptance_percent"] < 95:
        tips.append(
            (
                "acceptance",
                f"Raise your acceptance rate from {stats['acceptance_percent']}% to 95% to get more orders.",
            )
        )
    if stats["completed_orders"] and stats["on_time_percent"] < 90:
        tips.append(
            (
                "on_time",
                f"Only {stats['on_time_percent']}% of orders were ready on time. Review your daily capacity.",
            )
        )
    if photos < 12:
        tips.append(("portfolio", f"Add more portfolio photos ({photos} so far) to show your popular designs."))
    kinds = {x.service.order_type for x in workshop.services if x.is_active}
    if len(kinds) < 2:
        tips.append(("services", "Offer both stitching and alteration services to grow your earnings."))
    if stats["rework_percent"] > 5:
        tips.append(
            (
                "quality",
                f"{stats['rework_percent']}% of orders needed rework. Confirm measurements before cutting.",
            )
        )
    if not tips:
        tips.append(("keep_going", "Great work. Keep your availability calendar up to date."))
    return [{"code": code, "message": message} for code, message in tips]
