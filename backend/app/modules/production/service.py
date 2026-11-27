"""Production stages, quality inspection, fittings and revisions."""

import uuid
from datetime import datetime, timedelta

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.database import SessionLocal, utcnow
from app.core.errors import Conflict, Invalid, NotFound
from app.modules.files.models import FilePurpose
from app.modules.files.service import claim_file
from app.modules.logistics import service as logistics
from app.modules.logistics.models import TaskKind
from app.modules.notifications.models import Notification
from app.modules.notifications.service import notify
from app.modules.orders.models import HandoverMethod, ImageKind, Order, OrderImage, OrderStatus, ProductionStage
from app.modules.orders.state import add_history, require_status, transition
from app.modules.production.models import (
    FitSatisfaction,
    Fitting,
    FittingLocation,
    FittingStatus,
    ProductionUpdate,
    QualityCheck,
    QualityCheckItem,
    Revision,
    RevisionStatus,
)
from app.modules.tailors import service as tailors
from app.modules.users.models import User
from app.utils.dates import BUSINESS_TZ, local_today

P = ProductionStage
PROGRESS = {
    P.WORK_STARTED: 10,
    P.CUTTING: 25,
    P.STITCHING: 50,
    P.FITTING: 65,
    P.FINISHING: 80,
    P.QUALITY_INSPECTION: 90,
}
STAGE_LABELS = {
    P.CUTTING: "Cutting completed",
    P.STITCHING: "Stitching in progress",
    P.FITTING: "Ready for fitting",
    P.FINISHING: "Finishing",
    P.QUALITY_INSPECTION: "Quality check",
}
QUALITY_ITEMS = {
    "measurements_match": "Measurements match",
    "stitching_neat": "Stitching is neat and clean",
    "finishing": "Finishing (piping, edges, etc.)",
    "buttons_hooks": "Buttons / hooks properly fixed",
    "no_loose_threads": "No loose threads",
    "fabric_design": "Fabric and design as requested",
    "overall": "Overall quality is approved",
}
WORKING = (OrderStatus.IN_PRODUCTION, OrderStatus.QUALITY_CHECK)
MAX_PHOTOS = 5
FITTING_LENGTH = timedelta(minutes=30)
REVISION_WINDOW = timedelta(days=14)


def _customer_note(db: Session, order: Order, code: str, **context) -> None:
    notify(db, order.customer.user_id, code, {"order_id": str(order.id)}, order_code=order.code, **context)


def start_work(db: Session, order: Order, user: User) -> None:
    require_status(order, OrderStatus.AT_WORKSHOP)
    transition(db, order, OrderStatus.IN_PRODUCTION, "work_started", user)
    order.stage, order.progress, order.work_started_at = P.WORK_STARTED, PROGRESS[P.WORK_STARTED], utcnow()
    db.add(ProductionUpdate(order_id=order.id, stage=P.WORK_STARTED, created_by=user.id))
    _customer_note(db, order, "order.work_started")
    db.commit()


def add_update(
    db: Session, order: Order, user: User, stage: ProductionStage, note: str | None, photo_ids: list[uuid.UUID]
) -> ProductionUpdate:
    require_status(order, *WORKING)
    if stage not in PROGRESS or stage == P.WORK_STARTED:
        raise Invalid("Choose a production stage.", details=[s.value for s in STAGE_LABELS])
    if len(photo_ids) > MAX_PHOTOS:
        raise Invalid(f"Add up to {MAX_PHOTOS} photos per update.")
    changed = stage != order.stage
    update = ProductionUpdate(order_id=order.id, stage=stage, note=note, created_by=user.id)
    db.add(update)
    db.flush()
    for file_id in dict.fromkeys(photo_ids):
        claim_file(db, file_id, user, FilePurpose.PRODUCTION)
        order.images.append(OrderImage(file_id=file_id, kind=ImageKind.PRODUCTION, production_update_id=update.id))
    order.stage, order.progress = stage, PROGRESS[stage]
    target = OrderStatus.QUALITY_CHECK if stage == P.QUALITY_INSPECTION else OrderStatus.IN_PRODUCTION
    transition(db, order, target, "progress", user, note or STAGE_LABELS[stage])
    if changed:
        _customer_note(db, order, "order.progress", stage=STAGE_LABELS[stage])
    db.commit()
    db.refresh(update)
    return update


def quality_check(
    db: Session, order: Order, user: User, results: dict[str, bool], note: str | None
) -> QualityCheck:
    require_status(order, *WORKING)
    if set(results) != set(QUALITY_ITEMS):
        raise Invalid("Answer every item of the checklist.", details=sorted(QUALITY_ITEMS))
    check = QualityCheck(
        order_id=order.id,
        checked_by=user.id,
        passed=all(results.values()),
        note=note,
        items=[QualityCheckItem(code=c, passed=ok) for c, ok in results.items()],
    )
    db.add(check)
    db.flush()
    if check.passed:
        order.stage, order.progress = P.QUALITY_INSPECTION, PROGRESS[P.QUALITY_INSPECTION]
        transition(db, order, OrderStatus.QUALITY_CHECK, "quality_passed", user, note)
    else:
        order.stage, order.progress = P.FINISHING, PROGRESS[P.FINISHING]
        transition(db, order, OrderStatus.IN_PRODUCTION, "quality_failed", user, note)
    db.commit()
    return check


def latest_check(db: Session, order_id: uuid.UUID) -> QualityCheck | None:
    return db.scalar(
        select(QualityCheck)
        .where(QualityCheck.order_id == order_id)
        .order_by(QualityCheck.created_at.desc())
        .limit(1)
    )


def mark_ready(db: Session, order: Order, user: User) -> None:
    require_status(order, OrderStatus.QUALITY_CHECK)
    check = latest_check(db, order.id)
    if check is None or not check.passed:
        raise Conflict("Complete the quality checklist first.", code="quality_check_required")
    transition(db, order, OrderStatus.READY, "ready", user)
    order.stage, order.progress, order.ready_at = P.READY, 100, utcnow()
    db.add(ProductionUpdate(order_id=order.id, stage=P.READY, created_by=user.id))
    _customer_note(db, order, "order.ready")
    if order.delivery_method == HandoverMethod.DOORSTEP:
        logistics.create_task(db, order, TaskKind.DELIVERY, local_today())
    db.commit()


# ---------------------------------------------------------------- fittings

FITTABLE = (OrderStatus.IN_PRODUCTION, OrderStatus.QUALITY_CHECK, OrderStatus.READY, OrderStatus.DELIVERED)


def _check_slot(db: Session, order: Order, starts_at: datetime, location, ignore: uuid.UUID | None) -> datetime:
    if starts_at.tzinfo is None:
        raise Invalid("Include the timezone in the fitting time.")
    if starts_at <= utcnow() + timedelta(minutes=30):
        raise Invalid("Choose a time at least 30 minutes from now.")
    if starts_at > utcnow() + timedelta(days=90):
        raise Invalid("Choose a date within three months.")
    workshop = order.workshop
    if location == FittingLocation.HOME and not workshop.home_fitting:
        raise Invalid("This tailor offers fittings at the shop only.")
    ends_at = starts_at + FITTING_LENGTH
    local, local_end = starts_at.astimezone(BUSINESS_TZ), ends_at.astimezone(BUSINESS_TZ)
    day = local.date()
    if not tailors.working_days(db, workshop, day, day):
        raise Invalid("The workshop is closed on that day.", code="slot_unavailable")
    hours = next((h for h in workshop.hours if h.weekday == day.weekday()), None)
    if hours and hours.is_open and not (hours.opens <= local.time() and local_end.time() <= hours.closes):
        raise Invalid("Choose a time within working hours.", code="slot_unavailable")
    db.execute(select(type(workshop).id).where(type(workshop).id == workshop.id).with_for_update())
    clash = db.scalar(
        select(Fitting.id)
        .join(Order, Order.id == Fitting.order_id)
        .where(
            Order.workshop_id == workshop.id,
            Fitting.status == FittingStatus.SCHEDULED,
            Fitting.starts_at < ends_at,
            Fitting.ends_at > starts_at,
            Fitting.id != (ignore or uuid.UUID(int=0)),
        )
        .limit(1)
    )
    if clash:
        raise Conflict("That time slot is taken. Choose another.", code="slot_unavailable")
    return ends_at


def book_fitting(db: Session, order: Order, starts_at: datetime, location: FittingLocation) -> Fitting:
    require_status(order, *FITTABLE)
    existing = db.scalar(
        select(Fitting.id).where(
            Fitting.order_id == order.id, Fitting.status == FittingStatus.SCHEDULED, Fitting.ends_at > utcnow()
        )
    )
    if existing:
        raise Conflict("A fitting is already booked. Reschedule it instead.")
    ends_at = _check_slot(db, order, starts_at, location, None)
    fitting = Fitting(order_id=order.id, location=location, starts_at=starts_at, ends_at=ends_at)
    db.add(fitting)
    add_history(db, order, "fitting_booked", order.customer.user)
    _fitting_notes(db, order, starts_at)
    db.commit()
    return fitting


def _fitting_notes(db: Session, order: Order, starts_at: datetime) -> None:
    when = f"{starts_at.astimezone(BUSINESS_TZ):%d %b at %I:%M %p}"
    _customer_note(db, order, "fitting.scheduled", when=when)
    notify(
        db,
        order.workshop.tailor.user_id,
        "fitting.booked",
        {"order_id": str(order.id)},
        order_code=order.code,
        when=when,
    )


def get_fitting(db: Session, order: Order, fitting_id: uuid.UUID) -> Fitting:
    fitting = db.get(Fitting, fitting_id)
    if fitting is None or fitting.order_id != order.id:
        raise NotFound("Fitting was not found.")
    return fitting


def reschedule_fitting(db: Session, order: Order, fitting: Fitting, starts_at: datetime) -> Fitting:
    if fitting.status != FittingStatus.SCHEDULED:
        raise Conflict("This fitting can no longer be changed.")
    fitting.ends_at = _check_slot(db, order, starts_at, fitting.location, fitting.id)
    fitting.starts_at = starts_at
    add_history(db, order, "fitting_rescheduled", None)
    _fitting_notes(db, order, starts_at)
    db.commit()
    return fitting


def cancel_fitting(db: Session, order: Order, fitting: Fitting, actor: User, reason: str | None) -> None:
    if fitting.status != FittingStatus.SCHEDULED:
        raise Conflict("This fitting can no longer be cancelled.")
    fitting.status, fitting.cancel_reason = FittingStatus.CANCELLED, reason
    add_history(db, order, "fitting_cancelled", actor, reason)
    _customer_note(db, order, "fitting.cancelled")
    db.commit()


def complete_fitting(db: Session, order: Order, fitting: Fitting, actor: User) -> None:
    if fitting.status != FittingStatus.SCHEDULED:
        raise Conflict("This fitting is not open.")
    if fitting.starts_at > utcnow():
        raise Conflict("The fitting has not started yet.")
    fitting.status = FittingStatus.COMPLETED
    add_history(db, order, "fitting_completed", actor)
    db.commit()


def fitting_feedback(
    db: Session, fitting: Fitting, rating: int, feedback: str | None, satisfaction: FitSatisfaction | None
) -> Fitting:
    if fitting.status == FittingStatus.CANCELLED or fitting.starts_at > utcnow():
        raise Conflict("Feedback is available after the fitting.")
    fitting.rating, fitting.feedback = rating, feedback
    fitting.satisfaction = satisfaction or fitting.satisfaction
    fitting.status = FittingStatus.COMPLETED
    db.commit()
    return fitting


def fitting_reminders(db: Session | None = None) -> int:
    if db is None:
        with SessionLocal() as own:
            return fitting_reminders(own)
    now = utcnow()
    rows = db.scalars(
        select(Fitting).where(
            Fitting.status == FittingStatus.SCHEDULED, Fitting.starts_at.between(now, now + timedelta(hours=24))
        )
    ).all()
    sent = 0
    for fitting in rows:
        key = f"{fitting.id}:{fitting.starts_at.isoformat()}"
        if db.scalar(
            select(Notification.id)
            .where(Notification.code == "fitting.reminder", Notification.data["key"].astext == key)
            .limit(1)
        ):
            continue
        order = db.get(Order, fitting.order_id)
        notify(
            db,
            order.customer.user_id,
            "fitting.reminder",
            {"order_id": str(order.id), "key": key},
            when=f"{fitting.starts_at.astimezone(BUSINESS_TZ):%d %b at %I:%M %p}",
            order_code=order.code,
        )
        sent += 1
    db.commit()
    return sent


# ---------------------------------------------------------------- revisions

REVISION_CHANGES = ("length", "fit", "sleeves", "neck_collar", "other")
REVISION_FLOW = {
    "approve": (RevisionStatus.REQUESTED, RevisionStatus.APPROVED),
    "reject": (RevisionStatus.REQUESTED, RevisionStatus.REJECTED),
    "start": (RevisionStatus.APPROVED, RevisionStatus.IN_PROGRESS),
    "ready": (RevisionStatus.IN_PROGRESS, RevisionStatus.READY),
    "complete": (RevisionStatus.READY, RevisionStatus.COMPLETED),
}


def request_revision(
    db: Session, order: Order, user: User, changes: list[str], details: str, photo_ids: list[uuid.UUID]
) -> Revision:
    require_status(order, OrderStatus.READY, OrderStatus.DELIVERED, OrderStatus.COMPLETED, *WORKING)
    if order.status == OrderStatus.COMPLETED and utcnow() - order.completed_at > REVISION_WINDOW:
        raise Conflict("The revision period for this order has ended. Place an alteration order.")
    if not changes or set(changes) - set(REVISION_CHANGES):
        raise Invalid("Select the changes you need.", details=list(REVISION_CHANGES))
    if len(photo_ids) > MAX_PHOTOS:
        raise Invalid(f"Add up to {MAX_PHOTOS} photos.")
    open_one = db.scalar(
        select(Revision.id).where(
            Revision.order_id == order.id,
            Revision.status.not_in((RevisionStatus.COMPLETED, RevisionStatus.REJECTED)),
        )
    )
    if open_one:
        raise Conflict("A revision is already open for this order.")
    revision = Revision(order_id=order.id, changes=sorted(set(changes)), details=details)
    db.add(revision)
    db.flush()
    for file_id in dict.fromkeys(photo_ids):
        claim_file(db, file_id, user, FilePurpose.ISSUE, FilePurpose.GARMENT, FilePurpose.REFERENCE)
        db.add(OrderImage(order_id=order.id, revision_id=revision.id, file_id=file_id, kind=ImageKind.REVISION))
    add_history(db, order, "revision_requested", user, details)
    notify(
        db, order.workshop.tailor.user_id, "revision.requested", {"order_id": str(order.id)}, order_code=order.code
    )
    db.commit()
    db.refresh(revision)
    return revision


def advance_revision(db: Session, order: Order, revision: Revision, user: User, action: str, note: str | None):
    required, target = REVISION_FLOW[action]
    if revision.status != required:
        raise Conflict(f"This revision is {revision.status.value.replace('_', ' ')}.")
    if action == "reject" and not note:
        raise Invalid("Explain why the revision cannot be done.")
    revision.status = target
    if action == "complete":
        revision.completion_notes, revision.completed_at = note, utcnow()
        # Give the customer a fresh window to check the corrected garment.
        if order.status == OrderStatus.DELIVERED:
            order.delivered_at = utcnow()
    elif note:
        revision.response_note = note
    add_history(db, order, f"revision_{target.value}", user, note)
    _customer_note(db, order, "revision.updated", status=target.value.replace("_", " "))
    db.commit()
    return revision
