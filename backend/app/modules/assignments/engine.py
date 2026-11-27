"""Rule based matching. Hard checks decide eligibility; configurable weights only rank the eligible."""

import time
import uuid
from dataclasses import dataclass, field
from datetime import date, timedelta
from decimal import Decimal

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.database import SessionLocal, utcnow
from app.core.errors import Conflict, Invalid, NotFound
from app.modules.ai_measurements.models import AiFeature, AiRequest, AiResult
from app.modules.assignments.models import (
    ACTIVE_ASSIGNMENT,
    AssigneeType,
    Assignment,
    AssignmentSource,
    AssignmentStatus,
)
from app.modules.catalog.models import OrderType, Service
from app.modules.customers.models import CustomerAddress
from app.modules.logistics.models import OPEN_TASK, DeliveryTask, TaskKind, TaskStatus
from app.modules.notifications.service import notify, notify_admins
from app.modules.orders.models import HandoverMethod, Order, OrderStatus, ProductionStage
from app.modules.orders.state import add_history, require_status, transition
from app.modules.platform import audit, settings_service
from app.modules.riders.models import Rider, VehicleType
from app.modules.riders.service import in_schedule, on_break
from app.modules.tailors import service as tailors
from app.modules.tailors.models import Specialization, VerificationStatus, Workshop
from app.modules.users.models import User, UserStatus
from app.utils.dates import local_now, local_today, sql_local_date
from app.utils.geo import haversine_km

ENGINE = "rule-engine-v1"
UNKNOWN = 0.5  # neutral score when there is no data
NEW_WORKSHOP = 0.7
REASSIGNABLE = (
    OrderStatus.PLACED,
    OrderStatus.AWAITING_ACCEPTANCE,
    OrderStatus.ASSIGNED,
    OrderStatus.AT_WORKSHOP,
    OrderStatus.IN_PRODUCTION,
)


@dataclass
class Candidate:
    subject: Workshop | Rider
    eligible: bool
    reasons: list[str] = field(default_factory=list)
    breakdown: dict[str, float] = field(default_factory=dict)
    score: float = 0.0
    distance_km: float | None = None
    workload: int = 0
    utilization_percent: int = 0
    on_time_percent: int | None = None


def weighted(breakdown: dict[str, float], weights: dict[str, float]) -> float:
    total = sum(weights.get(k, 0) for k in breakdown)
    if not total:
        return 0.0
    return round(100 * sum(max(0.0, min(1.0, v)) * weights.get(k, 0) for k, v in breakdown.items()) / total, 2)


# ---------------------------------------------------------------- tailors


def _required_specializations(order: Order, services: list[Service]) -> set[Specialization]:
    audiences = {"men": Specialization.MENS, "women": Specialization.WOMENS, "kids": Specialization.KIDS}
    required = {audiences[s.garment_type.audience] for s in services if s.garment_type.audience in audiences}
    required.add(Specialization.ALTERATIONS if order.order_type == OrderType.ALTERATION else Specialization.CUSTOM)
    return required


def _customer_point(db: Session, order: Order) -> tuple:
    for address_id in (order.pickup_address_id, order.delivery_address_id):
        if address_id:
            address = db.get(CustomerAddress, address_id)
            if address.latitude is not None:
                return address.latitude, address.longitude
    return None, None


def _on_time_rate(db: Session, workshop_id: uuid.UUID) -> float | None:
    total, on_time = db.execute(
        select(func.count(), func.count().filter(sql_local_date(Order.ready_at) <= Order.due_date)).where(
            Order.workshop_id == workshop_id, Order.status == OrderStatus.COMPLETED, Order.ready_at.is_not(None)
        )
    ).one()
    return on_time / total if total else None


def _required_days(db: Session, order: Order, workshop: Workshop) -> int:
    from app.modules.orders.pricing import urgency_level

    level = urgency_level(db, order.order_type, order.urgency)
    if order.urgency != "normal":
        return level.min_days  # the surcharge buys priority over the usual turnaround
    offered = {x.service_id: x.min_days for x in workshop.services}
    return max((offered.get(i.service_id, level.min_days) for i in order.items), default=level.min_days)


def evaluate_tailor(
    db: Session, order: Order, workshop: Workshop, services: list[Service], config: dict
) -> Candidate:
    candidate = Candidate(workshop, True)
    reasons = candidate.reasons
    today = local_today()
    tailor = workshop.tailor
    if tailor.verification_status != VerificationStatus.APPROVED or tailor.user.status != UserStatus.ACTIVE:
        reasons.append("Not verified or not active")
    if not workshop.accepting_orders:
        reasons.append("Not accepting new orders")
    offered = {x.service_id for x in workshop.services if x.is_active}
    if missing := [s.name for s in services if s.id not in offered]:
        reasons.append("Does not offer: " + ", ".join(missing))

    # The order being matched must not count against the workshop that already holds it.
    holds = order.workshop_id == workshop.id and order.status in tailors.ACTIVE_WORK
    load = tailors.workload(db, workshop.id) - holds
    candidate.workload = load
    candidate.utilization_percent = round(load * 100 / workshop.weekly_capacity)
    if load >= workshop.weekly_capacity * config["max_utilization_percent"] / 100:
        reasons.append("At full capacity")
    offers_today = tailors.offers_on(db, workshop.id, today)
    daily_limit = min(workshop.max_orders_per_day, workshop.daily_capacity)
    if offers_today >= daily_limit:
        reasons.append("Daily order limit reached")
    if order.subtotal < workshop.min_order_value:
        reasons.append("Below the minimum order value")

    required = _required_days(db, order, workshop) if not missing else 1
    calendar_days = (order.due_date - today).days
    working = tailors.working_days(db, workshop, today, order.due_date) if calendar_days >= 0 else 0
    if calendar_days < required or working < 1:
        reasons.append("Cannot meet the deadline")

    lat, lng = _customer_point(db, order)
    distance = haversine_km(lat, lng, workshop.latitude, workshop.longitude)
    candidate.distance_km = None if distance is None else round(distance, 2)
    max_distance = float(config["max_distance_km"])
    if distance is not None and distance > max_distance:
        reasons.append("Too far from the customer")
    if workshop.rating_count and workshop.rating_avg < Decimal(str(config["min_rating"])):
        reasons.append("Below the minimum rating")

    needed = _required_specializations(order, services)
    held = {x.specialization for x in workshop.specializations}
    on_time = _on_time_rate(db, workshop.id)
    candidate.on_time_percent = None if on_time is None else round(on_time * 100)
    hours = sum(s.workload_hours for s in services)
    candidate.breakdown = {
        "specialization": len(needed & held) / len(needed),
        "availability": working / max(calendar_days + 1, 1),
        "workload": 1 - load / workshop.weekly_capacity,
        "capacity": (daily_limit - offers_today) / daily_limit,
        "distance": UNKNOWN if distance is None else 1 - distance / max(max_distance, 0.1),
        "rating": float(workshop.rating_avg) / 5 if workshop.rating_count else NEW_WORKSHOP,
        "performance": NEW_WORKSHOP if on_time is None else on_time,
        "complexity": 1.0 if hours <= 12 else min(tailor.experience_years / 10, 1.0),
        "deadline": (calendar_days - required) / max(calendar_days, 1),
    }
    candidate.breakdown = {k: round(max(0.0, min(1.0, v)), 3) for k, v in candidate.breakdown.items()}
    candidate.score = weighted(candidate.breakdown, config["tailor_weights"])
    candidate.eligible = not reasons
    return candidate


def _order_services(db: Session, order: Order) -> list[Service]:
    return [db.get(Service, i.service_id) for i in order.items]


def tailor_candidates(db: Session, order: Order, *, workshop_ids: list | None = None) -> list[Candidate]:
    """All workshops that offer at least one of the order's services, eligible ones first."""
    config = settings_service.get(db, "assignment")
    services = _order_services(db, order)
    stmt = tailors.public_query()
    if workshop_ids:
        stmt = stmt.where(Workshop.id.in_(workshop_ids))
    wanted = {s.id for s in services}
    result = [
        evaluate_tailor(db, order, w, services, config)
        for w in db.scalars(stmt).unique()
        if workshop_ids or any(x.service_id in wanted for x in w.services)
    ]
    result.sort(key=lambda c: (not c.eligible, -c.score, c.subject.name))
    return result


def _log_decision(
    db: Session, feature: AiFeature, order: Order, candidates: list[Candidate], started: float, actor_id=None
) -> None:
    eligible = [c for c in candidates if c.eligible]
    request = AiRequest(
        id=uuid.uuid4(),
        feature=feature,
        provider=ENGINE,
        model=ENGINE,
        order_id=order.id,
        user_id=actor_id,
        success=bool(eligible),
        latency_ms=int((time.perf_counter() - started) * 1000),
        error_type=None if eligible else "no_eligible_candidate",
    )
    db.add(request)
    db.flush()
    db.add(
        AiResult(
            request_id=request.id,
            confidence=Decimal(str(eligible[0].score)) if eligible else None,
            payload={
                "candidates": len(candidates),
                "eligible": len(eligible),
                "top": [
                    {"id": str(c.subject.id), "score": c.score, "breakdown": c.breakdown} for c in eligible[:3]
                ],
            },
        )
    )


def recommend(db: Session, order: Order, actor: User) -> list[Candidate]:
    started = time.perf_counter()
    candidates = tailor_candidates(db, order)
    _log_decision(db, AiFeature.RECOMMENDATION, order, candidates, started, actor.id)
    db.commit()
    return candidates


def _lock_order(db: Session, order_id: uuid.UUID) -> Order:
    db.execute(select(Order.id).where(Order.id == order_id).with_for_update())
    return db.get(Order, order_id, populate_existing=True)


def active_tailor_assignment(db: Session, order_id: uuid.UUID) -> Assignment | None:
    return db.scalar(
        select(Assignment).where(
            Assignment.order_id == order_id,
            Assignment.assignee_type == AssigneeType.TAILOR,
            Assignment.status.in_(ACTIVE_ASSIGNMENT),
        )
    )


def offer_tailor(
    db: Session,
    order: Order,
    candidate: Candidate,
    source: AssignmentSource,
    actor: User | None = None,
    reason: str | None = None,
) -> Assignment:
    if not candidate.eligible:
        raise Conflict("This tailor is not eligible.", code="not_eligible", details=candidate.reasons)
    config = settings_service.get(db, "assignment")
    workshop = candidate.subject
    # Serialise offers per workshop so two orders cannot take the last slot.
    db.execute(select(Workshop.id).where(Workshop.id == workshop.id).with_for_update())
    if tailors.workload(db, workshop.id) >= workshop.weekly_capacity:
        raise Conflict("This tailor just reached full capacity.", code="not_eligible")
    assignment = Assignment(
        order_id=order.id,
        assignee_type=AssigneeType.TAILOR,
        workshop=workshop,
        source=source,
        score=Decimal(str(candidate.score)),
        score_breakdown=candidate.breakdown,
        assigned_by=actor.id if actor else None,
        reason=reason,
        expires_at=utcnow() + timedelta(hours=config["offer_hours"]),
    )
    db.add(assignment)
    order.workshop = workshop
    transition(db, order, OrderStatus.AWAITING_ACCEPTANCE, "offered", actor, f"Offered to {workshop.name}")
    db.flush()
    notify(db, workshop.tailor.user_id, "order.offered", {"order_id": str(order.id)}, order_code=order.code)
    if workshop.auto_accept:
        _accept(db, order, assignment, None)
    return assignment


def _excluded_workshops(db: Session, order_id: uuid.UUID) -> set[uuid.UUID]:
    return set(
        db.scalars(
            select(Assignment.workshop_id).where(
                Assignment.order_id == order_id,
                Assignment.assignee_type == AssigneeType.TAILOR,
                Assignment.status.not_in(ACTIVE_ASSIGNMENT),
            )
        )
    )


def auto_assign(db: Session, order: Order) -> Assignment | None:
    """Offer a placed order to the best eligible workshop. The caller commits."""
    db.flush()
    if order.status != OrderStatus.PLACED or active_tailor_assignment(db, order.id):
        return None
    config = settings_service.get(db, "assignment")
    excluded = _excluded_workshops(db, order.id)
    preferred = order.preferred_workshop_id
    if not config["auto_enabled"] and not (preferred and preferred not in excluded):
        return None
    started = time.perf_counter()
    candidates = [c for c in tailor_candidates(db, order) if c.subject.id not in excluded]
    chosen = next((c for c in candidates if c.eligible and c.subject.id == preferred), None)
    source = AssignmentSource.CUSTOMER
    if chosen is None and config["auto_enabled"]:
        chosen = next((c for c in candidates if c.eligible), None)
        source = AssignmentSource.AUTO
        _log_decision(db, AiFeature.ASSIGNMENT, order, candidates, started)
    if chosen is None:
        add_history(db, order, "no_tailor_available")
        notify(db, order.customer.user_id, "order.assignment_delayed", order_code=order.code)
        notify_admins(
            db,
            "assignments:write",
            "Order needs assignment",
            f"No eligible tailor for order #{order.code}.",
            {"order_id": str(order.id)},
        )
        return None
    return offer_tailor(db, order, chosen, source)


def _accept(db: Session, order: Order, assignment: Assignment, actor: User | None) -> None:
    from app.modules.logistics import service as logistics

    assignment.status, assignment.responded_at = AssignmentStatus.ACCEPTED, utcnow()
    workshop = assignment.workshop
    order.workshop, order.accepted_at = workshop, utcnow()
    order.stage, order.progress = ProductionStage.ACCEPTED, max(order.progress, 5)
    transition(db, order, OrderStatus.ASSIGNED, "accepted", actor, f"{workshop.name} accepted the order.")
    notify(
        db,
        order.customer.user_id,
        "order.tailor_assigned",
        {"order_id": str(order.id)},
        order_code=order.code,
        workshop=workshop.name,
    )
    if order.pickup_method == HandoverMethod.NOT_REQUIRED:
        transition(db, order, OrderStatus.AT_WORKSHOP, "fabric_from_tailor", actor)
    elif order.pickup_method == HandoverMethod.DOORSTEP:
        picked = db.scalar(
            select(DeliveryTask.id).where(
                DeliveryTask.order_id == order.id,
                DeliveryTask.kind == TaskKind.PICKUP,
                DeliveryTask.status == TaskStatus.COMPLETED,
            )
        )
        if not picked:  # a reassigned garment is already out of the customer's hands
            logistics.create_task(
                db,
                order,
                TaskKind.PICKUP,
                max(order.pickup_date or local_today(), local_today()),
                order.pickup_slot_start,
                order.pickup_slot_end,
                order.pickup_notes,
            )


def _own_offer(db: Session, workshop: Workshop, order_id: uuid.UUID) -> tuple[Order, Assignment]:
    order = _lock_order(db, order_id)
    assignment = active_tailor_assignment(db, order_id) if order else None
    if assignment is None or assignment.workshop_id != workshop.id:
        raise NotFound("This order request is no longer available.")
    return order, assignment


def accept_offer(db: Session, workshop: Workshop, order_id: uuid.UUID) -> Order:
    order, assignment = _own_offer(db, workshop, order_id)
    if assignment.status != AssignmentStatus.OFFERED:
        raise Conflict("You already accepted this order.")
    if assignment.expires_at and assignment.expires_at <= utcnow():
        raise Conflict("This request has expired.", code="offer_expired")
    require_status(order, OrderStatus.AWAITING_ACCEPTANCE)
    _accept(db, order, assignment, workshop.tailor.user)
    db.commit()
    return order


def _release(db: Session, order: Order, assignment: Assignment, status: AssignmentStatus, actor, reason) -> None:
    assignment.status, assignment.responded_at = status, utcnow()
    assignment.response_reason = reason
    order.workshop = None
    order.accepted_at = None
    order.stage, order.progress = None, 0
    transition(db, order, OrderStatus.PLACED, status.value, actor, reason)
    db.flush()


def reject_offer(db: Session, workshop: Workshop, order_id: uuid.UUID, reason: str) -> None:
    order, assignment = _own_offer(db, workshop, order_id)
    if assignment.status != AssignmentStatus.OFFERED:
        raise Conflict("Use 'cancel accepted order' for an order you already accepted.")
    _release(db, order, assignment, AssignmentStatus.REJECTED, workshop.tailor.user, reason)
    auto_assign(db, order)
    db.commit()


def withdraw_accepted(db: Session, workshop: Workshop, order_id: uuid.UUID, reason: str) -> None:
    """A tailor may give an order back only before production starts."""
    from app.modules.logistics import service as logistics

    order, assignment = _own_offer(db, workshop, order_id)
    require_status(order, OrderStatus.ASSIGNED)
    for task in db.scalars(
        select(DeliveryTask).where(DeliveryTask.order_id == order.id, DeliveryTask.status.in_(OPEN_TASK))
    ):
        if task.status not in (TaskStatus.PENDING, TaskStatus.ASSIGNED, TaskStatus.ACCEPTED):
            raise Conflict("The rider is already handling this garment. Contact support.")
        logistics.cancel_task(db, task, workshop.tailor.user, "Tailor withdrew")
    _release(db, order, assignment, AssignmentStatus.CANCELLED, workshop.tailor.user, reason)
    notify_admins(
        db,
        "assignments:write",
        "Tailor withdrew",
        f"{workshop.name} gave back order #{order.code}: {reason}",
        {"order_id": str(order.id)},
    )
    auto_assign(db, order)
    db.commit()


def assign_manually(db: Session, order_id: uuid.UUID, workshop_id: uuid.UUID, actor: User, reason: str | None):
    """Admin assignment or reassignment. Hard checks still apply."""
    from app.modules.logistics import service as logistics

    order = _lock_order(db, order_id)
    if order is None:
        raise NotFound("Order was not found.")
    if order.status not in REASSIGNABLE:
        raise Conflict("This order can no longer be reassigned.", code="invalid_order_state")
    current = active_tailor_assignment(db, order.id)
    if current:
        if current.workshop_id == workshop_id:
            raise Conflict("This tailor already has the order.")
        if not reason:
            raise Invalid("A reason is required to reassign an order.")
    candidates = tailor_candidates(db, order, workshop_ids=[workshop_id])
    if not candidates:
        raise Invalid("Tailor was not found or is not verified.")
    candidate = candidates[0]
    if not candidate.eligible:
        raise Conflict("This tailor is not eligible.", code="not_eligible", details=candidate.reasons)
    if current:
        old = current.workshop
        current.status, current.responded_at, current.response_reason = (
            AssignmentStatus.REASSIGNED,
            utcnow(),
            reason,
        )
        for task in db.scalars(
            select(DeliveryTask).where(DeliveryTask.order_id == order.id, DeliveryTask.status.in_(OPEN_TASK))
        ):
            if task.status not in (TaskStatus.PENDING, TaskStatus.ASSIGNED, TaskStatus.ACCEPTED):
                raise Conflict("A rider is moving this garment. Wait until the trip ends.")
            logistics.cancel_task(db, task, actor, "Order reassigned")
        notify(db, old.tailor.user_id, "order.unassigned", order_code=order.code)
        order.stage, order.progress, order.accepted_at = None, 0, None
        db.flush()
    assignment = offer_tailor(db, order, candidate, AssignmentSource.MANUAL, actor, reason)
    audit.record(
        db,
        actor,
        "reassign" if current else "assign",
        "assignments",
        f"Order #{order.code} assigned to {candidate.subject.name}",
        assignment,
        {"reason": reason, "score": candidate.score},
    )
    db.commit()
    return assignment


# ---------------------------------------------------------------- riders


def rider_active_tasks(db: Session, rider_id: uuid.UUID) -> int:
    return db.scalar(
        select(func.count())
        .select_from(DeliveryTask)
        .where(DeliveryTask.rider_id == rider_id, DeliveryTask.status.in_(OPEN_TASK))
    )


def evaluate_rider(db: Session, task: DeliveryTask, rider: Rider, config: dict, weights: dict) -> Candidate:
    candidate = Candidate(rider, True)
    reasons = candidate.reasons
    now = local_now()
    scheduled_today = task.scheduled_date <= now.date()
    if rider.verification_status != VerificationStatus.APPROVED or rider.user.status != UserStatus.ACTIVE:
        reasons.append("Not verified or not active")
    if rider.vehicle is None:
        reasons.append("No vehicle registered")
    else:
        items = sum(i.quantity for i in task.order.items)
        if items > config["large_order_items"] and rider.vehicle.vehicle_type not in (
            VehicleType.CAR,
            VehicleType.VAN,
        ):
            reasons.append("Vehicle too small for this order")
    if scheduled_today:
        if not rider.is_online:
            reasons.append("Offline")
        if on_break(rider):
            reasons.append("On a break")
    elif task.slot_start:
        when = now.replace(
            year=task.scheduled_date.year,
            month=task.scheduled_date.month,
            day=task.scheduled_date.day,
            hour=task.slot_start.hour,
            minute=task.slot_start.minute,
        )
        if not in_schedule(rider, when) or on_break(rider, when):
            reasons.append("Not working at the scheduled time")
    load = rider_active_tasks(db, rider.id) - (task.rider_id == rider.id)
    candidate.workload = load
    maximum = config["max_active_tasks"]
    if load >= maximum:
        reasons.append("Too many active tasks")
    distance = None
    fresh = rider.location_at and utcnow() - rider.location_at <= timedelta(
        minutes=config["location_max_age_minutes"]
    )
    if fresh:
        distance = haversine_km(rider.latitude, rider.longitude, task.origin_latitude, task.origin_longitude)
    candidate.distance_km = None if distance is None else round(distance, 2)
    candidate.breakdown = {
        "distance": UNKNOWN if distance is None else max(0.0, 1 - distance / 20),
        "workload": max(0.0, 1 - load / maximum),
        "rating": float(rider.rating_avg) / 5 if rider.rating_count else NEW_WORKSHOP,
    }
    candidate.score = weighted(candidate.breakdown, weights)
    candidate.eligible = not reasons
    return candidate


def rider_candidates(db: Session, task: DeliveryTask, rider_ids: list | None = None) -> list[Candidate]:
    config = settings_service.get(db, "rider_pay")
    weights = settings_service.get(db, "assignment")["rider_weights"]
    stmt = (
        select(Rider)
        .join(User, User.id == Rider.user_id)
        .where(Rider.verification_status == VerificationStatus.APPROVED, User.status == UserStatus.ACTIVE)
    )
    if rider_ids:
        stmt = stmt.where(Rider.id.in_(rider_ids))
    result = [evaluate_rider(db, task, r, config, weights) for r in db.scalars(stmt).unique()]
    result.sort(key=lambda c: (not c.eligible, -c.score))
    return result


def active_rider_assignment(db: Session, task_id: uuid.UUID) -> Assignment | None:
    return db.scalar(
        select(Assignment).where(
            Assignment.task_id == task_id,
            Assignment.assignee_type == AssigneeType.RIDER,
            Assignment.status.in_(ACTIVE_ASSIGNMENT),
        )
    )


def offer_rider(
    db: Session, task: DeliveryTask, candidate: Candidate, source: AssignmentSource, actor=None, reason=None
) -> Assignment:
    if not candidate.eligible:
        raise Conflict("This rider is not eligible.", code="not_eligible", details=candidate.reasons)
    rider = candidate.subject
    config = settings_service.get(db, "rider_pay")
    db.execute(select(Rider.id).where(Rider.id == rider.id).with_for_update())
    if rider_active_tasks(db, rider.id) >= config["max_active_tasks"]:
        raise Conflict("This rider just reached the task limit.", code="not_eligible")
    expires = utcnow() + timedelta(minutes=config["offer_minutes"]) if source == AssignmentSource.AUTO else None
    assignment = Assignment(
        order_id=task.order_id,
        assignee_type=AssigneeType.RIDER,
        rider=rider,
        task_id=task.id,
        source=source,
        score=Decimal(str(candidate.score)),
        score_breakdown=candidate.breakdown,
        assigned_by=actor.id if actor else None,
        reason=reason,
        expires_at=expires,
    )
    db.add(assignment)
    task.rider, task.status = rider, TaskStatus.ASSIGNED
    db.flush()
    notify(
        db,
        rider.user_id,
        "task.offered",
        {"task_id": str(task.id), "order_id": str(task.order_id)},
        kind=task.kind.value,
        order_code=task.order.code,
        area=task.origin_address[:80],
    )
    return assignment


def auto_assign_rider(db: Session, task: DeliveryTask) -> Assignment | None:
    """Offer a pending task to the best rider, skipping those who already declined it."""
    db.flush()
    if task.status != TaskStatus.PENDING or not settings_service.get(db, "assignment")["auto_enabled"]:
        return None
    declined = set(
        db.scalars(
            select(Assignment.rider_id).where(
                Assignment.task_id == task.id, Assignment.status.not_in(ACTIVE_ASSIGNMENT)
            )
        )
    )
    for candidate in rider_candidates(db, task):
        if candidate.eligible and candidate.subject.id not in declined:
            return offer_rider(db, task, candidate, AssignmentSource.AUTO)
    return None


def assign_rider_manually(db: Session, task_id: uuid.UUID, rider_id: uuid.UUID, actor: User, reason: str | None):
    db.execute(select(DeliveryTask.id).where(DeliveryTask.id == task_id).with_for_update())
    task = db.get(DeliveryTask, task_id, populate_existing=True)
    if task is None:
        raise NotFound("Task was not found.")
    if task.status not in (TaskStatus.PENDING, TaskStatus.ASSIGNED, TaskStatus.ACCEPTED, TaskStatus.TO_ORIGIN):
        raise Conflict("The rider of this task can no longer be changed.")
    current = active_rider_assignment(db, task.id)
    if current:
        if current.rider_id == rider_id:
            raise Conflict("This rider already has the task.")
        if not reason:
            raise Invalid("A reason is required to reassign a rider.")
    candidates = rider_candidates(db, task, [rider_id])
    if not candidates:
        raise Invalid("Rider was not found or is not verified.")
    if not candidates[0].eligible:
        raise Conflict("This rider is not eligible.", code="not_eligible", details=candidates[0].reasons)
    if current:
        current.status, current.responded_at, current.response_reason = (
            AssignmentStatus.REASSIGNED,
            utcnow(),
            reason,
        )
        notify(db, current.rider.user_id, "task.cancelled", kind=task.kind.value, order_code=task.order.code)
        task.accepted_at = None
        db.flush()
    assignment = offer_rider(db, task, candidates[0], AssignmentSource.MANUAL, actor, reason)
    audit.record(
        db,
        actor,
        "reassign" if current else "assign",
        "assignments",
        f"{task.kind.value.title()} for #{task.order.code} assigned to {candidates[0].subject.user.full_name}",
        assignment,
        {"reason": reason},
    )
    db.commit()
    return assignment


# ---------------------------------------------------------------- scheduler


def expire_offers(db: Session | None = None) -> int:
    if db is None:
        with SessionLocal() as own:
            return expire_offers(own)
    ids = db.execute(
        select(Assignment.id, Assignment.order_id).where(
            Assignment.status == AssignmentStatus.OFFERED, Assignment.expires_at <= utcnow()
        )
    ).all()
    count = 0
    for assignment_id, order_id in ids:
        order = _lock_order(db, order_id)
        assignment = db.get(Assignment, assignment_id, populate_existing=True)
        if assignment.status != AssignmentStatus.OFFERED:
            db.rollback()
            continue
        if assignment.assignee_type == AssigneeType.TAILOR:
            _release(db, order, assignment, AssignmentStatus.EXPIRED, None, "No response in time")
            auto_assign(db, order)
        else:
            task = db.get(DeliveryTask, assignment.task_id)
            assignment.status, assignment.responded_at = AssignmentStatus.EXPIRED, utcnow()
            task.rider, task.status = None, TaskStatus.PENDING
            auto_assign_rider(db, task)
        db.commit()
        count += 1
    return count


def assign_pending(db: Session | None = None, today: date | None = None) -> int:
    """Retry unmatched orders and today's tasks without a rider."""
    if db is None:
        with SessionLocal() as own:
            return assign_pending(own, today)
    today = today or local_today()
    made = 0
    orders = db.scalars(
        select(Order.id).where(
            Order.status == OrderStatus.PLACED,
            (Order.payment_method == "cash_on_delivery") | (Order.payment_status == "paid"),
        )
    ).all()
    for order_id in orders:
        order = _lock_order(db, order_id)
        # Avoid repeating "no tailor" alerts every few minutes.
        candidates = [c for c in tailor_candidates(db, order) if c.eligible]
        if any(c.subject.id not in _excluded_workshops(db, order.id) for c in candidates):
            made += auto_assign(db, order) is not None
        db.commit()
    tasks = db.scalars(
        select(DeliveryTask.id).where(
            DeliveryTask.status == TaskStatus.PENDING, DeliveryTask.scheduled_date <= today
        )
    ).all()
    for task_id in tasks:
        db.execute(select(DeliveryTask.id).where(DeliveryTask.id == task_id).with_for_update())
        task = db.get(DeliveryTask, task_id, populate_existing=True)
        made += auto_assign_rider(db, task) is not None
        db.commit()
    return made
