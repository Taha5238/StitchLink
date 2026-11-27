"""Rider registration, vehicle, schedule, online state and live location."""

import re
import uuid
from datetime import date, datetime, timedelta
from decimal import Decimal

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.database import SessionLocal, utcnow
from app.core.errors import Conflict, Forbidden, Invalid
from app.core.security import decrypt, encrypt, mask
from app.modules.logistics.models import OPEN_TASK, DeliveryTask, TaskStatus
from app.modules.payments.models import LedgerEntry, LedgerType
from app.modules.riders import schemas as s
from app.modules.riders.models import (
    Rider,
    RiderLocation,
    RiderOnlineSession,
    RiderSchedule,
    RiderVehicle,
)
from app.modules.tailors import verification
from app.modules.tailors.models import VerificationStatus
from app.modules.users.models import User, UserStatus
from app.utils.dates import BUSINESS_TZ, day_bounds, local_now, local_today
from app.websocket.events import emit

CNIC = re.compile(r"^\d{5}-?\d{7}-?\d$")


def save_details(db: Session, rider: Rider, data: s.RiderDetailsIn) -> None:
    changes = data.model_dump(exclude_unset=True)
    cnic = changes.pop("cnic_number", None)
    if cnic:
        if not CNIC.match(cnic):
            raise Invalid("Enter a 13 digit CNIC number, e.g. 35202-1234567-8.")
        digits = cnic.replace("-", "")
        if rider.verification_status == VerificationStatus.APPROVED and rider.cnic_encrypted:
            if decrypt(rider.cnic_encrypted) != digits:
                raise Forbidden("A verified CNIC can only be changed by support.")
        rider.cnic_encrypted = encrypt(digits)
    if changes.get("cnic_expiry") and changes["cnic_expiry"] <= date.today():
        raise Invalid("This CNIC has expired.")
    for key, value in changes.items():
        if value is None:
            raise Invalid(f"{key} cannot be empty.")
        setattr(rider, key, value)
    db.commit()


def save_vehicle(db: Session, rider: Rider, data: s.VehicleIn) -> None:
    if data.year > date.today().year + 1:
        raise Invalid("Check the manufacturing year.")
    vehicle = rider.vehicle or RiderVehicle()
    old_number = vehicle.registration_number
    for key, value in data.model_dump().items():
        setattr(vehicle, key, value)
    clash = db.scalar(
        select(RiderVehicle.id).where(
            RiderVehicle.registration_number == data.registration_number, RiderVehicle.rider_id != rider.id
        )
    )
    if clash:
        raise Conflict("This registration number is already registered.")
    rider.vehicle = vehicle
    if rider.verification_status == VerificationStatus.APPROVED and old_number != data.registration_number:
        # A different vehicle has to be verified again.
        rider.verification_status, rider.is_online = VerificationStatus.DRAFT, False
    db.commit()


def missing_registration(rider: Rider) -> list[str]:
    checks = {
        "city": bool(rider.city),
        "date of birth": bool(rider.user.date_of_birth),
        "CNIC number": bool(rider.cnic_encrypted),
        "vehicle details": rider.vehicle is not None,
        "emergency contact": bool(rider.emergency_name and rider.emergency_phone),
    }
    return [name for name, ok in checks.items() if not ok]


def rider_out(db: Session, rider: Rider) -> s.RiderOut:
    from app.modules.authentication.schemas import UserOut

    cnic = None
    if rider.cnic_encrypted:
        cnic = mask(decrypt(rider.cnic_encrypted))
    return s.RiderOut(
        **{
            k: getattr(rider, k)
            for k in s.RiderOut.model_fields
            if k not in ("user", "vehicle", "schedule", "documents", "missing", "cnic_masked")
        },
        cnic_masked=cnic,
        user=UserOut.of(rider.user),
        vehicle=s.VehicleOut.model_validate(rider.vehicle) if rider.vehicle else None,
        schedule=[s.ScheduleDay.model_validate(d) for d in rider.schedule],
        documents=verification.documents(db, rider.user_id),
        missing=missing_registration(rider) + verification.missing_documents(db, rider.user),
    )


# ---------------------------------------------------------------- availability


def on_break(rider: Rider, at: datetime | None = None) -> bool:
    if not (rider.break_enabled and rider.break_start and rider.break_end):
        return False
    local = (at or local_now()).astimezone(BUSINESS_TZ)
    return local.weekday() in rider.break_weekdays and rider.break_start <= local.time() < rider.break_end


def in_schedule(rider: Rider, at: datetime) -> bool:
    if not rider.schedule:
        return True
    local = at.astimezone(BUSINESS_TZ)
    day = next((d for d in rider.schedule if d.weekday == local.weekday()), None)
    return bool(day and day.enabled and day.starts <= local.time() < day.ends)


def _set_online(db: Session, rider: Rider, online: bool) -> None:
    if rider.is_online == online:
        return
    rider.is_online = online
    if online:
        db.add(RiderOnlineSession(rider_id=rider.id, started_at=utcnow()))
    else:
        for session in db.scalars(
            select(RiderOnlineSession).where(
                RiderOnlineSession.rider_id == rider.id, RiderOnlineSession.ended_at.is_(None)
            )
        ):
            session.ended_at = utcnow()


def set_online(db: Session, rider: Rider, online: bool) -> None:
    if online and rider.verification_status != VerificationStatus.APPROVED:
        raise Forbidden("Your account is pending verification.", code="verification_required")
    _set_online(db, rider, online)
    db.commit()


def save_schedule(db: Session, rider: Rider, data: s.ScheduleIn) -> None:
    current = {d.weekday: d for d in rider.schedule}
    for item in data.days:
        row = current.get(item.weekday)
        if row is None:
            row = RiderSchedule(weekday=item.weekday)
            rider.schedule.append(row)
        row.enabled, row.starts, row.ends = item.enabled, item.starts, item.ends
    if data.auto_schedule is not None:
        rider.auto_schedule = data.auto_schedule
    db.commit()


def save_break(db: Session, rider: Rider, data: s.BreakIn) -> None:
    rider.break_enabled = data.enabled
    rider.break_start, rider.break_end = data.start, data.end
    rider.break_weekdays = sorted(set(data.weekdays))
    db.commit()


def apply_auto_schedules(db: Session | None = None) -> int:
    """Scheduler job: bring riders with auto schedule online / offline."""
    if db is None:
        with SessionLocal() as own:
            return apply_auto_schedules(own)
    changed = 0
    now = local_now()
    riders = db.scalars(
        select(Rider)
        .join(User, User.id == Rider.user_id)
        .where(
            Rider.auto_schedule,
            Rider.verification_status == VerificationStatus.APPROVED,
            User.status == UserStatus.ACTIVE,
        )
    ).unique()
    for rider in riders:
        wanted = bool(rider.schedule) and in_schedule(rider, now) and not on_break(rider, now)
        if wanted != rider.is_online:
            _set_online(db, rider, wanted)
            changed += 1
    db.commit()
    return changed


def online_seconds(db: Session, rider_id: uuid.UUID, day: date) -> int:
    start, end = day_bounds(day)
    now = utcnow()
    total = timedelta()
    for session in db.scalars(
        select(RiderOnlineSession).where(
            RiderOnlineSession.rider_id == rider_id,
            RiderOnlineSession.started_at < end,
            (RiderOnlineSession.ended_at.is_(None)) | (RiderOnlineSession.ended_at > start),
        )
    ):
        total += max(timedelta(), min(session.ended_at or now, end) - max(session.started_at, start))
    return int(total.total_seconds())


def today_summary(db: Session, rider: Rider) -> s.Availability:
    start, end = day_bounds(local_today())
    tasks = db.scalar(
        select(func.count())
        .select_from(DeliveryTask)
        .where(
            DeliveryTask.rider_id == rider.id,
            DeliveryTask.status == TaskStatus.COMPLETED,
            DeliveryTask.completed_at >= start,
            DeliveryTask.completed_at < end,
        )
    )
    earnings = db.scalar(
        select(func.coalesce(func.sum(LedgerEntry.amount), 0)).where(
            LedgerEntry.user_id == rider.user_id,
            LedgerEntry.entry_type.in_((LedgerType.TASK_EARNING, LedgerType.INCENTIVE)),
            LedgerEntry.created_at >= start,
            LedgerEntry.created_at < end,
        )
    )
    return s.Availability(
        is_online=rider.is_online,
        on_break=on_break(rider),
        auto_schedule=rider.auto_schedule,
        online_seconds_today=online_seconds(db, rider.id, local_today()),
        completed_today=tasks,
        earnings_today=Decimal(earnings),
    )


# ---------------------------------------------------------------- location


def record_location(db: Session, rider: Rider, data: s.LocationIn) -> None:
    """Store the latest position and stream it to the people watching the rider's orders."""
    now = utcnow()
    rider.latitude, rider.longitude, rider.location_at = data.latitude, data.longitude, now
    tasks = db.scalars(
        select(DeliveryTask).where(
            DeliveryTask.rider_id == rider.id,
            DeliveryTask.status.in_(OPEN_TASK),
            DeliveryTask.status.not_in((TaskStatus.PENDING, TaskStatus.ASSIGNED)),
        )
    ).all()
    # A breadcrumb trail is only kept while the rider is on a job.
    for task in tasks:
        db.add(
            RiderLocation(
                rider_id=rider.id,
                task_id=task.id,
                latitude=data.latitude,
                longitude=data.longitude,
                accuracy_m=data.accuracy_m,
                recorded_at=now,
            )
        )
        emit(
            db,
            "rider.location",
            {
                "task_id": task.id,
                "order_id": task.order_id,
                "latitude": data.latitude,
                "longitude": data.longitude,
                "recorded_at": now,
            },
            order_id=task.order_id,
        )
    db.commit()
