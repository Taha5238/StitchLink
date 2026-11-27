"""Pickup and delivery legs: creation, rider progress, QR / OTP verification, failure and reschedule."""

import hmac
import uuid
from datetime import date, time
from decimal import Decimal

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.database import SessionLocal, utcnow
from app.core.errors import Conflict, Invalid, NotFound, TooManyRequests
from app.core.security import decrypt, encrypt, new_token, numeric_code
from app.modules.assignments import engine as assignments
from app.modules.assignments.models import AssignmentStatus
from app.modules.customers.models import CustomerAddress
from app.modules.files.models import FilePurpose
from app.modules.files.service import claim_file
from app.modules.logistics.models import (
    OPEN_TASK,
    DeliveryTask,
    TaskEvent,
    TaskKind,
    TaskStatus,
    task_code_seq,
)
from app.modules.notifications.service import notify, notify_admins
from app.modules.orders.models import Order, OrderStatus
from app.modules.orders.state import add_history, participants, transition
from app.modules.platform import settings_service
from app.modules.riders.models import Rider
from app.modules.users.models import User
from app.utils.dates import local_today
from app.utils.geo import road_km
from app.websocket.events import emit

OTP_LENGTH = 4
MAX_OTP_ATTEMPTS = 5
T = TaskStatus
# Rider progress: action -> (allowed current states, new state)
STEPS: dict[str, tuple[tuple[TaskStatus, ...], TaskStatus]] = {
    "start": ((T.ACCEPTED,), T.TO_ORIGIN),
    "arrive_origin": ((T.ACCEPTED, T.TO_ORIGIN), T.AT_ORIGIN),
    "head_to_destination": ((T.PICKED_UP,), T.TO_DESTINATION),
    "arrive_destination": ((T.PICKED_UP, T.TO_DESTINATION), T.AT_DESTINATION),
}
BEFORE_PICKUP = (T.PENDING, T.ASSIGNED, T.ACCEPTED, T.TO_ORIGIN, T.AT_ORIGIN)


def _event(
    db: Session, task: DeliveryTask, actor: User | None, note: str | None = None, lat=None, lng=None
) -> None:
    db.add(
        TaskEvent(
            task_id=task.id,
            status=task.status,
            actor_id=actor.id if actor else None,
            note=note,
            latitude=lat,
            longitude=lng,
        )
    )
    users = participants(task.order)
    if task.rider:
        users.append(task.rider.user_id)
    emit(
        db,
        "task.status",
        {"task_id": task.id, "order_id": task.order_id, "kind": task.kind, "status": task.status},
        users=users,
        order_id=task.order_id,
    )


def _endpoints(db: Session, order: Order, kind: TaskKind) -> dict:
    address_id = order.pickup_address_id if kind == TaskKind.PICKUP else order.delivery_address_id
    address = db.get(CustomerAddress, address_id) if address_id else None
    workshop = order.workshop
    if address is None or workshop is None:
        raise Conflict("This order has no complete route for a rider.")
    customer = {
        "name": address.recipient_name,
        "phone": address.phone,
        "address": f"{address.line1}, {address.area}, {address.city}",
        "latitude": address.latitude,
        "longitude": address.longitude,
    }
    shop = {
        "name": workshop.name,
        "phone": workshop.phone or workshop.tailor.user.phone,
        "address": f"{workshop.address}, {workshop.area}, {workshop.city}",
        "latitude": workshop.latitude,
        "longitude": workshop.longitude,
    }
    origin, destination = (customer, shop) if kind == TaskKind.PICKUP else (shop, customer)
    return {f"origin_{k}": v for k, v in origin.items()} | {f"destination_{k}": v for k, v in destination.items()}


def fees(db: Session, kind: TaskKind, distance: Decimal | None) -> tuple[Decimal, Decimal]:
    pay = settings_service.get(db, "rider_pay")
    base = Decimal(pay["pickup_base" if kind == TaskKind.PICKUP else "delivery_base"])
    extra = max(Decimal("0"), (distance or Decimal("0")) - Decimal(pay["included_km"]))
    return base, (extra * Decimal(pay["per_extra_km"])).quantize(Decimal("1"))


def create_task(
    db: Session,
    order: Order,
    kind: TaskKind,
    day: date,
    slot_start: time | None = None,
    slot_end: time | None = None,
    note: str | None = None,
    previous: DeliveryTask | None = None,
) -> DeliveryTask:
    """Create a leg and try to find a rider. The caller commits."""
    ends = _endpoints(db, order, kind)
    distance = road_km(
        ends["origin_latitude"],
        ends["origin_longitude"],
        ends["destination_latitude"],
        ends["destination_longitude"],
    )
    base, bonus = fees(db, kind, distance)
    task = DeliveryTask(
        code=f"TSK-{db.scalar(select(task_code_seq.next_value()))}",
        order=order,
        kind=kind,
        status=T.PENDING,
        scheduled_date=day,
        slot_start=slot_start,
        slot_end=slot_end,
        notes=note,
        qr_code=f"{order.code}-{kind.value[0].upper()}-{new_token(9)}",
        otp_encrypted=encrypt(numeric_code(OTP_LENGTH)),
        distance_km=distance,
        base_fee=base,
        distance_bonus=bonus,
        attempt=previous.attempt + 1 if previous else 1,
        previous_task_id=previous.id if previous else None,
        **ends,
    )
    db.add(task)
    db.flush()
    _event(db, task, None, note)
    if day <= local_today():
        assignments.auto_assign_rider(db, task)
    return task


def get_task(db: Session, task_id: uuid.UUID, *, lock: bool = False) -> DeliveryTask:
    if lock:
        order_id = db.scalar(select(DeliveryTask.order_id).where(DeliveryTask.id == task_id))
        # Lock order first, then task: the same order everywhere avoids deadlocks.
        if order_id:
            db.execute(select(Order.id).where(Order.id == order_id).with_for_update())
        db.execute(select(DeliveryTask.id).where(DeliveryTask.id == task_id).with_for_update())
    task = db.get(DeliveryTask, task_id, populate_existing=lock)
    if task is None:
        raise NotFound("Task was not found.")
    return task


def rider_task(db: Session, rider: Rider, task_id: uuid.UUID) -> DeliveryTask:
    task = get_task(db, task_id, lock=True)
    if task.rider_id != rider.id:
        raise NotFound("This task is no longer assigned to you.")
    return task


def _require(task: DeliveryTask, *states: TaskStatus) -> None:
    if task.status not in states:
        raise Conflict(
            f"This step is not possible while the task is {task.status.value.replace('_', ' ')}.",
            code="invalid_task_state",
        )


def respond(db: Session, rider: Rider, task_id: uuid.UUID, accept: bool, reason: str | None) -> DeliveryTask:
    task = rider_task(db, rider, task_id)
    _require(task, T.ASSIGNED)
    assignment = assignments.active_rider_assignment(db, task.id)
    if assignment is None or assignment.status != AssignmentStatus.OFFERED:
        raise Conflict("This request is no longer available.")
    if accept:
        if assignment.expires_at and assignment.expires_at <= utcnow():
            raise Conflict("This request has expired.", code="offer_expired")
        assignment.status, assignment.responded_at = AssignmentStatus.ACCEPTED, utcnow()
        task.status, task.accepted_at = T.ACCEPTED, utcnow()
        _event(db, task, rider.user)
        if task.kind == TaskKind.PICKUP:
            notify(
                db,
                task.order.customer.user_id,
                "pickup.assigned",
                {"order_id": str(task.order_id)},
                rider=rider.user.full_name,
                order_code=task.order.code,
            )
    else:
        if not reason:
            raise Invalid("Select a reason for rejecting.")
        _release(db, task, rider, AssignmentStatus.REJECTED, reason)
    db.commit()
    return task


def _release(db: Session, task: DeliveryTask, rider: Rider, status: AssignmentStatus, reason: str) -> None:
    assignment = assignments.active_rider_assignment(db, task.id)
    if assignment:
        assignment.status, assignment.responded_at, assignment.response_reason = status, utcnow(), reason
    task.rider, task.status, task.accepted_at, task.qr_verified_at = None, T.PENDING, None, None
    _event(db, task, rider.user, reason)
    db.flush()
    assignments.auto_assign_rider(db, task)


def advance(db: Session, rider: Rider, task_id: uuid.UUID, action: str, lat=None, lng=None) -> DeliveryTask:
    task = rider_task(db, rider, task_id)
    allowed, target = STEPS[action]
    _require(task, *allowed)
    task.status = target
    _event(db, task, rider.user, lat=lat, lng=lng)
    if action == "start" and task.kind == TaskKind.PICKUP:
        notify(
            db,
            task.order.customer.user_id,
            "pickup.on_the_way",
            {"order_id": str(task.order_id)},
            rider=rider.user.full_name,
            order_code=task.order.code,
        )
    db.commit()
    return task


def collect(db: Session, rider: Rider, task_id: uuid.UUID, qr_code: str) -> DeliveryTask:
    """Rider takes custody of the parcel at the origin after scanning its code."""
    task = rider_task(db, rider, task_id)
    _require(task, T.AT_ORIGIN)
    if not hmac.compare_digest(qr_code.strip().encode(), task.qr_code.encode()):
        raise Invalid("This code does not belong to this order.", code="qr_mismatch")
    order = task.order
    if task.kind == TaskKind.DELIVERY and order.status == OrderStatus.READY:
        transition(db, order, OrderStatus.OUT_FOR_DELIVERY, "out_for_delivery", rider.user)
        notify(
            db,
            order.customer.user_id,
            "delivery.out",
            {"order_id": str(order.id)},
            order_code=order.code,
            otp=decrypt(task.otp_encrypted),
        )
    elif task.kind == TaskKind.DELIVERY and order.status != OrderStatus.CANCELLED:
        raise Conflict("This order is not ready for delivery.", code="invalid_order_state")
    task.status, task.picked_up_at, task.qr_verified_at = T.PICKED_UP, utcnow(), utcnow()
    _event(db, task, rider.user)
    if task.kind == TaskKind.PICKUP:
        add_history(db, order, "picked_up", rider.user, "Garment collected by the rider.")
    db.commit()
    return task


def complete(
    db: Session,
    rider: Rider,
    task_id: uuid.UUID,
    *,
    otp: str | None = None,
    proof_file_id: uuid.UUID | None = None,
    cash_collected: bool = False,
) -> DeliveryTask:
    from app.modules.orders.service import mark_delivered
    from app.modules.payments import service as payments

    task = rider_task(db, rider, task_id)
    _require(task, T.AT_DESTINATION)
    order = task.order
    if task.kind == TaskKind.DELIVERY:
        if task.otp_attempts >= MAX_OTP_ATTEMPTS:
            raise TooManyRequests("Too many wrong codes. Ask support to help.", code="otp_locked")
        if not otp or not hmac.compare_digest(otp.encode(), decrypt(task.otp_encrypted).encode()):
            task.otp_attempts += 1
            db.commit()
            raise Invalid("The delivery code is incorrect.", code="otp_invalid")
        if order.status != OrderStatus.CANCELLED and order.payment_status != "paid":
            if order.payment_method != "cash_on_delivery":
                raise Conflict("Payment for this order is not complete.", code="payment_required")
            if not cash_collected:
                raise Conflict(
                    f"Collect {order.currency} {order.total} in cash and confirm.", code="payment_required"
                )
            payments.collect_cash(db, order, rider.user, task)
    if proof_file_id:
        claim_file(db, proof_file_id, rider.user, FilePurpose.PROOF)
        task.proof_file_id = proof_file_id
    task.status, task.completed_at = T.COMPLETED, utcnow()
    assignment = assignments.active_rider_assignment(db, task.id)
    if assignment:
        assignment.status = AssignmentStatus.COMPLETED
    _event(db, task, rider.user)
    if task.kind == TaskKind.DELIVERY:
        if order.status == OrderStatus.OUT_FOR_DELIVERY:
            mark_delivered(db, order, rider.user)
    elif order.status == OrderStatus.ASSIGNED:
        transition(db, order, OrderStatus.AT_WORKSHOP, "at_workshop", rider.user)
        notify(
            db,
            order.workshop.tailor.user_id,
            "order.garment_arrived",
            {"order_id": str(order.id)},
            order_code=order.code,
        )
        notify(
            db,
            order.customer.user_id,
            "order.received",
            {"order_id": str(order.id)},
            order_code=order.code,
            workshop=order.workshop.name,
        )
    payments.credit_task(db, task)
    db.commit()
    return task


def fail(db: Session, rider: Rider, task_id: uuid.UUID, reason: str, note: str | None) -> DeliveryTask:
    task = rider_task(db, rider, task_id)
    _require(task, T.ACCEPTED, T.TO_ORIGIN, T.AT_ORIGIN, T.PICKED_UP, T.TO_DESTINATION, T.AT_DESTINATION)
    order = task.order
    task.status, task.failed_at = T.FAILED, utcnow()
    task.failure_reason, task.failure_note = reason, note
    assignment = assignments.active_rider_assignment(db, task.id)
    if assignment:
        assignment.status, assignment.response_reason = AssignmentStatus.CANCELLED, reason
    _event(db, task, rider.user, f"{reason}. {note or ''}".strip())
    if task.kind == TaskKind.DELIVERY and order.status == OrderStatus.OUT_FOR_DELIVERY:
        transition(db, order, OrderStatus.READY, "delivery_failed", rider.user, reason)
    else:
        add_history(db, order, f"{task.kind.value}_failed", rider.user, reason)
    notify(
        db,
        order.customer.user_id,
        f"{task.kind.value}.failed",
        {"order_id": str(order.id), "task_id": str(task.id)},
        order_code=order.code,
        reason=reason,
    )
    notify_admins(
        db,
        "operations:write",
        f"Failed {task.kind.value}",
        f"Order #{order.code}: {reason}",
        {"task_id": str(task.id)},
    )
    db.commit()
    return task


def rider_cancel(db: Session, rider: Rider, task_id: uuid.UUID, reason: str) -> None:
    """Give a task back before holding the parcel."""
    task = rider_task(db, rider, task_id)
    _require(task, T.ACCEPTED, T.TO_ORIGIN, T.AT_ORIGIN)
    _release(db, task, rider, AssignmentStatus.CANCELLED, reason)
    db.commit()


def cancel_task(db: Session, task: DeliveryTask, actor: User | None, reason: str) -> None:
    """System / staff cancellation. The caller commits."""
    assignment = assignments.active_rider_assignment(db, task.id)
    rider = task.rider
    if assignment:
        assignment.status, assignment.response_reason = AssignmentStatus.CANCELLED, reason
    task.status = T.CANCELLED
    _event(db, task, actor, reason)
    if rider:
        notify(db, rider.user_id, "task.cancelled", kind=task.kind.value, order_code=task.order.code)
    db.flush()


def reschedule(
    db: Session,
    task: DeliveryTask,
    actor: User,
    day: date,
    slot_start: time | None,
    slot_end: time | None,
    address_id: uuid.UUID | None = None,
) -> DeliveryTask:
    """Move a waiting leg, or open a new attempt for a failed one."""
    if day < local_today():
        raise Invalid("Choose today or a later date.")
    if slot_start and slot_end and slot_end <= slot_start:
        raise Invalid("The time slot is invalid.")
    order = task.order
    if order.status in (OrderStatus.COMPLETED, OrderStatus.DELIVERED):
        raise Conflict("This order is already delivered.")
    if task.status not in (T.PENDING, T.ASSIGNED, T.ACCEPTED, T.FAILED):
        raise Conflict("This trip is already under way or finished.", code="invalid_task_state")
    newer = db.scalar(
        select(DeliveryTask.id).where(
            DeliveryTask.order_id == order.id,
            DeliveryTask.kind == task.kind,
            DeliveryTask.status.in_(OPEN_TASK),
            DeliveryTask.id != task.id,
        )
    )
    if newer:
        raise Conflict("A new attempt is already scheduled.")
    if address_id:
        address = db.get(CustomerAddress, address_id)
        if address is None or address.deleted_at or address.customer_id != order.customer_id:
            raise Invalid("Choose one of your addresses.")
        if task.kind == TaskKind.PICKUP:
            order.pickup_address_id = address.id
        else:
            order.delivery_address_id = address.id
    if task.status != T.FAILED:
        cancel_task(db, task, actor, "Rescheduled")
    if task.kind == TaskKind.PICKUP:
        order.pickup_date, order.pickup_slot_start, order.pickup_slot_end = day, slot_start, slot_end
    new = create_task(db, order, task.kind, day, slot_start, slot_end, task.notes, previous=task)
    add_history(db, order, f"{task.kind.value}_rescheduled", actor, f"{day:%d %b %Y}")
    db.commit()
    return new


def send_reminders(db: Session | None = None) -> int:
    """Remind riders of today's accepted tasks starting within the hour (once per task)."""
    if db is None:
        with SessionLocal() as own:
            return send_reminders(own)
    from datetime import datetime, timedelta

    from app.modules.notifications.models import Notification
    from app.utils.dates import BUSINESS_TZ, local_now

    now = local_now()
    tasks = db.scalars(
        select(DeliveryTask).where(
            DeliveryTask.status == T.ACCEPTED,
            DeliveryTask.scheduled_date == now.date(),
            DeliveryTask.slot_start.is_not(None),
        )
    ).all()
    sent = 0
    for task in tasks:
        starts = datetime.combine(task.scheduled_date, task.slot_start, BUSINESS_TZ)
        if not now <= starts <= now + timedelta(hours=1):
            continue
        already = db.scalar(
            select(Notification.id)
            .where(Notification.code == "task.reminder", Notification.data["task_id"].astext == str(task.id))
            .limit(1)
        )
        if not already:
            notify(
                db,
                task.rider.user_id,
                "task.reminder",
                {"task_id": str(task.id)},
                kind=task.kind.value.title(),
                order_code=task.order.code,
                when=f"{task.slot_start:%I:%M %p}",
            )
            sent += 1
    db.commit()
    return sent
